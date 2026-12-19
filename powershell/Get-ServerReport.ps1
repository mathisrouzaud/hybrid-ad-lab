<#
.SYNOPSIS
Creates an HTML health report for one or more Windows computers.

.DESCRIPTION
Collects system, memory, disk and stopped automatic service information
with CIM, then writes one HTML report. A computer that cannot be reached
appears as an error in the report and does not stop the script.

.PARAMETER ComputerName
One or more computer names. Default: localhost.

.PARAMETER OutputPath
Existing folder where the report is saved.

.PARAMETER DiskWarningPercent
A disk is flagged WARNING when its free space is below this percentage (1-99).
Default: 15.

.EXAMPLE
.\Get-ServerReport.ps1 -OutputPath .\reports

Creates a report for the local computer.

.EXAMPLE
.\Get-ServerReport.ps1 -ComputerName SRV01, DC01 -OutputPath .\reports -DiskWarningPercent 20

Creates a report for two servers with a 20 % disk threshold.

.PARAMETER Credential
Account used for remote computers. Ignored for the local computer.
Default: the current user.

.EXAMPLE
.\Get-ServerReport.ps1 -ComputerName SRV01 -OutputPath .\reports -Credential (Get-Credential)

Asks for an account, then uses it to connect to SRV01.

.OUTPUTS
System.String. The path of the HTML report.
#>


[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()]
    [string[]]$ComputerName = 'localhost',

    [Parameter(Mandatory)]
    [ValidateScript({
        if (Test-Path -Path $_ -PathType Container) { $true }
        else { throw "Folder not found: $_" }
    })]
    [string]$OutputPath,

    [ValidateRange(1, 99)]
    [int]$DiskWarningPercent = 15,

    [pscredential]$Credential
)

$threshold = $DiskWarningPercent

$fragments = foreach ($computer in $ComputerName) {
    Write-Verbose "Collecting data from $computer"
    "<h2>$([System.Net.WebUtility]::HtmlEncode($computer))</h2>"

    $session = $null
    $cim = @{ ErrorAction = 'Stop' }

    try {
        if ($computer -notin 'localhost', '.', $env:COMPUTERNAME) {
            $sessionParams = @{ ComputerName = $computer; ErrorAction = 'Stop' }
            if ($Credential) { $sessionParams.Credential = $Credential }
            $session = New-CimSession @sessionParams
            $cim.CimSession = $session
        }

        $os = Get-CimInstance @cim -ClassName Win32_OperatingSystem
        $uptime = (Get-Date) - $os.LastBootUpTime

        $system = [pscustomobject]@{
            ComputerName = $os.CSName
            OS           = $os.Caption
            Version      = $os.Version
            LastBoot     = $os.LastBootUpTime
            Uptime       = '{0} d {1} h {2} min' -f $uptime.Days, $uptime.Hours, $uptime.Minutes
        }

        $usedKB = $os.TotalVisibleMemorySize - $os.FreePhysicalMemory

        $memory = [pscustomobject]@{
            TotalGB     = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
            FreeGB      = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
            UsedPercent = [math]::Round($usedKB / $os.TotalVisibleMemorySize * 100, 1)
        }

        $disks = Get-CimInstance @cim -ClassName Win32_LogicalDisk -Filter 'DriveType=3' |
            Select-Object -Property @{Name = 'Drive'; Expression = { $_.DeviceID } },
                @{Name = 'SizeGB'; Expression = { [math]::Round($_.Size / 1GB, 1) } },
                @{Name = 'FreeGB'; Expression = { [math]::Round($_.FreeSpace / 1GB, 1) } },
                @{Name = 'FreePercent'; Expression = { [math]::Round($_.FreeSpace / $_.Size * 100, 1) } },
                @{Name = 'Status'; Expression = {
                    if (($_.FreeSpace / $_.Size * 100) -lt $threshold) { 'WARNING' } else { 'OK' }
                } }

        $services = Get-CimInstance @cim -ClassName Win32_Service -Filter "StartMode='Auto' AND State<>'Running'" |
            Select-Object -Property Name, DisplayName, State

        $system | ConvertTo-Html -Fragment -As List -PreContent '<h3>System</h3>'
        $memory | ConvertTo-Html -Fragment -As List -PreContent '<h3>Memory</h3>'
        ($disks | ConvertTo-Html -Fragment -PreContent '<h3>Disks</h3>') -replace '<td>WARNING</td>', '<td class="warning">WARNING</td>'
        $services | ConvertTo-Html -Fragment -PreContent '<h3>Stopped automatic services</h3>'
    }
    catch {
        Write-Warning "Could not query ${computer}: $($_.Exception.Message)"
        "<p class='error'>Error: $([System.Net.WebUtility]::HtmlEncode($_.Exception.Message))</p>"
    }
    finally {
        if ($session) { Remove-CimSession -CimSession $session }
    }
}

$head = @'
<title>Server report</title>
<style>
body { font-family: Segoe UI, sans-serif; margin: 2em; }
table { border-collapse: collapse; }
th, td { border: 1px solid #ccc; padding: 4px 10px; text-align: left; }
th { background: #eee; }
.warning { background: #ffd6d6; color: #b00020; font-weight: bold; }
.error { color: #b00020; font-weight: bold; }
</style>
'@

$body = @('<h1>Server report</h1>') + $fragments

$path = Join-Path -Path $OutputPath -ChildPath "ServerReport_$(Get-Date -Format 'yyyy-MM-dd_HHmmss').html"
Write-Verbose "Writing report to $path"
ConvertTo-Html -Head $head -Body $body | Set-Content -Path $path -Encoding UTF8
$path
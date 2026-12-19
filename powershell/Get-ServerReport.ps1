$os = Get-CimInstance -ClassName Win32_OperatingSystem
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

$disks = Get-CimInstance -ClassName Win32_LogicalDisk -Filter 'DriveType=3' |
    Select-Object -Property @{Name = 'Drive'; Expression = { $_.DeviceID } },
        @{Name = 'SizeGB'; Expression = { [math]::Round($_.Size / 1GB, 1) } },
        @{Name = 'FreeGB'; Expression = { [math]::Round($_.FreeSpace / 1GB, 1) } },
        @{Name = 'FreePercent'; Expression = { [math]::Round($_.FreeSpace / $_.Size * 100, 1) } }

$services = Get-CimInstance -ClassName Win32_Service -Filter "StartMode='Auto' AND State<>'Running'" |
    Select-Object -Property Name, DisplayName, State

$system | Format-List
$memory | Format-List
$disks | Format-Table
$services | Format-Table
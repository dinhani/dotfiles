# Apps that Stop-GpuApp kills; Start-GpuApp starts the ones with Restore = $true.
$GpuApps = @(
    [PSCustomObject]@{ Process = "avpui";                   Restore = $false; Start = $null }
    [PSCustomObject]@{ Process = "chrome";                  Restore = $false; Start = "C:\Program Files\Google\Chrome\Application\chrome.exe" }
    [PSCustomObject]@{ Process = "Code";                    Restore = $false; Start = "C:\_scoop\apps\vscode\current\Code.exe" }
    [PSCustomObject]@{ Process = "CrossDeviceResume";       Restore = $false; Start = $null }
    [PSCustomObject]@{ Process = "EOSOverlayRenderer-Win64-Shipping"; Restore = $false; Start = $null }
    [PSCustomObject]@{ Process = "EpicGamesLauncher";       Restore = $false; Start = "C:\Program Files\Epic Games\Launcher\Portal\Binaries\Win64\EpicGamesLauncher.exe" }
    [PSCustomObject]@{ Process = "EpicWebHelper";           Restore = $false; Start = $null }
    [PSCustomObject]@{ Process = "explorer";                Restore = $true;  Start = "C:\Windows\explorer.exe" }
    [PSCustomObject]@{ Process = "Listary";                 Restore = $true;  Start = "C:\Program Files\Listary\Listary.exe" }
    [PSCustomObject]@{ Process = "Microsoft.CmdPal.UI";     Restore = $true;  Start = "shell:AppsFolder\Microsoft.CommandPalette_8wekyb3d8bbwe!App" }
    [PSCustomObject]@{ Process = "PhoneExperienceHost";     Restore = $false; Start = $null }
    [PSCustomObject]@{ Process = "PowerToys.ColorPickerUI"; Restore = $false; Start = $null }
    [PSCustomObject]@{ Process = "PowerToys.FancyZones";    Restore = $false; Start = $null }
    [PSCustomObject]@{ Process = "PowerToys.Peek.UI";       Restore = $false; Start = $null }
    [PSCustomObject]@{ Process = "PowerToys.QuickAccess";   Restore = $false; Start = $null }
    [PSCustomObject]@{ Process = "PowerToys";               Restore = $true;  Start = "C:\_scoop\apps\powertoys\current\PowerToys.exe" }
    [PSCustomObject]@{ Process = "RazerAppEngine";          Restore = $true;  Start = "C:\Program Files\Razer\RazerAppEngine\RazerAppEngine.exe" }
    [PSCustomObject]@{ Process = "rstudio";                 Restore = $false; Start = $null }
    [PSCustomObject]@{ Process = "ShellExperienceHost";     Restore = $false; Start = $null }
    [PSCustomObject]@{ Process = "Spotify";                 Restore = $false; Start = $null }
    [PSCustomObject]@{ Process = "StartMenuExperienceHost"; Restore = $false; Start = $null }
    [PSCustomObject]@{ Process = "StreamDeck";              Restore = $true;  Start = "C:\Program Files\Elgato\StreamDeck\StreamDeck.exe" }
    [PSCustomObject]@{ Process = "TabTip";                  Restore = $false; Start = $null }
    [PSCustomObject]@{ Process = "TextInputHost";           Restore = $false; Start = $null }
    [PSCustomObject]@{ Process = "WhatsApp.Root";           Restore = $true;  Start = "shell:AppsFolder\5319275A.WhatsAppDesktop_cv1g1gvanyjgm!App" }
    [PSCustomObject]@{ Process = "WindowsTerminal";         Restore = $false; Start = "shell:AppsFolder\Microsoft.WindowsTerminal_8wekyb3d8bbwe!App" }
)

# Services that Stop-MemApp stops to free RAM for local LLMs.
$MemServices = @(
    "BITS",
    "CoworkVMService",
    "DoSvc",
    "DPS",
    "GamingServices",
    "GamingServicesNet",
    "HapticService",
    "hns",
    "InstallService",
    "jhi_service",
    "lfsvc",
    "LGHUBUpdaterService",
    "ListaryServiceV2",
    "logi_lamparray_service",
    "LogiSyncStub",
    "NvContainerLocalSystem",
    "NVDisplay.ContainerLocalSystem",
    "OVRService",
    "PcaSvc",
    "PhoneSvc",
    "PIEServiceNew",
    "Razer Chroma SDK Diagnostic Service",
    "Razer Chroma SDK Server",
    "Razer Chroma SDK Service",
    "Razer Chroma Stream Server",
    "Razer Elevation Service",
    "Razer Game Manager Service 3",
    "RstMwService",
    "SharedAccess",
    "Spooler",
    "Start11",
    "Tailscale",
    "TobiiIS5LEYETRACKER5",
    "VirtualDesktop.Service.exe",
    "vmcompute",
    "vmms",
    "whesvc",
    "WSLService",
    "XblAuthManager"
)

# Apps that Stop-MemApp kills to free RAM for local LLMs.
$MemApps = @(
    "AutoHotkey64",
    "avpui",
    "chrome",
    "Code",
    "Corsair.Service",
    "CrossDeviceService",
    "ctfmon",
    "EncoderServer",
    "GameInputRedistService",
    "IDMan",
    "Listary",
    "MicrosoftStartFeedProvider",
    "MQRDCrashpadHandler",
    "OVRRedir",
    "OVRServer_x64",
    "PhoneExperienceHost",
    "PowerToys",
    "PowerToys.ColorPickerUI",
    "PowerToys.FancyZones",
    "PowerToys.Peek.UI",
    "PowerToys.QuickAccess",
    "RazerAppEngine",
    "RemoteDesktopCompanion",
    "RRCsrv",
    "RTSS",
    "RTSSHooksLoader64",
    "rstudio",
    "RzAppManager",
    "RzBTLEManager",
    "RzChromaConnectManager",
    "RzChromaConnectServer",
    "RzDeviceManager",
    "RzIoTDeviceManager",
    "RzSmartlightingDeviceManager",
    "RzWDLDeviceManager",
    "ShellHost",
    "Spotify",
    "SpyderEngage",
    "SpyderUtility",
    "Start11_64",
    "StreamDeck",
    "ToppingUsbAudioCpl",
    "WhatsApp.Root",
    "WidgetBoard",
    "WidgetService",
    "XboxPcAppFT",
    "XboxService"
)

$StopTimeoutSeconds = [int](Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control").WaitToKillServiceTimeout / 1000

# Prints total, used, reserved and free GPU memory and the dedicated memory each process holds.
function Show-GpuUsage {
    $memory = Get-GpuMemory
    $processes = Get-GpuProcessMemory

    $largest = $processes | Select-Object -First ([Console]::WindowHeight - 6)

    Write-MemoryReport -Memory $memory -Processes $largest
}

function Show-MemUsage {
    $memory = Get-SystemMemory
    $processes = Get-SystemProcessMemory

    $largest = $processes | Select-Object -First ([Console]::WindowHeight - 6)

    Write-MemoryReport -Memory $memory -Processes $largest
}

function Show-CpuUsage {
    $cpu = Get-SystemCpu
    $processes = Get-SystemProcessCpu -Threads $cpu.Threads

    $busiest = $processes | Select-Object -First ([Console]::WindowHeight - 6)

    # summary
    Write-Host "  $($cpu.Name)  " -NoNewline
    Write-UsageBar -Ratio $cpu.Used -Width 40
    Write-Host "  $($cpu.Clock)"
    Write-Host ("  Used {0:P1}" -f $cpu.Used) -ForegroundColor (Get-UsageColor -Ratio $cpu.Used) -NoNewline
    Write-Host ("  ·  Free {0:P1}" -f (1 - $cpu.Used)) -NoNewline
    Write-Host "  ·  $($cpu.Cores) cores / $($cpu.Threads) threads"
    Write-Host ""

    # processes
    $busiest |
        Format-Table Process, Count,
            @{ Name = "CPU"; Expression = { $_.Ratio }; FormatString = "P1"; Alignment = "Right" },
            @{ Name = "Usage"; Expression = { (Format-UsageBar -Ratio $_.Ratio -Width 20).PadRight(20, "░") } } -AutoSize |
        Out-String -Stream |
        Where-Object { $_ } |
        ForEach-Object { "  $_" } |
        Out-Host
}

function Show-DiskUsage {
    $disks = Get-SystemDisk
    $processes = Get-SystemProcessDisk

    $busiest = $processes | Select-Object -First ([Console]::WindowHeight - $disks.Count - 4)
    $total = ($processes | Measure-Object Bytes -Sum).Sum

    # summary
    $nameWidth = ($disks.Name | Measure-Object Length -Maximum).Maximum
    foreach ($disk in $disks) {
        Write-Host "  $($disk.Name.PadRight($nameWidth))  " -NoNewline
        Write-UsageBar -Ratio $disk.Active -Width 40
        Write-Host ("  Active {0,6:P1}" -f $disk.Active) -ForegroundColor (Get-UsageColor -Ratio $disk.Active) -NoNewline
        Write-Host ("  ·  Read {0,7:N1} MB/s  ·  Write {1,7:N1} MB/s" -f ($disk.Read / 1MB), ($disk.Write / 1MB))
    }
    Write-Host ""

    # processes
    $busiest |
        Format-Table Process, Count,
            @{ Name = "Read (MB/s)"; Expression = { $_.Read / 1MB }; FormatString = "N1"; Alignment = "Right" },
            @{ Name = "Write (MB/s)"; Expression = { $_.Write / 1MB }; FormatString = "N1"; Alignment = "Right" },
            @{ Name = "Usage"; Expression = { (Format-UsageBar -Ratio ($_.Bytes / $total) -Width 20).PadRight(20, "░") } } -AutoSize |
        Out-String -Stream |
        Where-Object { $_ } |
        ForEach-Object { "  $_" } |
        Out-Host
}

function Write-MemoryReport {
    param(
        [PSCustomObject]$Memory,
        [PSCustomObject[]]$Processes
    )

    $usedRatio = $Memory.Used / $Memory.Total
    $reservedRatio = $Memory.Reserved / $Memory.Total
    $freeRatio = $Memory.Free / $Memory.Total

    # summary
    $barWidth = 40
    $barUsed = [int][math]::Round($usedRatio * $barWidth)
    $barReserved = [int][math]::Round($reservedRatio * $barWidth)
    $barColor = Get-UsageColor -Ratio $usedRatio
    Write-Host "  $($Memory.Name)  [" -NoNewline
    Write-Host ("█" * $barUsed) -ForegroundColor $barColor -NoNewline
    Write-Host ("▓" * $barReserved) -ForegroundColor DarkGray -NoNewline
    Write-Host ("░" * ($barWidth - $barUsed - $barReserved)) -ForegroundColor DarkGray -NoNewline
    Write-Host "]  $($Memory.Clock)"
    Write-Host ("  Used {0:N1} GB ({1:P1})" -f ($Memory.Used / 1GB), $usedRatio) -ForegroundColor $barColor -NoNewline
    Write-Host ("  ·  Reserved {0:N1} GB ({1:P1})" -f ($Memory.Reserved / 1GB), $reservedRatio) -ForegroundColor DarkGray -NoNewline
    Write-Host ("  ·  Free {0:N1} GB ({1:P1})" -f ($Memory.Free / 1GB), $freeRatio) -NoNewline
    Write-Host ("  ·  Total {0:N1} GB" -f ($Memory.Total / 1GB))
    Write-Host ""

    # processes
    $identity = $Processes[0].PSObject.Properties.Name -ne "Bytes"
    $Processes |
        Format-Table (@($identity) + @(
            @{ Name = "Used (MB)"; Expression = { [long][math]::Round($_.Bytes / 1MB) }; Alignment = "Right" },
            @{ Name = "Of total"; Expression = { $_.Bytes / $Memory.Total }; FormatString = "P1"; Alignment = "Right" },
            @{ Name = "Usage"; Expression = { (Format-UsageBar -Ratio ($_.Bytes / $Memory.Total) -Width 20).PadRight(20, "░") } }
        )) -AutoSize |
        Out-String -Stream |
        Where-Object { $_ } |
        ForEach-Object { "  $_" } |
        Out-Host
}

function Write-UsageBar {
    param(
        [double]$Ratio,
        [int]$Width
    )

    $bar = Format-UsageBar -Ratio $Ratio -Width $Width
    Write-Host "[" -NoNewline
    Write-Host $bar -ForegroundColor (Get-UsageColor -Ratio $Ratio) -NoNewline
    Write-Host ("░" * ($Width - $bar.Length)) -ForegroundColor DarkGray -NoNewline
    Write-Host "]" -NoNewline
}

function Format-UsageBar {
    param(
        [double]$Ratio,
        [int]$Width
    )

    $eighths = [int][math]::Round($Ratio * $Width * 8)
    $partial = if ($eighths % 8 -gt 0) { "▏▎▍▌▋▊▉"[$eighths % 8 - 1] } else { "" }
    ("█" * [math]::Floor($eighths / 8)) + $partial
}

function Get-UsageColor {
    param(
        [double]$Ratio
    )

    if ($Ratio -lt 0.6) {
        "Green"
    } elseif ($Ratio -lt 0.85) {
        "Yellow"
    } else {
        "Red"
    }
}

# Returns the name, the total, reserved, used and free memory in bytes and the current clocks of the NVIDIA GPU.
function Get-GpuMemory {
    $output = nvidia-smi --query-gpu=name,memory.total,memory.reserved,memory.used,memory.free,clocks.gr,clocks.mem --format=csv,noheader,nounits
    if ($LASTEXITCODE -ne 0) {
        throw "nvidia-smi failed with exit code $LASTEXITCODE"
    }
    $fields = ($output | Select-Object -First 1) -split ',\s*'
    [PSCustomObject]@{
        Name     = $fields[0]
        Total    = [long]$fields[1] * 1MB
        Reserved = [long]$fields[2] * 1MB
        Used     = [long]$fields[3] * 1MB
        Free     = [long]$fields[4] * 1MB
        Clock    = "Core $($fields[5]) MHz  ·  Memory $($fields[6]) MHz"
    }
}

function Get-GpuProcessMemory {
    # virtual display adapters also report counters, with 0 bytes in use
    $adapter = (Get-Counter '\GPU Adapter Memory(*)\Dedicated Usage').CounterSamples |
        Sort-Object CookedValue -Descending |
        Select-Object -First 1
    (Get-Counter '\GPU Process Memory(*)\Dedicated Usage').CounterSamples |
        Where-Object { $_.InstanceName -like "*_$($adapter.InstanceName)" -and $_.CookedValue -gt 0 } |
        Group-Object { [int]($_.InstanceName -replace '^pid_(\d+)_.*$', '$1') } |
        ForEach-Object {
            $process = Get-Process -Id $_.Name -ErrorAction SilentlyContinue
            [PSCustomObject]@{
                PID     = [int]$_.Name
                Process = if ($process) {
                    $process.ProcessName
                } else {
                    "(exited)"
                }
                Bytes   = [long]($_.Group | Measure-Object CookedValue -Sum).Sum
            }
        } |
        Sort-Object Bytes -Descending
}

function Get-SystemMemory {
    $modules = @(Get-CimInstance Win32_PhysicalMemory)
    $visible = [long](Get-CimInstance Win32_OperatingSystem).TotalVisibleMemorySize * 1KB
    $free = [long](Get-Counter '\Memory\Available Bytes').CounterSamples[0].CookedValue

    $total = [long]($modules | Measure-Object Capacity -Sum).Sum
    $module = $modules[0]
    $type = switch ($module.SMBIOSMemoryType) {
        26 { "DDR4" }
        34 { "DDR5" }
        default { "RAM" }
    }
    [PSCustomObject]@{
        Name     = "$($modules.Count) × $($module.Capacity / 1GB) GB $type"
        Total    = $total
        Reserved = $total - $visible
        Used     = $visible - $free
        Free     = $free
        Clock    = "$($module.ConfiguredClockSpeed) MT/s"
    }
}

function Get-SystemProcessMemory {
    Get-CimInstance Win32_PerfFormattedData_PerfProc_Process |
        Where-Object Name -notin "_Total", "Idle" |
        Group-Object { $_.Name -replace '#\d+$', '' } |
        ForEach-Object {
            [PSCustomObject]@{
                Process = $_.Name
                Count   = $_.Count
                Bytes   = [long]($_.Group | Measure-Object WorkingSetPrivate -Sum).Sum
            }
        } |
        Sort-Object Bytes -Descending
}

function Get-SystemCpu {
    $processor = Get-CimInstance Win32_Processor | Select-Object -First 1
    $samples = (Get-Counter '\Processor Information(_Total)\% Processor Time', '\Processor Information(_Total)\% Processor Performance').CounterSamples
    $used = ($samples | Where-Object Path -like '*\% processor time').CookedValue / 100
    $performance = ($samples | Where-Object Path -like '*\% processor performance').CookedValue / 100

    [PSCustomObject]@{
        Name    = $processor.Name.Trim()
        Cores   = $processor.NumberOfCores
        Threads = $processor.NumberOfLogicalProcessors
        Used    = $used
        Clock   = "{0:N2} GHz" -f ($processor.MaxClockSpeed * $performance / 1000)
    }
}

function Get-SystemProcessCpu {
    param(
        [int]$Threads
    )

    Get-ProcessCounter -Counter "% Processor Time" |
        ForEach-Object {
            [PSCustomObject]@{
                Process = $_.Process
                Count   = $_.Count
                Ratio   = $_."% Processor Time" / 100 / $Threads
            }
        } |
        Sort-Object Ratio -Descending
}

function Get-SystemDisk {
    (Get-Counter -Counter '\PhysicalDisk(*)\% Idle Time', '\PhysicalDisk(*)\Disk Read Bytes/sec', '\PhysicalDisk(*)\Disk Write Bytes/sec').CounterSamples |
        Where-Object InstanceName -ne "_total" |
        Group-Object InstanceName |
        Sort-Object Name |
        ForEach-Object {
            $idle = ($_.Group | Where-Object Path -like '*\% idle time').CookedValue
            [PSCustomObject]@{
                Name   = "Disk $($_.Name.ToUpper())"
                Active = [math]::Max(0, 1 - $idle / 100)
                Read   = [long]($_.Group | Where-Object Path -like '*\disk read bytes/sec').CookedValue
                Write  = [long]($_.Group | Where-Object Path -like '*\disk write bytes/sec').CookedValue
            }
        }
}

function Get-SystemProcessDisk {
    Get-ProcessCounter -Counter "IO Read Bytes/sec", "IO Write Bytes/sec" |
        ForEach-Object {
            [PSCustomObject]@{
                Process = $_.Process
                Count   = $_.Count
                Read    = [long]$_."IO Read Bytes/sec"
                Write   = [long]$_."IO Write Bytes/sec"
                Bytes   = [long]($_."IO Read Bytes/sec" + $_."IO Write Bytes/sec")
            }
        } |
        Where-Object Bytes -gt 0 |
        Sort-Object Bytes -Descending
}

function Get-ProcessCounter {
    param(
        [string[]]$Counter
    )

    $names = @{}
    Get-Process | ForEach-Object { $names[$_.ProcessName] = $_.ProcessName }

    # processes that exit between samples give invalid samples
    (Get-Counter -Counter ($Counter | ForEach-Object { "\Process(*)\$_" }) -ErrorAction SilentlyContinue).CounterSamples |
        Where-Object { $_.Status -eq 0 -and $_.InstanceName -notin "_total", "idle" } |
        Group-Object { $_.InstanceName -replace '#\d+$', '' } |
        ForEach-Object {
            $row = [ordered]@{
                Process = $names[$_.Name] ?? $_.Name
                Count   = @($_.Group | ForEach-Object { $_.Path.Substring(0, $_.Path.LastIndexOf("\")) } | Select-Object -Unique).Count
            }
            foreach ($name in $Counter) {
                $row[$name] = ($_.Group | Where-Object Path -like "*\$name" | Measure-Object CookedValue -Sum).Sum
            }
            [PSCustomObject]$row
        }
}

# Kills apps that hold GPU VRAM so more is free for llama-server.
function Stop-GpuApp {
    $processes = @(Get-Process -Name $GpuApps.Process -ErrorAction SilentlyContinue)

    Stop-AppProcess -Process $processes
}

# Starts the apps from $GpuApps that have Restore = $true.
function Start-GpuApp {
    foreach ($app in $GpuApps | Where-Object Restore) {
        if (-not (Get-Process -Name $app.Process -ErrorAction SilentlyContinue)) {
            Write-Host "Starting: $($app.Process)"
            Start-Process $app.Start
        }
    }
}

# Stops services and kills apps that hold RAM so more is free for llama-server.
function Stop-MemApp {
    $services = @(Get-CimInstance Win32_Service | Where-Object { $_.Name -in $MemServices -and $_.ProcessId -gt 0 })
    $hosts = @($services | ForEach-Object { Get-Process -Id $_.ProcessId -ErrorAction SilentlyContinue })
    $processes = @(Get-Process -Name $MemApps -ErrorAction SilentlyContinue)

    # stop services
    foreach ($service in $services) {
        Write-Host "Stopping: $($service.Name)"
        Start-Process sc.exe -ArgumentList "stop", "`"$($service.Name)`"" -WindowStyle Hidden
    }

    # kill apps
    Stop-AppProcess -Process $processes

    # kill stuck services
    if (-not $hosts) {
        return
    }
    Wait-Process -InputObject $hosts -Timeout $StopTimeoutSeconds -ErrorAction SilentlyContinue
    $stuck = @($hosts | Where-Object { -not $_.HasExited })
    foreach ($service in $services | Where-Object ProcessId -in $stuck.Id) {
        Write-Host "Not stopped in $StopTimeoutSeconds s: $($service.Name)"
    }
    Stop-AppProcess -Process $stuck
}

function Stop-AppProcess {
    param(
        [System.Diagnostics.Process[]]$Process
    )

    if (-not $Process) {
        return
    }

    # kill
    $Process | Sort-Object ProcessName -Unique | ForEach-Object { Write-Host "Killing: $($_.ProcessName)" }
    taskkill /F ($Process | ForEach-Object { "/PID"; $_.Id }) *> $null

    # wait
    Wait-Process -InputObject $Process -Timeout $StopTimeoutSeconds -ErrorAction SilentlyContinue
    $Process | Where-Object { -not $_.HasExited } | ForEach-Object { Write-Warning "Still running: $($_.ProcessName) ($($_.Id))" }
}

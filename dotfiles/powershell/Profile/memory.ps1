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

    Write-MemoryReport -Memory $memory -Processes $processes -Note "Memory shared between processes is counted for each of them, so the rows can add up to more than Used."
}

function Show-MemUsage {
    $memory = Get-SystemMemory
    $processes = Get-SystemProcessMemory

    $largest = $processes | Select-Object -First 40

    Write-MemoryReport -Memory $memory -Processes $largest -Note "Showing the 40 largest of $($processes.Count) processes, grouped by name."
}

function Write-MemoryReport {
    param(
        [PSCustomObject]$Memory,
        [PSCustomObject[]]$Processes,
        [string]$Note
    )

    $usedRatio = $Memory.Used / $Memory.Total
    $reservedRatio = $Memory.Reserved / $Memory.Total
    $freeRatio = $Memory.Free / $Memory.Total

    # summary
    $barWidth = 40
    $barUsed = [int][math]::Round($usedRatio * $barWidth)
    $barReserved = [int][math]::Round($reservedRatio * $barWidth)
    $barColor = if ($usedRatio -lt 0.6) {
        "Green"
    } elseif ($usedRatio -lt 0.85) {
        "Yellow"
    } else {
        "Red"
    }
    Write-Host ""
    Write-Host "  $($Memory.Name)  [" -NoNewline
    Write-Host ("█" * $barUsed) -ForegroundColor $barColor -NoNewline
    Write-Host ("▓" * $barReserved) -ForegroundColor DarkGray -NoNewline
    Write-Host ("░" * ($barWidth - $barUsed - $barReserved)) -ForegroundColor DarkGray -NoNewline
    Write-Host "]"
    Write-Host ("  Used {0:N1} GB ({1:P1})" -f ($Memory.Used / 1GB), $usedRatio) -ForegroundColor $barColor -NoNewline
    Write-Host ("  ·  Reserved {0:N1} GB ({1:P1})" -f ($Memory.Reserved / 1GB), $reservedRatio) -ForegroundColor DarkGray -NoNewline
    Write-Host ("  ·  Free {0:N1} GB ({1:P1})" -f ($Memory.Free / 1GB), $freeRatio) -NoNewline
    Write-Host ("  ·  Total {0:N1} GB" -f ($Memory.Total / 1GB))

    # processes
    $identity = $Processes[0].PSObject.Properties.Name -ne "Bytes"
    $Processes |
        Format-Table (@($identity) + @(
            @{ Name = "Used (MB)"; Expression = { [long][math]::Round($_.Bytes / 1MB) }; Alignment = "Right" },
            @{ Name = "Of total"; Expression = { $_.Bytes / $Memory.Total }; FormatString = "P1"; Alignment = "Right" },
            @{ Name = "Usage"; Expression = {
                $eighths = [int][math]::Round($_.Bytes / $Memory.Total * 20 * 8)
                $partial = if ($eighths % 8 -gt 0) { "▏▎▍▌▋▊▉"[$eighths % 8 - 1] } else { "" }
                (("█" * [math]::Floor($eighths / 8)) + $partial).PadRight(20, "░")
            } }
        )) -AutoSize |
        Out-Host
    Write-Host "  $Note"
}

# Returns the name and the total, reserved, used and free memory in bytes of the NVIDIA GPU.
function Get-GpuMemory {
    $output = nvidia-smi --query-gpu=name,memory.total,memory.reserved,memory.used,memory.free --format=csv,noheader,nounits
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
        Name     = "$($modules.Count) × $($module.Capacity / 1GB) GB $type $($module.ConfiguredClockSpeed) MT/s"
        Total    = $total
        Reserved = $total - $visible
        Used     = $visible - $free
        Free     = $free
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

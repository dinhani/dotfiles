$BasaltQwenReasoning = [ordered]@{ none = "none"; low = "low"; high = "high"; xhigh = "xhigh" }
$BasaltGemmaReasoning = [ordered]@{ off = "none"; on = $null }
$BasaltModels = [ordered]@{
    "Qwen4-35B-A3B-NVFP4"   = [PSCustomObject]@{ Path = "D:/AI/jesdga/Qwen4-35B-A3B-Basalt/Qwen4-35B-A3B-NVFP4.basalt"; Arguments = @("--kv", "nvfp4", "--presence-penalty", "1.5", "--expert-profile-save", (Join-Path $env:LOCALAPPDATA "basalt-Qwen4-35B-A3B-NVFP4.prof")); Reasoning = $BasaltQwenReasoning; ReasoningDefault = "low" }
    "Qwen4-35B-A3B-STQ"     = [PSCustomObject]@{ Path = "D:/AI/florian862-art/Qwen4-35B-A3B-STQ-Basalt/Qwen4-35B-A3B-STQ-3.000bpw-16GB.basalt"; Arguments = @("--kv", "nvfp4", "--presence-penalty", "1.5", "--expert-profile-save", (Join-Path $env:LOCALAPPDATA "basalt-Qwen4-35B-A3B-STQ.prof")); Reasoning = $BasaltQwenReasoning; ReasoningDefault = "low" }
    "Gemma-4-26B-A4B-NVFP4" = [PSCustomObject]@{ Path = "D:/AI/jesdga/Gemma-4-Basalt/Gemma-4-26B-A4B-it-NVFP4-F8.basalt"; Arguments = @("--kv", "fp8"); Reasoning = $BasaltGemmaReasoning; ReasoningDefault = "on" }
}
$BasaltOptions = [ordered]@{
    Model     = @($BasaltModels.Keys)
    Reasoning = { param ($settings) @($BasaltModels[$settings.Model].Reasoning.Keys) }
    Context   = @("32k", "64k", "128k", "192k", "256k", "384k", "512k", "768k", "1M")
    Slots     = @("1", "2", "3", "4")
    Vision    = @("off", "on")
    Watch     = @("off", "on")
}
$BasaltSettingsFile = Join-Path $env:LOCALAPPDATA "basalt-settings.json"

function Select-Basalt {
    # load
    $settings = Get-BasaltSettings
    $fields = @($BasaltOptions.Keys)
    $cellWidth = ($BasaltModels.Values.Reasoning.Keys + $BasaltOptions.Context + $BasaltOptions.Vision + $BasaltOptions.Watch | Measure-Object Length -Maximum).Maximum + 2
    $row = 0

    # menu
    [Console]::CursorVisible = $false
    try {
        while ($true) {
            $lines = @("`e[1mStart basalt`e[0m   ↑↓ row · ←→ value · enter start · esc cancel", "")
            $lines += for ($i = 0; $i -lt $fields.Count; $i++) {
                $current = $i -eq $row
                $values = Get-BasaltOption -Settings $settings -Field $fields[$i]
                $width = [Math]::Max($cellWidth, ($values | Measure-Object Length -Maximum).Maximum + 2)
                $cells = foreach ($value in $values) {
                    $cell = " $value".PadRight($width)
                    if ($value -ne $settings.($fields[$i])) { $cell }
                    elseif ($current) { "`e[35;1;7m$cell`e[0m" }
                    else { "`e[35;1m$cell`e[0m" }
                }
                $label = $fields[$i].ToLower().PadRight(10)
                if ($current) { "`e[35;1m▌ $label`e[0m$($cells -join ' ')" } else { "  $label$($cells -join ' ')" }
            }
            $lines += "", "basalt $((Get-BasaltArguments -Settings $settings) + $args -join ' ')"
            $height = ($lines | ForEach-Object { [Math]::Max(1, [Math]::Ceiling(($_ -replace "`e\[[\d;]*[mK]").Length / [Console]::WindowWidth)) } | Measure-Object -Sum).Sum
            Write-Host ($lines -join "`n")
            $key = [Console]::ReadKey($true).Key
            Write-Host "`e[$($height)A`e[0J" -NoNewline
            if ($key -eq [ConsoleKey]::Escape) { return }
            if ($key -eq [ConsoleKey]::Enter) { break }

            $rowStep = @{ UpArrow = -1; DownArrow = 1 }["$key"]
            $valueStep = @{ LeftArrow = -1; RightArrow = 1 }["$key"]
            $field = $fields[$row]
            $values = Get-BasaltOption -Settings $settings -Field $field
            $row = ($row + $rowStep + $fields.Count) % $fields.Count
            $settings.$field = $values[($values.IndexOf($settings.$field) + $valueStep + $values.Count) % $values.Count]
            if ($settings.Reasoning -notin (Get-BasaltOption -Settings $settings -Field Reasoning)) { $settings.Reasoning = $BasaltModels[$settings.Model].ReasoningDefault }
        }
    } finally {
        [Console]::CursorVisible = $true
    }

    # start
    [IO.File]::WriteAllText($BasaltSettingsFile, ($settings | ConvertTo-Json -Compress) + "`n")
    $sync = Start-ThreadJob -ScriptBlock ([scriptblock]::Create(${function:Sync-OpencodeConfig}))
    try {
        if ($settings.Watch -eq "on") { Watch-Basalt @args } else { Start-Basalt @args }
    } finally {
        $sync | Remove-Job -Force
    }
}

function Get-BasaltSettings {
    $settings = [PSCustomObject]@{ Model = @($BasaltModels.Keys)[0]; Reasoning = $null; Context = "256k"; Slots = "1"; Vision = "off"; Watch = "off" }
    $saved = if (Test-Path $BasaltSettingsFile) { Get-Content $BasaltSettingsFile -Raw | ConvertFrom-Json }
    foreach ($field in $BasaltOptions.Keys) {
        if ($saved.$field -in (Get-BasaltOption -Settings $settings -Field $field)) { $settings.$field = $saved.$field }
    }
    if ($settings.Reasoning -notin (Get-BasaltOption -Settings $settings -Field Reasoning)) { $settings.Reasoning = $BasaltModels[$settings.Model].ReasoningDefault }
    $settings
}

function Get-BasaltOption {
    param (
        [Parameter(Mandatory = $true)]
        [PSCustomObject]$Settings,

        [Parameter(Mandatory = $true)]
        [string]$Field
    )

    $options = $BasaltOptions[$Field]
    if ($options -is [scriptblock]) { & $options $Settings } else { $options }
}

function Get-BasaltArguments {
    param (
        [Parameter(Mandatory = $true)]
        [PSCustomObject]$Settings
    )

    $model = $BasaltModels[$Settings.Model]
    $null = $Settings.Context -match "^(\d+)([kM])$"
    $maxContext = [int]$Matches[1] * @{ k = 1024; M = 1048576 }[$Matches[2]]
    $effort = $model.Reasoning[$Settings.Reasoning]
    $reasoning = @(if ($effort) { "--reasoning-effort", $effort })
    $vision = @(if ($Settings.Vision -eq "on") { "--vision", "dynamic" })
    @("serve", $model.Path, "--port", "9931", "--max-running", $Settings.Slots, "--max-context", "$maxContext", "--vram-reserve-mib", "256", "--ram-reserve-mib", "3072", "--conversation-cache-mib", "2048", "--force-call-on-reopen") + $model.Arguments + $vision + $reasoning
}

function Start-Basalt {
    uv sync --project (Join-Path $env:SCOOP "apps/basalt/current") --frozen --quiet

    $arguments = Get-BasaltArguments -Settings (Get-BasaltSettings)
    & basalt @arguments @args
}

# Runs Start-Basalt and restarts it when the current request generates under 100 t/s.
function Watch-Basalt {
    $command = "Start-Basalt $($args -join ' ')"
    while ($true) {
        $server = Start-Process pwsh -ArgumentList "-NoLogo", "-Command", $command -NoNewWindow -PassThru
        while (-not $server.HasExited) {
            Start-Sleep -Seconds 10
            $live = try { (Invoke-RestMethod "http://127.0.0.1:9931/metrics" -TimeoutSec 3).live } catch { $null }
            if ($live.state -eq "generating" -and $live.generated -gt 50 -and $live.tok_s -lt 100) {
                Write-Host ("{0:HH:mm:ss} │ basalt slow: {1} t/s │ restarting" -f (Get-Date), $live.tok_s)
                taskkill /T /F /PID $server.Id *> $null
                Stop-Process -Name basalt -Force -ErrorAction SilentlyContinue
            }
        }
    }
}

function Sync-OpencodeConfig {
    # wait for basalt
    $health = $null
    while (-not $health.loaded) {
        Start-Sleep -Seconds 2
        $health = try { Invoke-RestMethod "http://127.0.0.1:9931/health" -TimeoutSec 3 } catch { $null }
    }

    # load
    $props = Invoke-RestMethod "http://127.0.0.1:9931/props" -TimeoutSec 3
    $configFile = Join-Path $HOME ".config/opencode/opencode.json"
    $config = Get-Content $configFile -Raw | ConvertFrom-Json -AsHashtable

    # compute
    $config.provider.basalt.models = [ordered]@{
        ($health.model) = [ordered]@{
            name       = $health.model
            limit      = [ordered]@{ context = $health.max_context }
            tool_call  = $props.chat_template_caps.supports_tool_calls
            modalities = [ordered]@{ input = @("text") + @(if ($props.modalities.vision) { "image" }); output = @("text") }
        }
    }
    if ($config.model -like "basalt/*") { $config.model = "basalt/$($health.model)" }

    # save
    [IO.File]::WriteAllText($configFile, (($config | ConvertTo-Json -Depth 20) -replace "`r`n", "`n") + "`n")
    [Console]::WriteLine("opencode config: basalt/$($health.model) · context $($health.max_context) · vision $([bool]$props.modalities.vision)")
}

function Show-BasaltMemory {
    # load
    $metrics = try { Invoke-RestMethod "http://127.0.0.1:9931/metrics" -TimeoutSec 3 } catch { $null }
    if (-not $metrics.engine.expert_total) {
        Write-Error "basalt is not running on port 9931"
        return
    }
    $engine = $metrics.engine
    $hardware = $metrics.hardware
    $gpu = $hardware.gpus[0]
    $request = $metrics.requests | Select-Object -Last 1

    # compute
    $total = $engine.expert_total
    $vramExperts = $engine.expert_slots
    $ssdExperts = if ($engine.spill) { $engine.spill.experts } else { 0 }
    $ramExperts = $total - $vramExperts - $ssdExperts
    $ramExpertBytes = $engine.ram_experts_mib * 1MB
    $tiers = @(
        [PSCustomObject]@{ Tier = 'VRAM'; Experts = $vramExperts; Share = $vramExperts / $total; ExpertsBytes = $gpu.vram_parts.experts; OtherBytes = $gpu.vram_parts.other; KvBytes = $gpu.vram_parts.kv; UsedBytes = $gpu.mem_used; TotalBytes = $gpu.mem_total }
        [PSCustomObject]@{ Tier = 'RAM'; Experts = $ramExperts; Share = $ramExperts / $total; ExpertsBytes = $ramExpertBytes; OtherBytes = $hardware.ram_used - $ramExpertBytes; KvBytes = $null; UsedBytes = $hardware.ram_used; TotalBytes = $hardware.ram_total }
        [PSCustomObject]@{ Tier = 'SSD'; Experts = $ssdExperts; Share = $ssdExperts / $total; ExpertsBytes = if ($engine.spill) { $engine.spill.bytes } else { 0 }; OtherBytes = $null; KvBytes = $null; UsedBytes = $null; TotalBytes = $null }
    )

    # print
    $culture = [cultureinfo]::CurrentCulture
    [cultureinfo]::CurrentCulture = [cultureinfo]::InvariantCulture
    try {
        Write-Host ("`n{0} · {1} · KV {2} · {3}k context · {4}" -f $engine.model, $engine.quant, $engine.kv, ($engine.max_context / 1024), $metrics.live.state)
        $tiers | Format-Table -AutoSize -Property Tier, Experts,
            @{ Name = 'Share %'; Expression = { $_.Share * 100 }; FormatString = '0.0' },
            @{ Name = 'Experts GiB'; Expression = { $_.ExpertsBytes / 1GB }; FormatString = '0.0' },
            @{ Name = 'Other GiB'; Expression = { if ($null -ne $_.OtherBytes) { $_.OtherBytes / 1GB } }; FormatString = '0.0' },
            @{ Name = 'KV GiB'; Expression = { if ($null -ne $_.KvBytes) { $_.KvBytes / 1GB } }; FormatString = '0.0' },
            @{ Name = 'Used GiB'; Expression = { if ($null -ne $_.UsedBytes) { $_.UsedBytes / 1GB } }; FormatString = '0.0' },
            @{ Name = 'Total GiB'; Expression = { if ($null -ne $_.TotalBytes) { $_.TotalBytes / 1GB } }; FormatString = '0.0' } | Out-Host

        if (-not $request) {
            Write-Host "Last request: none yet`n"
            return
        }

        Write-Host "Last request"
        $request | Format-Table -AutoSize -Property @{ Name = 'Prompt'; Expression = { $_.prompt_tokens } },
            @{ Name = 'New'; Expression = { $_.prompt_tokens - $_.reused } },
            @{ Name = 'Prefill t/s'; Expression = { if ($_.prompt_ms -gt 0) { ($_.prompt_tokens - $_.reused) / $_.prompt_ms * 1000 } }; FormatString = '0' },
            @{ Name = 'Output'; Expression = { $_.output_tokens } },
            @{ Name = 'Decode t/s'; Expression = { $_.decode_tok_s }; FormatString = '0' },
            @{ Name = 'Draft %'; Expression = { if ($_.drafts_offered -gt 0) { $_.drafts_accepted / $_.drafts_offered * 100 } }; FormatString = '0' },
            @{ Name = 'Hit %'; Expression = { [double]$_.hit_rate * 100 }; FormatString = '0.0' },
            @{ Name = 'PCIe %'; Expression = { [double]$_.pcie_share * 100 }; FormatString = '0.0' },
            @{ Name = 'SSD %'; Expression = { [double]$_.ssd_share * 100 }; FormatString = '0.0' },
            @{ Name = 'Total s'; Expression = { $_.duration_s }; FormatString = '0.0' } | Out-Host
    } finally {
        [cultureinfo]::CurrentCulture = $culture
    }
}

function Remove-OpencodeSession {
    while ($true) {
        $sessions = (opencode api GET "/api/session?limit=1000" | ConvertFrom-Json).data | Where-Object { -not $_.parentID }
        if (-not $sessions) { break }

        foreach ($session in $sessions) {
            opencode session delete $session.id
            if ($LASTEXITCODE -ne 0) { throw "opencode session delete failed: $($session.id)" }
        }
    }
}

function Start-AiMode {
    Stop-MemApp

    if (-not (Get-Process -Name "MSIAfterburner" -ErrorAction SilentlyContinue)) {
        Write-Host "Starting: MSIAfterburner"
        Start-Process "C:\_scoop\apps\msiafterburner\current\MSIAfterburner.exe"
    }
    Start-Conhost

    Stop-GpuApp
}

function Start-Conhost {
    $background = "'{0}]11;rgb:e4/e1/d8{1}{0}]10;rgb:2b/2b/2b{1}' -f [char]27,[char]7"
    $tokens = "Set-PSReadLineOption -Colors @{Default='Black';Command='DarkBlue';Number='DarkMagenta';Member='Black';Type='DarkCyan';Variable='DarkGreen';Keyword='DarkGreen';Emphasis='DarkCyan';ContinuationPrompt='Black';InlinePrediction='DarkGray'}"

    1..4 | ForEach-Object {
        Start-Process conhost.exe -ArgumentList "pwsh.exe -NoLogo -NoExit -Command $background; $tokens"
    }
}

# llama-server writes one slot line per step of a request:
#   I slot print: id 0 | task 3 | processing task
class LlamaSlotLine {
    [int]$Slot
    [string]$Task
    [string]$Message

    static [LlamaSlotLine] Parse([string]$line) {
        if ($line -notmatch '^(?:[\d.]+\s+)?I slot\s+\w+: id\s+(\d+) \| task (-?\d+) \| (.*)$') {
            return $null
        }
        return [LlamaSlotLine]@{ Slot = $Matches[1]; Task = $Matches[2]; Message = $Matches[3] }
    }

    [bool] StartsJob() {
        return $this.Message -match '^processing task'
    }
}

# Timings gathered from the slot lines between "processing task" and "stop processing".
class LlamaJob {
    [int]$Slot
    [string]$Task
    [bool]$Timed
    [double]$PromptMs
    [int]$PromptTokens
    [double]$GenerationMs
    [int]$GenerationTokens
    [double]$GenerationSpeed
    [Nullable[double]]$DraftAcceptance
    [bool]$Released
    [bool]$Truncated
    [Diagnostics.Stopwatch]$Clock = [Diagnostics.Stopwatch]::StartNew()

    [bool] Record([string]$message) {
        if ($message -match '^\s*prompt eval time =\s*([\d.]+) ms /\s*(\d+) tokens') {
            $this.PromptMs = $Matches[1]
            $this.PromptTokens = $Matches[2]
            return $true
        }
        if ($message -match '^\s*eval time =\s*([\d.]+) ms /\s*(\d+) tokens \(\s*[\d.]+ ms per token,\s*([\d.]+) tokens per second') {
            $this.Timed = $true
            $this.GenerationMs = $Matches[1]
            $this.GenerationTokens = $Matches[2]
            $this.GenerationSpeed = $Matches[3]
            return $true
        }
        if ($message -match '^\s*draft acceptance = ([\d.]+)') {
            $this.DraftAcceptance = $Matches[1]
            return $true
        }
        if ($message -match '^stop processing: n_tokens = (\d+), truncated = (\d+)') {
            $this.Released = $true
            $this.Truncated = $Matches[2] -ne '0'
            if (-not $this.Timed) {
                $this.PromptTokens = $Matches[1]
                $this.PromptMs = $this.Clock.Elapsed.TotalMilliseconds
            }
            return $true
        }
        return $false
    }

    [string] ToSummary() {
        $culture = [cultureinfo]::InvariantCulture
        $summary = [string]::Format($culture, '{0:HH:mm:ss} │ slot {1,2}  task {2,6}', (Get-Date), $this.Slot, $this.Task)
        if ($this.Timed) {
            $totalMs = $this.PromptMs + $this.GenerationMs
            $draft = if ($null -ne $this.DraftAcceptance) { [string]::Format($culture, 'draft {0,4:0%}', $this.DraftAcceptance) } else { ' ' * 10 }
            $summary += [string]::Format($culture, ' │ prompt {0,7:N0} tks {1,5:0.0} s ({2,3:0%}) {3,6:N0} t/s',
                $this.PromptTokens, ($this.PromptMs / 1000), ($this.PromptMs / $totalMs), ($this.PromptTokens / $this.PromptMs * 1000))
            $summary += [string]::Format($culture, ' │ answer {0,6:N0} tks {1,5:0.0} s ({2,3:0%}) {3,4:N0} t/s  {4}',
                $this.GenerationTokens, ($this.GenerationMs / 1000), ($this.GenerationMs / $totalMs), $this.GenerationSpeed, $draft)
            $totalTokens = $this.PromptTokens + $this.GenerationTokens
            $summary += [string]::Format($culture, ' │ total {0,7:N0} tks {1,5:0.0} s {2:N0} t/s',
                $totalTokens, ($totalMs / 1000), ($totalTokens / $totalMs * 1000))
        }
        else {
            $summary += [string]::Format($culture, ' │ prompt {0,7:N0} tks {1,5:0.0} s {2,6:N0} t/s',
                $this.PromptTokens, ($this.PromptMs / 1000), ($this.PromptTokens / $this.PromptMs * 1000))
        }
        if ($this.Truncated) {
            $summary += ' │ truncated'
        }
        return $summary
    }
}

class BasaltRequest {
    [string]$Id
    [int]$Slot
    [double]$Time
    [double]$DurationS
    [string]$Finish
    [int]$PromptTokens
    [int]$ReusedTokens
    [double]$PromptMs
    [int]$OutputTokens
    [double]$DecodeSpeed
    [int]$DraftsOffered
    [int]$DraftsAccepted

    static [BasaltRequest] FromMetrics([PSCustomObject]$request) {
        return [BasaltRequest]@{
            Id             = $request.id
            Slot           = $request.slot
            Time           = $request.time
            DurationS      = $request.duration_s
            Finish         = $request.finish
            PromptTokens   = $request.prompt_tokens
            ReusedTokens   = $request.reused
            PromptMs       = $request.prompt_ms
            OutputTokens   = $request.output_tokens
            DecodeSpeed    = $request.decode_tok_s
            DraftsOffered  = $request.drafts_offered
            DraftsAccepted = $request.drafts_accepted
        }
    }

    [string] ToSummary() {
        $culture = [cultureinfo]::InvariantCulture
        $newTokens = $this.PromptTokens - $this.ReusedTokens
        $prefillSpeed = if ($this.PromptMs -gt 0) { $newTokens / $this.PromptMs * 1000 } else { 0 }
        $decodeS = if ($this.DecodeSpeed -gt 0) { $this.OutputTokens / $this.DecodeSpeed } else { 0 }
        $draft = if ($this.DraftsOffered -gt 0) { [string]::Format($culture, 'draft {0,4:0%}', $this.DraftsAccepted / $this.DraftsOffered) } else { ' ' * 10 }

        $summary = [string]::Format($culture, '{0:HH:mm:ss} │ slot {1,2}  {2,7}', (Get-Date), $this.Slot, $this.Id)
        $summary += [string]::Format($culture, ' │ prompt {0,7:N0} tks {1,6:N0} new {2,5:0.0} s {3,6:N0} t/s',
            $this.PromptTokens, $newTokens, ($this.PromptMs / 1000), $prefillSpeed)
        $summary += [string]::Format($culture, ' │ answer {0,6:N0} tks {1,5:0.0} s {2,4:N0} t/s  {3}',
            $this.OutputTokens, $decodeS, $this.DecodeSpeed, $draft)
        $summary += [string]::Format($culture, ' │ total {0,5:0.0} s', $this.DurationS)
        if ($this.Finish -ne 'stop') {
            $summary += " │ $($this.Finish)"
        }
        return $summary
    }
}

class BasaltServer {
    [double]$LastRequestTime = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() / 1000

    [BasaltRequest[]] TakeFinishedRequests() {
        $metrics = try { Invoke-RestMethod "http://127.0.0.1:9931/metrics" -TimeoutSec 3 } catch { $null }
        $requests = @($metrics.requests | Where-Object time -gt $this.LastRequestTime | Sort-Object time | ForEach-Object { [BasaltRequest]::FromMetrics($_) })
        if ($requests) {
            $this.LastRequestTime = $requests[-1].Time
        }
        return $requests
    }
}

# Prints one timing line per finished llama-server or basalt request: tks just llama, tks qwen, llama-server ... 2>&1 | tks, or tks beside a running basalt
function Measure-LlmRequest {
    begin {
        $jobs = @{}
    }

    process {
        if ($null -eq $_) {
            return
        }

        $text = "$_"
        $slotLine = [LlamaSlotLine]::Parse($text)
        if (-not $slotLine) {
            if ($text -notmatch '^(?:[\d.]+\s+)?[IWD] ' -and $text -notmatch '^\[server\] (?:live \||s[\d?]+ +(?:read|done) |thinking |images=|answer now:|the answer ended inside a quote|the model ended while thinking|req )') {
                Write-Host $text
            }
            return
        }

        if ($slotLine.StartsJob()) {
            $jobs[$slotLine.Slot] = [LlamaJob]@{ Slot = $slotLine.Slot; Task = $slotLine.Task }
            return
        }

        $job = $jobs[$slotLine.Slot]
        if ($job -and $job.Record($slotLine.Message) -and $job.Released) {
            $jobs.Remove($slotLine.Slot)
            Write-Host $job.ToSummary()
        }
    }

    end {
        if ($MyInvocation.ExpectingInput) {
            return
        }

        # checks
        if (-not $args -and -not (Get-Process -Name basalt -ErrorAction SilentlyContinue)) {
            if (Get-Process -Name llama-server -ErrorAction SilentlyContinue) {
                Write-Error "llama-server output must go through tks: tks just llama, or llama-server ... 2>&1 | tks"
            } else {
                Write-Error "No basalt or llama-server running"
            }
            return
        }

        # start server
        $lines = [System.Collections.Concurrent.ConcurrentQueue[string]]::new()
        $server = if ($args) {
            Start-ThreadJob -ArgumentList "$args", $lines -ScriptBlock {
                param ([string]$command, [System.Collections.Concurrent.ConcurrentQueue[string]]$lines)
                pwsh -NoLogo -Command $command 2>&1 | ForEach-Object { $lines.Enqueue("$_") }
            }
        }
        $llama = { Measure-LlmRequest }.GetSteppablePipeline()
        $llama.Begin($true)
        $basalt = [BasaltServer]::new()

        # follow
        try {
            do {
                Start-Sleep -Milliseconds 500
                $running = -not $server -or $server.State -eq "Running"

                $line = $null
                while ($lines.TryDequeue([ref]$line)) {
                    $llama.Process($line)
                }

                if (Get-Process -Name basalt -ErrorAction SilentlyContinue) {
                    foreach ($request in $basalt.TakeFinishedRequests()) {
                        Write-Host $request.ToSummary()
                    }
                }
            } while ($running)
        } finally {
            $llama.Dispose()
            if ($server) {
                $server | Remove-Job -Force
            }
        }
    }
}

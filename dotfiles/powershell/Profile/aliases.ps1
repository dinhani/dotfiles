# Function aliases
Set-Alias a            Show-Alias            # Lists aliases.
Set-Alias c            Clear                 # Clears the screen.
Set-Alias watch        Watch-Command         # Reruns a command every 2 seconds in place.

Set-Alias llm          Select-Basalt         # Picks basalt model, reasoning effort, context, slots and watch, then starts basalt.
Set-Alias tks          Measure-LlmRequest    # Shows one timing line per llama-server or basalt request.
Set-Alias basalt-stats Show-BasaltMemory     # Shows basalt expert placement in VRAM, RAM and SSD.
Set-Alias ockill       Remove-OpencodeSession # Deletes every opencode session of every project.

Set-Alias gpu          Show-GpuUsage         # Shows GPU memory usage.
Set-Alias gpu-clean    Stop-GpuApp           # Kills apps holding VRAM.
Set-Alias gpu-restore  Start-GpuApp          # Restarts apps killed by gpu-clean.
Set-Alias mem          Show-MemUsage         # Shows RAM usage.
Set-Alias mem-clean    Stop-MemApp          # Kills apps holding RAM.
Set-Alias cpu          Show-CpuUsage         # Shows CPU usage.
Set-Alias disk         Show-DiskUsage        # Shows disk activity.
Set-Alias ai-mode      Start-AiMode          # Runs mem-clean, starts MSI Afterburner, opens consoles, runs gpu-clean.
Set-Alias consoles     Start-Conhost         # Opens 4 light conhost windows with pwsh.

Set-Alias arc          Compress-Item         # Archives each item to 7z, zip, chd or rvz.
Set-Alias unarc        Expand-Item           # Extracts or tests archives.
Set-Alias hash         Set-FileHash          # Stores file hashes as alternate data streams.
Set-Alias dup          Find-Duplicate        # Lists duplicate files.
Set-Alias mvascii      Rename-ItemAscii      # Renames files to lowercase ASCII.

Set-Alias media        Get-MediaInfo         # Lists video, audio and subtitle info.

Set-Alias monitor      Set-Monitor           # Turns the left, right or top monitor on or off.

Set-Alias chrome-debug Start-ChromeDebug     # Starts Chrome with CDP remote debugging enabled.

Set-Alias nfs-mount    Mount-Nfs             # Mounts the NAS NFS share to N:.

# Lists the aliases in this file, grouped by the script that defines their command.
function Show-Alias {
    $aliases = Select-String -LiteralPath (Join-Path $PSScriptRoot 'aliases.ps1') -Pattern '^Set-Alias\s+(\S+)\s+(\S+)\s*(?:#\s*(.*))?' |
        ForEach-Object {
            $file = (Get-Command $_.Matches[0].Groups[2].Value -ErrorAction SilentlyContinue).ScriptBlock.File
            [PSCustomObject]@{
                Alias       = $_.Matches[0].Groups[1].Value
                Command     = $_.Matches[0].Groups[2].Value
                Context     = if ($file -and (Split-Path $file -Leaf) -ne 'aliases.ps1') {
                    [System.IO.Path]::GetFileNameWithoutExtension($file)
                } else {
                    'shell'
                }
                Description = $_.Matches[0].Groups[3].Value
            }
        }

    $aliasWidth = ($aliases.Alias | Measure-Object Length -Maximum).Maximum + 2
    $commandWidth = ($aliases.Command | Measure-Object Length -Maximum).Maximum + 2
    foreach ($context in $aliases.Context | Select-Object -Unique) {
        Write-Host ""
        Write-Host "  $context" -ForegroundColor Cyan
        foreach ($alias in $aliases | Where-Object Context -eq $context) {
            Write-Host "    $($alias.Alias.PadRight($aliasWidth))" -ForegroundColor Green -NoNewline
            Write-Host $alias.Command.PadRight($commandWidth) -NoNewline
            Write-Host $alias.Description -ForegroundColor DarkGray
        }
    }
    Write-Host ""
}

function Watch-Command {
    $command = [scriptblock]::Create($args -join " ")

    Clear-Host
    [Console]::CursorVisible = $false
    try {
        while ($true) {
            Write-Host "$([char]27)[H" -NoNewline
            & $command | Out-Host
            Write-Host "$([char]27)[J" -NoNewline
            Start-Sleep -Seconds 2
        }
    } finally {
        [Console]::CursorVisible = $true
        Clear-Host
    }
}

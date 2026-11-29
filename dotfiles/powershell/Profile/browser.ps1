# Starts Chrome with Chrome DevTools Protocol (CDP) remote debugging enabled.
function Start-ChromeDebug {
    param(
        [int]$Port = 9222,
        [string]$ProfileDir = (Join-Path $env:LOCALAPPDATA 'chrome-cdp'),
        [Parameter(ValueFromRemainingArguments = $true)]
        [string[]]$ExtraArgs
    )

    $chrome = @(
        'C:\Program Files\Google\Chrome\Application\chrome.exe',
        'C:\Program Files (x86)\Google\Chrome\Application\chrome.exe'
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1

    if (-not $chrome) {
        Write-Error 'Google Chrome not found.'
        return
    }

    $chromeArgs = @(
        "--remote-debugging-port=$Port",
        "--user-data-dir=$ProfileDir"
    )
    if ($ExtraArgs) {
        $chromeArgs += $ExtraArgs
    }

    Start-Process -FilePath $chrome -ArgumentList $chromeArgs
    Write-Host "Chrome CDP started on http://127.0.0.1:$Port (profile: $ProfileDir)" -ForegroundColor Green
}

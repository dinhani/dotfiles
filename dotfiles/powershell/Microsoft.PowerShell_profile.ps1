# console encoding
[Console]::InputEncoding = [Console]::OutputEncoding = $OutputEncoding = [Text.UTF8Encoding]::new()

# custom scripts
Get-ChildItem (Join-Path $PSScriptRoot 'Profile') -Filter *.ps1 | ForEach-Object { . $_.FullName }

# zoxide
Invoke-Expression (& { (zoxide init powershell | Out-String) })


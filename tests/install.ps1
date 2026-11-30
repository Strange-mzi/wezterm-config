$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$temporary = Join-Path ([IO.Path]::GetTempPath()) ([IO.Path]::GetRandomFileName())
$configDir = Join-Path $temporary 'config with spaces'
New-Item -ItemType Directory -Path $configDir -Force | Out-Null
try {
    $destination = Join-Path $configDir 'wezterm.lua'
    $localSettings = Join-Path $configDir 'wezterm.local.lua'
    [IO.File]::WriteAllText($destination, 'original config')
    [IO.File]::WriteAllText($localSettings, 'return { font_size = 15 }')
    & (Join-Path $root 'install.ps1') -ConfigDir $configDir
    if ((Get-FileHash $destination).Hash -ne (Get-FileHash (Join-Path $root 'wezterm.lua')).Hash) {
        throw 'Installed config does not match source'
    }
    $backups = @(Get-ChildItem -LiteralPath $configDir -Filter 'wezterm.lua.bak.*')
    if ($backups.Count -ne 1 -or [IO.File]::ReadAllText($backups[0].FullName) -ne 'original config') {
        throw 'Existing config was not backed up correctly'
    }
    & (Join-Path $root 'install.ps1') -ConfigDir $configDir
    if (@(Get-ChildItem -LiteralPath $configDir -Filter 'wezterm.lua.bak.*').Count -ne 1) {
        throw 'Unchanged reinstall created an extra backup'
    }
    if ([IO.File]::ReadAllText($localSettings) -ne 'return { font_size = 15 }') {
        throw 'Device settings were overwritten'
    }
    $fresh = Join-Path $temporary 'fresh'
    & (Join-Path $root 'install.ps1') -ConfigDir $fresh
    if ((Get-FileHash (Join-Path $fresh 'wezterm.local.lua')).Hash -ne
        (Get-FileHash (Join-Path $root 'wezterm.local.example.lua')).Hash) {
        throw 'Missing local settings template on fresh install'
    }
    Write-Host 'PASS: backup, repeat installation, device settings, fresh installation'
}
finally {
    Remove-Item -LiteralPath $temporary -Recurse -Force
}

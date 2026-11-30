$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$temporary = Join-Path ([IO.Path]::GetTempPath()) ([IO.Path]::GetRandomFileName())
$configDir = Join-Path $temporary "config's path ]=]"
$entryPoint = Join-Path $temporary 'profile/.wezterm.lua'
New-Item -ItemType Directory -Path $configDir -Force | Out-Null
New-Item -ItemType Directory -Path (Split-Path -Parent $entryPoint) -Force | Out-Null
try {
    $destination = Join-Path $configDir 'wezterm.lua'
    $localSettings = Join-Path $configDir 'wezterm.local.lua'
    [IO.File]::WriteAllText($destination, 'original config')
    [IO.File]::WriteAllText($localSettings, 'return { font_size = 15 }')
    [IO.File]::WriteAllText($entryPoint, 'old home config')
    & (Join-Path $root 'install.ps1') -ConfigDir $configDir -EntryPoint $entryPoint
    if ((Get-FileHash -LiteralPath $destination).Hash -ne (Get-FileHash -LiteralPath (Join-Path $root 'wezterm.lua')).Hash) {
        throw 'Installed config does not match source'
    }
    if ((Get-FileHash -LiteralPath (Join-Path $configDir 'devices.lua')).Hash -ne
        (Get-FileHash -LiteralPath (Join-Path $root 'devices.lua')).Hash) {
        throw 'Device module was not installed'
    }
    $backups = @(Get-ChildItem -LiteralPath $configDir -Filter 'wezterm.lua.bak.*')
    if ($backups.Count -ne 1 -or [IO.File]::ReadAllText($backups[0].FullName) -ne 'original config') {
        throw 'Existing config was not backed up correctly'
    }
    $entryBackups = @(Get-ChildItem -LiteralPath (Split-Path -Parent $entryPoint) -Filter '.wezterm.lua.bak.*')
    if ($entryBackups.Count -ne 1 -or [IO.File]::ReadAllText($entryBackups[0].FullName) -ne 'old home config') {
        throw 'Old home config was not backed up'
    }
    $loader = [IO.File]::ReadAllText($entryPoint)
    if (-not $loader.Contains($configDir.Replace('\', '/')) -or
        -not $loader.Contains('return assert(loadfile(config_file))(config_dir)')) {
        throw 'Home entry point does not forward to the installed configuration'
    }
    & (Join-Path $root 'install.ps1') -ConfigDir $configDir -EntryPoint $entryPoint
    if (@(Get-ChildItem -LiteralPath $configDir -Filter 'wezterm.lua.bak.*').Count -ne 1) {
        throw 'Unchanged reinstall created an extra backup'
    }
    if (@(Get-ChildItem -LiteralPath (Split-Path -Parent $entryPoint) -Filter '.wezterm.lua.bak.*').Count -ne 1) {
        throw 'Unchanged reinstall backed up the entry point again'
    }
    if ([IO.File]::ReadAllText($localSettings) -ne 'return { font_size = 15 }') {
        throw 'Device settings were overwritten'
    }
    $fresh = Join-Path $temporary 'fresh'
    $freshEntry = Join-Path $temporary 'fresh profile/.wezterm.lua'
    & (Join-Path $root 'install.ps1') -ConfigDir $fresh -EntryPoint $freshEntry
    if ((Get-FileHash -LiteralPath (Join-Path $fresh 'wezterm.local.lua')).Hash -ne
        (Get-FileHash -LiteralPath (Join-Path $root 'wezterm.local.example.lua')).Hash) {
        throw 'Missing local settings template on fresh install'
    }
    if (-not (Test-Path -LiteralPath $freshEntry -PathType Leaf)) {
        throw 'Missing entry point on fresh install'
    }
    Write-Host 'PASS: legacy entry migration, backup, repeat install, local settings, unusual paths, fresh installation'
}
finally {
    Remove-Item -LiteralPath $temporary -Recurse -Force
}

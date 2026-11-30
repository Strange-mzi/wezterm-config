[CmdletBinding()]
param(
    [string]$ConfigDir = (Join-Path ([Environment]::GetFolderPath('UserProfile')) '.config/wezterm'),
    [string]$EntryPoint = (Join-Path ([Environment]::GetFolderPath('UserProfile')) '.wezterm.lua')
)

$ErrorActionPreference = 'Stop'
$source = Join-Path $PSScriptRoot 'wezterm.lua'
$example = Join-Path $PSScriptRoot 'wezterm.local.example.lua'
$devices = Join-Path $PSScriptRoot 'devices.lua'
if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
    throw "Missing config: $source"
}
if (-not (Test-Path -LiteralPath $example -PathType Leaf)) {
    throw "Missing local settings example: $example"
}
if (-not (Test-Path -LiteralPath $devices -PathType Leaf)) {
    throw "Missing device module: $devices"
}

New-Item -ItemType Directory -Path $ConfigDir -Force | Out-Null
$ConfigDir = (Resolve-Path -LiteralPath $ConfigDir).ProviderPath
$destination = Join-Path $ConfigDir 'wezterm.lua'
$localSettings = Join-Path $ConfigDir 'wezterm.local.lua'
if ([IO.Path]::GetFullPath($EntryPoint) -eq [IO.Path]::GetFullPath($destination)) {
    throw 'EntryPoint must be separate from the installed wezterm.lua'
}

function Set-ConfigFile([string]$Path, [byte[]]$Bytes) {
    if (Test-Path -LiteralPath $Path) {
        if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
            throw "Config path is not a file: $Path"
        }
        $existing = [IO.File]::ReadAllBytes($Path)
        if ([Convert]::ToBase64String($existing) -eq [Convert]::ToBase64String($Bytes)) { return }
        $backup = $Path + '.bak.' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff')
        Copy-Item -LiteralPath $Path -Destination $backup
        Write-Host "Backup: $backup"
    }
    $directory = Split-Path -Parent ([IO.Path]::GetFullPath($Path))
    New-Item -ItemType Directory -Path $directory -Force | Out-Null
    $temporary = Join-Path $directory ([IO.Path]::GetRandomFileName())
    try {
        [IO.File]::WriteAllBytes($temporary, $Bytes)
        Move-Item -LiteralPath $temporary -Destination $Path -Force
    }
    finally {
        if (Test-Path -LiteralPath $temporary) { Remove-Item -LiteralPath $temporary }
    }
}

if (-not (Test-Path -LiteralPath $localSettings)) {
    Copy-Item -LiteralPath $example -Destination $localSettings
}

# Reuse Windows Terminal's installed Mono fonts without changing system fonts.
$terminalPackage = $null
try {
    $terminalPackage = Get-AppxPackage -Name Microsoft.WindowsTerminal -ErrorAction Stop |
        Sort-Object Version -Descending | Select-Object -First 1
}
catch { }
if ($terminalPackage) {
    foreach ($fontName in @('CascadiaMono.ttf', 'CascadiaMonoItalic.ttf')) {
        $fontSource = Join-Path $terminalPackage.InstallLocation $fontName
        if (Test-Path -LiteralPath $fontSource -PathType Leaf) {
            $fontTarget = Join-Path (Join-Path $ConfigDir 'fonts') $fontName
            Set-ConfigFile $fontTarget ([IO.File]::ReadAllBytes($fontSource))
        }
    }
}

Set-ConfigFile (Join-Path $ConfigDir 'devices.lua') ([IO.File]::ReadAllBytes($devices))
Set-ConfigFile $destination ([IO.File]::ReadAllBytes($source))

# Stable 20240203 checks ~/.wezterm.lua before ~/.config/wezterm/wezterm.lua.
# Keep both version-specific discovery orders pointing to the same configuration.
$luaDir = $ConfigDir.Replace('\', '/')
$equals = '='
while ($luaDir.Contains("]$equals]")) { $equals += '=' }
$loader = @"
-- Managed entry point; edit wezterm.local.lua in the installed directory.
local wezterm = require 'wezterm'
local config_dir = [$equals[$luaDir]$equals]
local config_file = config_dir .. '/wezterm.lua'
wezterm.add_to_config_reload_watch_list(config_file)
return assert(loadfile(config_file))(config_dir)
"@
Set-ConfigFile $EntryPoint ([Text.Encoding]::UTF8.GetBytes($loader))
Write-Host "Installed: $destination"
Write-Host "Entry point: $EntryPoint"
Write-Host "Device settings: $localSettings"
Write-Host 'Reload WezTerm with Ctrl+Shift+R. Ctrl+4 opens WSL on Windows.'

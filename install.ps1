[CmdletBinding()]
param(
    [string]$ConfigDir = (Join-Path ([Environment]::GetFolderPath('UserProfile')) '.config/wezterm')
)

$ErrorActionPreference = 'Stop'
$source = Join-Path $PSScriptRoot 'wezterm.lua'
$example = Join-Path $PSScriptRoot 'wezterm.local.example.lua'
if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
    throw "Missing config: $source"
}
if (-not (Test-Path -LiteralPath $example -PathType Leaf)) {
    throw "Missing local settings example: $example"
}

New-Item -ItemType Directory -Path $ConfigDir -Force | Out-Null
$destination = Join-Path $ConfigDir 'wezterm.lua'
$localSettings = Join-Path $ConfigDir 'wezterm.local.lua'
$changed = -not (Test-Path -LiteralPath $destination -PathType Leaf)
if (-not $changed) {
    $changed = (Get-FileHash -LiteralPath $source).Hash -ne (Get-FileHash -LiteralPath $destination).Hash
}

if ($changed) {
    if (Test-Path -LiteralPath $destination) {
        $backup = $destination + '.bak.' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff')
        Copy-Item -LiteralPath $destination -Destination $backup
        Write-Host "Backup: $backup"
    }
    $temporary = Join-Path $ConfigDir ([IO.Path]::GetRandomFileName())
    try {
        Copy-Item -LiteralPath $source -Destination $temporary
        Move-Item -LiteralPath $temporary -Destination $destination -Force
    }
    finally {
        if (Test-Path -LiteralPath $temporary) { Remove-Item -LiteralPath $temporary }
    }
}

if (-not (Test-Path -LiteralPath $localSettings)) {
    Copy-Item -LiteralPath $example -Destination $localSettings
}
Write-Host "Installed: $destination"
Write-Host "Device settings: $localSettings"
Write-Host 'Reload WezTerm with Ctrl+Shift+R. Ctrl+4 opens WSL on Windows.'

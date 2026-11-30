-- Copy/edit as wezterm.local.lua beside the installed wezterm.lua.
-- This file stays on each device; installer updates never overwrite it.
return {
  -- font_size = 11,
  -- font_weight = 'Regular',
  -- line_height = 1.0,
  -- fonts = {
  --   { family = 'Cascadia Mono', weight = 'Regular' },
  --   { family = 'Microsoft YaHei', weight = 'Regular' },
  -- },

  -- Windows only: start in WSL instead of PowerShell.
  -- default_shell = 'wsl',

  -- Windows only: use PowerShell 7 when installed.
  -- powershell = 'pwsh.exe',

  -- Windows only: omit to use the system's default WSL distribution.
  -- wsl_distribution = 'Ubuntu-24.04',

  -- Device menus use WSL OpenSSH and Windows ADB by default on Windows.
  -- ssh_backend = 'wsl',       -- 'local' uses the host OS ssh.
  -- adb_backend = 'windows',   -- Or explicitly select 'wsl' / 'local'.
  -- adb_program = 'C:/Android/platform-tools/adb.exe',

  -- Optional explicit SSH aliases (useful with Include/wildcard config entries).
  -- ssh_hosts = { 'my-board', 'my-server' },
  -- ssh_profiles = {
  --   ['my-board'] = {
  --     label = 'Lab board',
  --     log_command = 'journalctl -f', -- Choose a command supported by this device.
  --     project_dir = '/home/me/project', -- Local WSL directory, not a remote path.
  --   },
  -- },
  -- adb_profiles = {
  --   ['DEVICE_SERIAL'] = { label = 'USB board', log_command = 'logcat' },
  -- },
}

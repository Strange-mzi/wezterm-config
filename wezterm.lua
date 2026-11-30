-- Catppuccin colors, readable Chinese, and familiar Windows Terminal shortcuts.
local wezterm = require 'wezterm'
local act = wezterm.action
local windows = wezterm.target_triple:find('windows', 1, true) ~= nil
local settings = {}
-- The home entry point passes the actual installed directory when forwarding.
local config_dir = ... or wezterm.config_dir
local settings_path = config_dir .. '/wezterm.local.lua'
wezterm.add_to_config_reload_watch_list(settings_path)
local settings_file = io.open(settings_path, 'r')
if settings_file then
  settings_file:close()
  settings = dofile(settings_path)
  assert(type(settings) == 'table', 'wezterm.local.lua must return a table')
end

local config = wezterm.config_builder()
local powershell = {
  label = 'PowerShell',
  args = { settings.powershell or 'powershell.exe', '-NoLogo' },
  domain = { DomainName = 'local' },
}

local function basename(path)
  return path and path:gsub('[/\\]+$', ''):match('[^/\\]+$') or ''
end

local function linux_directory(uri)
  local path = uri and uri.file_path
  if path and path:sub(1, 1) == '/' and not path:match('^/%a:') then
    return path
  end
end

local function wsl_command(cwd)
  local args = { 'wsl.exe' }
  if settings.wsl_distribution then
    args[#args + 1] = '--distribution'
    args[#args + 1] = settings.wsl_distribution
  end
  args[#args + 1] = '--cd'
  args[#args + 1] = cwd or '~'
  return { label = 'WSL', args = args, domain = { DomainName = 'local' } }
end

local devices_file = config_dir .. '/devices.lua'
wezterm.add_to_config_reload_watch_list(devices_file)
local devices = assert(loadfile(devices_file))(wezterm, settings, windows, wsl_command)

local function environment(domain, process)
  if domain and domain:lower():match('^wsl:') then return 'WSL' end
  if domain and domain ~= 'local' then return domain end
  local name = basename(process):lower():gsub('%.exe$', '')
  if name == 'wsl' or name == 'wslhost' then return 'WSL' end
  if name == 'powershell' or name == 'pwsh' then return 'PS' end
  return name ~= '' and name or 'Shell'
end

-- Keep WSL when opening another tab/split from a directly launched WSL session.
-- A Linux directory is reused only when the shell reports one (OSC 7).
local function current_command(pane)
  local domain = pane:get_domain_name()
  if windows and domain == 'local'
      and environment(domain, pane:get_foreground_process_name()) == 'WSL' then
    return wsl_command(linux_directory(pane:get_current_working_dir()))
  end
  return { domain = 'CurrentPaneDomain' }
end

local function split(direction)
  return wezterm.action_callback(function(window, pane)
    if devices.split(window, pane, direction) then return end
    window:perform_action(act.SplitPane {
      direction = direction,
      command = current_command(pane),
    }, pane)
  end)
end

config.color_scheme = 'Catppuccin Mocha'
local fonts = { windows and 'Cascadia Mono' or 'JetBrains Mono' }
if windows then
  fonts[#fonts + 1] = 'JetBrains Mono'
  fonts[#fonts + 1] = { family = 'Microsoft YaHei', weight = 'Regular' }
  config.font_dirs = {
    (os.getenv('WINDIR') or 'C:/Windows') .. '/Fonts',
    config_dir .. '/fonts',
  }
end
config.font = wezterm.font_with_fallback(settings.fonts or fonts, {
  weight = settings.font_weight or 'Regular',
})
config.font_size = settings.font_size or 11
config.line_height = settings.line_height or 1.0
config.window_background_opacity = 1.0
config.window_padding = { left = 12, right = 12, top = 10, bottom = 10 }
config.initial_cols = 128
config.initial_rows = 34
config.scrollback_lines = 20000
config.enable_scroll_bar = true
config.audible_bell = 'Disabled'
config.window_close_confirmation = 'AlwaysPrompt'

config.use_fancy_tab_bar = false
config.hide_tab_bar_if_only_one_tab = false
config.tab_max_width = 34
config.show_tab_index_in_tab_bar = false -- The formatter supplies the index.
config.colors = {
  tab_bar = { background = '#11111b' },
  split = '#585b70',
}

wezterm.on('format-tab-title', function(tab, _, _, _, hover, max_width)
  local pane = tab.active_pane
  local kind = environment(pane.domain_name, pane.foreground_process_name)
  local uri = pane.current_working_dir
  local cwd = uri and uri.file_path
  -- Do not show a Windows host directory as the WSL project directory.
  if kind == 'WSL' then cwd = linux_directory(uri) end
  local project = basename(cwd)
  local title = tab.tab_title
  if not title or title == '' then
    title = devices.label_for(pane.pane_id) or (kind .. (project ~= '' and ' / ' .. project or ''))
  end
  local unseen = false
  for _, item in ipairs(tab.panes) do
    if item.has_unseen_output then unseen = true end
  end
  local marker = not tab.is_active and unseen and ' *' or ''
  local text = string.format('%d  %s%s', tab.tab_index + 1, title, marker)
  text = wezterm.truncate_right(text, math.max(0, max_width - 2))
  local bg = tab.is_active and '#89b4fa' or (hover and '#313244' or '#181825')
  local fg = tab.is_active and '#11111b' or '#bac2de'
  return {
    { Background = { Color = bg } },
    { Foreground = { Color = fg } },
    { Text = ' ' .. text .. ' ' },
  }
end)

config.status_update_interval = 1000
wezterm.on('update-status', function(window, pane)
  local kind = environment(pane:get_domain_name(), pane:get_foreground_process_name())
  local uri = pane:get_current_working_dir()
  local cwd = uri and uri.file_path
  if kind == 'WSL' then cwd = linux_directory(uri) end
  local project = basename(cwd)
  local label = devices.label_for(pane:pane_id()) or (kind .. (project ~= '' and ' / ' .. project or ''))
  local width = math.floor(pane:get_dimensions().cols * 0.35)
  window:set_right_status(wezterm.format {
    { Foreground = { Color = '#a6adc8' } },
    { Text = ' ' .. wezterm.truncate_right(label, math.max(0, width - 8)) },
    { Foreground = { Color = '#89b4fa' } },
    { Text = '  ' .. wezterm.strftime('%H:%M') .. ' ' },
  })
end)

config.keys = {
  {
    key = 'T', mods = 'CTRL|SHIFT',
    action = wezterm.action_callback(function(window, pane)
      if devices.new_tab(window, pane) then return end
      window:perform_action(act.SpawnCommandInNewTab(current_command(pane)), pane)
    end),
  },
  { key = 'D', mods = 'CTRL|SHIFT', action = split('Right') },
  { key = 'E', mods = 'CTRL|SHIFT', action = split('Down') },
  { key = 'W', mods = 'CTRL|SHIFT', action = act.CloseCurrentPane { confirm = true } },
  {
    key = 'r', mods = 'CTRL|ALT',
    action = act.PromptInputLine {
      description = 'Tab name (leave empty for automatic naming)',
      action = wezterm.action_callback(function(_, pane, line)
        if line ~= nil then pane:tab():set_title(line) end
      end),
    },
  },
}

for _, binding in ipairs(devices.keys) do config.keys[#config.keys + 1] = binding end

-- Right click copies the selection and clears it; the next click can paste.
-- Handle mouse-reporting mode too so AI TUIs don't swallow clipboard clicks.
local right_click = wezterm.action_callback(function(window, pane)
  if window:get_selection_text_for_pane(pane) ~= '' then
    window:perform_action(act.CopyTo 'Clipboard', pane)
    window:perform_action(act.ClearSelection, pane)
  else
    window:perform_action(act.PasteFrom 'Clipboard', pane)
  end
end)
config.mouse_bindings = {}
for _, reporting in ipairs { false, true } do
  config.mouse_bindings[#config.mouse_bindings + 1] = {
    event = { Down = { streak = 1, button = 'Right' } },
    mods = 'NONE', mouse_reporting = reporting, action = right_click,
  }
  config.mouse_bindings[#config.mouse_bindings + 1] = {
    event = { Up = { streak = 1, button = 'Right' } },
    mods = 'NONE', mouse_reporting = reporting, action = act.Nop,
  }
end

if windows then
  config.default_prog = settings.default_shell == 'wsl' and wsl_command().args or powershell.args
  config.launch_menu = { powershell, wsl_command() }
  config.keys[#config.keys + 1] = {
    key = '1', mods = 'CTRL', action = act.SpawnCommandInNewTab(powershell),
  }
  config.keys[#config.keys + 1] = {
    key = '4', mods = 'CTRL', action = act.SpawnCommandInNewTab(wsl_command()),
  }
end

return config

-- Run with Lua 5.2+; mocks the WezTerm API rather than opening a GUI.
local handlers = {}
local events = {}
local sandbox = os.tmpname()
os.remove(sandbox)
assert(os.execute('mkdir -p "' .. sandbox .. '"'))
local function copy_devices(directory)
  local source = assert(io.open('devices.lua', 'r'))
  local target = assert(io.open(directory .. '/devices.lua', 'w'))
  target:write(source:read('*a'))
  source:close(); target:close()
end
copy_devices(sandbox)
local mock = {
  target_triple = 'x86_64-pc-windows-msvc',
  config_dir = sandbox,
  GLOBAL = {},
  action = setmetatable({
    ClearSelection = { name = 'ClearSelection' }, Nop = { name = 'Nop' },
  }, { __index = function(_, name)
    return function(value) return { name = name, value = value } end
  end }),
  config_builder = function() return {} end,
  add_to_config_reload_watch_list = function() end,
  font_with_fallback = function(families, attributes)
    return { families = families, attributes = attributes }
  end,
  action_callback = function(callback) return callback end,
  on = function(name, callback) handlers[name] = callback end,
  truncate_right = function(value, width)
    -- Test strings use generous widths, so this needn't emulate font metrics.
    return value:sub(1, width)
  end,
  format = function(value) return value end,
  strftime = function() return '12:34' end,
}
package.preload.wezterm = function() return mock end
local function load_config(platform, config_dir)
  handlers = {}
  mock.target_triple = platform or 'x86_64-pc-windows-msvc'
  return assert(loadfile('wezterm.lua'))(config_dir)
end
local config = load_config()
local function key(config, name, mods)
  for _, item in ipairs(config.keys) do
    if item.key == name and item.mods == mods then return item.action end
  end
end
local function pane(domain, process, cwd)
  return {
    pane_id = function() return 42 end,
    get_domain_name = function() return domain end,
    get_foreground_process_name = function() return process end,
    get_current_working_dir = function() return cwd and { file_path = cwd } end,
    get_dimensions = function() return { cols = 128 } end,
  }
end
local window = {
  perform_action = function(_, action) events[#events + 1] = action end,
  set_right_status = function(_, status) events.status = status end,
}
assert(config.default_prog[1] == 'powershell.exe')
assert(config.disable_default_key_bindings ~= true)
assert(config.font.attributes.weight == 'Regular')
assert(config.font.families[1] == 'Cascadia Mono')
assert(config.font.families[3].family == 'Microsoft YaHei')
assert(config.font.families[3].weight == 'Regular')
assert(config.font_size == 11 and config.line_height == 1.0)
assert(key(config, '1', 'CTRL').value.args[1] == 'powershell.exe')
local wsl = key(config, '4', 'CTRL').value
assert(wsl.args[1] == 'wsl.exe' and wsl.args[2] == '--cd' and wsl.args[3] == '~')
assert(wsl.domain.DomainName == 'local')

key(config, 'T', 'CTRL|SHIFT')(window, pane('local', 'C:\\Windows\\wsl.exe', '/home/user/my project'))
assert(events[#events].value.args[3] == '/home/user/my project')
key(config, 'D', 'CTRL|SHIFT')(window, pane('local', 'wsl.exe', 'C:\\Users\\User'))
assert(events[#events].value.command.args[3] == '~')
assert(events[#events].value.direction == 'Right')
key(config, 'E', 'CTRL|SHIFT')(window, pane('local', 'powershell.exe', nil))
assert(events[#events].value.command.domain == 'CurrentPaneDomain')
key(config, 'T', 'CTRL|SHIFT')(window, pane('WSL:Ubuntu', 'bash', '/tmp'))
assert(events[#events].value.domain == 'CurrentPaneDomain')
key(config, 'T', 'CTRL|SHIFT')(window, pane('SSH:server', 'bash', '/tmp'))
assert(events[#events].value.domain == 'CurrentPaneDomain')
assert(key(config, 'W', 'CTRL|SHIFT').name == 'CloseCurrentPane')
assert(key(config, 'W', 'CTRL|SHIFT').value.confirm == true)

-- Copying must not paste or submit text; a later click pastes after selection clears.
local selection = '中文 selection'
window.get_selection_text_for_pane = function() return selection end
window.perform_action = function(_, action)
  events[#events + 1] = action
  if action.name == 'ClearSelection' then selection = '' end
end
for _, reporting in ipairs { false, true } do
  local click, release
  for _, binding in ipairs(config.mouse_bindings) do
    if binding.mouse_reporting == reporting then
      if binding.event.Down then click = binding.action else release = binding.action end
    end
  end
  assert(click and release.name == 'Nop')
  selection = '中文 selection'
  local before = #events
  click(window, {})
  assert(#events == before + 2)
  assert(events[before + 1].name == 'CopyTo' and events[before + 1].value == 'Clipboard')
  assert(events[before + 2].name == 'ClearSelection')
  click(window, {})
  assert(#events == before + 3 and events[before + 3].name == 'PasteFrom')
  assert(events[before + 3].value == 'Clipboard')
end

local function tab(cwd, process, domain)
  return {
    tab_index = 0, is_active = true, panes = {},
    active_pane = {
      domain_name = domain or 'local', foreground_process_name = process or 'wsl.exe',
      current_working_dir = cwd and { file_path = cwd },
    },
  }
end
local render = handlers['format-tab-title']
local title = render(tab('/home/user/project'), {}, {}, {}, false, 60)
assert(title[3].Text:find('WSL / project', 1, true))
title = render(tab('C:\\Users\\User'), {}, {}, {}, false, 60)
assert(title[3].Text:find('WSL', 1, true) and not title[3].Text:find('User', 1, true))
title = render(tab(nil, nil, 'WSL:Ubuntu'), {}, {}, {}, false, 60)
assert(title[3].Text:find('WSL', 1, true))
title = render(tab('/home/user/项目'), {}, {}, {}, false, 60)
assert(title[3].Text:find('项目', 1, true))
title = render(tab('/C:/Users/User'), {}, {}, {}, false, 60)
assert(not title[3].Text:find('User', 1, true))
local named = tab(nil)
named.tab_title = 'Review'
assert(render(named, {}, {}, {}, false, 60)[3].Text:find('Review', 1, true))
named.is_active = false
named.panes = { { has_unseen_output = true } }
assert(render(named, {}, {}, {}, false, 60)[3].Text:find('*', 1, true))
handlers['update-status'](window, pane('local', 'wsl.exe', '/home/user/project'))
assert(events.status[2].Text:find('WSL / project', 1, true))
assert(events.status[4].Text:find('12:34', 1, true))

for _, platform in ipairs { 'x86_64-unknown-linux-gnu', 'aarch64-apple-darwin' } do
  local native = load_config(platform)
  assert(native.default_prog == nil, 'Native login shell must be preserved')
  assert(key(native, '4', 'CTRL') == nil, 'WSL shortcut is Windows only')
end

local temporary = os.tmpname()
os.remove(temporary)
assert(os.execute('mkdir -p "' .. temporary .. '"'))
copy_devices(temporary)
mock.config_dir = temporary
local local_path = temporary .. '/wezterm.local.lua'
local file = assert(io.open(local_path, 'w'))
file:write("return { font_size = 15, font_weight = 'Bold', default_shell = 'wsl', powershell = 'pwsh.exe', wsl_distribution = 'Ubuntu-24.04' }")
file:close()
-- A forwarding entry point has a different config_dir; use the passed directory.
mock.config_dir = '/not-the-settings-directory'
local customized = load_config(nil, temporary)
assert(customized.font_size == 15)
assert(customized.font.attributes.weight == 'Bold')
assert(customized.default_prog[1] == 'wsl.exe')
local target = key(customized, '4', 'CTRL').value.args
assert(target[2] == '--distribution' and target[3] == 'Ubuntu-24.04')
assert(key(customized, '1', 'CTRL').value.args[1] == 'pwsh.exe')
os.remove(local_path)
os.remove(temporary .. '/devices.lua')
assert(os.execute('rmdir "' .. temporary .. '"'))

if arg and arg[1] then
  local installed = dofile(arg[1])
  assert(installed.font_size == 15, 'Home loader lost the device-local settings directory')
  assert(installed.color_scheme == 'Catppuccin Mocha')
  print('PASS: installed home entry forwards configuration and device settings')
end

os.remove(sandbox .. '/devices.lua')
assert(os.execute('rmdir "' .. sandbox .. '"'))

print('PASS: shortcuts, WSL boundaries, callbacks, Chinese labels, status, native shells, local overrides, clipboard, font weight')

-- Offline device workflow checks. No SSH/ADB process is launched by this test.
local next_id, active = 0, 'default'
local windows, spawned, commands, notices = {}, {}, {}, {}
local settings = {
  wsl_distribution = 'Test-Ubuntu', adb_program = 'C:/test/adb.exe',
  ssh_profiles = { ['board-a'] = { label = '测试板', log_command = "tail -F '/tmp/device log'", project_dir = '/work/project' } },
  adb_profiles = { ['SERIAL1'] = { label = 'USB 板', log_command = 'logcat' } },
}
local actions = setmetatable({}, { __index = function(_, name)
  return function(value) return { name = name, value = value } end
end })
local fake = {
  home_dir = '/nonexistent-device-test-home', GLOBAL = {}, action = actions,
  action_callback = function(fn) return fn end,
  mux = {},
}
local function new_pane(owner, spec)
  next_id = next_id + 1
  local id = next_id
  local result = {
    pane_id = function() return id end,
    split = function(_, options)
      spawned[#spawned + 1] = options
      return new_pane(owner, options)
    end,
  }
  owner.panes[#owner.panes + 1] = result
  result.spec = spec
  return result
end
local function new_window(spec)
  local owner = { panes = {} }
  local tab = { activate = function() owner.activated = true end }
  function owner:spawn_tab(options)
    spawned[#spawned + 1] = options
    return tab, new_pane(owner, options), owner
  end
  spawned[#spawned + 1] = spec
  local first = new_pane(owner, spec)
  windows[spec.workspace] = owner
  return tab, first, owner
end
fake.mux.spawn_window = new_window
fake.mux.get_workspace_names = function()
  local names = { 'default' }
  for name in pairs(windows) do names[#names + 1] = name end
  return names
end
fake.mux.set_active_workspace = function(name) active = name end
local ssh_config = [[
Host board-a board-b
  HostName 192.0.2.1
Host wildcard* !excluded
Host board-a # duplicate
]]
local adb_output = [[List of devices attached
SERIAL1 device product:test model:Test_Board transport_id:1
SERIAL2 unauthorized usb:1-2
SERIAL3 offline
]]
local fail_query = false
fake.run_child_process = function(args)
  commands[#commands + 1] = args
  if fail_query then return false, '', 'test client unavailable' end
  for _, arg in ipairs(args) do
    if arg == 'devices' then return true, adb_output, '' end
  end
  return true, ssh_config, ''
end
local function local_shell(cwd)
  return { args = { 'wsl.exe', '--cd', cwd or '~' }, domain = { DomainName = 'local' } }
end
local function load_devices()
  return assert(loadfile('devices.lua'))(fake, settings, true, local_shell)
end
local device = load_devices()
assert(#commands == 0 and #spawned == 0, 'Startup must not discover or connect')
local gui = {
  perform_action = function(_, action) actions.last = action end,
  toast_notification = function(_, _, message) notices[#notices + 1] = message end,
  mux_window = function() return windows[active] end,
  active_workspace = function() return active end,
}
local source = { pane_id = function() return 0 end }

device.ssh_picker(gui, source)
local picker = actions.last.value
assert(picker.fuzzy and picker.title:find('WSL', 1, true))
assert(#picker.choices == 3, 'Duplicate/wildcard hosts must not become selectable hosts')
assert(commands[1][1] == 'wsl.exe' and commands[1][3] == 'Test-Ubuntu')
picker.action(gui, source, nil)
assert(#spawned == 0, 'Cancel must not connect')
picker.action(gui, source, '__manual__')
assert(actions.last.name == 'PromptInputLine')
actions.last.value.action(gui, source, '--bad-option')
assert(#spawned == 0 and #notices > 0)

device.ssh_picker(gui, source)
actions.last.value.action(gui, source, 'board-a')
assert(active == 'SSH/wsl/board-a')
local owner = windows[active]
local shell = owner.panes[1]
local shell_args = shell.spec.args
assert(shell_args[1] == 'wsl.exe' and shell_args[#shell_args - 1] == 'ssh' and shell_args[#shell_args] == 'board-a')
assert(shell.spec.domain.DomainName == 'local')
assert(device.label_for(shell:pane_id()):find('测试板', 1, true))
local count = #spawned
device.ssh_picker(gui, source)
actions.last.value.action(gui, source, 'board-a')
assert(#spawned == count, 'Selecting an existing device workspace must not duplicate the connection')

assert(device.new_tab(gui, shell))
local second = owner.panes[#owner.panes]
assert(second.spec.args[#second.spec.args] == 'board-a')
assert(device.split(gui, second, 'Down'))
assert(owner.panes[#owner.panes].spec.direction == 'Bottom')
device = load_devices()
assert(device.new_tab(gui, shell), 'Device context must survive config reload')

count = #spawned
device.layout(gui, shell)
assert(#spawned == count + 3, 'Layout needs a device shell, log pane and local terminal')
local log = owner.panes[#owner.panes - 1]
local host = owner.panes[#owner.panes]
assert(log.spec.args[#log.spec.args] == "tail -F '/tmp/device log'", 'Remote command must remain one SSH argument')
assert(log.spec.direction == 'Right')
assert(host.spec.args[3] == '/work/project' and host.spec.top_level)
assert(device.label_for(log:pane_id()):find('日志', 1, true))
assert(device.label_for(host:pane_id()) == '本地 / 测试板')
assert(not device.new_tab(gui, host), 'Local build pane must stay local')
assert(not device.split(gui, host, 'Right'))
assert(device.new_tab(gui, log), 'A split/new tab from logs should open the same device shell')
assert(owner.panes[#owner.panes].spec.args[#owner.panes[#owner.panes].spec.args] == 'board-a')

device.adb_picker(gui, source)
picker = actions.last.value
assert(picker.title:find('WINDOWS', 1, true) and #picker.choices == 3)
assert(commands[#commands][1] == 'C:/test/adb.exe')
count = #spawned
picker.action(gui, source, 'SERIAL2')
picker.action(gui, source, 'SERIAL3')
assert(#spawned == count, 'Unauthorized/offline devices must not open shells')
picker.action(gui, source, 'SERIAL1')
assert(active == 'ADB/windows/SERIAL1')
owner = windows[active]
shell = owner.panes[1]
assert(shell.spec.args[2] == '-s' and shell.spec.args[3] == 'SERIAL1' and shell.spec.args[4] == 'shell')
device.layout(gui, shell)
assert(owner.panes[#owner.panes - 1].spec.args[5] == 'logcat')

-- No log command: user cancels, or deliberately creates only shell + local panes.
settings.adb_profiles.SERIAL1.log_command = nil
count = #spawned
device.layout(gui, shell)
assert(actions.last.name == 'PromptInputLine', 'Changes to per-device log settings must apply to existing workspaces')
actions.last.value.action(gui, shell, nil)
assert(#spawned == count)
device.adb_picker(gui, source)
actions.last.value.action(gui, source, 'SERIAL1')
-- A fresh device has no cached log command.
adb_output = 'List of devices attached\nSERIAL4 device\n'
device.adb_picker(gui, source)
actions.last.value.action(gui, source, 'SERIAL4')
owner = windows[active]
shell = owner.panes[1]
count = #spawned
device.layout(gui, shell)
assert(actions.last.name == 'PromptInputLine')
actions.last.value.action(gui, shell, nil)
assert(#spawned == count)
actions.last.value.action(gui, shell, '')
assert(#spawned == count + 2)

fail_query = true
count = #spawned
device.adb_picker(gui, source)
assert(#spawned == count and notices[#notices]:find('test client unavailable', 1, true))
fail_query = false
settings.adb_backend = 'wsl'
settings.adb_program = 'adb'
device.adb_choices()
assert(commands[#commands][1] == 'wsl.exe' and commands[#commands][5] == 'adb')
settings.ssh_hosts = { 'explicit', 'explicit', 'bad;command' }
count = #commands
assert(#device.ssh_choices() == 2)
assert(#commands == count, 'Explicit SSH hosts must not read config or start clients')

print('PASS: discovery, cancellation, client selection, explicit serial, workspace reuse, same-device panes, reloads, logs and local layout')

-- Loaded with explicit dependencies; no discovery or connection runs at startup.
local wezterm, settings, windows, local_shell = ...
local act = wezterm.action
local M = {}
local local_domain = { DomainName = 'local' }

local function append(target, values)
  for _, value in ipairs(values) do target[#target + 1] = value end
  return target
end

local function wsl_prefix()
  local args = { 'wsl.exe' }
  if settings.wsl_distribution then
    append(args, { '--distribution', settings.wsl_distribution })
  end
  return append(args, { '--exec' })
end

local function backend(kind)
  if kind == 'ssh' then return settings.ssh_backend or (windows and 'wsl' or 'local') end
  return settings.adb_backend or (windows and 'windows' or 'local')
end

local function adb_program()
  if settings.adb_program then return settings.adb_program end
  if backend('adb') ~= 'windows' then return 'adb' end
  local appdata = os.getenv('LOCALAPPDATA') or (wezterm.home_dir .. '/AppData/Local')
  for _, path in ipairs {
    appdata .. '/Android/platform-tools/adb.exe',
    appdata .. '/Android/Sdk/platform-tools/adb.exe',
  } do
    local file = io.open(path, 'rb')
    if file then file:close(); return path end
  end
  return 'adb.exe'
end

local function prefix(kind)
  local selected = backend(kind)
  assert(selected == 'local' or selected == 'wsl' or (kind == 'adb' and selected == 'windows'),
    'Unsupported ' .. kind .. ' backend: ' .. tostring(selected))
  local program = kind == 'ssh' and (settings.ssh_program or 'ssh') or adb_program()
  local args = selected == 'wsl' and wsl_prefix() or {}
  args[#args + 1] = program
  return args, selected
end

local function run(args)
  local ok, success, stdout, stderr = pcall(wezterm.run_child_process, args)
  if not ok then return nil, tostring(success) end
  if not success then return nil, (stderr ~= '' and stderr or stdout) end
  return stdout
end

local function notify(window, message)
  window:toast_notification('WezTerm', message, nil, 6000)
end

local function valid_host(host)
  return type(host) == 'string' and host ~= '' and host:sub(1, 1) ~= '-'
    and not host:find('[^%w._@:%[%]+%-]')
end

local function profile(kind, target)
  local args, selected = prefix(kind)
  return {
    kind = kind, target = target, backend = selected, prefix = args,
    workspace = kind:upper() .. '/' .. selected .. '/' .. target,
  }
end

local function options(device)
  return (settings[device.kind .. '_profiles'] or {})[device.target] or {}
end

local function command(device, log_command)
  local args = append({}, device.prefix)
  if device.kind == 'ssh' then
    args[#args + 1] = device.target
    if log_command and log_command ~= '' then args[#args + 1] = log_command end
  else
    append(args, { '-s', device.target, 'shell' })
    if log_command and log_command ~= '' then args[#args + 1] = log_command end
  end
  return { args = args, domain = local_domain }
end

local function remember(pane, device, role)
  wezterm.GLOBAL['device-pane:' .. pane:pane_id()] = { device = device, role = role }
end

local function context(id)
  if id == nil then return nil end
  return wezterm.GLOBAL['device-pane:' .. id]
end

function M.label_for(id)
  local item = context(id)
  if not item then return nil end
  local name = options(item.device).label or item.device.target
  local label = item.device.kind:upper() .. ' / ' .. name
  if item.role == 'logs' then return label .. ' / 日志' end
  if item.role == 'local' then return '本地 / ' .. name end
  return label
end

function M.open(device)
  local exists = false
  for _, name in ipairs(wezterm.mux.get_workspace_names()) do
    if name == device.workspace then exists = true end
  end
  if not exists then
    local spawn = command(device)
    spawn.workspace = device.workspace
    local _, pane = wezterm.mux.spawn_window(spawn)
    remember(pane, device, 'shell')
    wezterm.GLOBAL['device-workspace:' .. device.workspace] = device
  end
  wezterm.mux.set_active_workspace(device.workspace)
end

function M.new_tab(window, pane)
  local item = context(pane:pane_id())
  if not item or item.role == 'local' then return false end
  local _, spawned = window:mux_window():spawn_tab(command(item.device))
  remember(spawned, item.device, 'shell')
  return true
end

function M.split(_, pane, direction)
  local item = context(pane:pane_id())
  if not item or item.role == 'local' then return false end
  local spawn = command(item.device)
  spawn.direction = direction == 'Down' and 'Bottom' or direction
  local spawned = pane:split(spawn)
  remember(spawned, item.device, 'shell')
  return true
end

function M.ssh_choices()
  local hosts = settings.ssh_hosts
  if not hosts then
    local text, err
    if backend('ssh') == 'wsl' then
      local args = append(wsl_prefix(), { 'sh', '-c', 'test ! -f "$HOME/.ssh/config" || cat "$HOME/.ssh/config"' })
      text, err = run(args)
    else
      local file = io.open(wezterm.home_dir .. '/.ssh/config', 'r')
      text = file and file:read('*a') or ''
      if file then file:close() end
    end
    if not text then return nil, err end
    hosts = {}
    for line in text:gmatch('[^\r\n]+') do
      local keyword, values = line:match('^%s*(%S+)%s+(.+)$')
      if keyword and keyword:lower() == 'host' then
        for host in values:gmatch('%S+') do
          if host:sub(1, 1) == '#' then break end
          if valid_host(host) then hosts[#hosts + 1] = host end
        end
      end
    end
  end
  local choices, seen = {}, {}
  for _, host in ipairs(hosts) do
    if valid_host(host) and not seen[host] then
      seen[host] = true
      local item = (settings.ssh_profiles or {})[host] or {}
      choices[#choices + 1] = { id = host, label = item.label and (item.label .. '  [' .. host .. ']') or host }
    end
  end
  table.sort(choices, function(a, b) return a.label < b.label end)
  choices[#choices + 1] = { id = '__manual__', label = '输入其他 SSH 别名或 user@host…' }
  return choices
end

function M.ssh_picker(window, pane)
  local choices, err = M.ssh_choices()
  if not choices then notify(window, '读取 SSH 别名失败：' .. tostring(err)); return end
  window:perform_action(act.InputSelector {
    title = 'SSH 主机 · ' .. backend('ssh'):upper(), fuzzy = true, choices = choices,
    action = wezterm.action_callback(function(inner, source, id)
      if not id then return end
      if id == '__manual__' then
        inner:perform_action(act.PromptInputLine {
          description = 'SSH 别名或 user@host（端口等选项请写在 SSH config 中）',
          action = wezterm.action_callback(function(prompt_window, _, host)
            if host == nil then return end
            if not valid_host(host) then notify(prompt_window, '请输入有效的 SSH 别名或 user@host'); return end
            M.open(profile('ssh', host))
          end),
        }, source)
      else M.open(profile('ssh', id)) end
    end),
  }, pane)
end

function M.adb_choices()
  local args = prefix('adb')
  local text, err = run(append(args, { 'devices', '-l' }))
  if not text then return nil, err end
  local choices, devices = {}, {}
  for line in text:gmatch('[^\r\n]+') do
    local serial, state, details = line:match('^(%S+)%s+(%S+)%s*(.*)$')
    if serial and serial ~= 'List' and serial:sub(1, 1) ~= '*' and state ~= 'of' then
      local item = (settings.adb_profiles or {})[serial] or {}
      local model = details:match('model:(%S+)')
      local label = item.label or model or serial
      choices[#choices + 1] = { id = serial, label = label .. '  [' .. state .. ']  ' .. serial }
      devices[serial] = state
    end
  end
  return choices, nil, devices
end

function M.adb_picker(window, pane)
  local choices, err, devices = M.adb_choices()
  if not choices then notify(window, 'ADB 查询失败（' .. backend('adb') .. '）：' .. tostring(err)); return end
  if #choices == 0 then notify(window, '未发现 ADB 设备；请检查 USB 或先完成设备连接'); return end
  window:perform_action(act.InputSelector {
    title = 'ADB 设备 · ' .. backend('adb'):upper(), fuzzy = true, choices = choices,
    action = wezterm.action_callback(function(inner, _, id)
      if not id then return end
      if devices[id] ~= 'device' then
        notify(inner, '设备状态为 ' .. tostring(devices[id]) .. '，请先处理连接或授权'); return
      end
      M.open(profile('adb', id))
    end),
  }, pane)
end

local function layout(window, device, log_command)
  local tab, shell = window:mux_window():spawn_tab(command(device))
  remember(shell, device, 'shell')
  if log_command and log_command ~= '' then
    local log = command(device, log_command)
    log.direction, log.size = 'Right', 0.5
    remember(shell:split(log), device, 'logs')
  end
  local project_dir = options(device).project_dir
  local host = windows and local_shell(project_dir) or { domain = local_domain, cwd = project_dir }
  host.label = nil -- Pane:split accepts command fields, not launch-menu labels.
  host.direction, host.size, host.top_level = 'Bottom', 0.3, true
  remember(shell:split(host), device, 'local')
  tab:activate()
end

function M.layout(window, pane)
  local item = context(pane:pane_id())
  local device = item and item.device or wezterm.GLOBAL['device-workspace:' .. window:active_workspace()]
  if not device then notify(window, '请先用 F6 或 F7 选择设备'); return end
  local log_command = options(device).log_command
  if log_command then layout(window, device, log_command); return end
  window:perform_action(act.PromptInputLine {
    description = '设备日志命令（将在此设备运行；留空只开设备 Shell 和本地终端）',
    action = wezterm.action_callback(function(inner, _, line)
      if line ~= nil then layout(inner, device, line) end
    end),
  }, pane)
end

M.keys = {
  { key = 'F6', mods = 'NONE', action = wezterm.action_callback(M.ssh_picker) },
  { key = 'F7', mods = 'NONE', action = wezterm.action_callback(M.adb_picker) },
  { key = 'F8', mods = 'NONE', action = act.ShowLauncherArgs { flags = 'FUZZY|WORKSPACES' } },
  { key = 'F9', mods = 'NONE', action = wezterm.action_callback(M.layout) },
}

return M

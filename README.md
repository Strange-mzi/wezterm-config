# WezTerm Config

给 Windows、WSL 和 AI CLI 使用的 WezTerm 配置。采用 Catppuccin Mocha 配色、清晰的中英文字体和接近 Windows Terminal 的快捷键，同时提供项目标签、分屏与简单状态栏。

配置由主文件和 `devices.lua` 设备模块组成，使用 WezTerm 内置功能，不需要额外的 Lua 插件、Nerd Font、Fish 或提示符框架。Windows 默认字体对齐 Windows Terminal 的 Cascadia Mono；Linux、macOS 使用 JetBrains Mono，并保留原来的默认登录 Shell。

## 外观与行为

- 不透明的深色背景；默认 11 号常规字重（Regular）、1.0 行距。
- Windows 使用 Cascadia Mono，中文使用微软雅黑 Regular 回退；字体缺失时使用 JetBrains Mono。
- 顶部标签显示编号、环境和项目目录，例如 `1  WSL / my-project`。
- 活动标签使用蓝色背景；非活动标签有新输出时显示 `*`。它只表示新输出，不代表 Agent 正在等待输入。
- 右侧状态栏显示当前环境、项目名和时间。
- 保留 20,000 行普通终端滚动缓存。AI CLI 内部的对话历史仍由各 CLI 自己管理。
- Windows 上使用 `Ctrl+4` 直接打开系统默认的 WSL 发行版，无需先进入 CMD。
- 终端正文右键：有选区时复制并取消选区，没有选区时粘贴；在 AI CLI 鼠标接管模式下也生效。
- 在 WSL 中新建标签、分屏时继续使用 WSL。已获得 Linux 工作目录时沿用该目录，否则进入 Linux 用户主目录。
- SSH 主机选择、ADB 设备选择，以及按设备组织的工作区与调试布局。

## 安装

先安装 [WezTerm](https://wezterm.org/install/)。最低要求为 `20240203-110809-5046fc22`，建议使用当前稳定版。

### Windows

在 PowerShell 中执行：

```powershell
git clone https://github.com/Strange-mzi/wezterm-config.git "$env:USERPROFILE\wezterm-config"
Set-Location "$env:USERPROFILE\wezterm-config"
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
```

如果已下载仓库 ZIP，解压后在仓库目录执行最后一条命令即可。安装脚本不会安装或升级 PowerShell、WSL。

安装位置：

```text
%USERPROFILE%\.config\wezterm\wezterm.lua
%USERPROFILE%\.config\wezterm\devices.lua
%USERPROFILE%\.config\wezterm\wezterm.local.lua
%USERPROFILE%\.wezterm.lua  (加载入口，指向上面的通用配置)
```

已有的通用配置和用户目录旧入口都会先备份为 `文件名.bak.时间戳`；设备本地设置 `wezterm.local.lua` 在更新时保留。默认启动 Windows 自带的 PowerShell；PowerShell 7 可在设备本地设置中选择。

如果本机已安装 Windows Terminal，安装器会将其现有的 Cascadia Mono 正体、斜体文件复制到配置目录的 `fonts` 子目录，供 WezTerm 直接使用。字体只保存在本机，不提交到仓库。没有 Windows Terminal 时仍可使用 JetBrains Mono 回退。

稳定版 `20240203` 实际优先读取 `%USERPROFILE%\.wezterm.lua`，与新版文档的目录顺序不同。安装器会备份并将这个旧入口改为加载 `.config\wezterm\wezterm.lua`，因此两种目录顺序都会加载同一份配置。入口也会监视通用配置的更新，并把正确的本地设置目录传递给它。

如果设置了 `WEZTERM_CONFIG_FILE`，或便携版程序目录中另有 `wezterm.lua`，它们仍可能覆盖用户目录入口。可在 WezTerm 按 `Ctrl+Shift+L` 打开调试面板，输入 `wezterm.config_file` 查看实际入口；不要仅凭磁盘上文件存在来判断已生效。

### Linux / macOS

```sh
git clone https://github.com/Strange-mzi/wezterm-config.git ~/wezterm-config
cd ~/wezterm-config
sh install.sh
```

安装到 `${XDG_CONFIG_HOME:-$HOME/.config}/wezterm/`，同时备份并维护 `~/.wezterm.lua` 加载入口，保留原有默认 Shell。安装的是运行 WezTerm 的操作系统配置；Windows 版 WezTerm 应运行 Windows 安装脚本，不必在 WSL 内重复安装。

保存后通常会自动加载，也可按 `Ctrl+Shift+R` 重新加载。首次安装后可以另开一个窗口验证，已有任务窗口先保留。

## 快捷键

| 快捷键 | 功能 |
| --- | --- |
| `F6` | SSH 主机选择器 |
| `F7` | ADB 设备选择器 |
| `F8` | 搜索并切换工作区 |
| `F9` | 在当前设备工作区新建调试布局标签 |
| `Ctrl+1` | Windows：新建 PowerShell 标签 |
| `Ctrl+4` | Windows：直接新建 WSL 标签 |
| `Ctrl+Shift+T` | 在当前环境中新建标签 |
| `Ctrl+Shift+N` | 新建窗口（内置） |
| `Ctrl+Shift+D` | 向右分屏 |
| `Ctrl+Shift+E` | 向下分屏 |
| `Ctrl+Shift+方向键` | 切换分屏（内置） |
| `Ctrl+Shift+Z` | 放大 / 恢复当前分屏（内置） |
| `Ctrl+Shift+W` | 关闭当前分屏；保留 WezTerm 的关闭确认机制 |
| `Ctrl+Alt+R` | 重命名当前标签；提交空名称恢复自动命名 |
| `Ctrl+Tab` / `Ctrl+Shift+Tab` | 下一个 / 上一个标签（内置） |
| `Ctrl+Shift+1`～`8` | 切换到已有的第 1～8 个标签（内置） |
| `Ctrl+Shift+9` | 切换到最后一个标签（内置） |
| `Ctrl+Shift+C` / `Ctrl+Shift+V` | 复制 / 粘贴（内置） |
| `Ctrl+Shift+F` | 搜索终端文字（内置） |
| `Ctrl+Shift+P` | 命令面板（内置） |
| `Ctrl+Shift+R` | 重新加载配置（内置） |
| `Ctrl+Shift+L` | 调试面板，可查询实际配置入口（内置） |
| `Shift+PageUp` / `Shift+PageDown` | 向上 / 向下翻页（内置） |
| `Ctrl+Shift+PageUp` / `Ctrl+Shift+PageDown` | 向左 / 向右移动当前标签（内置） |
| `Alt+Enter` | 全屏 / 退出全屏（内置） |
| `Ctrl+=` / `Ctrl+-` / `Ctrl+0` | 放大 / 缩小 / 重置字号（内置） |

右键顶部 `+` 也可打开启动菜单。这份配置仅覆盖表中需要自定义的键位，其余默认快捷键继续可用。`Ctrl+1`、`Ctrl+4` 是创建环境；`Ctrl+Shift+数字` 是切换已有标签。

原生 `Ctrl+Shift+W` 关闭整个标签页，本配置将其改为关闭当前分屏；标签里只有一个分屏时，两者结果相同。停止正在运行的命令用 `Ctrl+C`，不需要关闭终端。

查看当前版本完整的原生快捷键，可运行 `wezterm --skip-config show-keys`；查看已加载配置后的实际快捷键，用 `wezterm show-keys`。这两条都包含完整键位表，具体以安装的版本为准。

如果 AI CLI 或 Vim 接管了鼠标，按住 `Shift` 再拖动左键来选择终端文字，然后右键复制。正文右键用于剪贴板操作，不会把右键点击传给应用；顶部 `+` 的右键菜单不受影响。

## SSH、ADB 与设备工作区

### SSH

按 `F6`，选择主机即可进入该设备的工作区。再次选择同一主机时切回已有工作区；需要额外会话时使用 `Ctrl+Shift+T`。

Windows 默认通过所选 WSL 发行版中的 OpenSSH 连接，沿用 WSL 的 `~/.ssh/config`、密钥和连接选项。Linux、macOS 默认使用本机 OpenSSH。设备端沿用已有 SSH 服务，无需安装 WezTerm。

自动发现读取主配置文件中的普通 `Host` 别名，跳过通配符与排除规则。通过 `Include` 引入的别名或其他目标可在选择器中手工输入，或在本地设置的 `ssh_hosts` 中列出。实际连接仍由 OpenSSH 完整解析配置。菜单直接执行 SSH，不运行交互式 Shell 的启动文件；仅在启动脚本中设置的 agent、代理环境应按需配置到 SSH 的 `IdentityAgent`、`ProxyCommand` 等选项。

### ADB

按 `F7`，选择器显示当前客户端以及 `adb devices -l` 的结果。只有状态为 `device` 的设备会打开 Shell；`offline`、`unauthorized` 等状态会提示先处理连接。所有设备命令都使用明确的 `-s 序列号`，不会自动改选另一台设备。

Windows 默认使用 Windows ADB，依次查找本机 `LOCALAPPDATA/Android/platform-tools/adb.exe`、`LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe`，最后使用 PATH 中的 `adb.exe`。Linux、macOS 使用本机 `adb`。如果平时使用 WSL ADB，请明确设置 `adb_backend = 'wsl'`；不会在不同客户端之间自动切换。

ADB 设备查询只在打开选择器时执行；终端启动、配置重载和标签绘制不会探测或连接设备。打开选择器可能按 ADB 自身行为启动对应客户端的本机 server。

### 分屏、日志与本地操作

通过 `F6` / `F7` 创建的设备终端会记住所选目标和客户端。`Ctrl+Shift+T`、`Ctrl+Shift+D/E` 会再打开同一设备的 Shell；从日志分屏操作时也会打开该设备的 Shell。本地构建分屏继续保持本地环境。手工在普通 Shell 中输入的 `ssh` / `adb shell` 不会自动获得这层设备关联。

在设备工作区按 `F9` 新建一个调试标签：左侧为设备 Shell，右侧为设备日志，下方为本地终端。日志命令来自本地设备设置；未设置时先提示输入，取消则不创建，留空只创建设备 Shell 和本地终端。没有统一假定所有 ADB 设备都支持 Android `logcat`。每次按 `F9` 都新建一个布局标签，不会改动已有终端。

在 `wezterm.local.lua` 中添加自己的设备设置，例如：

```lua
return {
  ssh_backend = 'wsl',
  adb_backend = 'windows',
  -- adb_program = 'C:/Android/platform-tools/adb.exe',
  -- ssh_hosts = { 'my-board', 'my-server' },
  ssh_profiles = {
    ['my-board'] = {
      label = 'Lab board',
      log_command = 'journalctl -f',
      project_dir = '/home/me/project',
    },
  },
  adb_profiles = {
    ['DEVICE_SERIAL'] = { label = 'Android device', log_command = 'logcat' },
  },
}
```

`log_command` 会在所选设备上执行，应填写该设备实际支持的日志命令；`project_dir` 是本地 WSL / 本机项目目录，不是远端路径。设备别名、地址、序列号和自定义命令均留在本机设置中，不提交到公开仓库。非 Windows 环境的 `ssh_backend`、`adb_backend` 默认均为 `local`。

设备关联保存在 WezTerm 进程内，配置重载后保留；退出程序后不恢复运行中的任务。工作区切换不会关闭其中的 Shell，网络断开与关闭窗口后的任务保活仍需服务端工具。

## 每台设备的设置

编辑安装目录中的 `wezterm.local.lua`，例如：

```lua
return {
  font_size = 11,
  font_weight = 'Regular',
  line_height = 1.0,
  default_shell = 'wsl',       -- Windows：启动时直接进入 WSL
  powershell = 'pwsh.exe',      -- Windows：使用已安装的 PowerShell 7
  wsl_distribution = 'Ubuntu', -- 可省略，省略时使用系统默认发行版
}
```

只有确认设备上安装了对应程序或发行版后才添加该设置；发行版名称可用 `wsl -l -v` 查看。默认模板不指定用户名、路径或发行版。

本地设置不需要提交到 GitHub。仓库中的 `wezterm.local.example.lua` 仅用于首次安装；更新脚本不会覆盖已存在的本地设置。

字号、字重、行距可以分别设置。如果自定义 `fonts` 列表，也可为每项分别指定 `family` 和 `weight`，参见本地设置模板。字体和字号相同时，Windows Terminal 与 WezTerm 的不同渲染引擎仍可能产生细微显示差异。

## 更新与恢复

其他设备不需要重新复制配置代码。进入克隆目录后更新：

```powershell
git pull --ff-only
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
```

Linux、macOS 运行 `git pull --ff-only` 后执行 `sh install.sh`。安装脚本检测到通用配置内容发生变化时才备份并替换文件。

需要恢复时，将安装目录中所需的 `wezterm.lua.bak.*` 复制回 `wezterm.lua`，然后重新加载 WezTerm。

## 项目名、中文与运行状态

项目目录来自 Shell 的工作目录信息。原生 WSL 域、SSH 和直接启动的 WSL 在元数据能力上有区别：如果 Shell 尚未向 WezTerm 报告 Linux 工作目录，标签只显示 `WSL`，新标签或分屏回到用户主目录。配置不会把 Windows 主机目录冒充为 Linux 项目目录。

如需准确跟随 WSL 目录变化，可在 WSL 使用的 Bash 中按官方 [Shell integration](https://wezterm.org/shell-integration.html) 配置 OSC 7；不需要更换 Shell。该配置未自动修改 `.bashrc`、PowerShell profile 或 WSL 设置。

Windows 版 WezTerm 的输入法支持默认启用。字体回退改善中文显示，不能保证修复系统输入法偶发失效。可在设备设置里自选系统已有的中文字体；Linux 需具备可用的中文字体。

当前仓库的自动检查覆盖配置回调逻辑与安装器行为，不代表已经完成 Windows 实机中文输入、字体、DPI 或长时间 AI CLI 验收。

## 验证

在仓库目录运行：

```sh
lua tests/check.lua
lua tests/devices.lua
sh tests/install.sh
```

Windows PowerShell 安装器测试：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\install.ps1
```

Lua 检查使用 WezTerm API mock，覆盖 WSL / 设备新标签与分屏、工作目录边界、标签状态、默认 Shell、配置重载和本地设置目录。设备测试使用模拟输出，覆盖选择取消、设备状态、明确序列号、客户端、工作区复用和日志布局，不建立真实设备连接。安装器测试使用临时目录，覆盖旧入口迁移、备份、重复安装、特殊字符路径和本地设置保留。GitHub Actions 对 Lua 和 Windows PowerShell 安装器分别检查。

## 参考与许可

- [Catppuccin for WezTerm](https://github.com/catppuccin/wezterm)：使用 WezTerm 内置 Mocha 配色。
- [KevinSilvester/wezterm-config](https://github.com/KevinSilvester/wezterm-config)：借鉴标签栏和状态区的信息组织方式。
- [deja666/wezterm-dotfiles](https://github.com/deja666/wezterm-dotfiles)：参考简洁布局与接近 Windows Terminal 的操作方式。
- [WezTerm documentation](https://wezterm.org/config/files.html)：配置和事件 API。

本仓库实现与安装脚本使用 [MIT License](LICENSE)。

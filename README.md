# LG Input Switch

两台电脑各用自己的键盘，经视频线控制同一台 LG 显示器。单独切换画面无需局域网、SSH 或另一台电脑上的服务。两台电脑都开启 LANHub 键鼠共享后，还可以让键鼠跟随画面切换。

| 目标电脑 | Mac 键盘 | Windows 键盘 |
| --- | --- | --- |
| Mac | Control + Option + 1 | Ctrl + Alt + 1 |
| Windows | Control + Option + 2 | Ctrl + Alt + 2 |

按键使用主键盘数字行。两个快捷键分别指定输入源。LG 私有 DDC/CI 指令使用源地址 0x50 和 VCP 0xF4，标准输入源回读在实测时始终为 15，不能据此判断切换成功。请先开启显示器的 DDC/CI，并保留实体按键作为恢复手段。

## 识别显示器和接口

快捷键对应电脑。安装时按 LG 的 EDID 字母数字序列号绑定，两端以相同的序列号识别这块屏。换线后产品编号、macOS UUID 或 Windows 显示编号可能变化。启动、显示拓扑变化和每次快捷键触发时都会重新探测。macOS 用 m1ddc 的 `serial=` 选择器，Windows 通过 winddc 的 `Device`、显示器设备接口和 WMI 匹配当前 DDC 编号。缺少序列号、同一序列号重复或无法唯一匹配时停止切换。

| 接口 | LG input-alt | 识别依据 |
| --- | --- | --- |
| DP 1 | 208 | 适用于只有一个 DP 输入的 LG。Mac 使用 EDID 标记，Windows 使用 WMI 的外接 DP 类型 |
| HDMI 1 | 144 | 有效 EDID 扩展中的直连 HDMI 物理地址 1.0.0.0，或用户校准 |
| HDMI 2 | 145 | 同上，物理地址 2.0.0.0，或用户校准 |

有的显卡只返回 128 字节基础 EDID。此时可能只能判断为 HDMI。请根据**显示器背面**的插口标签，在这台电脑的 LANHub「我的设备 → 显示器」中选择 HDMI 1 或 HDMI 2。把线从 HDMI 1 换到 2 后需要重新校准。换成 DP 时会忽略旧 HDMI 校准。遇到转换器、扩展坞、分配器或多个 DP 接口时，请先确认设备能提供正确的直连信息。

不使用 LANHub 时，按下文安装命令明确指定两台电脑的离线端口。安装器把序列号和离线端口保存在各自的 `monitor.local`，重复安装会保留相同序列号的设置。原来使用 `display.local` 的安装首次升级会保留 DP 1 / HDMI 1 作为离线映射。如接线不同，请在安装时显式指定，或用 `auto` 清除对应的离线映射。旧版 Mac 后台程序应重跑安装器以启用自动探测。

## 可选的 LANHub 联动

两套键鼠保持原来的连接方式。请使用支持键鼠共享与 LG 联动的 LANHub，在两端分别配对并在「我的设备」中启用键鼠共享。联动需要在各自的 LANHub 数据目录创建 UTF-8 纯文本文件 `input-follow-lg`，填入本机的标识。设置后重启两端 LANHub。

| 本机 | 默认数据目录 | 文件内容 |
| --- | --- | --- |
| Mac | `~/Library/Application Support/LANHub` | `mac` |
| Windows 便携版 | `%LOCALAPPDATA%\Programs\LANHub` | `windows` |
| Windows 安装版 | `%LOCALAPPDATA%\LANHub` | `windows` |

自定义目录时，LANHub 和快捷键脚本应使用相同的 `LANHUB_HOME` 绝对路径。请让 LANHub 管理授权文件 `input-share.json`。只有本机标识匹配、授权文件存在、两端接口确认且互不冲突、DDC 命令成功时，脚本才会向本机数据目录原子写入 `input-target`。文件只包含目标名称 `mac` 或 `windows`。

三个文件记录联动状态，均为单行文本。Mac 数据目录需归当前用户所有且权限为 `0700`。下表示例中的 `PANEL123` 请理解为同一台 LG 的序列号，脚本会去掉空白并转成大写。

| 文件 | 示例 | 写入方 |
| --- | --- | --- |
| `input-lg-local` | `PANEL123 dp1 edid`、`PANEL123 hdmi unknown` 或 `PANEL123 unknown unknown` | 快捷键程序写入本机原始探测结果，失去匹配时清除 |
| `input-lg-override` | `PANEL123 hdmi1` | LANHub 设置，仅在本机识别为同序列号且 HDMI 编号未知时生效 |
| `input-lg-peer` | `PANEL123 hdmi1 manual` | LANHub 配对通道写入。确定的接口来自探测 `edid` 或校准 `manual` |

已确认的接口优先。断网时可以继续按上次记录或安装时设置的离线映射切画面。若端口仍不明、两端接口冲突，或对端记录指向另一块屏，程序不会通知 LANHub 转移键鼠。离线映射本身只用于画面切换，不能代替 LANHub 的校准。

连接就绪后，控制另一台电脑时仍使用上表的快捷键。Mac 键盘按 `Control + Option + Esc`，Windows 键盘按 `Ctrl + Alt + Esc` 可紧急收回本机控制。用显示器摇杆切换不会通知 LANHub。键鼠与画面不一致时，请再次按目标电脑的快捷键。LANHub 停止或断线时，仍可各用各的键鼠独立切换画面。

## macOS · Apple Silicon

安装 Xcode Command Line Tools 后，在仓库根目录运行。首行准备 [m1ddc](https://github.com/waydabber/m1ddc) 并列出设备。第二行按当前示例指定离线端口。多台 LG 时用列表中的 UUID 替换 `--auto`。

```zsh
./macos/install.zsh
./macos/install.zsh --auto --mac-port dp1 --windows-port hdmi1
./macos/switch detect
```

最后一行只读探测并输出与 `input-lg-local` 相同的格式，不会切画面或写文件。安装器默认使用 `~/workspace/LG-Switch`，保存机器配置和编译产物，链接源码，注册 `local.lg-switch` 登录启动项。仓库应保留在原位置。已有 m1ddc 时须支持 `display list all detailed`、`serial=` 和 `input-alt`。更新后重跑安装脚本。原有两个 `.command` 文件仍按电脑名称切换。

停用时运行 `launchctl bootout "gui/$UID/local.lg-switch"`，移走 ~/Library/LaunchAgents/local.lg-switch.plist 并保留所需备份。

## Windows 11 · NVIDIA

在 Windows **本机桌面**用 Windows PowerShell 从仓库根目录运行。SSH 会话通常看不到 winddc 显示器。多台 LG 时用 `-Display N` 替换 `-Auto`，仅首次绑定需要编号。

```powershell
.\windows\install.ps1
.\windows\install.ps1 -Auto -MacPort dp1 -WindowsPort hdmi1 -Startup
& .\tools\ahk\AutoHotkey64.exe /ErrorStdOut .\windows\lg-detect.ahk | Out-String
```

最后一行是独立只读探测，不会停止现有快捷键进程或写入显示器。

安装器从上游下载并校验 [winddc](https://github.com/choplin/winddc) v2026.06.10 和 [AutoHotkey](https://github.com/AutoHotkey/AutoHotkey) v2.0.36，保存在 tools 下。需要 NVIDIA 显卡直连和可用的 NVAPI。未测试 Intel、AMD、扩展坞或其他 LG 型号。省略 -Startup 可仅启动程序。Windows 快捷键在后台运行，默认隐藏托盘图标。切换失败时可查看 `windows/errors.local`。要停止监听，在仓库根目录的 PowerShell 执行 `& .\tools\ahk\AutoHotkey64.exe .\windows\lg-switch.ahk stop`。要取消自启动，从 `shell:startup` 移除 `LG Input Switch.lnk`。

## 验证记录

2026-12-29，LG ULTRAGEAR+，Mac mini M4 经 DP，Windows 11 RTX 3050 Laptop 经 HDMI 1。两台主机分别独立发送 144 和 208，用户观察到 Windows 桌面和 Mac 回切。最终 Windows 独立测试没有 Mac 定时回切。命令行和映射测试通过，Windows 实体键盘快捷键已由用户确认。

2026-12-30，Mac 和 Windows 实机只读探测得到相同序列号，Mac 为 DP 1，Windows 返回 HDMI 且插口编号未知。两端模拟测试覆盖编号变化、接口互换、手动校准、同序列号冲突以及 DDC 写入失败。HDMI 2 解析使用合成 EDID，未进行实体换线测试。

- macOS 在仓库根目录运行 `./tests/mac.zsh`，使用模拟命令核对参数并编译快捷键程序。
- Windows 安装后运行 `.\tests\windows.ps1`，在临时目录内使用模拟程序验证两条命令。

两项测试均使用隔离的 LANHub 目录，验证联动通知和失败处理，不会切换实体显示器。

## 开源许可

本仓库中的快捷键程序和安装脚本按 [MIT License](LICENSE) 发布。DDC 实现和 AutoHotkey 由各自上游提供，遵循各自许可。机器配置与二进制不入库。

# LG Input Switch

两台电脑各用自己的键盘，经视频线控制同一台 LG 显示器。无需局域网、SSH 或另一台电脑上的服务。只切换画面，键盘和鼠标仍连接原电脑。

| 目标 | Mac 键盘 | Windows 键盘 | LG input-alt |
| --- | --- | --- | --- |
| DP 1 · Mac | Control + Option + 1 | Ctrl + Alt + 1 | 208 |
| HDMI 1 · Windows | Control + Option + 2 | Ctrl + Alt + 2 | 144 |

按键使用主键盘数字行。两个快捷键分别指定输入源。LG 私有 DDC/CI 指令使用源地址 0x50 和 VCP 0xF4，标准输入源回读在实测时始终为 15，不能据此判断切换成功。请先开启显示器的 DDC/CI，并保留实体按键作为恢复手段。

## macOS · Apple Silicon

安装 Xcode Command Line Tools 后，在仓库根目录运行以下命令。首次运行会构建 [m1ddc](https://github.com/waydabber/m1ddc) 并列出显示器。第二行替换为实际 UUID。

```zsh
./macos/install.zsh
./macos/install.zsh "LG 的 UUID"
```

安装器默认使用 ~/workspace/LG-Switch，保存 display.local 和编译产物，链接源码，注册 local.lg-switch 登录启动项。仓库应保留在原位置。已有 m1ddc 时会复用，须支持 input-alt。更新后重跑安装脚本。也可双击运行目录内的 .command 文件。

停用时运行 `launchctl bootout "gui/$UID/local.lg-switch"`，移走 ~/Library/LaunchAgents/local.lg-switch.plist 并保留所需备份。

## Windows 11 · NVIDIA

在 Windows 桌面用 Windows PowerShell 从仓库根目录运行。第一行列出显示器，第二行的 1 替换为 LG 所在编号。多显示器环境先确认目标。显示拓扑变化可能导致编号改变。

```powershell
.\windows\install.ps1
.\windows\install.ps1 -Display 1 -Startup
```

安装器从上游下载并校验 [winddc](https://github.com/choplin/winddc) v2026.06.10 和 [AutoHotkey](https://github.com/AutoHotkey/AutoHotkey) v2.0.36，保存在 tools 下。需要 NVIDIA 显卡直连和可用的 NVAPI。未测试 Intel、AMD、扩展坞或其他 LG 型号。省略 -Startup 可仅启动程序。Windows 快捷键在后台运行，默认隐藏托盘图标。切换失败时可查看 `windows/errors.local`。要停止监听，在仓库根目录的 PowerShell 执行 `& .\tools\ahk\AutoHotkey64.exe .\windows\lg-switch.ahk stop`。要取消自启动，从 `shell:startup` 移除 `LG Input Switch.lnk`。

## 验证记录

2026-12-29，LG ULTRAGEAR+，Mac mini M4 经 DP，Windows 11 RTX 3050 Laptop 经 HDMI 1。两台主机分别独立发送 144 和 208，用户观察到 Windows 桌面和 Mac 回切。最终 Windows 独立测试没有 Mac 定时回切。命令行和映射测试通过，Windows 实体键盘快捷键已由用户确认。

- macOS 在仓库根目录运行 `./tests/mac.zsh`，使用模拟命令核对参数并编译快捷键程序。
- Windows 安装后运行 `.\tests\windows.ps1`，在临时目录内使用模拟程序验证两条命令。测试本身不会切换屏幕。

仓库包含快捷键程序和安装脚本。DDC 实现和 AutoHotkey 由各自上游提供，遵循各自许可。机器配置与二进制不入库。

# Lyric Canvas

[English](README.md) · macOS 14 及以上 · Windows x64 预览版 · 中文界面

Lyric Canvas 跟随 Mac 上的 Spotify 或 Apple Music 播放进度，用贴近专辑视觉风格的字样显示歌词。可以在主窗口看整首歌词，也可以让半透明的单行歌词浮在其他窗口上方，或贴在桌面上。

![Lyric Canvas 内置无声演示](docs/images/demo.png)

## 2.0 预览版

[macOS DMG](https://github.com/Emil-Stampfly-He/LyricCanvas/releases/download/v2.0.0-beta.1/LyricCanvas-2.0.0-universal.dmg) · [Windows x64 ZIP](https://github.com/Emil-Stampfly-He/LyricCanvas/releases/download/v2.0.0-beta.1/LyricCanvas-2.0-preview-windows-x64.zip) · [发布说明与校验文件](https://github.com/Emil-Stampfly-He/LyricCanvas/releases/tag/v2.0.0-beta.1)

下方 1.9 的下载链接指向原版 Mac 应用。新来源和 Windows 支持需要 2.0 预览版或从当前源码构建。

| 播放来源 | macOS | Windows x64 |
| --- | --- | --- |
| Spotify、Apple Music | 桌面应用的自动化接口 | Windows 系统媒体会话 |
| YouTube Music、网易云音乐网页版 | Chrome 扩展 | Chrome 扩展 |
| 网易云音乐客户端 | 实验性辅助功能读取，建议打开迷你播放器 | 需客户端提供系统媒体会话及有效时间轴 |

在播放来源中选择「自动识别」。当前来源暂停后，应用会切换到正在播放的来源。多个来源同时播放时保留当前来源，也可以手动指定。手动选「网易云音乐 · 客户端」时，Mac 可在「系统设置 → 隐私与安全性 → 辅助功能」授权。如果读不到曲目和进度，或客户端没有提供专辑名或跳转能力，请改用网页版。请勿把客户端支持视为已在所有版本验证。

### 连接 Chrome

1. 将应用放在固定位置并启动。在 Mac 的播放来源菜单选择「配置 Chrome 扩展」，Windows 点击「连接 Chrome」。这会为当前用户注册本机消息主机并打开 Browser 目录。
2. 在 Chrome 中打开 `chrome://extensions`，开启开发者模式，选择「加载已解压的扩展程序」并指定刚才的 Browser 目录。
3. 刷新音乐标签页并播放。移动应用后请重新配置，升级后请在 Chrome 中重新加载扩展。

扩展仅匹配 `music.youtube.com` 与 `music.163.com`。曲目、进度与图片地址通过本机消息传输，临时快照保存在系统临时目录的 LyricCanvasBrowser 中。封面可从对应图片服务器下载。网页结构、广告及后台标签页节流都可能影响同步和控制。无需输入音乐平台密码。移除扩展即可停止网页连接。

### Windows 快速启动

解压整个便携包，运行根目录的 `Start.cmd`。建议 Windows 10 22H2 或 Windows 11 x64。源码用户请安装含 Tk 和 Python Launcher 的 64 位 Python 3.12，运行 [Windows/Start.cmd](Windows/Start.cmd)，首次运行会联网为当前用户安装依赖。详见 [Windows 说明](Windows/INSTALL.txt)。

Windows 版提供悬浮歌词、锁定穿透、整体缩放、不透明度、本地 LRC、可选 LRCLIB 和 41 组专辑预设。部分字体使用替代字形。尚未移植 Mac 的 AI 配字、外部助手和桌面底层模式。Windows 实机与真实音乐网站仍需验证。

使用 Python 3.12 及以上运行 `python3 Windows/package.py` 可构建便携包。构建会下载并校验 Python 运行时和依赖。跨平台测试为 `node Tests/browser.cjs`、`python3 Tests/cross_platform.py` 及图形会话中的 `python3 Tests/desktop_preview.py`。在 Mac 上先运行 `./build.command`。运行 `./test-windows.command` 会测试 Mac 窗口并导出 `work/styles.json`，可与 `Windows/styles.json` 对比。

## 下载 Mac 稳定版

[下载 Lyric Canvas 1.9 通用版 DMG](https://github.com/Emil-Stampfly-He/LyricCanvas/releases/download/v1.9/LyricCanvas-1.9-universal.dmg) · [SHA-256 校验文件](https://github.com/Emil-Stampfly-He/LyricCanvas/releases/download/v1.9/LyricCanvas-1.9-universal.dmg.sha256)

适用于 macOS 14 及以上，包含 Apple 芯片和 Intel 两种架构。打开 DMG，将 **Lyric Canvas** 拖入「应用程序」，推出磁盘映像，再从「应用程序」启动。直接安装无需 Xcode。

应用采用临时签名，未经 Apple 公证。首次启动时若提示无法验证开发者，请先核对下载来源。确认信任后，可按照 [Apple 安全打开应用指南](https://support.apple.com/zh-cn/102445) 在「系统设置 → 隐私与安全性」中选择「仍要打开」。

## 从源码编译（可选）

在 Mac 上安装 Xcode 26 或配套的命令行工具，需要 macOS 26 SDK 和 Swift 编译器。构建脚本会在本地编译并签名。体验演示无需 API 密钥。

```sh
git clone https://github.com/Emil-Stampfly-He/LyricCanvas.git
cd LyricCanvas
./build.command
open "Lyric Canvas.app"
```

运行 `./package.command` 可在 `work/releases/` 生成通用版 DMG 和校验文件。

## 开始使用

1. 按 **⌘D** 进入无声演示，用上一首和下一首切换三组示例。
2. 在同一台 Mac 的 Spotify 桌面版或「音乐」中播放歌曲。回到 Lyric Canvas，按 **⌘L** 连接 Spotify，或按 **⌘7** 连接 Apple Music。首次连接时允许自动化控制。之后可在「系统设置 → 隐私与安全性 → 自动化」中调整权限。
3. 选择「导入 LRC」载入带时间戳的歌词，或选择「开启联网找词」使用 LRCLIB。应用优先读取导入的歌词。播放器提供曲目信息和进度，播放器里能看到的歌词在 LRCLIB 中可能没有同步版本。
4. 点击歌词跳到对应时间。如果歌词比人声慢，在计时菜单中选「提前」，反之选「延后」。每次微调 0.25 秒，每首歌分别保存，范围为正负 30 秒。

## 让歌词跟随专辑风格

按 **⌘5** 浏览预设。遇到没有预设的专辑时，应用可以参考封面和宣发图，用 Vision 在本机识别文字。支持并已启用 Apple Intelligence 的 Mac 还可以用端侧模型辅助选字。专门绘制的专辑标志通常只能近似还原。

![专辑字样对照](docs/images/lettering.png)

按 **⌘,** 调整样式，或导入自己的 TTF、OTF、TTC 字体。修改按专辑保存，选择「恢复自动」即可重新匹配。

## 桌面控制

快捷键在 Lyric Canvas 位于前台时生效。关闭主窗口后，仍可从菜单栏的波形图标操作。

| 快捷键 | 功能 |
| --- | --- |
| ⌘1 | 打开主窗口 |
| ⌘2 / ⌘3 | 开关可点击穿透的置顶歌词或桌面歌词 |
| ⌘4 | 解锁拖动歌词条，或重新锁定 |
| ⌘6 | 整体缩放封面、曲目信息和歌词（30–100%），调整不透明度（15–100%） |
| 空格 / ⌘Q | 播放或暂停 / 退出 |

## 联网与本地数据

- **专辑图片**　Spotify 封面可能从其图片服务器加载。宣发图搜索默认开启，可能向维基共享资源和英文维基百科发送艺人名与专辑名，向 Universal Music Canada、Warner Music Canada 和 Turntable Lab 发送专辑名。可在「字形与来源」中关闭。
- **歌词**　联网找词默认关闭。开启后，应用可能向 LRCLIB 发送歌名、艺人、专辑名和歌曲时长。
- **外部 AI 助手**　可在「AI 助手」里准备提示词，按需附上封面，交给自己选择的助手。支持文件操作的助手读取任务目录中的 `request.txt` 和可选的 `cover.jpg`，再把 `answer.json` 写回同一目录。也可以手动粘贴回复。预览满意后再应用。外部助手可能在云端处理这些数据。
- **本地存储**　开发版把数据保存在项目的 `Library/` 下。单独复制到「应用程序」后，数据保存在 `~/Library/Application Support/LyricCanvas/`。Git 已忽略本地歌词、设置和缓存。

## 开发与测试

构建后运行 `./test.command` 检查核心逻辑，在图形桌面会话中运行 `./test-windows.command` 检查窗口交互。可选的模型测试命令为 `./test-ai.command` 和 `./test-windows.command --test-ai`。

感谢 [lyrics-bar](https://github.com/gabrielxie55/lyrics-bar) 带来的灵感，以及 [LRCLIB](https://lrclib.net/) 提供的同步歌词查询服务。第三方字体的许可文件位于 [Resources/Fonts](Resources/Fonts)。

## 许可证

项目原创代码采用 [MIT 许可证](LICENSE)。随附的第三方字体各自遵循 [Resources/Fonts](Resources/Fonts) 内的许可条款。

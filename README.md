# LyricBar

一个 macOS 本地音乐播放器：导入本地音乐文件夹，听歌、看歌词，状态栏也能显示当前歌词。

## 截图

主界面

![LyricBar 主界面](docs/images/main-window.png)

沉浸播放页

![LyricBar 沉浸播放页](docs/images/immersive-player.png)

设置与关于

![LyricBar 设置与关于](docs/images/settings-about.png)

## 功能

- 导入本地文件夹，扫描歌曲生成歌单
- 支持 MP3、FLAC 播放
- 自动读取同文件夹同名 LRC 歌词，支持歌词毫秒偏移调整
- 状态栏实时展示歌词，状态栏菜单控制播放
- 对接系统媒体中心、媒体按键
- 自定义主题色、歌词宽度、循环模式；关闭窗口可以后台继续播放

此外，当前版本还包含侧边栏多歌单管理、沉浸播放页、系统音量双向联动等功能，详见 [CHANGELOG.md](CHANGELOG.md)。

## 系统要求

- macOS 13 及以上
- 解压后的 App 无需安装其他依赖
- 从源码编译需要 Xcode 15 或更高版本（Swift 5.9+）

## 安装

### 方式一：下载 Release 的 dmg

1. 前往 [Releases](https://github.com/3588423124-sudo/LyricBar/releases/tag/1) 页面。
2. 把 `LyricBar.app` 拖入“应用程序”文件夹。
3. 首次打开时，macOS 可能会因为应用未经过 Apple 公证而拦截。

**未公证说明：打包的应用程序没有经过 Apple 公证，macOS 会拦截。** 如果提示“无法打开”“无法验证开发者”或“已损坏”，可以按以下任一方式放行：

- 打开 **系统设置 → 隐私与安全性**，在页面下方找到被拦截的 LyricBar，点击 **仍要打开**，再确认一次。
- 或者在“终端”中执行：

  ```bash
  xattr -dr com.apple.quarantine /Applications/LyricBar.app
  ```

  然后重新打开应用。

本项目源码公开，可以自行审计并在本地编译，不必依赖预打包的 dmg。

### 方式二：从源码编译

```bash
git clone https://github.com/3588423124-sudo/LyricBar.git
cd LyricBar
open LyricBar.xcodeproj
```

在 Xcode 中选择 `LyricBar` scheme 和 `My Mac`，按 `⌘R` 运行即可。也可以在终端中构建：

```bash
xcodebuild -project LyricBar.xcodeproj -scheme LyricBar -configuration Release build
```

## 使用

1. 启动 LyricBar。
2. 通过工具栏的导入按钮或侧边栏底部的导入按钮，选择本地文件夹或音乐文件。
3. 选择歌单和歌曲，开始播放；同目录下的同名 `.lrc` 会随歌曲自动加载。
4. 顶部菜单栏的状态栏图标会显示当前歌词，点击可控制播放或打开主窗口。

## 许可证

[MIT](LICENSE)

本项目按现状提供，不附带任何明示或暗示的担保。

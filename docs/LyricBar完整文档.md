# LyricBar 完整文档

> 离线本地音乐播放器 · 全模块设计与开发文档整合版

| 项目 | 内容 |
| --- | --- |
| 应用名称 | LyricBar |
| 版本 | V1.4（第 4 次修改，Build 4） |
| 系统要求 | macOS 13.0 及以上 |
| 应用架构 | Universal（x86_64 + arm64） |
| 技术栈 | Swift + AppKit + Storyboard，无 SwiftUI、无第三方依赖 |
| 修改记录 | 第 1 次 V1.0（Build 1）；第 2 次 V1.2（Build 2）；第 3 次 V1.3（Build 3）；第 4 次 V1.4（Build 4） |
| 文档整合日期 | 2026-12-20 |

本文件由工程内全部 11 份 Markdown 文档按模块与版本顺序合并生成，原始文档仍保留在工程 `docs/` 与 `README.md` 中。截图位于 `docs/images/`，原始日志位于 `docs/logs/`。

## 目录
- [第 1 部分：项目说明（README）](#part-1)
  - LyricBar
- [第 2 部分：QuickTime 播放器内核可行性评估](#part-2)
  - QuickTime 播放器内核可行性评估
- [第 3 部分：模块 2–4 设计与实现](#part-3)
  - LyricBar 模块 2–4 设计与实现说明
- [第 4 部分：模块 2–4 开发日志](#part-4)
  - LyricBar 模块 2–4 开发日志
- [第 5 部分：模块 2–4 测试与验证报告](#part-5)
  - LyricBar 模块 2–4 测试与验证报告
- [第 6 部分：模块 5–7 与歌单管理 设计与实现](#part-6)
  - LyricBar 模块 5–7 与歌单管理 设计与实现
- [第 7 部分：模块 5–7 与歌单管理 开发日志](#part-7)
  - LyricBar 模块 5–7 与歌单管理 开发日志
- [第 8 部分：模块 5–7 与歌单管理 测试与验证报告](#part-8)
  - LyricBar 模块 5–7 与歌单管理 测试与验证报告
- [第 9 部分：V1.2（第 2 次修改）改动说明与测试报告](#part-9)
  - V1.2（第 2 次修改）改动说明与测试报告
- [第 10 部分：V1.3（第 3 次修改）改动说明与测试报告](#part-10)
  - LyricBar V1.3 改动说明与测试报告（第 3 次修改 / Build 3）
- [第 11 部分：V1.4（第 4 次修改）改动说明与测试报告](#part-11)
  - LyricBar V1.4 改动说明与测试报告（第 4 次修改 / Build 4）


---

<a id="part-1"></a>

# 第 1 部分：项目说明（README）

> 来源：`README.md`

## LyricBar

离线本地音乐播放器，基于 **Swift + AppKit + Storyboard**，目标系统为 **macOS 13 及以上**。当前版本 **V1.4（第 4 次修改，Build 4）**。项目不使用 SwiftUI、不引入第三方依赖，全部功能通过系统框架（AppKit、AVFoundation、Foundation、MediaPlayer、CoreAudio、UserDefaults 等）实现。

本机验证环境：macOS 13.7.8（22H730），Intel x86_64（十代 i5 / 8 GB 内存），Xcode 15.2 / Swift 5.9.2。

### 当前进度

| 模块 | 内容 | 状态 |
| --- | --- | --- |
| 1 | 工程脚手架：AppKit 工程、Storyboard、AppDelegate、主窗口控制器、模块入口 | 已完成 |
| 2 | 本地文件夹导入与歌单（递归扫描 mp3 / flac / m4a、元数据与内嵌封面、NSTableView） | 已完成 |
| 3 | 音频播放控制（AVPlayer、播放/暂停/切歌/进度/音量、自动切歌、三种循环模式） | 已完成 |
| 4 | LRC 歌词解析与时间对齐（同目录同名 .lrc、标准 LRC、逐句高亮、±毫秒偏移） | 已完成 |
| 5 | 状态栏实时歌词（NSStatusItem、动态菜单、截断/简单滚动） | 已完成 |
| 6 | 系统媒体中心集成（MPNowPlayingInfoCenter / MPRemoteCommandCenter） | 已完成 |
| 7 | 设置面板（主题色、歌词偏移、循环模式、状态栏样式、歌单管理） | 已完成 |
| 扩展 | 歌单添加歌曲文件、追加导入、移除所选、清空歌单与设置项 | 已完成 |
| V1.2（第 2 次修改） | 系统输出音量双向联动、官方 SF Symbols 播放控件、歌词面板宽度设置、全窗口沉浸播放页、“关于”版本 V1.2（Build 2） | 已完成 |
| V1.3（第 3 次修改） | 专属应用图标（AppIcon.appiconset）、沉浸页缩放展开/收起过渡动画、Apple Music 风格进度条与圆形播放按钮、“关于”版本 V1.3（Build 3） | 已完成 |
| V1.4（第 4 次修改） | 歌词滚动动画、主题色“朴素 / 丰富”使用模式、主窗口关闭行为设置（挂后台 / 完全退出）、完整尺寸 `LyricBar.icns` 修复 Dock / Finder / 关于本机图标、“关于”版本 V1.4（Build 4） | 已完成 |

> QuickTime 播放器内核评估结论：**不采用，保留 AVPlayer**。QuickTime Player 在 macOS 13 上是独立的 AVFoundation/AVKit 图形应用，不提供可嵌入内核 API，且跨进程控制无法满足状态栏歌词同步与媒体中心归属要求。详见 `docs/QuickTime内核评估.md`。

### V1.4（第 4 次修改）新增内容

- **歌词滚动动画**：主界面歌词面板 `LyricsPanelView.scrollLineToCenter` 改为 0.32 秒 easeInOut 动画，沉浸页 `ImmersiveLyricsView` 为 0.34 秒；通过 `NSAnimationContext` 驱动 `clipView.animator().setBoundsOrigin(_:)`，结束后校准精确位置并同步滚动条。每次切行用 `scrollGeneration` 让旧动画的完成回调失效，避免快速连续切行时跳回旧位置；切歌 `reload` 直接回到顶部，切换主题时直接定位不做动画，系统开启“减弱动态效果”时也直接定位。
- **主题色使用模式（朴素 / 丰富）**：设置 → 外观新增“应用模式”分段控件，默认“朴素”（与 V1.3 完全一致，主题色只点缀播放按钮、进度条、当前歌词、空状态图标与沉浸页当前行）；“丰富”会额外着色顶部标题/摘要/强调线/按钮图标、歌单表头区域底色、播放栏底色/时间/音量图标与滑块/循环按钮、歌词面板底色/标题/偏移区/普通歌词、沉浸页顶栏文字/玻璃按钮/底部控制面板底色与边框/时间/音量/循环/背景主题蒙层/普通歌词。切换即时生效并保存到 `settings.themeUsageMode`；歌单选中行仍使用系统强调色，避免破坏系统选中态可读性。
- **主窗口关闭行为**：设置 → 窗口新增“关闭主窗口时”下拉，默认“挂在后台（保留状态栏歌词）”，此时点击左上角红色关闭按钮或按 `⌘W` 只隐藏主窗口，播放、状态栏歌词、控制中心继续运行；选择“完全退出 LyricBar”后关闭主窗口会同时退出应用。`⌘Q`、菜单“退出 LyricBar”、状态栏“退出”始终完全退出，不受该设置影响。补充 `applicationShouldHandleReopen`：挂在后台时再次点击 Dock 图标（或重新 `open` App）会重新显示主窗口。
- **应用图标显示修复**：V1.3 的 `AppIcon.icns` 实际只包含 16/32/128/256 四个代表尺寸，且 Xcode 的 `actool` 会把 `CFBundleIconFile` 强制写回 `AppIcon`，导致 Dock、Finder、“关于本机”等位置可能取到不完整图标或旧缓存。V1.4 改用 `iconutil` 将 `AppIcon.appiconset` 的 10 张 PNG 合成完整 `LyricBar/Resources/LyricBar.icns`（含 16–1024 全部代表尺寸，约 1.3 MB），加入 Resources 构建阶段；`Info.plist` 显式设置 `CFBundleIconFile = LyricBar`；移除 `ASSETCATALOG_COMPILER_APPICON_NAME` 与 `CFBundleIconName`，避免 `actool` 生成缩水的 `AppIcon.icns` 覆盖图标键；启动时再把 `LyricBar.icns` 显式赋给 `NSApp.applicationIconImage` 并打印日志。
- **版本与关于**：`MARKETING_VERSION = 1.4`、`CURRENT_PROJECT_VERSION = 4`；“关于 LyricBar”显示 V1.4（第 4 次修改）与 Build 4。完整说明见 `docs/V1.4改动说明与测试报告.md`。

### V1.3（第 3 次修改）新增内容

- **专属应用图标**：`LyricBar/Resources/Assets.xcassets/AppIcon.appiconset/` 新增 16–1024px 全套 PNG 与 `Contents.json`；图案为蓝青到靛蓝渐变的圆角方形底、底部 Edge 风格流动曲面、白色简化黑胶圆环与三条歌词条。Debug / Release 配置加入 `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon`，`Info.plist` 加入 `CFBundleIconName = AppIcon`，构建产物包含 `AppIcon.icns`。
- **沉浸页过渡动画**：点击底部封面/信息区展开时，沉浸页从底部封面中心（实测起点 `127, 52`）以 10% 大小、圆角 24pt、透明状态放大到全窗口（0.38s easeOut）；收起时反向缩小并淡出（0.30s easeIn）。过渡期间有 `isNowPlayingTransitioning` 防重入，系统开启“减弱动态效果”时退化为 0.16s 淡入淡出。
- **Apple Music 风格控件**：`SeekSlider` 重写为细圆角轨道 + 主题色已播放段 + 白色圆点，悬停/拖动时轨道变粗、圆点放大；鼠标按下即可定位并拖动，拖动中只预览时间、松手才 seek，键盘与辅助功能仍走原生 NSSlider。新增 `CircularPlayButton`（NSButton 子类），带主题色圆形底、悬停提亮、按压变暗、柔和投影与禁用态。主界面与沉浸页共用这两个控件，进度条已播放颜色跟随主题色。
- **版本与关于**：`MARKETING_VERSION = 1.3`、`CURRENT_PROJECT_VERSION = 3`；“关于 LyricBar”显示 V1.3（第 3 次修改）与 Build 3，并展示新图标。完整说明见 `docs/V1.3改动说明与测试报告.md`。

### V1.2（第 2 次修改）新增内容

- **官方播放控件评估**：macOS 的 MediaPlayer 框架没有 `MPVolumeView`，AVKit 也没有可直接嵌入歌词播放页的官方“正在播放”控件；因此应用内继续使用原生 `NSButton` + 官方 SF Symbols 图标（上一首/下一首换成 `backward.end.fill` / `forward.end.fill`，缺失时自动回退旧符号），系统级媒体控制仍由 `MPNowPlayingInfoCenter` / `MPRemoteCommandCenter` 与 macOS 控制中心提供。
- **系统音量双向联动**：`SystemVolumeController` 通过 CoreAudio 读取、监听并写入默认输出设备的 `kAudioDevicePropertyVolumeScalar`；拖动应用内音量滑块会直接调整系统输出音量，用菜单栏、键盘或控制中心改变系统音量时应用播放栏与沉浸页滑块会同步更新。设备不支持软件音量时回退到 AVPlayer 音量并记录日志。
- **歌词面板宽度可调**：设置 → 歌词新增“歌词宽度（像素）”滑块、数值输入框与“默认”按钮，范围 260…640 px（默认 330），实时生效并保存到 `layout.lyricsPanelWidth`。
- **沉浸播放页**：默认仍是原主界面；点击底部正在播放的封面/歌曲信息区域展开覆盖整个窗口的沉浸页——底层为高斯模糊的专辑封面 + 暗色渐变遮罩，左侧圆角大封面与曲名/歌手/专辑，右侧逐句高亮并自动居中的歌词列表，底部为进度、上一首/播放暂停/下一首/循环与音量控件；支持收起按钮、Esc 与系统全屏按钮。
- **版本与关于**：`MARKETING_VERSION = 1.2`、`CURRENT_PROJECT_VERSION = 2`；“关于 LyricBar”与设置页副标题显示 **V1.2（第 2 次修改）**。完整说明见 `docs/V1.2改动说明与测试报告.md`。

### 已实现功能（模块 1–7）

#### 本地歌单与离线导入（模块 2 + 歌单管理）

- **导入文件夹 / 追加导入**：点击“导入文件夹”选择目录，后台递归扫描 `.mp3`、`.flac`、`.m4a`，跳过隐藏文件、包目录与不支持的扩展名；全程离线，不发起任何网络请求。设置中开启“导入文件夹时追加到当前歌单（不替换）”后可在保留当前播放进度的情况下追加曲目，否则替换歌单并停止。
- **添加歌曲文件**：顶部“添加歌曲”或空状态“添加歌曲…”打开多选文件面板，自动去重并提示新增/已在歌单/无效数量。
- **元数据与封面**：用 `AVFoundation` 读取标题、歌手、专辑、时长与内嵌封面；缺失标题回退文件名，缺失歌手/专辑显示“未知歌手”/“未知专辑”。封面通过 `NSCache` 缓存并在歌单首列显示 38pt 缩略图。
- **歌单编辑**：表格选中后按 Delete 键、右键菜单“从歌单移除”、设置窗口“移除所选…”均可移除；右键菜单还提供“播放”“在访达中显示”。设置窗口“清空歌单…”会弹出确认 sheet；移除/清空都**只改歌单，不删除本地音频与 `.lrc` 文件**。
- **持久化恢复**：歌单以 `library.trackPaths` 保存路径列表（空歌单保存空数组），启动时按“启动时自动恢复上次歌单”开关恢复，不自动起播；失效路径会被剔除写回。无 `trackPaths` 的旧版本回退读取 `library.lastFolderPath` 扫描并补写。

#### 播放控制与歌词（模块 3–4）

- **播放控制**：`AVPlayer` 播放/暂停、上一首/下一首（首尾循环）、进度条拖拽跳转、音量调节（滑块并持久化）；自然播放结束按循环模式自动处理。
- **循环模式**：列表循环（默认）、单曲循环、关闭循环；可在播放栏循环按钮或设置窗口下拉中切换。
- **LRC 解析**：匹配同目录、与音频文件名同名的 `.lrc`（优先精确匹配，大小写不敏感兜底）；支持 `[mm:ss.xx]`、`[mm:ss.xxx]`、`[mm:ss]`、一行多时间标签、同时间戳合并，以及 UTF-8 / GB18030 / UTF-16 编码回退。
- **歌词逐句对齐**：播放器每 0.2 秒推送时间，歌词模块二分查找“不晚于当前时间”的最后一行并高亮；偏移支持 ±60000 ms（正值延后、负值提前），主界面歌词面板与设置窗口都可调整。

#### 状态栏实时歌词（模块 5）

- 使用 `NSStatusItem`（`variableLength`）常驻菜单栏，**不创建独立悬浮歌词窗口**。
- 显示优先级：当前歌词行 → 无当前行时 `♪ 歌名` → 无曲目时 `♪ LyricBar`；曲目与歌词切换时自动刷新。
- 超长处理支持“截断（…）”与“简单滚动”（每 0.4 秒向左移动 1 个字符并循环）；文字大小（小/标准/大）与最大显示字数（8/12/16/20）可在设置中调整。
- 点击状态栏弹出动态菜单：当前曲目/歌词头项、播放/暂停（标题动态切换）、上一首、下一首、打开主窗口、退出 LyricBar；歌单为空时禁用播放控制项。

#### 系统媒体中心（模块 6）

- 通过 `MPNowPlayingInfoCenter` 推送曲名、歌手、专辑、时长、当前进度、播放速率与封面；无内嵌封面时生成 512×512 蓝色渐变“♪”占位图并缓存。
- 通过 `MPRemoteCommandCenter` 响应系统媒体键、控制中心播放/暂停、上一首/下一首与进度拖动命令；歌单为空时自动禁用相关命令。
- 时间进度更新节流（≥0.95 秒变化才写回），降低系统 IPC 压力；每次推送输出 `[LyricBar] 系统媒体中心已更新：…` 日志。

#### 设置面板（模块 7）

- 原生 `NSWindow`（代码构建，560×668，可滚动复用），分六区：
  - **外观**：主题色六预设（系统蓝/薄荷绿/紫罗兰/暖橙/玫瑰粉/石墨灰）+ `NSColorWell` 自选色 + hex 显示；“应用模式”可选朴素（少量点缀）或丰富（全面着色），下方提示随模式与主题色更新。
  - **歌词**：偏移毫秒输入框、步进器、`−100`/`+100`/`归零` 按钮，越界钳制并即时保存。
  - **播放**：循环模式下拉。
  - **窗口**（V1.4）：关闭主窗口时选择“挂在后台（保留状态栏歌词）”或“完全退出 LyricBar”。
  - **状态栏**：文字大小、最多显示字数、超长处理分段、即时预览与提示。
  - **歌单**：当前歌单统计、`添加歌曲…`/`导入文件夹…`/`移除所选…`/`清空歌单…` 按钮、“启动时自动恢复上次歌单”与“导入文件夹时追加到当前歌单（不替换）”复选框。

### 目录结构

```text
LyricBar/
├── LyricBar.xcodeproj
├── LyricBar/
│   ├── App/
│   │   ├── AppDelegate.swift              # 应用生命周期、六模块装配与闭包接线
│   │   ├── AppModule.swift                # 模块统一入口协议
│   │   ├── MainWindowController.swift     # 主窗口尺寸、位置记忆
│   │   ├── MainViewController.swift       # 主界面、歌单 CRUD UI、主题应用、通知协调
│   │   └── UI/
│   │       ├── PlayerBarView.swift        # 底部播放栏、SeekSlider、CircularPlayButton、主题色
│   │       ├── NowPlayingView.swift       # 全窗口沉浸播放页、模糊封面背景、缩放过渡动画
│   │       ├── LyricsPanelView.swift      # 右侧歌词列表、空状态、偏移控件、主题色
│   │       └── TrackTitleCellView.swift   # 歌单首列：封面 + 标题
│   ├── Models/
│   │   ├── Track.swift                    # 曲目模型
│   │   └── ArtworkCache.swift             # 封面缓存（NSCache）
│   ├── Modules/
│   │   ├── Playlist/
│   │   │   ├── PlaylistModule.swift       # 歌单状态、trackPaths 持久化、追加/添加/移除/清空/恢复
│   │   │   └── MusicLibraryScanner.swift  # 文件夹/文件列表扫描、元数据/封面/lrc 匹配
│   │   ├── Playback/PlaybackModule.swift  # AVPlayer 封装、循环、applyPlaylistEdit
│   │   ├── Lyrics/LRCParser.swift         # LRC 文本解析与编码回退
│   │   ├── Lyrics/LyricsModule.swift      # 自动加载、逐句定位、偏移、通知
│   │   ├── StatusBar/StatusBarModule.swift        # NSStatusItem 歌词、滚动、动态菜单
│   │   ├── StatusBar/StatusBarTextFormatter.swift # 状态栏文字样式/截断/滚动/持久化
│   │   ├── MediaCenter/MediaCenterModule.swift    # Now Playing 与远程媒体命令
│   │   ├── Settings/SettingsModule.swift         # 设置模型、主题预设、窗口入口
│   │   └── Settings/SettingsWindowController.swift # 原生设置窗口六区布局与同步
│   ├── Resources/
│   │   ├── Base.lproj/Main.storyboard     # 主菜单、主窗口与根视图场景
│   │   ├── LyricBar.icns                  # V1.4 完整 10 尺寸应用图标（CFBundleIconFile 指向它）
│   │   └── Assets.xcassets                # AppIcon.appiconset 图标源图（10 张 PNG，供 iconutil 合成 icns）
│   └── Info.plist
├── Scripts/
│   ├── run_self_test.sh                   # 独立自测：编译、运行、写日志、看门狗
│   └── SelfTest/SelfTestMain.swift        # 9 组 230 项自测：素材生成 + 断言
├── docs/
│   ├── QuickTime内核评估.md
│   ├── 模块2-4设计与实现.md
│   ├── 模块2-4开发日志.md
│   ├── 模块2-4测试与验证报告.md
│   ├── 模块5-7设计与实现.md
│   ├── 模块5-7开发日志.md
│   ├── 模块5-7测试与验证报告.md
│   ├── V1.2改动说明与测试报告.md
│   ├── V1.3改动说明与测试报告.md
│   ├── V1.4改动说明与测试报告.md
│   ├── images/                            # 真实 App 运行截图与图标（01–31）
│   └── logs/                              # 构建、自测、界面验证、QuickTime 评估原始日志
└── README.md
```

### 打开、编译与运行

用 Xcode 打开 `LyricBar.xcodeproj` 后按 `⌘R` 运行，或使用终端：

```bash
cd LyricBar
xcodebuild \
  -project LyricBar.xcodeproj \
  -scheme LyricBar \
  -configuration Debug \
  -derivedDataPath /tmp/LyricBarDerivedData \
  -jobs 2 \
  build
```

生成产物位于 `/tmp/LyricBarDerivedData/Build/Products/Debug/LyricBar.app`。建议单实例运行，避免同时启动多个播放器进程占用内存。

### 使用说明

1. 点击右上角“导入文件夹”或空状态中的“选择音乐文件夹”导入整个目录；点击“添加歌曲”或空状态“添加歌曲…”可多选单个文件加入歌单。
2. 点击任意歌曲行即开始播放；底部播放栏可播放/暂停、上一首、下一首、拖动进度条、调节音量、点击循环按钮切换三种循环模式。
3. 将同名 `.lrc` 放在音频同一目录（例如 `夜曲.flac` 对应 `夜曲.lrc`），播放时右侧歌词面板逐句高亮，菜单栏状态项同步显示当前一句；无 LRC 时状态栏显示 `♪ 歌名`，右侧显示占位说明。
4. 右侧歌词面板底部或设置窗口的“歌词偏移”可输入毫秒或使用 `−100`/`+100`/`归零` 调整（范围 ±60000 ms），正值让歌词延后出现，修改即时生效并自动保存。
5. 按 `⌘,` 或菜单“LyricBar → 设置…”打开设置窗口，调整主题色与“应用模式（朴素 / 丰富）”、歌词偏移、歌词宽度、循环模式、关闭主窗口行为、状态栏文字样式，或在“歌单”区执行添加/导入/移除/清空与恢复开关。
6. 在歌单表格选中行后按 Delete 键或右键选择“从歌单移除”可移除歌曲（不删本地文件）；右键“在访达中显示”可定位原文件。
7. 默认关闭主窗口不退出应用（设置 → 窗口可改为“完全退出 LyricBar”）；挂在后台时可从状态栏菜单“打开主窗口”、菜单“文件 → 打开主窗口（⌘0）”、再次点击 Dock 图标或重新 `open` App 重新显示。点击菜单栏状态项可播放/暂停、切歌、打开主窗口或退出 LyricBar。
8. 系统媒体键与控制中心 Now Playing 卡片可直接控制 LyricBar 的播放、暂停与切歌。
9. 点击底部播放栏左侧的封面/歌曲信息区域（tooltip 提示“点击展开正在播放视图”）可展开沉浸播放页；按 Esc 或点右上角向下箭头收起。
10. 应用内音量滑块与 macOS 系统输出音量双向同步；歌词面板宽度可在设置 → 歌词中调整（260…640 px，默认 330）。

### 自测与验证

```bash
cd LyricBar
./Scripts/run_self_test.sh docs/logs/self-test-modules5-7-2026-12-19.log
```

可选参数：第 1 个位置参数为日志路径；其后可传 `1|2|3|4|5|6|7|8|9` 只跑指定分组（1=LRC 解析，2=歌词模块，3=扫描/歌单，4=播放控制，5=歌单编辑，6=媒体中心，7=状态栏格式化，8=V1.2 音量钳制与通知，9=V1.4 主题模式 / 窗口关闭行为 / 版本标识）；加 `--reuse-fixtures` 复用 `/tmp/LyricBarSelfTestFixtures` 测试素材。为了测试 V1.4 设置项，自测脚本现在一并编译 `SettingsModule.swift` 与 `SettingsWindowController.swift`（仅链接 AppKit，不启动设置窗口）。

当前结果：**230 项全部通过，0 项失败**（V1.0 阶段 192 项 + V1.2 新增 11 项 + V1.4 新增 27 项）；Debug 与 Release 构建均为 **0 error / 0 warning**。证据文档与日志：

- `docs/logs/build-debug-2026-12-19.log`（模块 2–4 阶段）
- `docs/logs/self-test-2026-12-19.log`（模块 2–4 阶段，110 项）
- `docs/logs/ui-verification-2026-12-19.log`（模块 2–4 阶段界面验证）
- `docs/logs/build-modules5-7-2026-12-19.log`（模块 5–7 最终构建，0 error / 0 warning）
- `docs/logs/self-test-modules5-7-2026-12-19.log`（模块 5–7 全量自测，192 PASS / 0 FAIL）
- `docs/logs/ui-run-modules5-7-round1-2026-12-19.log` / `round2` / `round3`（真实 App 三轮验证）
- `docs/logs/quicktime-evaluation-2026-12-19.log`（QuickTime 内核评估原始输出）
- `docs/模块2-4测试与验证报告.md`、`docs/模块5-7测试与验证报告.md`
- `docs/V1.2改动说明与测试报告.md`（V1.2 变更说明、官方控件评估与真实 App 验证记录）
- `docs/logs/build-v1.2-debug-2026-12-19.log` / `build-v1.2-release-2026-12-19.log`
- `docs/logs/self-test-v1.2-2026-12-19.log`（203 PASS / 0 FAIL）
- `docs/logs/ui-run-v1.2-2026-12-19.log` / `smoke-v1.2-release-2026-12-19.log`
- `docs/V1.3改动说明与测试报告.md`（V1.3 图标、过渡动画、Apple Music 风格控件与真实 App 验证记录）
- `docs/logs/build-v1.3-debug-2026-12-20.log` / `build-v1.3-release-2026-12-20.log`
- `docs/logs/self-test-v1.3-2026-12-20.log`（203 PASS / 0 FAIL）
- `docs/logs/ui-run-v1.3-2026-12-20.log` / `smoke-v1.3-release-2026-12-20.log`
- `docs/V1.4改动说明与测试报告.md`（V1.4 歌词滚动动画、主题模式、关闭行为、图标修复与真实 App 验证记录）
- `docs/logs/build-v1.4-debug-2026-12-20.log` / `build-v1.4-release-2026-12-20.log` / `build-v1.4-test-2026-12-20.log`
- `docs/logs/self-test-v1.4-2026-12-20.log`（230 PASS / 0 FAIL）
- `docs/logs/ui-run-v1.4-2026-12-20.log` / `smoke-v1.4-release-2026-12-20.log` / `smoke-v1.4-desktop-2026-12-20.log`

### 持久化键（UserDefaults，Bundle ID `com.lyricbar.local`）

| 键 | 含义 | 默认值 |
| --- | --- | --- |
| `library.trackPaths` | 歌单曲目路径列表（空歌单为空数组） | 无 |
| `library.lastFolderPath` | 上次导入源文件夹（兼容旧版恢复） | 无 |
| `library.autoRestoreEnabled` | 启动时自动恢复上次歌单 | `true` |
| `library.appendOnFolderImport` | 导入文件夹时追加到当前歌单（不替换） | `false` |
| `playback.repeatMode` | `list` / `single` / `off` | `list` |
| `playback.volume` | 播放音量 0…1 | `0.8` |
| `lyrics.offsetMilliseconds` | 歌词时间偏移（毫秒，±60000） | `0` |
| `settings.themeColorHex` | 主题色（不透明 sRGB 十六进制） | `#0A84FF` |
| `settings.themeUsageMode` | 主题色使用模式：`subtle`（朴素）/ `rich`（丰富） | `subtle` |
| `general.windowCloseAction` | 主窗口关闭行为：`keepInBackground`（挂后台）/ `quitApp`（完全退出） | `keepInBackground` |
| `layout.lyricsPanelWidth` | 主界面右侧歌词面板宽度（像素，260…640） | `330` |
| `statusBar.textSize` | `small` / `medium` / `large`（11 / 12 / 13 pt） | `medium` |
| `statusBar.maxCharacters` | 状态栏最多显示字数（4…40，预设 8/12/16/20） | `12` |
| `statusBar.overflowMode` | `truncate` / `scroll` | `truncate` |

窗口位置由系统 `NSWindow Frame LyricBar.MainWindow` 自动保存。

### 已知限制与兼容说明

- 当前采用本地 ad-hoc 签名且未开启 App Sandbox，便于直接读取用户选择的本地文件夹与同名 `.lrc`；如后续上架 Mac App Store，需要补充 Sandbox 与安全作用域书签。
- 真实 App 验证使用合成短 FLAC 静音素材，能证明扫描、元数据、播放状态机、循环、歌词同步、状态栏、媒体中心、设置与歌单 CRUD 逻辑正常，不能替代真实音乐文件在具体声卡/驱动环境下的试听。
- 控制中心截图确认的是无内嵌封面测试曲的默认占位封面；内嵌封面到 `MPMediaItemArtwork` 的分支已由自测覆盖，但未在控制中心单独截图；远程进度拖动命令已注册并通过自测，未在控制中心 UI 手动拖拽验证；右键菜单与“在访达中显示”已实现但未做自动化右键验证。
- 黑苹果环境提示：AVPlayer 与 QuickTime 都依赖系统 CoreAudio 栈与声卡驱动（AppleALC / layout-id 等）；若出现无声、爆音或解码失败，先检查系统声音输出设备与驱动；应用层只通过 `playbackDidFail` 通知与弹窗反馈错误，不会绕过系统音频栈。
- 状态栏宽度为 `variableLength`，当菜单栏图标过多或外接小分辨率屏幕时，系统可能折叠/压缩状态项，属于 macOS 菜单栏管理行为。
- V1.3 说明：macOS 没有可嵌入第三方 App 的 Apple Music“正在播放”官方控件，`SeekSlider` 与 `CircularPlayButton` 是原生 `NSSlider` / `NSButton` 子类上的 Apple Music 风格实现，不使用私有 API；展开/收起过渡是整页图层从底部封面位置缩放，不是逐元素封面快照匹配；系统“减弱动态效果”开启时退化为淡入淡出。
- V1.4 说明：若旧机器 Dock / Finder 仍显示旧图标，通常是 LaunchServices / Dock 图标缓存；替换桌面包并重新打开后一般会自动刷新，仍不刷新可执行 `touch /Users/dodo-effort/Desktop/LyricBar/LyricBar.app` 与 `/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f /Users/dodo-effort/Desktop/LyricBar/LyricBar.app`，必要时再重启 Dock 或重新登录，不需要改应用代码。
- 完整的设计、兼容性标注、开发日志与测试证据见 `docs/` 下文档。


---

<a id="part-2"></a>

# 第 2 部分：QuickTime 播放器内核可行性评估

> 来源：`docs/QuickTime内核评估.md`

## QuickTime 播放器内核可行性评估

评估日期：2026-12-19  
评估环境：macOS 13.7.8（Intel x86_64 / 十代 i5 / 8 GB），Xcode 15.2  
原始命令输出：`docs/logs/quicktime-evaluation-2026-12-19.log`

### 结论

**不采用 QuickTime Player 内核，保留现有 AVPlayer 方案。**

原因可以概括为一句话：macOS 13 上的 QuickTime Player 是建立在 AVFoundation / AVKit 之上的独立图形应用，不是可以嵌入第三方 App 的播放器框架；它和当前使用的 `AVPlayer` 本来就运行在同一套系统媒体栈上，改成“调用 QuickTime”既没有解码能力上的收益，又会失去状态栏歌词所需的毫秒级时间同步与系统媒体中心控制权。

### 实际验证到的结构

| 检查项 | 命令 | 结果 |
| --- | --- | --- |
| 应用是否存在 | `ls -ld "/System/Applications/QuickTime Player.app"` | 存在，`com.apple.QuickTimePlayerX` |
| 播放器二进制链接的媒体框架 | `otool -L ".../QuickTime Player"` | `AVFoundation`、`AVKit`、`CoreMedia`、`CoreMediaIO`；**没有链接 QTKit** |
| 旧 QuickTime 框架 | `ls -d /System/Library/Frameworks/QTKit.framework` | 目录仍在，但 QuickTime Player 二进制不使用它；`ls /System/Library/Frameworks \| grep -i quicktime` 无 QuickTime 框架 |
| 可编程接口 | `sdef "/System/Applications/QuickTime Player.app"` | 只有文档级 AppleScript 命令（`open URL`、`play`、`pause`、`resume`、`stop`、`trim`、`present` 等），没有“把播放内核嵌入别的窗口”的 API |

### 逐项评估

1. **没有可嵌入的播放器内核 API**
   QuickTime Player 只暴露 AppleScript 文档操作。外部只能通过 `open URL` 让它打开并新建独立文档窗口，播放画面与控件由 QuickTime 自己管理，LyricBar 无法把播放头、时间回调、音频输出接到自己的 AppKit 界面里。旧 `QTKit`（`QTMovieView` / `QTMovie`）早已被 Apple 废弃，且 QuickTime Player 自身都不再链接它，继续走 QTKit 属于逆着系统栈走。

2. **与 AVFoundation 是同一媒体栈，没有解码收益**
   QuickTime Player 链接的就是 `AVFoundation` + `AVKit` + `CoreMedia`。LyricBar 当前用 `AVPlayer` 播放 `.mp3`、`.flac`、`.m4a`，走的是同一套系统解复用与解码管线。能播放哪些格式、硬件解码路径、音频输出路由最终都由 macOS 13 的系统组件和声卡驱动决定，不会因为换成 QuickTime 就获得额外格式或绕开黑苹果的声卡问题。

3. **跨进程延迟无法满足状态栏歌词同步**
   状态栏歌词依赖 `AVPlayer.addPeriodicTimeObserver` 每 0.2 秒回调播放时间，歌词模块再做二分查找、状态栏 0.2–0.4 秒级刷新。若外部控制 QuickTime Player，只能通过 AppleScript 轮询文档属性来猜播放位置，脚本 IPC 延迟、轮询粒度都不稳定，LRC 逐句高亮和状态栏“简单滚动”会出现明显延迟或抖动。

4. **系统媒体中心与远程控制会冲突**
   把音频交给 QuickTime Player 播放后，`MPNowPlayingInfoCenter` 的“正在播放”归属和系统媒体按键会被 QuickTime 接管。LyricBar 想推送“歌名 / 歌手 / 专辑 / 封面 / 播放状态”到控制中心，或响应键盘媒体键、控制中心播放/暂停，就会变成两个应用抢同一套系统媒体会话，难以稳定工作。

5. **资源与权限成本不适合本机环境**
   额外常驻 QuickTime Player 进程会占用更多内存（本机仅 8 GB），且跨应用 AppleScript 控制会触发“自动化”隐私授权弹窗，权限被拒或用户未授权时整条链路直接失效。相比下 AVPlayer 在进程内运行，无额外进程、无跨应用授权。

6. **与项目硬性约束的匹配度**
   项目要求优先系统框架、禁止重型外部依赖、内存有限、尽量少 GUI 操作。AVPlayer 是 `AVFoundation` 原生类，完全满足；引入 QuickTime 作为外部播放器反而增加依赖与不确定性。

### 哪些“QuickTime 相关能力”仍然值得保留

- **同一系统媒体栈**：`AVPlayer` 与 QuickTime Player 同源，常见格式的播放兼容性与 QuickTime 基本一致。
- **评估结论已写入模块文档**：本项目不再尝试 QTKit / AppleScript 外控方案，模块 3 保持 `AVPlayer`，模块 5 状态栏歌词、模块 6 媒体中心均直接基于现有 `PlaybackModule` 的播放时间与状态通知。

### 备注

- 若未来确实需要“调用系统 QuickTime 播放某个文件的视频窗口”，可以在“用其他应用打开”这类外链功能里用 `NSWorkspace.shared.open(_:)` 一次性打开，但这不属于播放器内核，也不纳入 LyricBar 的播放链路。
- 黑苹果环境提示：无论 AVPlayer 还是 QuickTime，都依赖系统音频输出设备与声卡驱动（AppleALC / layout-id 等）；若出现无声、爆音或解码失败，请先检查系统声音输出与驱动，而不是归因于播放器内核选择。


---

<a id="part-3"></a>

# 第 3 部分：模块 2–4 设计与实现

> 来源：`docs/模块2-4设计与实现.md`

## LyricBar 模块 2–4 设计与实现说明

- 文档日期：2026-12-19
- 适用范围：模块 2「本地文件夹导入与歌单」、模块 3「音频播放控制（AVPlayer）」、模块 4「LRC 歌词解析与时间对齐」
- 目标平台：macOS 13.0 及以上（本机 macOS 13.7.8，Intel x86_64）
- 技术约束：Swift + AppKit + Storyboard；不使用 SwiftUI；不引入第三方依赖；不集成 FFmpeg 等重型库；使用系统框架 AVFoundation / Foundation / AppKit / UniformTypeIdentifiers（仅系统面板）等

---

### 1. 总体架构

工程延续模块 1 的“AppDelegate 装配 + AppModule 模块协议 + MainViewController 协调”的结构：

```text
AppDelegate
 ├─ PlaylistModule ── MusicLibraryScanner（后台线程）
 ├─ PlaybackModule ── AVPlayer（单实例）
 ├─ LyricsModule   ── LRCParser
 ├─ StatusBarModule / MediaCenterModule / SettingsModule（模块 5–7 占位）
 └─ MainViewController
      ├─ 顶部导入栏（标题、摘要、导入按钮、扫描指示器）
      ├─ 中部 NSTableView 歌单（歌曲 / 歌手 / 专辑 / 时长）
      ├─ 右侧 LyricsPanelView 歌词面板
      └─ 底部 PlayerBarView 播放栏
```

模块之间不直接互相调用界面控件，而是通过 `NotificationCenter` 广播状态，由 `MainViewController` 和 `LyricsModule` 订阅并更新 UI：

| 模块 | 依赖 | 主要输出 |
| --- | --- | --- |
| `PlaylistModule` | `MusicLibraryScanner`、`UserDefaults` | 曲目数组、来源文件夹、`ScanReport` |
| `PlaybackModule` | `AVPlayer`、`UserDefaults` | 播放状态、当前曲目、时间、循环模式、错误通知 |
| `LyricsModule` | `PlaybackModule` 的通知、`LRCParser`、`UserDefaults` | 歌词文档、当前歌词行、偏移值 |

启动顺序（`AppDelegate.applicationDidFinishLaunching`）：

1. 取出 Storyboard 自动创建的 `MainWindowController`；
2. 按 `playlist → playback → lyrics → statusBar → mediaCenter → settings` 依次 `bootstrap()`，保证 `LyricsModule` 订阅时播放器的周期时间观察器已安装；
3. 调用 `MainViewController.configure(playlist:playback:lyrics:)` 注入依赖、注册通知、同步初始状态并尝试恢复上次导入的文件夹。

---

### 2. 模块 2：本地文件夹导入与歌单

#### 2.1 文件与职责

| 文件 | 职责 |
| --- | --- |
| `LyricBar/Models/Track.swift` | 曲目只读模型：`fileURL`、`title`、`artist`、`album`、`duration`、`artworkData`、`lyricURL`；`Equatable` 仅比较 `fileURL`，避免比较较大的封面数据 |
| `LyricBar/Models/ArtworkCache.swift` | 用 `NSCache<NSURL, NSImage>` 缓存解码后的封面，`countLimit = 160`，降低表格滚动时的重复解码开销 |
| `LyricBar/Modules/Playlist/MusicLibraryScanner.swift` | 纯本地扫描器：目录校验、递归遍历、格式筛选、元数据/时长/封面读取、同名 LRC 索引 |
| `LyricBar/Modules/Playlist/PlaylistModule.swift` | 歌单状态入口：当前曲目、来源文件夹、最近报告、导入替换策略、上次文件夹持久化 |
| `LyricBar/App/UI/TrackTitleCellView.swift` | 歌单首列单元格：38pt 圆角封面（无封面为音符占位）+ 标题 |
| `LyricBar/App/MainViewController.swift` | 导入面板、扫描状态 UI、空状态、`NSTableView` 数据源/代理、点击行触发播放 |

#### 2.2 扫描流程

`MusicLibraryScanner.scan(folder:)` 用 `Task.detached(priority: .userInitiated)` 将扫描放到后台，避免阻塞主线程；返回 `MusicLibraryScanResult { tracks, report }`。

1. **目录校验**
   - 不存在或不是目录 → 抛出 `MusicLibraryError.folderNotFound`（“所选文件夹不存在或已被移动。”）
   - 不可读 → `folderUnreadable`（“没有权限读取所选文件夹…”）
2. **递归遍历**
   - `FileManager.enumerator(at:includingPropertiesForKeys:options:errorHandler:)`
   - `options = [.skipsHiddenFiles, .skipsPackageDescendants]`
   - 子目录读取失败时 `errorHandler` 返回 `true` 跳过该子目录继续扫描
   - 再次检查 `isRegularFile == true` 且 `isHidden != true`
3. **格式筛选**
   - 仅接受扩展名（不区分大小写）：`mp3`、`flac`、`m4a`（`supportedExtensions` 集合）
   - 无支持文件 → `noSupportedAudioFiles`
4. **稳定排序**
   - 对音频完整路径执行 `localizedStandardCompare`，保证同一目录多次导入顺序一致；子目录路径参与完整比较，因此子目录文件排在根目录文件之后符合自然路径顺序
5. **同名 LRC 索引（按目录缓存）**
   - 对每个音频所在目录构建 `LyricDirectoryIndex`，只扫描非隐藏 `.lrc` 文件
   - `exact[baseName]` 优先完全同名；`folded[lowercased]` 作为大小写不敏感兜底（适配大小写不敏感卷或大小写不一致的 LRC）
   - 例：`01_metadata.m4a` → `01_metadata.lrc`
6. **逐首读取元数据（`AVURLAsset` 异步 API）**
   - 时长：`try? await asset.load(.duration)`，失败或非正数记为 0，不阻止曲目进入歌单
   - 元数据：`try? await asset.load(.commonMetadata)`，遍历 `commonKey`：
     - `.commonKeyTitle` → 标题
     - `.commonKeyArtist` → 歌手
     - `.commonKeyAlbumName` → 专辑
     - `.commonKeyArtwork` → `dataValue` 作为 `artworkData`
   - 字符串值去首尾空白，空串视为缺失
   - 回退规则：标题为空 → 去扩展名的文件名（并计入 `metadataFallbackCount`）；歌手为空 → `未知歌手`；专辑为空 → `未知专辑`

#### 2.3 统计报告 `ScanReport`

| 字段 | 含义 |
| --- | --- |
| `folder` | 来源文件夹 URL |
| `audioFileCount` | 收录曲目数 |
| `lyricFileCount` | 匹配到同名 `.lrc` 的曲目数 |
| `artworkFileCount` | 读取到非空封面的曲目数 |
| `metadataFallbackCount` | 标题缺失、回退为文件名的曲目数 |
| `elapsed` | 扫描耗时（秒） |

导入完成后 `MainViewController` 输出 NSLog：

```text
[LyricBar] 歌单导入完成：3 首，带歌词 2 首，带封面 0 首，元数据回退 3 首，耗时 0.02s
```

并在顶部摘要显示“共 N 首歌曲 · M 首带歌词 · 文件夹名”。

#### 2.4 歌单替换策略与持久化

- `PlaylistModule.importFolder(_:)` 只有在扫描成功后才替换 `tracks`、`sourceFolder`、`lastReport`，并写入 `UserDefaults` 键 `library.lastFolderPath`；扫描失败抛出错误，原歌单与上次路径保持不变。
- 启动时 `MainViewController.restoreLastFolderIfNeeded()` 读取 `persistedFolderURL`（校验路径存在且为目录，不存在返回 `nil`），自动调用导入并 `setPlaylist`；恢复过程出错不弹窗（`showErrors: false`），只记录日志。
- 导入新歌单后 `PlaybackModule.setPlaylist(_:)` 停止当前播放并清空当前曲目，不自动起播，由用户点击歌曲决定。
- 启动恢复后 `MainViewController` 先刷新表格再显示；导入期间显示扫描指示器与“正在扫描音乐文件…”，并禁用导入按钮，避免重复导入。

#### 2.5 歌单表格

- 控件：`NSTableView` 放在 `NSScrollView` 中，`rowHeight = 56`，`usesAlternatingRowBackgroundColors = true`，单选，`style = .fullWidth`，首列自动拉伸，其余列可手动调整宽度。
- 列定义：
  - `title` 歌曲：自定义 `TrackTitleCellView`（38×38 圆角封面或音符占位 + 单行截断标题）
  - `artist` 歌手：次级文字颜色、单行截断、`toolTip` 显示完整内容
  - `album` 专辑：同上
  - `duration` 时长：等宽数字字体、右对齐，`PlayerBarView.formatTime` 显示 `m:ss`，未知时长显示 `--:--`
- 交互：`tableViewSelectionDidChange` 中忽略程序化同步选中（`isSyncingSelection`），用户选中某行即调用 `playbackModule.play(trackAt: selectedRow)`；播放模块切歌后通过通知反向同步表格选中行并滚动可见。
- 离线保证：扫描与元数据读取全部来自本地文件，`AVURLAsset` 只指向 `file://` URL；工程不包含任何网络请求代码。

---

### 3. 模块 3：音频播放控制（AVPlayer）

#### 3.1 核心状态

`PlaybackModule` 为 `@MainActor final class`，持有单个 `AVPlayer` 实例，向界面暴露只读状态：

| 属性 | 说明 |
| --- | --- |
| `tracks` | 当前歌单 |
| `currentIndex` | 当前曲目下标，无则 `nil` |
| `state` | `stopped` / `playing` / `paused` |
| `repeatMode` | `off` / `list` / `single`，默认 `.list` |
| `isCurrentItemFinished` | 当前曲目是否已自然播放到末尾并停止（用于再次播放时从头重播） |
| `currentTrack` / `currentTime` / `duration` / `volume` | 计算属性，时长优先取 `AVPlayerItem.duration`，无效时回退 `Track.duration` |

`bootstrap()` 初始化：`automaticallyWaitsToMinimizeStalling = false`（本地文件无需缓冲等待）、`actionAtItemEnd = .pause`、从 `UserDefaults` 恢复循环模式与音量（默认 0.8）、安装周期时间观察器。

#### 3.2 时间与切歌

- 周期观察器：`addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.2, timescale: 600), queue: .main)`，每 0.2 秒发送 `playbackTimeDidUpdate`（含 `currentTime`、`duration`），同时驱动进度条与歌词逐句切换；0.2 秒间隔在同步精度与 8 GB 低内存设备的 CPU 占用之间取平衡。
- `play(trackAt:)`：
  - 若点击的是当前曲目且已有 `AVPlayerItem`：播放中不做操作；暂停中调用 `resume()`；停止状态根据 `isCurrentItemFinished` 决定从头重播或继续。
  - 否则 `loadTrack(at:autoPlay: true)`。
- `loadTrack(at:autoPlay:)`：`playbackGeneration += 1` 生成代次、移除旧观察者、`currentIndex` 更新、创建 `AVPlayerItem(url:)`、安装状态/结束/失败观察者、`replaceCurrentItem`、广播 `trackDidChange` 与时间归零；`autoPlay` 为真时状态置 `playing` 并 `player.play()`。
- 代次 `playbackGeneration`：每次换歌递增，所有异步回调（KVO、seek 完成、播放结束）回到主线程后先比对代次，丢弃旧 `AVPlayerItem` 的迟到回调，避免快速切歌时状态串扰。

#### 3.3 播放、暂停、上一首、下一首、进度、音量

| 方法 | 行为 |
| --- | --- |
| `togglePlayPause()` | playing → `pause()`；paused → `resume()`；stopped 且有 item → `resume()`；无 item 且有曲目 → 从当前或第一首开始播放 |
| `pause()` | 仅当 playing 时执行 `player.pause()`，状态置 `paused`，广播状态与当前时间 |
| `resume()` | 无 item 时尝试加载并播放；`isCurrentItemFinished` 为真时先设 playing 再 `restartCurrentItemAndPlay()`；否则 `player.play()` 并广播 |
| `next()` | 手动下一首，`((currentIndex ?? -1) + 1) % count`，首尾循环，总是自动播放 |
| `previous()` | 手动上一首，`(index - 1 + count) % count`，无当前曲目时从第 0 首开始，首尾循环，总是自动播放 |
| `seek(to:)` | 仅在存在 `AVPlayerItem` 时生效；把目标时间钳制到 `[0, duration]`；若跳转位置早于末尾 0.05 秒以上则清除 `isCurrentItemFinished`；使用零容差 `seek(to:toleranceBefore:toleranceAfter:)`，完成回调校验代次后广播新时间 |
| `setVolume(_:)` | 钳制到 `[0, 1]`，立即写入 `player.volume` 并持久化到 `playback.volume`（拖动过程中即保存最终值） |
| `cycleRepeatMode()` / `setRepeatMode(_:)` | 按 `off → list → single → off` 循环；值变化时写入 `playback.repeatMode` 并广播 `playbackRepeatModeDidChange` |

`PlayerBarView.formatTime` 对秒数向下取整（如 1.8 秒显示 `0:01`）；拖动进度条时 `SeekSlider` 维护拖拽中状态，松手才回调 `onSeek`，避免拖动期间被 0.2 秒通知回弹。

#### 3.4 循环模式与“自然结束”语义

循环模式只影响**当前曲目自然播放结束**（`AVPlayerItemDidPlayToEndTime`）时的行为；手动上一首/下一首始终首尾循环。

| 模式 | 自然结束时的行为 |
| --- | --- |
| 列表循环 `.list`（默认） | 播放下标 `(index + 1) % count`，最后一首结束后回到第一首并继续播放 |
| 单曲循环 `.single` | 把当前 item seek 到 0，清除 `isCurrentItemFinished`，保持 playing 后继续调用 `player.play()` |
| 关闭循环 `.off` | 非最后一首：自动加载并播放下一首；最后一首：暂停、状态置 `stopped`、保留当前曲目与 `isCurrentItemFinished = true`，并把播放头 seek 到 0 后广播 `currentTime = 0`，保证界面进度归零 |

补充行为：`.off` 末曲停止后再次点击播放，`resume()` 检测到 `isCurrentItemFinished` 为真，会从 0 秒重播当前曲目；`setPlaylist` 后状态为 `stopped`、不自动选中曲目。

#### 3.5 错误处理

- `AVPlayerItem.status == .failed`：KVO 转为 `playbackDidFail` 通知；
- `AVPlayerItemFailedToPlayToEndTime`：同样转为 `playbackDidFail`；
- `handlePlaybackFailure` 暂停播放器、状态置 `stopped`、广播状态与携带 `NSError` 的失败通知；
- `MainViewController` 收到失败通知后 NSLog 记录并弹出 `NSAlert`：“无法播放这首歌…请确认文件完整且为 macOS 支持的音频编码。”

#### 3.6 通知一览

| 通知名 | userInfo 键 | 触发时机 |
| --- | --- | --- |
| `LyricBar.playback.trackDidChange` | `track`、`index` | 换歌、清空歌单 |
| `LyricBar.playback.stateDidChange` | `state`（字符串 rawValue） | 播放/暂停/停止状态变化 |
| `LyricBar.playback.timeDidUpdate` | `currentTime`、`duration` | 每 0.2 秒、暂停、seek、归零等 |
| `LyricBar.playback.repeatModeDidChange` | `repeatMode` | 循环模式变化 |
| `LyricBar.playback.didFail` | `error`（`NSError`） | 加载或播放失败 |

对应常量定义在 `PlaybackUserInfoKey` 中。

#### 3.7 持久化

| 键 | 读写位置 | 说明 |
| --- | --- | --- |
| `playback.repeatMode` | `PlaybackModule.bootstrap()` / `setRepeatMode` | 无法识别的值忽略并保持默认列表循环 |
| `playback.volume` | `bootstrap()` / `setVolume` | 无存储值时默认 0.8，读取时钳制 0…1 |

---

### 4. 模块 4：LRC 歌词解析与时间对齐

#### 4.1 `LRCParser` 解析规则

- 输入：LRC 文本或本地文件 URL；输出：按时间升序排列的 `[LyricLine]`，`LyricLine { time: TimeInterval, text: String }`。
- 时间标签正则：

  ```regex
  \[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]
  ```

  - 支持 `[mm:ss.xx]`、`[mm:ss.xxx]`、`[mm:ss]`、`[mm:ss:xx]` 以及三位分钟；
  - 小数部分位数决定权重：1 位 → 十分之一秒，2 位 → 百分之一秒，3 位 → 毫秒；
  - `[ti:...]`、`[ar:...]`、`[offset:...]` 等元数据标签不会命中该正则。
- 一行多个时间标签：每个时间标签都生成一条同文本歌词（用于副歌重复）。
- 歌词文本取最后一个时间标签之后的内容并去除首尾空白；只有时间标签没有文本的行丢弃。
- 相同时间戳（容差 0.0005 秒）的多行歌词（如原文与翻译）合并为一条，用 ` / ` 连接，避免只显示其中一行。
- 排序：先按时间升序，同时间按原文出现顺序稳定排序。
- 编码探测顺序：UTF-8 → GB18030（`0x80000632`）→ UTF-16 → UTF-16LE → UTF-16BE；解码后去除 UTF-8 BOM；文件不存在、为空或无法解码时安全返回空数组。
- 换行兼容：使用 `.newlines` 拆分，兼容 `\n`、`\r\n`、`\r`。

#### 4.2 `LyricsModule` 加载与对齐

- 依赖注入：`init(playback: PlaybackModule)`，`bootstrap()` 订阅播放器两个通知：
  - `playbackTrackDidChange` → `loadLyrics(for: track)`：取 `track.lyricURL`，调用 `LRCParser.lines(fromFileAt:)`，重置 `currentLineIndex`，广播 `lyricsDocumentDidChange`，并立即按当前播放时间定位一次；
  - `playbackTimeDidUpdate` → `update(playbackTime:)`。
- 定位算法：`lineIndex(atPlaybackTime:)` 使用二分查找，找到满足 `line.time <= effectiveTime + 0.0005` 的最大下标；无歌词、时间非有限或早于第一行（前奏）时返回 `nil`；超过最后一行时间后保持最后一行。
- 当前行变化才广播 `lyricsCurrentLineDidChange`（userInfo 含 `index`、可选 `text`），同一句内时间推进不触发 UI 刷新。

#### 4.3 歌词时间偏移（毫秒）

- 公式：

  ```text
  effectiveTime = playbackTime - offsetMilliseconds / 1000.0
  ```

- 语义：偏移为**正**时 `effectiveTime` 变小，歌词更晚命中 → 歌词**延后**出现（适合歌词比声音早的情况）；偏移为**负**时歌词**提前**出现。
- 范围：±60 000 ms，`setOffset` / `adjustOffset` 自动钳制；默认 0，持久化到 `lyrics.offsetMilliseconds`。
- 修改偏移后：写入 UserDefaults、广播 `lyricsOffsetDidChange`（含 `offsetMilliseconds`），并立即用当前播放时间重新定位，无需等待下一次 0.2 秒刷新。
- 界面：`LyricsPanelView` 底部显示“歌词偏移  −  0 ms  +  正值延后”，按钮每次调整 ±100 ms。

#### 4.4 通知一览

| 通知名 | userInfo 键 | 触发时机 |
| --- | --- | --- |
| `LyricBar.lyrics.documentDidChange` | `hasLyrics`、`lineCount` | 切歌加载/清空歌词 |
| `LyricBar.lyrics.currentLineDidChange` | `index`（无当前行为 -1）、`text` | 当前高亮行变化 |
| `LyricBar.lyrics.offsetDidChange` | `offsetMilliseconds` | 偏移值变化 |

对应常量定义在 `LyricsUserInfoKey` 中。

#### 4.5 歌词面板 UI

- 右侧固定宽 330pt，顶部标题“歌词”，旁边状态文案：有歌词时“同名 LRC · N 行”，无歌词时“未找到同名 .lrc”。
- 中部为不可编辑歌词列表：当前行蓝色加粗，其余行次级灰色；切句时自动滚动到当前行附近；列表操作中置位 `isScrollingProgrammatically` 防止滚动回调干扰。
- 无歌词空状态：“未找到同名 LRC / 将同名 .lrc 文件放在歌曲同一文件夹 / 例如：C_无歌词.lrc”。
- 底部偏移控件始终可用，便于提前调整。

---

### 5. 主界面结构与交互

- 主窗口内容尺寸约 1040×708（由模块 1 的 Storyboard / `MainWindowController` 决定）：
  - 顶部栏高 64pt：标题“LyricBar”、摘要标签、扫描指示器、右侧“导入文件夹”按钮；
  - 底部播放栏高 104pt：封面（52pt）、曲名与“歌手 · 专辑”、上一首、播放/暂停（蓝色圆形）、下一首、循环模式图标与文案、进度条与时间、音量图标与滑块；
  - 中部：左侧歌单表格占剩余宽度，右侧歌词面板固定 330pt，之间为分隔线。
- 导入按钮与空状态“选择音乐文件夹”都弹出 `NSOpenPanel`：只能选目录、不可多选、不显示隐藏文件、默认定位到上次文件夹或用户“音乐”目录；有窗口时以 sheet 方式弹出。
- 所有 `MainViewController` 通知回调与播放/歌词模块 API 调用都在 `@MainActor` 上执行；通知 block 内通过 `Task { @MainActor in ... }` 切回主线程。

---

### 6. 低内存与性能适配（Intel 8 GB）

1. 扫描放到 `Task.detached` 后台串行执行，逐首 `await` 读取元数据，内存中只保留必要模型与封面原始 Data。
2. 同名 LRC 按目录建立索引并缓存，避免每首歌都重新列举同一目录。
3. 封面使用 `NSCache`（`countLimit = 160`）按需解码缓存，表格单元格复用；`Track` 相等比较只比 URL，不比较封面 Data。
4. 播放器只有一个 `AVPlayer`，周期观察器间隔 0.2 秒，未使用高频 timer。
5. 工程无第三方二进制依赖；自测脚本编译参数 `-jobs 2` 限制并行编译；验证过程中只运行单个 App 实例。
6. 关闭主窗口不退出应用（模块 5 状态栏常驻预留）；测试完成后结束验证实例，避免后台进程残留。

---

### 7. macOS 13 兼容与黑苹果环境标注

#### 7.1 API 版本控制

- 部署目标：`macOS 13.0`；编译器目标 `x86_64-apple-macos13.0`。
- 只使用 macOS 13 可用的 API：
  - `AVURLAsset.load(_:)` 系列 async API（macOS 12+）；
  - `NSImage(systemSymbolName:accessibilityDescription:)`（macOS 11+）；
  - `NSTableView.style = .fullWidth`（macOS 11+）；
  - `NSOpenPanel.beginSheetModal(for:completionHandler:)` 等传统 AppKit API；
  - 避开了 `NSViewController.loadViewIfNeeded()` 等 macOS 14 才提供的便捷方法，改为直接访问 `view` 触发布局。
- 所有代码均通过 Xcode 15.2 / Swift 5.9.2 在 `x86_64-apple-macos13.0` 下编译（0 error / 0 warning）。

#### 7.2 黑苹果（Hackintosh）/ 环境独有问题标注

以下为需要留意的环境因素，当前代码按系统标准行为处理，未强行假设与正版 Mac 完全一致：

| 场景 | 可能表现 | 代码 / 排查说明 |
| --- | --- | --- |
| 声卡 / AppleALC / layout-id 配置异常 | AVPlayer 播放进度推进但无声、爆音或输出设备异常 | 应用不做音频驱动绕过；请检查“系统设置 → 声音”输出设备与声卡注入。代码仅通过系统音频栈播放 |
| 部分编码解码能力差异 | FLAC / 高规格音频在个别机型无法解码或加载失败 | `AVPlayerItem` 状态 KVO 与失败通知会转为 `playbackDidFail` 弹窗；列表仍保留元数据（`AVURLAsset` 能读取多少读多少，失败回退占位） |
| 音频输出设备切换 | 播放中切换输出可能短暂停顿或中断 | 未使用自定义 AudioUnit；如遇中断可重新点击播放。`timeObserver` 每 0.2 秒刷新，恢复正常后界面自动跟上 |
| 文件夹权限 / TCC | 个别系统或受保护目录提示不可读 | 使用 `NSOpenPanel` 让用户主动选择，降低权限问题；`isReadableFile` 失败抛出 `folderUnreadable` 并弹窗；不启用 App Sandbox（本地 ad-hoc 签名） |
| 自定义状态栏 / 媒体中心 | 本阶段未使用 `NSStatusItem` 与 MediaPlayer | 模块 5 / 6 尚未接入，不存在状态栏图标被刘海/菜单栏工具遮挡或媒体键冲突问题；后续接入时需单独在真机验证 |
| 本机 Swift 5.9.2 `-Onone` 异步入口挂起 | 命令行自测程序在 `-Onone` 的 `@main async` 下静默挂起 | 经最小复现确认与业务代码无关；自测脚本改用 `-O` 编译并带 90 秒 watchdog。真实 App 的 Debug（`-Onone`）在 NSApplication 下运行正常，已通过界面验证 |
| 屏幕坐标与自动化权限 | CGEvent 坐标点击在窗口最小化、未激活或权限未授予时无效 | 验证时先取消最小化、激活应用、确认 AX 状态，再结合 `AXPress` 操作按钮；坐标为当前窗口位置（254,76,1040×708）下的取值，窗口移动后需重新枚举 |

---

### 8. 已知限制与后续接口预留

1. 模块 5（状态栏实时歌词）、模块 6（`MPNowPlayingInfoCenter` 与媒体按键）、模块 7（设置窗口）当前仍为占位类，不参与本轮验证；`Track.artworkData` 已保留原始封面数据，后续模块 6 可直接复用。
2. LRC 解析覆盖常见标准格式；带 `[offset:...]` 元数据标签的 LRC 文件目前不自动应用其内置偏移（会忽略该标签），可在界面用毫秒偏移控件手动修正。
3. 扫描仅识别 `.mp3`、`.flac`、`.m4a`，其他格式不会进入歌单。
4. 程序不做音频转码，实际解码能力取决于 macOS 系统 `AVFoundation`。
5. 歌单顺序按完整路径自然排序，子目录文件可能排在根目录文件之后；暂不支持自定义排序或拖拽排序。
6. 当前场景下 `PlayerBarView`、`LyricsPanelView` 的个别状态字段（如 `isTransportEnabled`、`configureTransportButton` 的 `size` 参数）尚未参与逻辑，属于界面实现的清洁点，不影响功能与构建。


---

<a id="part-4"></a>

# 第 4 部分：模块 2–4 开发日志

> 来源：`docs/模块2-4开发日志.md`

## LyricBar 模块 2–4 开发日志

- 日期：2026-12-19
- 阶段目标：在模块 1 脚手架基础上完成模块 2（本地文件夹导入与歌单）、模块 3（AVPlayer 播放控制）、模块 4（LRC 歌词解析与时间对齐）
- 开发环境：macOS 13.7.8（22H730），Intel x86_64（十代 i5 / 8 GB 内存），Xcode 15.2，Swift 5.9.2（swiftlang-5.9.2.2.56 clang-1500.1.0.2.5）
- 工程根目录：`/Users/dodo-effort/Doubao/chats/2026-12-19/new-chat-3/LyricBar`

---

### 1. 阶段开始状态

- 模块 1 已完成：`LyricBar.xcodeproj`、共享 scheme `LyricBar`、Bundle ID `com.lyricbar.local`、部署目标 macOS 13.0、无沙盒、`CODE_SIGN_IDENTITY = "-"`、`CODE_SIGN_STYLE = Manual`；`Main.storyboard` 与 `AppDelegate` / `MainWindowController` / `MainViewController` 可编译启动。
- 模块 2–7 的模块文件仍为占位实现；`MainViewController` 只有空状态占位。

### 2. 实现过程（按依赖顺序推进）

#### 2.1 数据模型与模块 2

- 新增 `Models/Track.swift`：只读曲目模型，包含 `fileURL / title / artist / album / duration / artworkData / lyricURL`；`Equatable` 只比较 `fileURL`；提供 `unknownArtist = "未知歌手"`、`unknownAlbum = "未知专辑"` 常量。
- 新增 `Models/ArtworkCache.swift`：基于 `NSCache<NSURL, NSImage>`，`countLimit = 160`。
- 新增 `Modules/Playlist/MusicLibraryScanner.swift`：
  - `Task.detached(priority: .userInitiated)` 后台扫描；
  - 递归遍历并跳过隐藏文件、包目录；
  - 仅收录 `mp3 / flac / m4a`；
  - 按完整路径 `localizedStandardCompare` 排序；
  - 按目录构建 LRC 索引（精确同名优先、忽略大小写兜底）；
  - `AVURLAsset` 异步读取时长、`commonMetadata` 的标题/歌手/专辑/封面；
  - 标题缺失回退文件名，歌手/专辑缺失使用默认值；
  - 错误枚举：`folderNotFound`、`folderUnreadable`、`noSupportedAudioFiles`；
  - 输出 `MusicLibraryScanResult { tracks, report }`，`ScanReport` 记录曲目数、带歌词数、带封面数、元数据回退数、耗时。
- 新增 `Modules/Playlist/PlaylistModule.swift`：持有 `tracks / sourceFolder / lastReport`；`importFolder` 成功后才替换状态并写入 `library.lastFolderPath`，失败保留原歌单；提供 `persistedFolderURL` 校验上次文件夹仍然存在。
- 新增 `App/UI/TrackTitleCellView.swift`：歌单首列 38pt 圆角封面/音符占位 + 标题，单元格复用。

#### 2.2 模块 3：AVPlayer 播放控制

- 重写 `Modules/Playback/PlaybackModule.swift`：
  - 单 `AVPlayer` 实例；`@MainActor`；`automaticallyWaitsToMinimizeStalling = false`；`actionAtItemEnd = .pause`；
  - `PlaybackState`（stopped / playing / paused）与 `RepeatMode`（off / list / single，默认 list）；
  - 0.2 秒 `addPeriodicTimeObserver` 广播时间；
  - `play(trackAt:) / togglePlayPause() / pause() / resume() / next() / previous() / seek(to:) / setVolume(_:) / cycleRepeatMode() / setRepeatMode(_:) / setPlaylist(_:)`；
  - `playbackGeneration` 代次校验，丢弃旧 item 迟到的结束/KVO/seek 回调；
  - KVO 监听 `AVPlayerItem.status == .failed`，通知中心监听 `AVPlayerItemDidPlayToEndTime` 与 `AVPlayerItemFailedToPlayToEndTime`；
  - 音量（默认 0.8）与循环模式持久化到 `playback.volume`、`playback.repeatMode`；
  - 定义 5 个播放通知与 `PlaybackUserInfoKey`。
- 针对“关闭循环且最后一首自然结束”的语义做补充：停止后把当前 item seek 到 0 并广播 `currentTime = 0`，避免界面进度停在末尾；同时保留 `isCurrentItemFinished = true`，使再次点击播放从头重播。
- 新增 `App/UI/PlayerBarView.swift`：封面占位、曲名/歌手专辑、上一首、圆形播放/暂停、下一首、循环按钮、`SeekSlider` 进度条、时间标签、音量滑块；松手才提交 seek，避免拖动期间回弹。

#### 2.3 模块 4：LRC 解析与歌词对齐

- 新增 `Modules/Lyrics/LRCParser.swift`：
  - `LyricLine { time, text }`；
  - 时间标签正则 `\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]`，支持 1–3 位小数与冒号小数格式；
  - 支持一行多时间标签、同时间戳合并（用 ` / ` 连接）、忽略元数据标签、丢弃无文本行；
  - 编码回退：UTF-8 → GB18030 → UTF-16 → UTF-16LE → UTF-16BE，去 BOM；
  - 文件不存在或无有效内容返回空数组。
- 新增 `Modules/Lyrics/LyricsModule.swift`：
  - 订阅 `playbackTrackDidChange` 自动加载 `track.lyricURL`；
  - 订阅 `playbackTimeDidUpdate`，二分查找命中“不晚于 `playbackTime - offset/1000`”的最后一行；
  - 仅当前行变化时发送 `lyricsCurrentLineDidChange`；
  - 偏移默认 0、范围 ±60 000 ms、持久化 `lyrics.offsetMilliseconds`；`setOffset` 后立即重新定位；
  - 定义 3 个歌词通知与 `LyricsUserInfoKey`。
- 新增 `App/UI/LyricsPanelView.swift`：歌词标题与“同名 LRC · N 行”/“未找到同名 .lrc”状态、不可编辑歌词列表、当前行蓝色加粗与自动滚动、无歌词占位、底部 `− / +` 偏移控件（每次 ±100 ms，“正值延后”）。

#### 2.4 主界面接入

- 重写 `App/MainViewController.swift`：
  - 顶部导入栏、左侧歌单 `NSTableView`、右侧歌词面板、底部播放栏自动布局；
  - `NSOpenPanel` 选择文件夹（仅目录、单选、不显示隐藏文件、sheet 弹出）；
  - 启动时恢复 `persistedFolderURL`；导入成功调用 `playbackModule.setPlaylist` 并刷新；
  - 表格 4 列：歌曲（自定义封面+标题）、歌手、专辑、时长；点击行调用 `playbackModule.play(trackAt:)`；
  - 订阅播放 5 个通知、歌词 3 个通知，把状态同步到播放栏、歌词面板和表格选中行；
  - 播放失败弹窗提示；导入失败仅在用户主动导入时弹窗，自动恢复失败仅记日志。
- 更新 `App/AppDelegate.swift`：新增 `lyricsModule = LyricsModule(playback: playbackModule)`，启动时按 playlist → playback → lyrics → 其余顺序 bootstrap，随后注入三个模块到主界面。
- 更新 `Models/ArtworkCache.swift`、`LyricBar.xcodeproj/project.pbxproj`，把新增源文件加入编译目标。

### 3. 构建与编译记录

#### 3.1 Debug 构建命令

```bash
cd /Users/dodo-effort/Doubao/chats/2026-12-19/new-chat-3/LyricBar
xcodebuild \
  -project LyricBar.xcodeproj \
  -scheme LyricBar \
  -configuration Debug \
  -derivedDataPath /tmp/LyricBarDerivedData \
  -jobs 2 \
  build
```

- 最终结果：`** BUILD SUCCEEDED **`，0 error / 0 warning。
- 完整日志：`docs/logs/build-debug-2026-12-19.log`（94 行，含构建结束标记）。
- 产物：`/tmp/LyricBarDerivedData/Build/Products/Debug/LyricBar.app`。
- 说明：为 `PlaybackModule` 补上“关闭循环末曲结束后播放头归零 seek”后重新执行了上述完整 Debug 构建，之后才进行自测与真实 App 运行验证。

#### 3.2 构建过程中处理的问题

1. **`MainViewController` 在 macOS 13 下不能用 `loadViewIfNeeded()`**：改为在 `configure` 中直接访问 `_ = view` 触发布局加载。
2. **模块 3 补充改动后需要重编译**：关闭循环末曲归零逻辑加入 `PlaybackModule.handleItemDidEnd` 后重新完整构建，确认 0 warning。
3. 其余增量开发中通过 `xcodebuild` 日志做小步修复，未大面积重写已有模块 1 的文件；最终构建日志中没有 error/warning 记录。

### 4. 独立自测程序与挂起问题定位

#### 4.1 自测程序设计

- 新增 `Scripts/SelfTest/SelfTestMain.swift`：使用纯 Swift 命令行程序直接编译项目源文件（`AppModule.swift`、`Track.swift`、`PlaybackModule.swift`、`MusicLibraryScanner.swift`、`PlaylistModule.swift`、`LRCParser.swift`、`LyricsModule.swift`），不依赖 XCTest 与 Xcode 界面。
- 新增 `Scripts/run_self_test.sh`：
  - 编译参数：`swiftc -target x86_64-apple-macos13.0 -swift-version 5 -parse-as-library -O`，链接 `AVFoundation`、`Foundation`；
  - 运行后把输出重定向到日志文件；
  - 90 秒 watchdog，超时 `kill -9`，避免无限挂起；
  - 支持第 1 个位置参数为日志路径，后续参数 `1|2|3|4` 只跑对应分组，`--reuse-fixtures` 复用已有测试素材；
  - 已 `chmod +x`。
- 测试素材生成在 `/tmp/LyricBarSelfTestFixtures`，全部为脚本离线生成：
  - `MusicLibrary/01_metadata.m4a`：用 Python 写 WAV，`AVAssetExportSession`（`AVAssetExportPresetAppleM4A`）导出，并写入 iTunes 元数据 `©nam / ©art / ©alb / covr`（标题“测试歌曲”、歌手“测试歌手”、专辑“测试专辑”、68 字节 PNG 封面），约 1.8 秒；
  - `MusicLibrary/Sub/02_second.flac`：`afconvert -f flac -d flac` 生成，约 1.5 秒，无元数据；
  - `MusicLibrary/03_third.mp3`：手写 417 字节静音 MP3 帧合成，约 1.3 秒，无元数据；
  - 三首均配同名 `.lrc`；
  - 隐藏文件 `.hidden.mp3`、不支持文件 `notes.txt`、空目录 `EmptyFolder`；
  - `LRC/alignment.lrc`（`[00:01.00] 第一句`、`[00:03.50] 第二句`、`[00:05.123] 第三句`）、`LRC/gb18030.lrc`（GB18030 编码）、UTF-8 BOM 与 CRLF 样例等。
- 测试分组：
  1. `LRCTests`（23 项）：标准 LRC、多时间标签、同时间戳合并、小数位、冒号小数、BOM/CRLF、GB18030、缺失文件等；
  2. `LyricsModuleTests`（29 项）：自动加载、前奏无行、逐句边界、±500 ms 偏移、范围钳制与持久化、通知触发、无歌词清空；
  3. `ScannerTests`（33 项）：递归扫描、格式筛选、隐藏/不支持文件过滤、稳定排序、元数据/回退/封面/时长、同名 LRC、报告统计、错误枚举、`PlaylistModule` 导入与失败保留、上次文件夹持久化；
  4. `PlaybackTests`（25 项）：真实 `AVPlayer` 播放/暂停/恢复、暂停中 seek、手动切歌首尾回绕、列表/单曲/关闭循环、关闭循环末曲停止并归零、停止后再次播放、关闭循环非末曲自动前进、音量与循环模式持久化、缺失文件触发 `playbackDidFail`、合成 MP3 可起播。

#### 4.2 问题：自测程序在 `-Onone` 下静默卡死

- 现象：首轮自测使用 `-Onone` 编译，运行到“曲目按路径自然顺序稳定排列”最后一条输出后无进展、无输出、进程不退出。
- 定位过程：
  1. 用 `sample <pid>` 采样，主线程停在 `CFRunLoop` 空转，没有 Swift 并发 worker 活动；
  2. 将问题缩小到最小复现：Swift 5.9.2 在 `-Onone` + `@main async`（主线程隔离 Task）+ 元组 `map` / `Dictionary` 组合时静默挂起；
  3. 同一段逻辑改成同步 `main()` 或使用 `-O` 编译均正常；最小复现中甚至纯 Foundation 的 `a.sorted { localizedStandardCompare }.map { ($0, 1) }` 在 `-Onone` 的 async main 下也会挂住；
  4. 结论：这是本机 Swift 5.9.2 编译器/运行时在 `-Onone` 下对该语言组合的行为，与 LyricBar 业务代码无关。
- 处理：
  - `Scripts/run_self_test.sh` 改为 `-O` 编译，并在脚本注释中记录原因；
  - 保留 watchdog 作为兜底；
  - 额外验证真实 App 的 Debug（`-Onone`）版本在 `NSApplication` 生命周期下不存在该挂起，可正常启动、扫描、播放与更新歌词；
  - 临时最小复现文件留在 `/tmp/mini_*.swift`，未加入项目。

#### 4.3 自测最终结果

- 命令：

  ```bash
  cd /Users/dodo-effort/Doubao/chats/2026-12-19/new-chat-3/LyricBar
  ./Scripts/run_self_test.sh docs/logs/self-test-2026-12-19.log
  ```

- 输出：`自测完成：110 项通过，0 项失败`（23 + 29 + 33 + 25 = 110）。
- 完整 PASS/INFO 明细：`docs/logs/self-test-2026-12-19.log`。
- 清理：自测中的临时 trace 调试方法与调用已移除；保留 `--reuse-fixtures` 与分组参数便于后续回归。

### 5. 真实 App 运行与界面验证

#### 5.1 验证方法

- 以文件读写 + 终端为主：
  - 通过 `defaults write com.lyricbar.local library.lastFolderPath ...` 注入测试文件夹，触发启动自动恢复；
  - 直接运行 `LyricBar.app/Contents/MacOS/LyricBar`，把 NSLog 重定向到 `/tmp/lyricbar-app-ui.log`；
  - 用 `screencapture -l <windowID>` 截图，再用 Read 工具读取图像；
  - 用 `osascript` + System Events（Accessibility API）读取按钮描述、静态文字、滑块位置/值，并用 `AXPress` 操作按钮；
  - 由于 System Events 的 `click at` 点击 `NSTableView` 行不生效，编写并编译了临时工具 `/tmp/click`（CGEvent 真实鼠标点击：x y）和 `/tmp/drag`（CGEvent 拖动：x1 y1 x2 y2）。
- 测试素材：
  - 短素材 `/tmp/LyricBarSelfTestFixtures/MusicLibrary`（3 首，带封面 1 首，带歌词 3 首）；
  - 长时长 UI 素材 `/tmp/LyricBarUiFixtures`：
    - `A_长夜.flac`（12 秒）+ `A_长夜.lrc`（8 行：0.5 / 1.8 / 3.1 / 4.4 / 5.7 / 7.0 / 8.3 / 9.6 秒，文本依次为“夜色落在窗台 / 风把旧歌轻轻翻开 / 第三句是当前高亮 / 时间继续往前走 / 第五句用来验证滚动 / 第六句 / 第七句 / 第八句”）；
    - `B_慢歌.flac`（9 秒）+ `B_慢歌.lrc`（2 行：0.6 / 3.0 秒）；
    - `C_无歌词.flac`（8 秒，无 LRC）。

#### 5.2 实际验证发现与处理

1. **短素材启动验证**：自动导入日志 `歌单导入完成：3 首，带歌词 3 首，带封面 1 首，元数据回退 2 首，耗时 0.02s`；截图确认顶部统计、四列歌单、封面缩略图、空歌词占位与底部播放栏正常显示。
2. **长素材启动验证**：单实例启动日志 `歌单导入完成：3 首，带歌词 2 首，带封面 0 首，元数据回退 3 首，耗时 0.03s`；表格显示 A/B/C 三首、时长 0:12 / 0:09 / 0:08。
3. **点击表格行**：System Events 的 `click at` 不能触发 `NSTableView` 选中；改用 `/tmp/click 600 225`（CGEvent）后行 1 蓝色选中并开始播放，播放栏显示“A_长夜 / 未知歌手 · 未知专辑”、封面占位、暂停图标与进度条；歌词面板标题变为“同名 LRC · 8 行”。
4. **真实播放中的歌词逐句高亮**：A_长夜播放到约 2 秒时第二句“风把旧歌轻轻翻开”蓝色加粗高亮；seek 到约 6.8 秒时“第六句”高亮（见 `docs/images/01-playing-lyrics.png`），证明“AVPlayer 周期时间 → LyricsModule 二分定位 → 通知 → LyricsPanelView 高亮”链路在真实 App 中闭环工作。
5. **无歌词占位**：选中 C_无歌词后右侧显示“未找到同名 LRC / 将同名 .lrc 文件放在歌曲同一文件夹 / 例如：C_无歌词.lrc”（见 `docs/images/02-no-lyrics-placeholder.png`）。
6. **验证脚本中途的异常**：
   - 早期一次缺少 `activate` 的坐标点击脚本未命中按钮，截图出现“暂停文件实际仍在播放”的时序错位；后续统一先激活应用、取消最小化并用 AX 读取状态确认每一步；
   - 后续一次点击表格行无效，排查发现主窗口处于最小化状态（`AXMinimized = true`，`winlist` 无窗口输出）；用 AX 将 `AXMinimized` 置为 `false` 并激活后恢复，点击立即生效。此现象属于验证操作状态问题，非应用缺陷，已记录在测试报告；
   - `System Events` 对 `NSSlider` 读取到内部值为秒（播放进度）与 0…1（音量），与界面显示一致；
   - 两个 LyricBar 实例曾同时存在造成窗口干扰；之后清理旧进程再单实例启动，最终清理时确认无残留进程。
7. **紧凑的最终 UI 交互验证**（同一窗口，AXPress + CGEvent，已写入 `docs/logs/ui-verification-2026-12-19.log`）：
   - 播放/暂停：暂停态 0:01 → 点击“播放” 0.9 秒后 0:02 且按钮描述变为“暂停” → 点击“暂停”后 0.4 秒与再 0.7 秒均为 0:02，按钮描述回到“播放”；
   - 上一首/下一首：时长 0:09（B）→ 下一首 0:08（C）→ 下一首 0:12（A，末尾回绕）→ 上一首 0:08（C，开头回绕），完整文本确认 C_无歌词与无歌词占位；
   - 循环模式：列表循环 → 单曲循环 → 关闭循环 → 列表循环，界面文案与按钮描述同步；
   - 歌词偏移：0 → +100 ms → 0 → −100 ms → 0，并验证 `lyrics.offsetMilliseconds` 写入 100 后恢复 0；
   - 进度条：点击进度条约 50% 处，进度由 0:01 变为 0:06~0:07（AX 值由约 1.07 变为 6.8，暂停后 6.13），暂停状态下歌词仍定位到第六句；
   - 音量：滑块由 0.1 点至约 75.8%，`playback.volume` 写为 `0.7580645`；再点至约 16.1%，写为 `0.1612903`，播放进度不受影响；
   - 循环模式与偏移持久化：点击后 `defaults read` 读得 `repeatMode=single`、`offset=100`，恢复后为 `list`、`0`。
8. **验证后清理**：结束 PID 45072 的测试实例并确认无 LyricBar 进程；删除测试写入的 `library.lastFolderPath`、`playback.repeatMode`、`playback.volume`、`lyrics.offsetMilliseconds`，仅保留模块 1 的窗口位置记忆 `NSWindow Frame LyricBar.MainWindow`。下次启动回到首次使用的空状态。

### 6. 文档与日志产出

| 文件 | 内容 |
| --- | --- |
| `README.md` | 更新为模块 1–4 完成状态：功能、目录、构建/运行、使用说明、自测命令、持久化键、限制与黑苹果提示 |
| `docs/模块2-4设计与实现.md` | 架构、三大模块数据结构与流程、循环与偏移语义、通知、界面、低内存适配、macOS 13/黑苹果兼容标注、已知限制 |
| `docs/模块2-4测试与验证报告.md` | 构建、110 项自测分组与结果、真实 App UI 验证矩阵、截图索引、未覆盖项与结论 |
| `docs/模块2-4开发日志.md` | 本文档：实现顺序、构建、问题定位与修复、验证与清理记录 |
| `docs/logs/build-debug-2026-12-19.log` | Debug 完整 xcodebuild 日志（BUILD SUCCEEDED） |
| `docs/logs/self-test-2026-12-19.log` | 110 项自测完整输出 |
| `docs/logs/ui-verification-2026-12-19.log` | 真实 App 界面交互验证原始记录摘录 |
| `docs/images/01-playing-lyrics.png` | A_长夜播放至约 0:07 时第六句歌词高亮截图 |
| `docs/images/02-no-lyrics-placeholder.png` | C_无歌词暂停状态与无歌词占位截图 |

### 7. 后续事项

- 按既定顺序进入模块 5（`NSStatusItem` 状态栏实时歌词与菜单）、模块 6（`MPNowPlayingInfoCenter` 与媒体按键）、模块 7（设置面板）。
- 模块 5 可直接订阅 `lyricsCurrentLineDidChange`、`playbackTrackDidChange`、`playbackStateDidChange`；模块 6 可直接复用 `Track.artworkData` 与 `PlaybackModule` 状态；届时需在真机 / 黑苹果上另行验证菜单栏图标与媒体键行为。
- 模块 7 的设置项（主题色、歌词偏移、循环模式、状态栏文字样式）当前偏移与循环模式已有底层读写接口（`LyricsModule.setOffset`、`PlaybackModule.setRepeatMode`），可直接复用。


---

<a id="part-5"></a>

# 第 5 部分：模块 2–4 测试与验证报告

> 来源：`docs/模块2-4测试与验证报告.md`

## LyricBar 模块 2–4 测试与验证报告

- 报告日期：2026-12-19
- 测试对象：LyricBar 模块 2（本地文件夹导入与歌单）、模块 3（AVPlayer 播放控制）、模块 4（LRC 解析与时间对齐）
- 结论：**Debug 构建通过（0 error / 0 warning）；独立自测 110 项全部通过；真实 App 成功启动、自动恢复歌单，并完成播放/暂停、切歌、循环、进度跳转、音量、歌词高亮、无歌词占位、偏移与持久化的界面交互验证。**
- 说明：本轮未接入模块 5–7（状态栏、系统媒体中心、设置面板），不在测试范围内。

---

### 1. 环境与方法

| 项目 | 内容 |
| --- | --- |
| 机器 / 系统 | Intel x86_64（十代 i5 / 8 GB），macOS 13.7.8（22H730） |
| 工具链 | Xcode 15.2，Swift 5.9.2 |
| 构建配置 | Debug，`x86_64-apple-macos13.0`，`-jobs 2`，无沙盒，ad-hoc 签名 |
| 验证手段 | 终端命令 + 文件读写为主；`xcodebuild` 构建日志；独立 Swift 自测程序；真实 App 进程 + NSLog 日志；`screencapture -l` 截图；`osascript` / System Events Accessibility 读取与 `AXPress`；CGEvent 坐标点击工具 `/tmp/click` |
| 测试素材 | 自测素材 `/tmp/LyricBarSelfTestFixtures`（合成 m4a/flac/mp3、多编码 LRC、隐藏与不支持文件）；界面素材 `/tmp/LyricBarUiFixtures`（12s / 9s / 8s 合成静音 FLAC，2 首带 LRC、1 首无 LRC） |

---

### 2. 构建验证

```bash
cd /Users/dodo-effort/Doubao/chats/2026-12-19/new-chat-3/LyricBar
xcodebuild -project LyricBar.xcodeproj -scheme LyricBar -configuration Debug \
  -derivedDataPath /tmp/LyricBarDerivedData -jobs 2 build
```

- 结果：`** BUILD SUCCEEDED **`
- 编译日志 error / warning 数量：0 / 0
- 完整日志：`docs/logs/build-debug-2026-12-19.log`
- 产物：`/tmp/LyricBarDerivedData/Build/Products/Debug/LyricBar.app`

---

### 3. 独立自测（110 项）

#### 3.1 运行方式

```bash
./Scripts/run_self_test.sh docs/logs/self-test-2026-12-19.log
```

脚本用 `swiftc -O` 编译独立自测程序，运行时带 90 秒 watchdog；完整日志写入 `docs/logs/self-test-2026-12-19.log`。

> 编译器备注：本机 Swift 5.9.2 在 `-Onone` + `@main async` + 主线程隔离 Task 的特定组合下会静默挂起（已做最小复现，纯 Foundation 代码亦可复现）。自测脚本因此改用 `-O`；真实 App 的 Debug（`-Onone`）版本在 `NSApplication` 下运行正常，详见开发日志第 4.2 节。

#### 3.2 分组结果

| 分组 | 内容 | 通过项 |
| --- | --- | --- |
| 1. LRCParser | 标准 LRC 解析、时间格式、多标签、合并、编码回退 | 23 |
| 2. LyricsModule | 自动加载、逐句边界、偏移、钳制、持久化、通知 | 29 |
| 3. MusicLibraryScanner / PlaylistModule | 扫描、筛选、元数据、封面、LRC 匹配、错误与持久化 | 33 |
| 4. PlaybackModule | 真实 AVPlayer 播放控制、切歌、循环、失败处理 | 25 |
| **合计** | | **110 通过 / 0 失败** |

#### 3.3 关键覆盖点

- **LRC**：`[mm:ss.xx]`、`[mm:ss.xxx]`、`[mm:ss]`、`[mm:ss:xx]`、一位小数、一行多时间标签、同时间戳合并为 `原文 / 译文`、忽略元数据标签、UTF-8 BOM、CRLF、GB18030 中文、文件不存在返回空。
- **歌词对齐**：`0.99s` 前奏无当前行；`1.00s` 命中第 1 行；`3.499s` 仍为第 1 行、`3.50s` 命中第 2 行；`5.122s → 5.123s` 命中第 3 行；超出最后一行保持最后一行；+500 ms 时 1.49s 尚未出现、1.50s 命中第 1 行；−500 ms 时 0.50s 提前命中；偏移持久化与 ±60000 ms 钳制；仅当前行变化才发通知；无同名 LRC 时清空。
- **歌单导入**：递归扫描到 3 首（m4a / flac / mp3 各 1）；只收录支持格式；忽略 `.hidden.mp3` 与 `notes.txt`；按路径自然排序；m4a 标题/歌手/专辑与 68 字节 PNG 封面读取成功且时长约 1.8s；flac、mp3 缺失元数据回退；子目录 flac 匹配同目录同名 LRC；报告统计（3 / 3 / 1 / 2）与耗时；空目录抛 `noSupportedAudioFiles`、不存在目录抛 `folderNotFound`；导入失败保留原歌单与上次文件夹。
- **播放控制（真实 AVPlayer）**：`setPlaylist` 后 stopped 且不自动选中；`togglePlayPause` 起播第 1 首；暂停 0.4 秒时间基本不前进；恢复继续推进；seek 到目标时间；`next/previous` 首尾回绕；列表循环末曲自动回第 1 首；单曲循环重播并保持播放；关闭循环末曲停止并把播放头归零、再次播放从头重播；关闭循环非末曲自动下一首；音量 0.33 生效；循环模式与音量从 UserDefaults 恢复；缺失文件触发 `playbackDidFail` 并回到 stopped；合成 MP3 可被 AVPlayer 正常起播。

---

### 4. 真实 App 运行与界面验证

#### 4.1 启动与自动恢复

- 启动前设置 `defaults write com.lyricbar.local library.lastFolderPath /tmp/LyricBarUiFixtures`。
- 单实例启动日志：

  ```text
  2026-12-19 22:17:50.879 LyricBar[45072:332489] [LyricBar] 歌单导入完成：3 首，带歌词 2 首，带封面 0 首，元数据回退 3 首，耗时 0.03s
  ```

- 界面（AX 读取）：`共 3 首歌曲 · 2 首带歌词 · LyricBarUiFixtures`；表格三行 A_长夜 0:12、B_慢歌 0:09、C_无歌词 0:08；播放栏初始停止、列表循环、音量滑块 0.1（当次测试预设）。
- 日志文件：`/tmp/lyricbar-app-ui.log`。

#### 4.2 界面交互验证矩阵

| 验证项 | 执行步骤 | 实际观察 | 结论 |
| --- | --- | --- | --- |
| 点击歌单行切换播放 | 激活窗口后 CGEvent 点击第 1 行（600,225），等待约 1.1s | 行 1 蓝色选中；播放栏“A_长夜 / 未知歌手 · 未知专辑”，时长 0:01/0:12，按钮描述为“暂停”，歌词标题“同名 LRC · 8 行” | 通过 |
| 播放 / 暂停按钮 | 在 C_无歌词暂停态 0:01：AXPress“播放”→ 等 0.9s → 读取 → AXPress“暂停”→ 等 0.4s 读取 → 再等 0.7s 读取 | 播放后 0:02、按钮变“暂停”；暂停后两次读取均 0:02、按钮回“播放”；进度 AX 值播放中推进、暂停后保持不变 | 通过 |
| 上一首 / 下一首与首尾回绕 | 暂停态 B_慢歌(0:09)：AXPress“下一首”→ 暂停 → 读取；再“下一首”→ 暂停 → 读取；再“上一首”→ 暂停 → 读取 | 时长序列 `0:09(B) → 0:08(C) → 0:12(A，末尾回绕) → 0:08(C，开头回绕)`；完整文本确认 C_无歌词与无歌词占位；更早一次连续切换得到 B → C → A → B | 通过 |
| 无歌词占位 | 选中 C_无歌词 | 歌词状态“未找到同名 .lrc”；正文“未找到同名 LRC / 将同名 .lrc 文件放在歌曲同一文件夹 / 例如：C_无歌词.lrc”；见 `docs/images/02-no-lyrics-placeholder.png` | 通过 |
| 歌词逐句高亮（真实播放） | 播放 A_长夜，截图于约 0:02 与 seek 后约 0:07 | 约 2s 时第 2 句“风把旧歌轻轻翻开”蓝色加粗；约 7s 时显示“第六句”蓝色加粗（见 `docs/images/01-playing-lyrics.png`）；列表随高亮自动定位 | 通过 |
| 进度条跳转 | A_长夜播放中 CGEvent 点击进度条约 50% 处（829,755） | 界面时间由 0:01 变为 0:06/0:12；AX 进度值由约 1.07 变为 6.8；约 0.7s 后截图显示 0:07/0:12、歌词高亮“第六句”；另一次暂停读取进度为 6.1346 | 通过 |
| 循环模式切换 | 依次 AXPress `循环模式：列表循环` / `单曲循环` / `关闭循环` | 界面文案与按钮描述同步：列表循环 → 单曲循环 → 关闭循环 → 列表循环 | 通过 |
| 歌词偏移按钮 | 依次 AXPress `歌词延后 100 毫秒`、`歌词提前 100 毫秒` ×2、`歌词延后 100 毫秒` | 标签依次为 `0 ms → +100 ms → 0 ms → −100 ms → 0 ms` | 通过 |
| 音量滑块 | 滑块值 0.1 时 CGEvent 点击约 70% 与 25% 位置（1251,732 → 1214,732） | 进度值保持 6.1346 不变；音量依次变为 0.7580645、0.1612903；`defaults read com.lyricbar.local playback.volume` 分别读到 0.7580645、0.1612903 | 通过 |
| 偏好设置持久化 | 切到单曲循环并点一次 `歌词延后` 后读取 defaults，再恢复 | `playback.repeatMode = single`、`lyrics.offsetMilliseconds = 100`；恢复后为 `list`、`0` | 通过 |
| 单曲/列表/关闭循环的实际自动行为 | 独立自测 PlaybackTests 真实 AVPlayer 播放至自然结束 | 三种模式断言全部通过（见 `docs/logs/self-test-2026-12-19.log`） | 通过 |

界面验证原始输出摘录见 `docs/logs/ui-verification-2026-12-19.log`。

#### 4.3 截图证据

| 文件 | 内容 |
| --- | --- |
| `docs/images/01-playing-lyrics.png` | 主窗口播放 A_长夜 至 0:07/0:12，进度条约 57%，右侧“第六句”蓝色高亮，标题“同名 LRC · 8 行”，底部列表循环、音量约 0.1 |
| `docs/images/02-no-lyrics-placeholder.png` | 主窗口暂停 C_无歌词 于 0:06/0:08，播放按钮显示三角形，右侧无歌词占位与示例，底部列表循环、音量约 0.16 |

#### 4.4 验证过程中的环境现象（非应用缺陷）

1. **System Events `click at` 无法触发 `NSTableView` 行选中**：改为 CGEvent 坐标点击 `/tmp/click` 后正常。
2. **窗口最小化导致坐标点击无效**：一次验证中 `AXMinimized = true` 使 `/tmp/click` 未命中；恢复 `AXMinimized = false` 并激活窗口后所有点击恢复正常。脚本验证前需确认窗口处于前台且未最小化。
3. **缺少 `activate` 的坐标点击脚本状态错位**：首次点击仅激活应用或未命中原按钮，导致“暂停”截图显示仍在播放；后续统一切到 AXPress 按钮 + 显式激活并逐步读取状态，结果可重复。
4. **同时启动两个实例**：早期出现两个 LyricBar 窗口与不同窗口号；清理为单实例后验证稳定。交付前已结束全部测试进程。

#### 4.5 未覆盖 / 需手动确认的项

- **`NSOpenPanel` 手动选择文件夹流程**：自动化没有实际点击系统打开面板（其界面由系统进程提供且随系统版本变化）；扫描与导入逻辑已由 110 项自测中的 `MusicLibraryScanner` / `PlaylistModule` 用例以及启动自动恢复流程间接覆盖，建议首次使用时手动点一次“导入文件夹”确认面板交互与权限。
- **真实音乐的有声试听**：所有测试音频为合成静音素材（WAV→m4a/FLAC、手写帧 MP3），只能验证解码起播、计时、状态机与歌词同步，无法判断实际声音输出质量；需用真实歌曲在目标机（含黑苹果声卡驱动环境）试听确认。
- **无效或损坏 LRC 的界面占位**：`LRCParser` 已测缺失文件、无时间标签等情况返回空；真实界面已验证“没有 .lrc 文件”占位，尚未构造“存在 LRC 但无可解析行”的界面截图（逻辑上同样走无歌词占位）。
- **窗口缩放到最小尺寸**：当前窗口固定/最小尺寸沿用模块 1 约束，未做 1040×708 以下尺寸的界面截图验证。
- **模块 5–7 相关功能**：未实现，不在本轮范围。

---

### 5. 兼容性与黑苹果环境结论

- 代码只使用 macOS 13 可用 API（`AVURLAsset.load`、`NSImage(systemSymbolName:)`、`NSTableView.style = .fullWidth` 等），`x86_64-apple-macos13.0` 下 0 warning 编译通过。
- 黑苹果风险集中在系统音频栈与驱动（声卡 AppleALC / layout-id、输出设备切换）与部分音频编码解码能力；应用层不绕过系统框架，解码/播放失败通过 `playbackDidFail` 通知与弹窗反馈。
- 未启用沙盒，使用 `NSOpenPanel` 选择目录；未使用任何网络请求与第三方库。
- 本机 Swift 5.9.2 `-Onone` 异步入口挂起仅影响命令行自测程序，已用 `-O` 规避并保留 watchdog；真实 App Debug 运行正常。

---

### 6. 验证后清理状态

- 已结束测试用 LyricBar 实例（原 PID 45072），确认无残留 `LyricBar.app/Contents/MacOS/LyricBar` 进程。
- 已删除测试写入的偏好键：`library.lastFolderPath`、`playback.repeatMode`、`playback.volume`、`lyrics.offsetMilliseconds`；仅保留 `NSWindow Frame LyricBar.MainWindow`。下次启动应用为首次使用的空歌单状态。
- 自测素材保留在 `/tmp/LyricBarSelfTestFixtures` 与 `/tmp/LyricBarUiFixtures`，不属于工程交付物，可随时删除或通过自测脚本重新生成。


---

<a id="part-6"></a>

# 第 6 部分：模块 5–7 与歌单管理 设计与实现

> 来源：`docs/模块5-7设计与实现.md`

## LyricBar 模块 5–7 与歌单管理 设计与实现

日期：2026-12-19  
对应工程：`LyricBar.xcodeproj`（Bundle ID `com.lyricbar.local`，部署目标 macOS 13.0，Swift 5.9.2 / Xcode 15.2）  
关联文档：`README.md`、`docs/模块2-4设计与实现.md`、`docs/QuickTime内核评估.md`

本阶段在模块 1–4（脚手架、扫描与歌单、AVPlayer 播放、LRC 解析对齐）的基础上完成：

- 模块 5：状态栏实时歌词（`NSStatusItem` + 动态菜单 + 截断/简单滚动）
- 模块 6：系统媒体中心集成（`MPNowPlayingInfoCenter` / `MPRemoteCommandCenter`）
- 模块 7：原生 AppKit 设置窗口（主题色、歌词偏移、循环模式、状态栏文字样式、歌单管理入口）
- 歌单完整增删改：添加歌曲文件、导入/追加文件夹、移除所选/右键移除/Delete 键移除、清空歌单、自动恢复与追加导入开关
- QuickTime 播放器内核可行性评估（结论：不采用，保留 AVPlayer，见独立文档）

---

### 1. 总体架构

#### 1.1 模块分工

```text
LyricBar/
├── App/
│   ├── AppDelegate.swift              应用入口、六模块懒加载与依赖注入、状态栏/设置窗口闭包接线
│   ├── AppModule.swift                模块统一入口协议
│   ├── MainWindowController.swift     主窗口尺寸与位置记忆
│   ├── MainViewController.swift       主界面、歌单表格、添加/导入/移除/清空、主题应用
│   └── UI/
│       ├── PlayerBarView.swift        底部播放栏（主题色应用于播放按钮/进度/音量）
│       ├── LyricsPanelView.swift      右侧歌词面板（主题色应用于当前行高亮）
│       └── TrackTitleCellView.swift   歌单首列封面+标题
├── Models/
│   ├── Track.swift                    曲目模型（标题/歌手/专辑/时长/封面/歌词/URL）
│   └── ArtworkCache.swift             封面缓存（NSCache）
├── Modules/
│   ├── Playlist/
│   │   ├── PlaylistModule.swift       歌单状态、trackPaths 持久化、追加导入/添加/移除/清空/恢复
│   │   └── MusicLibraryScanner.swift  离线扫描、元数据/封面/LRC 匹配、按单文件列表解析
│   ├── Playback/
│   │   └── PlaybackModule.swift       AVPlayer 封装、循环模式、时间通知、applyPlaylistEdit
│   ├── Lyrics/
│   │   ├── LRCParser.swift            LRC 解析与编码回退
│   │   └── LyricsModule.swift         自动加载、逐句定位、毫秒偏移、持久化
│   ├── StatusBar/
│   │   ├── StatusBarModule.swift      NSStatusItem、实时歌词、0.4s 滚动、动态菜单
│   │   └── StatusBarTextFormatter.swift 状态栏文字样式/截断/滚动窗口/持久化（纯 Foundation）
│   ├── MediaCenter/
│   │   └── MediaCenterModule.swift    Now Playing 信息推送、占位封面、远程命令
│   └── Settings/
│       ├── SettingsModule.swift       设置数据模型、主题预设、窗口打开与歌单操作闭包
│       └── SettingsWindowController.swift 560×640 原生设置窗口（代码构建，复用单例窗口）
└── Resources/
    ├── Base.lproj/Main.storyboard     主菜单、主窗口、根视图场景
    └── Assets.xcassets
```

#### 1.2 数据流与事件流

```text
PlaylistModule ──(.playlistDidChange)──▶ MainViewController / SettingsWindowController / MediaCenterModule
       │
       ▼ 点击歌曲 / 上一首 / 下一首 / 自动结束
PlaybackModule ──(.playbackTrackDidChange/.playbackStateDidChange/.playbackTimeDidUpdate/
       │           .playbackRepeatModeDidChange/.playbackDidFail)──▶
       │
       ├──▶ LyricsModule ──(.lyricsDocumentDidChange/.lyricsCurrentLineDidChange)──▶ LyricsPanelView
       │        │                                                         └──▶ StatusBarModule（歌词行文本）
       │        └──▶ PlaybackModule（歌词偏移会影响当前行定位，由歌词模块消费）
       ├──▶ StatusBarModule（曲目切换 / 播放状态 / 歌词切换 → 刷新状态栏标题）
       └──▶ MediaCenterModule（曲目、状态、时间、失败 → 推送 Now Playing、刷新远程命令可用性）

SettingsModule ──(.settingsThemeDidChange)──▶ MainViewController.applyThemeColor / SettingsWindowController
               ──(.statusBarStyleDidChange)──▶ StatusBarModule / SettingsWindowController
               └── 歌词偏移 → LyricsModule；循环模式 → PlaybackModule；歌单按钮 → AppDelegate 闭包 → MainViewController
```

所有模块均为 `@MainActor`，通知统一在主线程队列处理；后台扫描通过 `Task.detached` 执行并在主线程写回 UI 状态。

#### 1.3 通知名一览

| 通知 | 发出方 | 主要接收方 | 说明 |
| --- | --- | --- | --- |
| `.playbackTrackDidChange` | PlaybackModule | LyricsModule、StatusBarModule、MediaCenterModule、MainViewController | 当前曲目切换 |
| `.playbackStateDidChange` | PlaybackModule | StatusBarModule、MediaCenterModule、MainViewController | 播放/暂停/停止 |
| `.playbackTimeDidUpdate` | PlaybackModule | LyricsModule、MediaCenterModule（0.2s 回调） | 播放时间推进 |
| `.playbackRepeatModeDidChange` | PlaybackModule | MainViewController、SettingsWindowController | 循环模式变化 |
| `.playbackDidFail` | PlaybackModule | MainViewController、MediaCenterModule | 播放失败弹窗与状态清理 |
| `.lyricsDocumentDidChange` | LyricsModule | MainViewController（歌词面板）、StatusBarModule | 新歌词文档加载 |
| `.lyricsCurrentLineDidChange` | LyricsModule | MainViewController、StatusBarModule | 当前歌词行变化 |
| `.lyricsOffsetDidChange` | LyricsModule | MainViewController、SettingsWindowController | 毫秒偏移变化 |
| `.statusBarStyleDidChange` | SettingsModule / StatusBarTextFormatter | StatusBarModule、SettingsWindowController | 状态栏文字样式变化 |
| `.settingsThemeDidChange` | SettingsModule | MainViewController、SettingsWindowController | 主题色变化，`userInfo["color"]` 为 `NSColor` |
| `.playlistDidChange` | PlaylistModule | MainViewController、SettingsWindowController、MediaCenterModule | 歌单内容/当前索引变化 |

#### 1.4 UserDefaults 持久化键（Bundle ID `com.lyricbar.local`）

| 键 | 类型 | 默认值 | 说明 |
| --- | --- | --- | --- |
| `library.trackPaths` | `[String]` | 无 | 歌单曲目路径列表；空歌单保存空数组以区别于“旧版本无记录” |
| `library.lastFolderPath` | `String` | 无 | 上次导入的源文件夹；混合目录/无共同来源时移除 |
| `library.autoRestoreEnabled` | `Bool` | `true` | 启动时自动恢复上次歌单 |
| `library.appendOnFolderImport` | `Bool` | `false` | 导入文件夹时追加到当前歌单（不替换） |
| `lyrics.offsetMilliseconds` | `Int` | `0` | 歌词偏移（±60000 ms） |
| `playback.repeatMode` | `String` | `list` | `list` / `single` / `off` |
| `playback.volume` | `Double` | `0.8` | 音量 0…1 |
| `settings.themeColorHex` | `String` | `#0A84FF` | 主题色十六进制（不透明 sRGB） |
| `statusBar.textSize` | `String` | `medium` | `small` / `medium` / `large`（11 / 12 / 13 pt） |
| `statusBar.maxCharacters` | `Int` | `12` | 允许档位 `[8, 12, 16, 20]`，读写钳制到 4…40 |
| `statusBar.overflowMode` | `String` | `truncate` | `truncate` / `scroll` |

窗口位置由系统 `NSWindow Frame LyricBar.MainWindow` 自动记忆，不属于业务配置。

---

### 2. 模块 5：状态栏实时歌词

实现文件：`LyricBar/Modules/StatusBar/StatusBarModule.swift`、`LyricBar/Modules/StatusBar/StatusBarTextFormatter.swift`

#### 2.1 NSStatusItem 与显示优先级

- 使用 `NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)`，按钮 `image = NSImage(systemSymbolName: "music.note", ...)`、`imagePosition = .imageLeading`、辅助功能描述为“LyricBar 状态栏歌词”（方便 VoiceOver 与自动化验证识别）。
- 状态栏文字按以下优先级取值：
  1. 当前播放曲目有歌词且存在“当前歌词行” → 显示该行歌词；
  2. 有当前曲目但尚无当前歌词行（前奏或该曲无 LRC） → 显示 `♪ 歌名`；
  3. 没有当前曲目 → 显示 `♪ LyricBar`。
- 字幕与图标间距用按钮 `attributedTitle` 控制，字号来自 `StatusBarStyle.pointSize`（11/12/13 pt），文字颜色在深色菜单栏下使用 `NSColor.labelColor`（模板图标自动适配深浅色菜单栏）。
- **不创建悬浮歌词窗口**，歌词唯一常驻展示位就是状态栏。

#### 2.2 刷新时机

- `bootstrap()` 中订阅 `.playbackTrackDidChange`、`.playbackStateDidChange`、`.lyricsCurrentLineDidChange`、`.lyricsDocumentDidChange`、`.statusBarStyleDidChange`、`.playlistDidChange`。
- 每次收到通知只做轻量的“重新计算显示文本 + 更新按钮标题”，不做磁盘读写；样式从 `UserDefaults` 重新读取。
- 内部维护 `scrollOffset`，定时器 `Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true)` 只在 `StatusBarTextFormatter.needsScrolling(text, style)` 为真时运行，避免无谓唤醒；停止滚动或切回截断时立即 `invalidate()`。
- `deinit` 中移除通知观察者、停止定时器。

#### 2.3 超长处理（`StatusBarTextFormatter`）

纯 Foundation 工具，便于独立自测：

- **截断**：`truncated(_:maxCharacters:)` 保留前 `maxCharacters - 1` 个字符并追加 `…`；`maxCharacters` 最小为 4。
- **简单滚动**：`scrollingWindow(_:maxCharacters:offset:)` 把文本与分隔符 `"   ·   "` 拼成循环字符数组，返回从 `offset` 开始的 `maxCharacters` 个字符窗口；每 0.4 秒 `offset += 1`，循环往复。文本长度不超过上限时直接原样返回、不启动定时器。
- 样式存储由 `StatusBarStyleStore` 负责：读取时非法值回退默认，`maxCharacters` 钳制到 4…40；保存时同样钳制。
- 示例：文本“风把旧歌轻轻翻开，夜色落在窗台”，默认 12 字截断 → “风把旧歌轻轻翻开，夜色…”；8 字滚动 → 依次可见“第五句用来验证滚…”等窗口片段。

#### 2.4 状态栏点击菜单

- 为状态栏按钮设置 `menu` 并实现 `NSMenuDelegate.menuNeedsUpdate(_:)`，每次打开菜单前重建/更新内容，保证歌名、歌词、播放状态与按钮可用性实时一致：

| 菜单项 | 行为 | 可用性 |
| --- | --- | --- |
| 头项（曲名/歌词/状态） | 当前曲目名或“未在播放”，次要信息显示当前歌词或“LyricBar” | 禁用，仅展示 |
| 播放 / 暂停（标题动态切换） | 调用 `PlaybackModule.togglePlayPause()` | 歌单为空时禁用 |
| 上一首 | `PlaybackModule.previous()` | 歌单为空时禁用 |
| 下一首 | `PlaybackModule.next()` | 歌单为空时禁用 |
| 打开主窗口 | 由 AppDelegate 注入闭包：`showMainWindow()` 并激活应用 | 始终可用 |
| 退出 LyricBar | `NSApp.terminate(nil)` | 始终可用 |

- 菜单项 target 为 `StatusBarModule`，菜单动作通过 `@objc` 转发到播放模块或闭包；`statusBarMenu` 保存最近一次显示的标题文本供状态使用。

#### 2.5 与模块 7 的联动

状态栏样式变化时，`SettingsModule` 保存样式并发出 `.statusBarStyleDidChange`；`StatusBarModule` 收到后重新读取 `StatusBarStyleStore.load()`，重建字号与标题，并按新样式决定是否开启/停止滚动定时器。设置窗口里的预览使用同一个 `StatusBarTextFormatter.displayText`，所见即所得。

---

### 3. 模块 6：系统媒体中心集成

实现文件：`LyricBar/Modules/MediaCenter/MediaCenterModule.swift`

#### 3.1 Now Playing 信息推送

- 使用 `MPNowPlayingInfoCenter.default().nowPlayingInfo` 字典，随曲目/状态/时间变化更新以下键：
  - `MPMediaItemPropertyTitle`：曲名
  - `MPMediaItemPropertyArtist`：歌手（无则“未知歌手”）
  - `MPMediaItemPropertyAlbumTitle`：专辑（无则“未知专辑”）
  - `MPMediaItemPropertyPlaybackDuration`：总时长
  - `MPNowPlayingInfoPropertyElapsedPlaybackTime`：当前播放时间
  - `MPNowPlayingInfoPropertyPlaybackRate`：播放中 `1.0` / 暂停 `0.0`
  - `MPMediaItemPropertyArtwork`：`MPMediaItemArtwork`（内嵌封面或默认占位封面）
- **封面处理**：优先使用 `Track.artworkData` 解码出的图片；无内嵌封面时，首次按当前主题色/固定蓝色渐变绘制 512×512 的“♪”占位图并缓存为 `MPMediaItemArtwork`，后续同曲复用，避免频繁重绘；曲目变化时按 URL 比对缓存。
- **日志**：每次有效推送输出 `[LyricBar] 系统媒体中心已更新：<曲名> — <歌手>（播放中/已暂停，封面：内嵌封面/默认占位封面）`，便于终端验证。
- **节流**：`playbackTimeDidUpdate` 每 0.2 秒触发一次，但只有与上次推送的 elapsed 差值 ≥ 0.95 秒时才写回 `nowPlayingInfo`，减少系统媒体中心 IPC 压力；曲目切换与播放状态切换则立即推送。
- 无当前曲目时清空标题相关键，保留空字典/占位状态，同时禁用远程控制命令。

#### 3.2 远程命令（`MPRemoteCommandCenter`）

在 `bootstrap()` 注册并启用：

| 命令 | 处理 | 说明 |
| --- | --- | --- |
| `playCommand` | `playback.resume()` | 控制中心/耳机播放 |
| `pauseCommand` | `playback.pause()` | 控制中心/耳机暂停 |
| `togglePlayPauseCommand` | `playback.togglePlayPause()` | 媒体键播放/暂停 |
| `nextTrackCommand` | `playback.next()` | 下一首 |
| `previousTrackCommand` | `playback.previous()` | 上一首 |
| `changePlaybackPositionCommand` | `playback.seek(to: position)` | 控制中心拖动进度 |

- 处理器可能在非主线程回调：统一用 `Task { @MainActor [weak self] in ... }` 转发到播放模块，并立即返回 `.success`；`changePlaybackPositionCommand` 事件类型不符时返回 `.commandFailed`。
- `updateCommandAvailability()` 在 `playlistDidChange` 及曲目/播放状态变化时更新：歌单为空时禁用全部播放相关命令，有歌曲时启用。
- `deinit` 遍历 `commandTargets` 调用 `command.removeTarget(token)` 并移除通知观察者。
- 无需在 Info.plist 额外声明后台模式：macOS 上桌面 App 注册 `MPRemoteCommandCenter` 即可接收媒体键与控制中心事件。

#### 3.3 实际验证

- 系统媒体键（`NSEvent.otherEvent(.systemDefined, subtype: 8)` 发送 NX_KEYTYPE 16/17/18）实测：下一首、播放/暂停、上一首均触发应用切歌/暂停/恢复，日志与主窗口同步。
- 系统控制中心 Now Playing 卡片实测显示曲名、歌手/专辑、蓝色音符占位封面、播放/暂停与下一首按钮；点击卡片暂停/播放按钮可驱动应用状态变化（证据见测试报告与 `docs/images/07-control-center-now-playing.png`）。

---

### 4. 模块 7：设置面板

实现文件：`LyricBar/Modules/Settings/SettingsModule.swift`、`LyricBar/Modules/Settings/SettingsWindowController.swift`

#### 4.1 窗口形态

- 原生 `NSWindow`（纯代码构建，不新增 Storyboard 场景），标题“LyricBar 设置”，默认 560×640，可缩放；`isReleasedWhenClosed = false`，由 `SettingsModule` 持有复用，重复打开时 `showWindow` + `makeKeyAndOrderFront`。
- 内部为 `NSScrollView` + 翻转坐标的 `FlippedDocumentView` + 垂直 `NSStackView`，保证内容超过一屏时可滚动。
- 菜单“LyricBar → 设置…”（`⌘,`）与主界面均可打开。窗口关闭按钮默认只关闭窗口不退出应用。

#### 4.2 分区与控件

##### 外观

- “主题色”下拉：六个预设 `系统蓝 #0A84FF`、`薄荷绿 #30D158`、`紫罗兰 #BF5AF2`、`暖橙 #FF9F0A`、`玫瑰粉 #FF375F`、`石墨灰 #8E8E93`，另加“自定…”项展示 `NSColorWell` 选取的非预设色。
- `NSColorWell` 支持系统拾色面板；颜色变化经 `SettingsModule.setThemeColor` 归一化为不透明 sRGB 并写入 `settings.themeColorHex`，同时发出 `.settingsThemeDidChange`。
- 右侧 hex 标签实时显示当前颜色，如 `#BF5AF2`。
- 主题色应用范围：主界面播放按钮圆底、进度/音量条高亮、歌词当前行高亮、空状态图标、设置窗口内预览色与控件强调色；播放栏与歌词面板提供 `applyThemeColor(_:)` 入口。

##### 歌词

- “歌词偏移（毫秒）”：`NSTextField` 可直接输入（回车提交）、`NSStepper` 步进 ±100、`−100` / `+100` 按钮、`归零` 按钮；范围 ±60000 ms，输入越界自动钳制，非数字回退当前值。
- 说明文字：“正值让歌词延后出现，负值让歌词提前出现（范围 ±60000 ms）。修改后立即生效并自动保存。”
- 修改写入 `lyrics.offsetMilliseconds`，由 `LyricsModule` 触发 `.lyricsOffsetDidChange`，主窗口歌词面板底部静态文本同步显示带符号数值（如 `+250 ms`）。

##### 播放

- “循环模式”下拉：列表循环 / 单曲循环 / 关闭循环，对应 `RepeatMode.list/single/off`，写入 `playback.repeatMode` 并发出 `.playbackRepeatModeDidChange`；说明文字注明循环模式仅影响自然播放结束，手动上一首/下一首始终首尾循环。

##### 状态栏

- “文字大小”下拉：小 / 标准 / 大（11 / 12 / 13 pt）。
- “最多显示”下拉：8 个字 / 12 个字 / 16 个字 / 20 个字。
- “超长处理”分段控件：截断（…） / 简单滚动。
- 即时预览标签：“状态栏预览：<格式化结果>”；下方提示文案随模式变化（截断保留前 N-1 个字符并追加“…”；简单滚动每 0.4 秒向左滚动 1 个字符循环显示）。
- 保存通过 `StatusBarStyleStore.save` 写入三个 `statusBar.*` 键并广播 `.statusBarStyleDidChange`。

##### 歌单

- 信息标签：“当前歌单：<来源文件夹或 未选择来源> · N 首歌曲 · M 首带歌词”。
- 四个按钮：`添加歌曲…`、`导入文件夹…`、`移除所选…`、`清空歌单…`；后两者在歌单为空时禁用。
- 两个复选框：
  - “启动时自动恢复上次歌单”（`library.autoRestoreEnabled`，默认开）；
  - “导入文件夹时追加到当前歌单（不替换）”（`library.appendOnFolderImport`，默认关）。
- 设置窗口中的歌单操作通过 `SettingsModule` 闭包转交 `AppDelegate`：先关闭设置窗口并显示主窗口，再在下一轮主线程 RunLoop 调用 `MainViewController` 对应方法（`presentAddFilesPanel` / `presentImportFolderPanel` / `removeSelectedPlaylistTrack` / `confirmClearPlaylist`），避免 NSOpenPanel/NSAlert 挂在设置窗口上造成层级混乱。

#### 4.3 双向同步

- `SettingsWindowController` 订阅 `.playlistDidChange`、`.lyricsOffsetDidChange`、`.playbackRepeatModeDidChange`、`.settingsThemeDidChange`、`.statusBarStyleDidChange`，在外部（主界面按钮、快捷键或主题变化）改动设置后自动刷新控件显示。
- 窗口每次 `showWindow` 前调用 `refreshAll()` 拉取最新状态；`deinit` 移除观察者。
- 重要修复：`refreshPlaylistControls()` 除更新歌单统计与按钮可用性外，还同步 `autoRestoreCheck.state` 与 `appendImportCheck.state`，避免设置窗口首次/再次打开时复选框不回显（详见开发日志）。

#### 4.4 macOS 13 兼容处理

- 不使用 `NSColorWell.supportsAlpha`（macOS 14+ API），改为在选择颜色后由 `SettingsModule.setThemeColor` 通过 `usingColorSpace(.sRGB)` 取 RGB 分量重组为 alpha=1 的颜色并生成 hex。
- 不使用 `NSHostingView` / SwiftUI，不依赖 macOS 14 的控件属性。
- `NSTextField`、`NSStepper`、`NSPopUpButton`、`NSSegmentedControl`、`NSButton`、`NSColorWell`、`NSScrollView`、`NSStackView` 均为 macOS 13 稳定可用控件。

---

### 5. 歌单添加、导入、设置与删除

#### 5.1 数据层（`MusicLibraryScanner` / `PlaylistModule`）

- `MusicLibraryScanner.buildTracks(from:folder:startedAt:)`：保留原文件夹递归扫描与元数据读取逻辑，拆出可复用构建流程。
- `MusicLibraryScanner.scanFileURLs(_:)`：
  - 仅保留支持的常规、非隐藏文件（`.mp3`、`.flac`、`.m4a`，大小写不敏感）；
  - 去重并保持输入顺序；
  - 为同目录多个文件按需缓存 LRC 目录索引，避免重复枚举；
  - 无可扫描文件时抛出 `noSupportedAudioFiles`，统一提示“没有找到支持的音频文件（.mp3、.flac、.m4a）。”。
- `PlaylistModule` 新增能力：
  - **持久化**：新增 `library.trackPaths`，每次歌单变化写入完整路径数组；空歌单保存空数组，确保“清空后重启仍为空”而不是回退旧文件夹扫描。
  - **`hasPersistedPlaylist`**：区分“从未保存”与“明确为空”。
  - **`restorePlaylist()`**：
    - 若有 `library.trackPaths`：按路径重新解析（文件不存在/不支持的路径剔除并写回）；空数组直接返回空歌单、不回扫旧目录；若全部失效且彻底为空，移除 `library.lastFolderPath`；
    - 若无 `trackPaths`（旧版本升级）：回退 `library.lastFolderPath` 扫描并补写 `trackPaths`；
    - `sourceFolder` 由当前曲目路径的公共父目录推导；来自多个目录时置 `nil`（界面显示“我的歌单”）。
  - **`importFolder(_:appending:)`**：替换导入或追加导入；追加时保留已有曲目顺序、去重后追加新曲目，并发出 `.playlistDidChange`。
  - **`addFiles(_:) -> PlaylistAddSummary`**：返回新增数、已在歌单数、跳过无效文件数；用于“添加歌曲…”面板。
  - **`removeTracks(at:)` / `removeTrack(at:)` / `clear()`**：只修改内存歌单与持久化，不触碰本地音频与 `.lrc` 文件。
- 所有变更统一发出 `.playlistDidChange`。

#### 5.2 播放状态机配合（`PlaybackModule.applyPlaylistEdit(_:)`）

歌单被编辑但希望尽量不打断当前播放时使用该入口：

- 新歌单为空：停止播放（`AVPlayer` 移除当前项、当前索引清空、状态 stopped、时间归零）并发出相应通知；
- 当前正在播放的曲目仍在新歌单中：只更新 `tracks` 与当前索引，**保留 AVPlayer 当前项与播放进度**，不重新加载；
- 当前曲目被移除：加载 `min(oldIndex, count - 1)` 对应曲目；若编辑前正在播放则自动续播，若编辑前暂停/未播放则加载为停止状态，不自动起播；
- 原本没有当前曲目：只更新列表，不自动选中。

对比：`setPlaylist`（替换导入时使用）会清空并停止当前播放；`applyPlaylistEdit` 用于追加导入、添加歌曲、移除、清空等编辑场景。

#### 5.3 主界面交互（`MainViewController`）

- **顶部工具区**：新增“添加歌曲”按钮（位于“导入文件夹”左侧）；空状态区域新增“选择音乐文件夹”与“添加歌曲…”按钮。
- **添加歌曲**：`NSOpenPanel` 多选文件，限定 `.mp3` / `.flac` / `.m4a`；选择后调用 `PlaylistModule.addFiles`，弹窗告知新增/重复/跳过数量；无有效新增时给出提示；日志 `添加歌曲完成：新增 N 首，已在歌单 M 首，跳过无效 K 首；当前歌单共 X 首`。
- **导入文件夹**：`NSOpenPanel` 目录选择；读取 `settings.appendFolderOnImport` 决定：关闭时替换歌单并停止当前播放；开启时扫描后追加并调用 `applyPlaylistEdit` 保持当前曲目与进度。日志区分“歌单导入完成”与“歌单追加导入完成：…；当前歌单共 X 首”。
- **移除所选**：工具栏/右键/Delete 键/设置窗口均可触发；仅从歌单移除，不删除本地文件；日志 `从歌单移除：<标题>（<文件名>）；剩余 X 首，本地文件未删除`。
- **清空歌单**：设置窗口或菜单入口触发 `NSAlert` 确认 sheet（标题“清空歌单？”，说明“将从歌单中移除全部 N 首歌曲。此操作不会删除本地的音频文件与歌词文件。”，按钮“取消 / 清空”）；确认后日志 `歌单已清空：移除 N 首，本地文件未删除`。
- **Delete 键支持**：`PlaylistTableView` 子类拦截 keyCode 51（Delete/Backspace）与 117（Forward Delete），调用 `deleteBackward`/`deleteForward` 转发到移除所选。
- **右键菜单**：`NSMenuDelegate.menuNeedsUpdate` 动态启用；菜单项包括“播放”“在访达中显示”“从歌单移除”。选中行通过表格 `clickedRow`/`selectedRow` 确定。
- **恢复策略**：启动时按 `settings.autoRestorePlaylist` 与 `playlist.hasPersistedPlaylist` 决定是否调用 `restorePlaylist()`；不清空用户设置，也不自动起播。
- **主题应用**：初始化与收到 `.settingsThemeDidChange` 时调用 `applyThemeColor(_:)`，刷新播放栏、歌词面板、空状态图标与标题摘要。
- **标题摘要**：`共 N 首歌曲 · M 首带歌词 · <来源或 我的歌单>`；无曲目时显示“离线本地音乐 · 选择一个文件夹或添加歌曲开始”。

#### 5.4 装配（`AppDelegate`）

- 懒加载并装配六个模块：Playlist、Playback、Lyrics、StatusBar、MediaCenter、Settings，均实现 `AppModule.bootstrap()`。
- `configure(playlist:playback:lyrics:settings:)` 之后接线：
  - `StatusBarModule.onOpenMainWindow` → `showMainWindow()`
  - `SettingsModule.onOpenMainWindow/onImportFolder/onAddFiles/onRemoveSelectedTrack/onClearPlaylist` → 先 `showMainWindow()`，再 `DispatchQueue.main.async` 调用主界面方法
- 关闭主窗口不退出应用；点击 Dock 图标重新显示主窗口。

---

### 6. 工程与构建配置

- 新增源文件已登记到 `LyricBar.xcodeproj/project.pbxproj`：`StatusBarTextFormatter.swift`（`STATUSBAR` group，Sources）、`SettingsWindowController.swift`（`SETTINGS` group，Sources）。
- 未引入任何第三方依赖或 xcframework；仅链接系统 `AppKit`、`AVFoundation`、`MediaPlayer`、`Foundation`、`CoreMedia`、`UniformTypeIdentifiers`（文件选择类型过滤）。
- 未开启 App Sandbox：便于直接读取用户选择的本地文件夹与同名 `.lrc`；代价是上架 Mac App Store 前需补充沙盒与安全作用域书签。
- 代码签名 `CODE_SIGN_IDENTITY="-"`（ad-hoc），仅本机运行。
- 自测脚本 `Scripts/run_self_test.sh` 已追加编译 `StatusBarTextFormatter.swift`、`MediaCenterModule.swift` 并链接 `-framework AppKit -framework MediaPlayer`；`SelfTestMain.swift` 追加第 5–7 组共 82 项断言，全量 192 项。

---

### 7. 兼容性与黑苹果环境备注

1. **macOS 13 API 边界**：所有模块均只使用 macOS 13 可用 API；已主动避开 `NSColorWell.supportsAlpha`（14+）、`NSViewController.loadViewIfNeeded()`（14+）等较新接口。
2. **状态栏**：`NSStatusItem` 宽度为 `variableLength`，菜单栏空间不足时系统可能压缩/隐藏状态项；本机 1368pt 逻辑宽度下显示正常。若外接显示器或刘海屏导致状态项被系统折叠，属于 macOS 菜单栏管理行为，应用侧无法强制保留。
3. **媒体中心**：`MPNowPlayingInfoCenter` / `MPRemoteCommandCenter` 在 macOS 13 上无需特殊 entitlement；但同一时间系统“正在播放”会话只归一个活跃媒体应用，若同时打开音乐/浏览器播放媒体，可能被其他应用抢占。控制中心卡片对占位封面显示正常；真实封面需音频文件带内嵌封面。
4. **权限**：本项目未使用麦克风、摄像头、媒体库（Apple Music）权限，因此不会申请隐私权限；若在“系统设置 → 隐私与安全性 → 自动化/辅助功能”中拒绝终端控制 System Events，只影响自动化验证脚本，不影响 App 本身功能。
5. **黑苹果音频**：AVPlayer 依赖系统 CoreAudio 栈与 AppleALC/layout-id 等声卡驱动；无声、爆音、解码失败先排查系统输出设备与驱动。音频播放进度、循环、歌词同步逻辑与声卡无关，已在合成静音素材上完成自动化验证。
6. **内存**：本机 8 GB，验证期间保持单实例；停止滚动定时器、封面缓存（NSCache）、Now Playing 时间节流均用于降低常驻开销。开发与验证过程中未同时启动模拟器。

---

### 8. 源码规模与职责索引

| 文件 | 行数（约） | 职责 |
| --- | ---: | --- |
| `Modules/StatusBar/StatusBarModule.swift` | 328 | 状态栏歌词显示、滚动定时器、动态菜单 |
| `Modules/StatusBar/StatusBarTextFormatter.swift` | 129 | 字号/字数/截断/滚动窗口/持久化 |
| `Modules/MediaCenter/MediaCenterModule.swift` | 300 | Now Playing 推送、占位封面、远程命令 |
| `Modules/Settings/SettingsModule.swift` | 196 | 设置模型、主题预设、窗口入口与歌单闭包 |
| `Modules/Settings/SettingsWindowController.swift` | 645 | 设置窗口五区布局、控件同步、动作处理 |
| `Modules/Playlist/PlaylistModule.swift` | 248 | 歌单持久化、恢复、追加、添加、移除、清空 |
| `Modules/Playlist/MusicLibraryScanner.swift` | 292 | 文件夹/文件列表扫描、元数据/封面/LRC 匹配 |
| `Modules/Playback/PlaybackModule.swift` | 548 | AVPlayer、循环、`applyPlaylistEdit` |
| `App/MainViewController.swift` | 1135 | 主界面、表格、歌单 CRUD UI、主题 |
| `App/AppDelegate.swift` | 132 | 模块装配与闭包接线 |
| `Scripts/SelfTest/SelfTestMain.swift` | 1331 | 7 组 192 项离线自测 |

> 完整测试证据见 `docs/模块5-7测试与验证报告.md`，实现过程、报错与修复 diff 见 `docs/模块5-7开发日志.md`。


---

<a id="part-7"></a>

# 第 7 部分：模块 5–7 与歌单管理 开发日志

> 来源：`docs/模块5-7开发日志.md`

## LyricBar 模块 5–7 与歌单管理 开发日志

日期：2026-12-19（Asia/Shanghai）  
环境：macOS 13.7.8，Intel x86_64（十代 i5 / 8 GB），Xcode 15.2 / Swift 5.9.2  
工程根：`/Users/dodo-effort/Doubao/chats/2026-12-19/new-chat-3/LyricBar`  
Debug 产物：`/tmp/LyricBarDerivedData/Build/Products/Debug/LyricBar.app`

> 说明：本日志按开发阶段记录设计取舍、命令、报错与最小修复 diff，以及真实 App 验证过程。所有修改均在既有模块 1–4 工程上增量完成，未大面积重写已有播放/歌词解析逻辑。

---

### 0. 阶段总览

| 阶段 | 内容 | 结果 |
| --- | --- | --- |
| A | 评估“基于 QuickTime 播放器内核”可行性 | 不采用，保留 AVPlayer |
| B | 扩展歌单数据层（trackPaths、追加导入、添加、移除、清空、恢复） | 编译通过，自测 43 项通过 |
| C | 扩展 PlaybackModule（`applyPlaylistEdit` 编辑时保持播放） | 编译通过 |
| D | 实现模块 5 状态栏实时歌词与菜单 | 完成 |
| E | 实现模块 6 媒体中心与远程命令 | 完成 |
| F | 实现模块 7 设置模块与设置窗口 | 完成 |
| G | 主界面与 AppDelegate 接线、主题色应用、pbxproj 登记 | 0 error / 0 warning |
| H | 扩展独立自测脚本与断言（第 5–7 组） | 192 PASS / 0 FAIL |
| I | 真实 App 第一轮/第二轮 UI 与功能验证 | 完成，修复 1 个复选框回显 bug |
| J | 真实 App 第三轮：系统媒体键、控制中心、状态栏菜单退出、偏移按钮 | 全部验证通过 |
| K | 文档、日志、截图归档与测试偏好清理 | 完成 |

---

### A. QuickTime 播放器内核评估

原始命令与输出归档：`docs/logs/quicktime-evaluation-2026-12-19.log`；结论文档：`docs/QuickTime内核评估.md`。

执行的关键命令：

```bash
ls -ld "/System/Applications/QuickTime Player.app"
mdls -name kMDItemCFBundleIdentifier "/System/Applications/QuickTime Player.app"
otool -L "/System/Applications/QuickTime Player.app/Contents/MacOS/QuickTime Player" \
  | grep -iE 'AVFoundation|AVKit|CoreMedia|QTKit'
ls -d /System/Library/Frameworks/QTKit.framework
sdef "/System/Applications/QuickTime Player.app" \
  | grep -E '<(class|command|property)' | head -12
```

观察结果：

- QuickTime Player 存在，Bundle ID `com.apple.QuickTimePlayerX`；
- 可执行文件链接 `AVFoundation`、`AVKit`、`CoreMedia`、`CoreMediaIO`，**不链接 QTKit**；
- `QTKit.framework` 目录在系统中仍存在，但 QuickTime Player 未使用；`/System/Library/Frameworks` 无 QuickTime 框架；
- `sdef` 仅暴露文档级 AppleScript（`open URL`、`play`、`pause`、`resume`、`stop`、`trim`、`present` 等），没有可嵌入的播放器内核 API。

结论与取舍：

1. QuickTime Player 是独立 GUI 应用，无法把播放内核嵌入 LyricBar 主窗口；
2. 它与 AVPlayer 同属 AVFoundation 媒体栈，改用 QuickTime 不增加解码能力；
3. 外部 AppleScript 控制只能弹独立窗口、轮询播放位置，跨进程延迟与权限弹窗无法满足状态栏 0.2–0.4 秒歌词同步；
4. 系统媒体中心会话会被 QuickTime 接管，与模块 6 目标冲突；
5. 额外进程在 8 GB 机器上不划算。

最终决策：**不采用 QuickTime，保留当前 AVPlayer 实现**；评估文档与原始日志一并归档。

---

### B. 歌单数据层扩展

修改文件：

- `LyricBar/Modules/Playlist/MusicLibraryScanner.swift`
- `LyricBar/Modules/Playlist/PlaylistModule.swift`
- `LyricBar/Modules/Playback/PlaybackModule.swift`

实现要点：

1. `MusicLibraryScanner`
   - 抽出 `buildTracks(from:folder:startedAt:)`，文件夹扫描与单文件列表解析共用元数据/封面/LRC 匹配；
   - 新增 `scanFileURLs(_:)`：仅接受存在、非隐藏、常规文件且扩展名为 `mp3/flac/m4a`（大小写不敏感）；按输入顺序去重；按目录按需缓存 LRC 文件索引；全部无效时抛 `noSupportedAudioFiles`；错误描述统一为“没有找到支持的音频文件（.mp3、.flac、.m4a）。”。
2. `PlaylistModule`
   - 新增 `library.trackPaths` 持久化（`[String]`）；空歌单也写入空数组，避免重启后回退旧 `lastFolderPath` 扫描；
   - `hasPersistedPlaylist`、`restorePlaylist()`：优先按 `trackPaths` 恢复，剔除失效路径并写回；空数组直接得到空歌单；无 `trackPaths` 键时兼容旧版回退 `lastFolderPath` 扫描并补写；彻底为空时移除 `library.lastFolderPath`；
   - `sourceFolder` 改为由当前曲目路径公共父目录推导，跨目录歌单为 `nil`；
   - 新增 `importFolder(_:appending:)`、`addFiles(_:) -> PlaylistAddSummary`、`removeTracks(at:)`、`removeTrack(at:)`、`clear()`；
   - 全部写操作统一发出 `.playlistDidChange`。
3. `PlaybackModule.applyPlaylistEdit(_:)`
   - 空列表：停止播放、清空当前索引、时间归零；
   - 当前曲目仍存在：只更新列表与索引，不重载 AVPlayer，保留进度与播放状态；
   - 当前曲目被移除：加载 `min(oldIndex, count - 1)`；原本播放中则续播，原本暂停/未播则加载为停止状态；
   - 原本无当前曲目：只更新列表，不自动选中。

---

### C. 模块 5 实现：状态栏实时歌词

重写 `LyricBar/Modules/StatusBar/StatusBarModule.swift`，复用并登记 `StatusBarTextFormatter.swift`。

实现过程：

1. `NSStatusItem` 使用 `variableLength`，按钮 `image = music.note` 模板图标 + `imagePosition = .imageLeading`，设置 `accessibilityDescription = "LyricBar 状态栏歌词"`，便于 VoiceOver 与自动化识别。
2. 标题优先级：
   - 当前歌词行非空 → 歌词；
   - 无当前行但有曲目 → `♪ 歌名`；
   - 无曲目 → `♪ LyricBar`。
3. 订阅 `.playbackTrackDidChange`、`.playbackStateDidChange`、`.lyricsCurrentLineDidChange`、`.lyricsDocumentDidChange`、`.statusBarStyleDidChange`、`.playlistDidChange`，只刷新标题与滚动状态，不读写磁盘。
4. 简单滚动：仅当 `StatusBarTextFormatter.needsScrolling` 为真时启动 0.4 秒 `Timer`，每步 `scrollOffset += 1`，`scrollingWindow` 返回 `maxCharacters` 个字符窗口；截断/无需滚动立即 `invalidate()`。
5. 状态栏按钮挂 `NSMenu`，`NSMenuDelegate.menuNeedsUpdate` 每次重算菜单：头项（未在播放/曲名+歌词）、播放/暂停（动态标题）、上一首、下一首、打开主窗口、退出 LyricBar；歌单为空时禁用播放控制项。
6. 不创建任何独立歌词浮窗。

验证中观察到：状态栏项辅助功能描述为 `LyricBar 状态栏歌词`；无曲目时 `title=♪ LyricBar`，菜单项 `未在播放[false] 播放[true] 上一首[true] 下一首[true] 打开主窗口[true] 退出 LyricBar[true]`；播放 A_长夜 后状态栏依次显示“第五句用来验证滚动”“慢歌第二句”“第八句”等；C_无歌词 时显示 `♪ C_无歌词`，菜单头项变为曲名且播放项显示“暂停”。

---

### D. 模块 6 实现：系统媒体中心集成

重写 `LyricBar/Modules/MediaCenter/MediaCenterModule.swift`。

1. `bootstrap()`：注册远程命令、订阅播放通知、首次推送 Now Playing。
2. Now Playing 字典包含标题、歌手、专辑、时长、elapsed、playbackRate 与 `MPMediaItemArtwork`；无内嵌封面时生成 512×512 蓝色渐变“♪”占位图并缓存（按曲目 URL 比对），有封面时使用 `Track.artworkData`。
3. 时间节流：`handleTimeUpdate` 距上次 elapsed 变化不足 0.95 秒不写回；曲目/状态变化立即推送。
4. 日志格式：`[LyricBar] 系统媒体中心已更新：<曲名> — <歌手>（播放中/已暂停，封面：默认占位封面/内嵌封面）`。
5. 远程命令：`playCommand`、`pauseCommand`、`togglePlayPauseCommand`、`nextTrackCommand`、`previousTrackCommand`、`changePlaybackPositionCommand`，回调统一 `Task { @MainActor }` 转发；`commandTargets` 记录 token，`deinit` 时 `removeTarget` 并移除观察者；歌单为空时禁用全部命令。
6. `playlistDidChange` 时更新命令可用性，无曲目时清空 Now Playing 标题键并刷新。

---

### E. 模块 7 实现：设置模块与设置窗口

修改/新增文件：

- `LyricBar/Modules/Settings/SettingsModule.swift`
- `LyricBar/Modules/Settings/SettingsWindowController.swift`（新增）

1. `SettingsModule`：
   - `AppTheme` 六预设：`系统蓝 #0A84FF`、`薄荷绿 #30D158`、`紫罗兰 #BF5AF2`、`暖橙 #FF9F0A`、`玫瑰粉 #FF375F`、`石墨灰 #8E8E93`；
   - 主题持久化 `settings.themeColorHex`，写入前归一化为不透明 sRGB，发 `.settingsThemeDidChange`；
   - `autoRestorePlaylist`（`library.autoRestoreEnabled`，默认 true）、`appendFolderOnImport`（`library.appendOnFolderImport`，默认 false）；
   - 状态栏样式 getter/setter 走 `StatusBarStyleStore` 发 `.statusBarStyleDidChange`；
   - 持有 `SettingsWindowController` 复用窗口；提供 `onOpenMainWindow/onImportFolder/onAddFiles/onRemoveSelectedTrack/onClearPlaylist` 闭包。
2. `SettingsWindowController`：
   - 纯代码 `NSWindow` 560×640，`FlippedDocumentView` + `NSScrollView` + 垂直 `NSStackView`；
   - 五区：外观（主题下拉 + `NSColorWell` + hex）、歌词（输入框 + `NSStepper` ±100 + `−100`/`+100`/`归零`，范围 ±60000）、播放（循环下拉）、状态栏（字号/最大字数/截断或滚动分段 + 预览 + 提示）、歌单（统计 + 添加/导入/移除/清空 + 两个复选框）；
   - 订阅 `.playlistDidChange`、`.lyricsOffsetDidChange`、`.playbackRepeatModeDidChange`、`.settingsThemeDidChange`、`.statusBarStyleDidChange`，双向刷新；
   - 歌单按钮动作先关闭设置窗口，再通过 settings 闭包让 AppDelegate 显示主窗口并在下一轮主线程 RunLoop 调主界面面板/确认框。

#### 编译报错与最小修复

**报错 1：`NSColorWell.supportsAlpha` 在 macOS 13 SDK 不可用（macOS 14+ API）。**

```diff
-        colorWell.supportsAlpha = false
          colorWell.target = self
          colorWell.action = #selector(colorWellChanged(_:))
```

改为不在 `NSColorWell` 上设置该属性，在 `SettingsModule.setThemeColor` 中用 `usingColorSpace(.sRGB)` 取红绿蓝分量重组为 alpha=1 的颜色并生成 hex，效果同样保证主题色不透明：

```swift
let rgb = color.usingColorSpace(.sRGB) ?? color
let opaque = NSColor(srgbRed: rgb.redComponent, green: rgb.greenComponent, blue: rgb.blueComponent, alpha: 1)
```

**报错 2：`MainViewController.removeSelectedPlaylistTrack` 中未使用的 `playbackModule` 解包触发编译告警。**

```diff
-        guard let playback = playbackModule else { ... }
-        // 后续实际只调用 playlist 的移除接口
+        // 移除时通过 playlist/playback 已有接口处理，不再做无用的 playbackModule 解包
```

按最小改动删除无用解包后，Debug 构建为 0 error / 0 warning。

---

### F. 主界面与装配改动

1. `MainViewController`
   - 新增 `PlaylistTableView` 子类，拦截 keyCode 51（Delete）与 117（Forward Delete）触发移除所选；
   - 表格支持右键菜单（播放 / 在访达中显示 / 从歌单移除），`NSMenuDelegate` 动态更新可用性；
   - 顶部新增“添加歌曲”按钮；空状态新增“添加歌曲…”；`headerSpinner` 左移避让；
   - 新增 `configure(playlist:playback:lyrics:settings:)`、`presentImportFolderPanel`、`presentAddFilesPanel`、`removeSelectedPlaylistTrack`、`confirmClearPlaylist`；
   - `importFolder` 按 `settings.appendFolderOnImport` 走 `applyPlaylistEdit`（追加/保留播放）或 `setPlaylist`（替换并停止）；
   - `addFiles` 使用 `PlaylistAddSummary` 弹结果提示；
   - 订阅 `.settingsThemeDidChange` 调用 `applyThemeColor`；标题摘要改为 `tracks.filter(\.hasLyrics).count` 且无来源时显示“我的歌单”。
2. `UI/PlayerBarView.swift`、`UI/LyricsPanelView.swift`、`LyricLineCellView`
   - 增加 `applyThemeColor(_:)`，歌词行 cell 接受 accentColor；高亮、进度/音量、播放按钮圆底、空状态图标随之更新。
3. `AppDelegate`
   - 懒加载装配六模块，依赖注入（lyrics/statusBar/mediaCenter/settings）；
   - `configure(playlist:playback:lyrics:settings:)` 后接线状态栏“打开主窗口”与设置窗口五个歌单/主窗口闭包；闭包先 `showMainWindow()` 再 `DispatchQueue.main.async` 调主界面方法；
   - 关闭主窗口不退出；点击 Dock 图标重新显示主窗口。
4. `project.pbxproj`
   - 登记 `StatusBarTextFormatter.swift`（fileRef `AB000000000000000000003C`、buildFile `AB000000000000000000003E`）到 StatusBar group 与 Sources；
   - 登记 `SettingsWindowController.swift`（fileRef `AB000000000000000000003D`、buildFile `AB000000000000000000003F`）到 Settings group 与 Sources。

构建命令：

```bash
cd "/Users/dodo-effort/Doubao/chats/2026-12-19/new-chat-3/LyricBar"
xcodebuild -project LyricBar.xcodeproj -scheme LyricBar -configuration Debug \
  -derivedDataPath /tmp/LyricBarDerivedData -jobs 2 build \
  > docs/logs/build-modules5-7-2026-12-19.log 2>&1
```

结果：`** BUILD SUCCEEDED **`，`grep -c 'warning:'` = 0，`grep -c 'error:'` = 0。

---

### G. 自测扩展（192 项）

修改：

- `Scripts/run_self_test.sh`：追加 `StatusBarTextFormatter.swift`、`MediaCenterModule.swift` 参与编译，链接 `-framework AppKit -framework MediaPlayer`；继续使用 `-O` 与 90s watchdog（此前已验证 Swift 5.9.2 `-Onone` 下 `@main async` 与主线程隔离 Task 组合可能挂起，自测用 `-O` 规避）。
- `Scripts/SelfTest/SelfTestMain.swift`：新增
  - 第 5 组 `PlaylistEditTests`（43 项）：扫描单文件列表、去重、过滤隐藏/不支持、追加导入、添加汇总、移除/清空不删本地文件、`trackPaths` 持久化、空歌单保存空数组、恢复失效路径剔除、旧版 `lastFolderPath` 兼容、`applyPlaylistEdit` 当前曲目保留/移除续播/暂停保持/空列表停止；
  - 第 6 组 `MediaCenterTests`（15 项）：命令注册与启用/禁用状态、无歌单禁用、占位封面生成与缓存、Now Playing 字段组装、日志文案辅助等；
  - 第 7 组 `StatusBarFormatterTests`（24 项）：截断保留 N-1 + “…”（最小 4）、滚动窗口长度与循环偏移、无需滚动判定、样式大小默认/非法回退、字数 4…40 钳制、读写往返。

#### 自测初版中的两处错误期望（已修正）

1. 初版断言滚动窗口长度为“文本长度 + 分隔符长度”，实际设计是窗口只取 `maxCharacters` 个字符（超出部分循环平移），修正期望为 `maxCharacters`；
2. 初版断言“过小字数回退默认 12”，实际实现及设计为钳制到最小值 4，修正期望为“过小字数钳制为 4”。

修正后全量运行：

```bash
./Scripts/run_self_test.sh docs/logs/self-test-modules5-7-2026-12-19.log --reuse-fixtures
```

分组统计：

| 组 | 内容 | 通过 | 失败 |
| --- | --- | ---: | ---: |
| 1 | LRCParser 标准 LRC 解析 | 23 | 0 |
| 2 | LyricsModule 逐句对齐、毫秒偏移与持久化 | 29 | 0 |
| 3 | MusicLibraryScanner / PlaylistModule 离线导入歌单 | 33 | 0 |
| 4 | PlaybackModule AVPlayer 播放、自动切歌与循环模式 | 25 | 0 |
| 5 | PlaylistModule 添加/追加/移除/清空/恢复 | 43 | 0 |
| 6 | MediaCenterModule Now Playing 与远程媒体命令 | 15 | 0 |
| 7 | StatusBarTextFormatter / Store 截断、滚动与持久化 | 24 | 0 |
| **合计** | | **192** | **0** |

> 注：`docs/logs/self-test-group7-2026-12-19.log` 是修正期望前的旧分组日志（22 PASS / 2 FAIL），仅作过程留档；最终结果以 `docs/logs/self-test-modules5-7-2026-12-19.log` 为准。

---

### H. 真实 App 验证

使用合成的 FLAC 测试音频（每首仅数秒，带同名 LRC / 无歌词 / 含内嵌封面素材在自测目录）在真实 Debug App 上分三轮验证；辅助工具为临时编译的 `/tmp/click`（CGEvent 鼠标点击）、`/tmp/media_key`（NX_KEYTYPE 媒体键事件）、`/tmp/winlist` 与 `osascript`（System Events 辅助功能读取与操作）。临时素材放在 `/tmp/LyricBarUiFixtures`（A_长夜 8 行词、B_慢歌 2 行词、C_无歌词）与 `/tmp/LyricBarExtra/D_new.flac`（复制自 C_无歌词，加快添加/导入验证），不属于项目文件。

#### 第一轮（PID 47606，日志 `docs/logs/ui-run-modules5-7-round1-2026-12-19.log`）

1. 预置 `library.trackPaths` 三首测试曲，启动日志 `歌单恢复成功：3 首歌曲`；辅助功能读取到窗口按钮“添加歌曲/导入文件夹”、摘要“共 3 首歌曲 · 2 首带歌词 · LyricBarUiFixtures”、表格 3 行。
2. 状态栏项 `description=LyricBar 状态栏歌词`；无曲目时 `title=♪ LyricBar`，菜单项完整可见且歌单控制项在无歌单时禁用；点击菜单“播放”开始播放 A_长夜，日志 `系统媒体中心已更新：A_长夜 — 未知歌手（播放中，封面：默认占位封面）`；状态栏随歌词切换显示“第五句用来验证滚动”“慢歌第二句”“第八句”等；C_无歌词 时回退 `♪ C_无歌词`。
3. 单曲循环下 A_长夜循环可稳定复现；菜单的下一首/上一首/播放/打开主窗口均可达。
4. 设置窗口五区控件可见；通过辅助功能扁平遍历 `entire contents of scroll area 1` 定位控件，验证主题预设“紫罗兰”→ `settings.themeColorHex=#BF5AF2`、十六进制标签 `#BF5AF2`；歌词偏移输入 `250` 回车 → `lyrics.offsetMilliseconds=250`、主窗口静态文本 `+250 ms`；循环模式选“单曲循环”→ `playback.repeatMode=single`、主窗口显示“单曲循环”；状态栏字号/字数/超长处理修改 → defaults `statusBar.textSize=large`、`statusBar.maxCharacters=8`、`statusBar.overflowMode=scroll`。
5. 状态栏滚动实测（以 0.25 秒轮询状态栏标题采样）：`|第五句用来验证滚|` → `|五句用来验证滚动|` → `|用来验证滚动  |`；切回截断后采样到 `|第五句用来验证…|`；设置窗口预览文案同步。
6. 观察到首次打开设置窗口时“启动时自动恢复上次歌单”复选框 AX 读到 0（实际默认应为开），定位为设置窗口回显缺陷，转入第二轮前修复。

#### 第二轮（PID 48172，日志 `docs/logs/ui-run-modules5-7-round2-2026-12-19.log`）

前置修复（`SettingsWindowController.swift`，`refreshPlaylistControls()` 内最小改动）：

```diff
     private func refreshPlaylistControls() {
         playlistInfoLabel.stringValue = settings.playlistSummary
+        autoRestoreCheck.state = settings.autoRestorePlaylist ? .on : .off
+        appendImportCheck.state = settings.appendFolderOnImport ? .on : .off
         let hasTracks = !settings.playlist.tracks.isEmpty
         removeSelectedButton.isEnabled = hasTracks
         clearPlaylistButton.isEnabled = hasTracks
         addFilesButton.isEnabled = true
         importFolderButton.isEnabled = true
     }
```

重新编译后验证设置窗口回显：`POPUP 主题色预设=紫罗兰 / FIELD 歌词偏移毫秒=250 / POPUP 循环模式=单曲循环 / POPUP 状态栏文字大小=大 / POPUP 状态栏最大显示字数=8 个字 / CHECK 启动时自动恢复上次歌单=1 / CHECK 导入文件夹时追加到当前歌单（不替换）=0`。

歌单 CRUD 实测：

1. **添加歌曲**：点击顶部“添加歌曲”打开面板（窗口名“添加歌曲”），`Cmd+Shift+G` 输入 `/tmp/LyricBarExtra/D_new.flac` 回车两次；日志 `添加歌曲完成：新增 1 首，已在歌单 0 首，跳过无效 0 首；当前歌单共 4 首`；摘要“共 4 首歌曲 · 2 首带歌词 · LyricBarUiFixtures”、表格 4 行、`trackPaths` 4 项。
2. **Delete 键移除**：点击第 3 行 C_无歌词 开始播放后发送 Delete 键；日志 `从歌单移除：C_无歌词（C_无歌词.flac）；剩余 3 首，本地文件未删除`；自动续播 D_new，`trackPaths=[A,B,D_new]`。
3. **设置窗口移除所选**：点击第 3 行 D_new，`⌘,` 打开设置点击“移除所选…”；日志 `从歌单移除：D_new（D_new.flac）；剩余 2 首，本地文件未删除`；自动切到 B_慢歌。
4. **追加导入**：设置勾选“导入文件夹时追加到当前歌单（不替换）”→ defaults `library.appendOnFolderImport=1`；主窗口点“导入文件夹”选择 `/tmp/LyricBarExtra`；日志 `歌单追加导入完成：LyricBarExtra 内 1 首，带歌词 0 首，带封面 0 首，元数据回退 1 首，耗时 0.00s；当前歌单共 3 首`；B_慢歌保持暂停（日志 `B_慢歌（已暂停）`），`trackPaths=[A,B,D_new]`。
5. **清空歌单**：设置点击“清空歌单…”→ 主窗口弹出 sheet，文本“清空歌单？将从歌单中移除全部 3 首歌曲。此操作不会删除本地的音频文件与歌词文件。”，按钮“取消/清空”；点击“清空”后日志 `歌单已清空：移除 3 首，本地文件未删除`；界面只剩“还没有音乐”空状态，`defaults read com.lyricbar.local library.trackPaths` 为空数组 `()`，本地 `/tmp/LyricBarUiFixtures/{A_长夜,B_慢歌,C_无歌词}.flac` 与 `/tmp/LyricBarExtra/D_new.flac` 均保留。

#### 第三轮（PID 48449，日志 `docs/logs/ui-run-modules5-7-round3-2026-12-19.log`）

本轮补充系统级交互验证：

1. **状态栏菜单退出**：打开状态栏菜单，`AXPress` 标题为“退出 LyricBar”的菜单项，1.2 秒后 `pgrep` 无残留进程，退出成功。
2. **重新恢复歌单**：设置 `library.trackPaths` 为三首测试曲、偏移 0、列表循环、清空状态栏样式键后启动；日志 `歌单恢复成功：3 首歌曲`，窗口正常恢复。
3. **系统媒体键**：编译临时工具 `/tmp/media_key`（`NSEvent.otherEvent(.systemDefined, subtype: 8)` + `data1 = (key << 16) | (flags << 8)`，key 16 播放/暂停、17 下一首、18 上一首，post 到 `.cghidEventTap`）：
   - 发送 `17`（下一首）：日志 `系统媒体中心已更新：B_慢歌 — 未知歌手（播放中，封面：默认占位封面）`，主窗口文本显示 B_慢歌；
   - 发送 `16`（播放/暂停）：日志 `B_慢歌（已暂停）`，主窗口歌词高亮与时间停止；再次发送 `16`：日志 `B_慢歌（播放中）`；
   - 发送 `18`（上一首）：日志 `A_长夜（播放中）`，主窗口显示 A_长夜。
4. **控制中心 Now Playing**：点击菜单栏控制中心图标，控制中心卡片显示曲名、`未知歌手 – 未知专辑`、蓝色渐变音符占位封面、暂停/下一首按钮；点击卡片暂停按钮，日志在 23:02:23 输出 `A_长夜（已暂停）`；点击播放按钮，23:02:44 输出 `A_长夜（播放中）`；再次点击控制中心卡片区域截图保存为 `docs/images/07-control-center-now-playing.png`（仅裁剪播放卡片，避免带出无关桌面信息）。
5. **设置窗口偏移按钮**：打开设置，依次点击 `+100` 两次 → defaults `lyrics.offsetMilliseconds=200`、主窗口文本 `+200 ms`；点击 `−100` → `100`；点击 `归零` → `0`、主窗口 `0 ms`，按钮与持久化全部正常。
6. 验证完成后停止实例（`kill`，必要时 `pkill -9` 清理），删除全部业务测试键，仅保留 `NSWindow Frame LyricBar.MainWindow`；同时删除系统保存的 `NSNavLastRootDirectory`（曾指向 `/tmp/LyricBarExtra`）等临时面板键。

---

### I. 遇到的问题与处理记录

| 问题 | 现象 | 处理 |
| --- | --- | --- |
| `NSColorWell.supportsAlpha` 编译失败 | macOS 13 SDK 无此属性（14+） | 删除该调用，在 `SettingsModule.setThemeColor` 归一化不透明 sRGB |
| `removeSelectedPlaylistTrack` 编译告警 | 未使用的 `playbackModule` 解包 | 删除无用解包 |
| 自测两处期望与实现不符 | 滚动窗口长度、过小字数处理 | 核对设计后修正断言期望，不改业务代码 |
| 设置窗口复选框初始未回显 | 默认应为开的“自动恢复上次歌单”在 AX 读到 0 | `refreshPlaylistControls()` 补两行 `state` 同步，最小改动修复并重编译验证 |
| 状态栏 AX 定位偶发 `-1728` | 状态栏标题随歌词变化，AppleScript 按标题引用会失效 | 改用 `menu bar item 1 of menu bar 2` 或直接按坐标点击，仅影响自动化脚本 |
| 表格行 `AXPress` 无效 | 对 table row 执行 AXPress 返回 missing value 且不选中 | 使用 `/tmp/click` 点击行坐标（row1 y=197、row2 y=253、row3 y=309，高 56） |
| 设置窗口控件无法按层级 `of scroll area 1` 取得 | 滚动区域内容为扁平 AX 列表 | 遍历 `entire contents of window "LyricBar 设置"` 按 role+title/description 匹配 |
| `osascript` 查询 ControlCenter 进程挂起 | 系统控制中心进程 AX 查询可能无响应 | 中止查询，改为按菜单栏图标坐标点击并用截图与日志验证 |
| `kill` 后短暂仍可见进程 | 应用退避/清理延迟 | 等待后 `pkill -9` 兜底，确认无残留再清理 defaults |

---

### J. 交付前清理与归档

归档文件：

- `docs/logs/build-modules5-7-2026-12-19.log`（最终构建日志，`BUILD SUCCEEDED`，0 error / 0 warning）
- `docs/logs/self-test-modules5-7-2026-12-19.log`（最终 192 PASS / 0 FAIL）
- `docs/logs/self-test-group6-2026-12-19.log`、`docs/logs/self-test-group7-2026-12-19.log`（分组调试留档，group7 为修正前旧版）
- `docs/logs/ui-run-modules5-7-round1-2026-12-19.log`
- `docs/logs/ui-run-modules5-7-round2-2026-12-19.log`
- `docs/logs/ui-run-modules5-7-round3-2026-12-19.log`
- `docs/logs/quicktime-evaluation-2026-12-19.log`
- 截图：`docs/images/03-main-purple-theme.png`、`04-settings-overview.png`、`05-settings-configured.png`、`06-empty-after-clear.png`、`07-control-center-now-playing.png`、`08-menubar-lyric.png`、`09-main-blue-lyrics.png`（另有既有 `01-playing-lyrics.png`、`02-no-lyrics-placeholder.png`）

测试状态清理：

- 已结束所有 LyricBar 测试进程（`pgrep` 无残留）。
- 已删除 `com.lyricbar.local` 中的业务测试键：`library.trackPaths`、`library.lastFolderPath`、`library.autoRestoreEnabled`、`library.appendOnFolderImport`、`lyrics.offsetMilliseconds`、`playback.repeatMode`、`playback.volume`、`settings.themeColorHex`、`statusBar.textSize`、`statusBar.maxCharacters`、`statusBar.overflowMode`，以及 `NSNavLastRootDirectory` 等系统文件面板临时键；仅保留窗口位置 `NSWindow Frame LyricBar.MainWindow`。
- 未删除任何用户工程文件；`/tmp/LyricBarUiFixtures`、`/tmp/LyricBarExtra` 为本次验证临时素材，可按需清理，不影响工程编译与自测（自测脚本会自行生成素材）。

最终状态：模块 1–7 全部实现，Debug 构建 0 error / 0 warning，独立自测 192/192 通过，真实 App 三轮验证通过。文档交付：`README.md`、`docs/QuickTime内核评估.md`、`docs/模块5-7设计与实现.md`、本开发日志、`docs/模块5-7测试与验证报告.md`。


---

<a id="part-8"></a>

# 第 8 部分：模块 5–7 与歌单管理 测试与验证报告

> 来源：`docs/模块5-7测试与验证报告.md`

## LyricBar 模块 5–7 与歌单管理 测试与验证报告

日期：2026-12-19（Asia/Shanghai）  
被测工程：`LyricBar.xcodeproj`（Debug，Bundle ID `com.lyricbar.local`）  
测试环境：macOS 13.7.8（Intel x86_64，十代 i5 / 8 GB 内存），Xcode 15.2 / Swift 5.9.2

### 1. 验证结论摘要

| 项目 | 结果 | 证据 |
| --- | --- | --- |
| Debug 构建 | **通过**，`BUILD SUCCEEDED`，0 error / 0 warning | `docs/logs/build-modules5-7-2026-12-19.log` |
| 独立自测（7 组） | **192 项通过 / 0 项失败** | `docs/logs/self-test-modules5-7-2026-12-19.log` |
| 真实 App 第一轮（状态栏/设置/主题/滚动） | 通过 | `docs/logs/ui-run-modules5-7-round1-2026-12-19.log`；`docs/images/04-settings-overview.png`、`05-settings-configured.png`、`08-menubar-lyric.png`、`09-main-blue-lyrics.png` |
| 真实 App 第二轮（歌单 CRUD/持久化/复选框回显） | 通过（期间修复 1 个复选框回显 bug 并重编译验证） | `docs/logs/ui-run-modules5-7-round2-2026-12-19.log`；`docs/images/03-main-purple-theme.png`、`06-empty-after-clear.png` |
| 真实 App 第三轮（媒体键/控制中心/状态栏退出/偏移按钮） | 通过 | `docs/logs/ui-run-modules5-7-round3-2026-12-19.log`；`docs/images/07-control-center-now-playing.png` |
| QuickTime 内核评估 | 结论：不采用，保留 AVPlayer | `docs/QuickTime内核评估.md`、`docs/logs/quicktime-evaluation-2026-12-19.log` |
| 测试状态清理 | 完成，测试实例已退出，业务测试键已删除 | 见第 6 节 |

---

### 2. 构建验证

```bash
xcodebuild \
  -project LyricBar.xcodeproj \
  -scheme LyricBar \
  -configuration Debug \
  -derivedDataPath /tmp/LyricBarDerivedData \
  -jobs 2 build \
  > docs/logs/build-modules5-7-2026-12-19.log 2>&1
```

- 末尾：`** BUILD SUCCEEDED **`
- `grep -c 'warning:'` → `0`
- `grep -c 'error:'` → `0`
- 产物：`/tmp/LyricBarDerivedData/Build/Products/Debug/LyricBar.app`

新增源文件 `StatusBarTextFormatter.swift` 与 `SettingsWindowController.swift` 已正确登记进 `project.pbxproj` 并参与链接，无 “no such module”、无未解析符号。

---

### 3. 独立自测（192 项）

执行命令：

```bash
cd "/Users/dodo-effort/Doubao/chats/2026-12-19/new-chat-3/LyricBar"
./Scripts/run_self_test.sh docs/logs/self-test-modules5-7-2026-12-19.log --reuse-fixtures
```

自测脚本以 `swiftc -O` 编译全部测试相关源文件（含 `StatusBarTextFormatter.swift`、`MediaCenterModule.swift`，链接 `AppKit`、`MediaPlayer`），带 90 秒看门狗与每次临时 `UserDefaults` suite（`LyricBarSelfTest.*`，跑完清理），不依赖真实音乐库。

| 组 | 测试主题 | 覆盖要点 | 通过 | 失败 |
| --- | --- | --- | ---: | ---: |
| 1 | LRCParser | 标准 `[mm:ss.xx]`、多时间标签、同时间合并、编码回退（UTF-8/GB18030）、BOM/CRLF | 23 | 0 |
| 2 | LyricsModule | 同名 LRC 自动加载、逐句二分定位、前奏/空档、偏移 ±ms 与持久化、通知 | 29 | 0 |
| 3 | MusicLibraryScanner / PlaylistModule | 递归扫描、隐藏/包目录/不支持扩展名过滤、元数据缺失回退、内嵌封面、`lastFolderPath` 兼容、空目录错误 | 33 | 0 |
| 4 | PlaybackModule | AVPlayer 播放/暂停/上下首/seek/音量、自然结束自动切歌、列表/单曲/关闭循环、末曲停止归零 | 25 | 0 |
| 5 | PlaylistModule 歌单编辑 | `scanFileURLs` 去重与过滤、追加导入、`addFiles` 汇总计数、移除/清空不删本地文件、`trackPaths` 持久化、空歌单保存空数组、失效路径剔除、旧版兼容、`applyPlaylistEdit` 保留进度/被移除曲目续播/暂停保持/空列表停止 | 43 | 0 |
| 6 | MediaCenterModule | 命令注册目标、启用/禁用切换、歌单为空禁用、占位封面生成/缓存、Now Playing 字段与日志文案、无曲目清理 | 15 | 0 |
| 7 | StatusBarTextFormatter / Store | 截断保留 N-1 + “…”（最小 4）、滚动窗口取 `maxCharacters` 字符并循环偏移、无需滚动判定、字号默认/非法回退、字数上限下限钳制、读写往返 | 24 | 0 |
| **合计** | | | **192** | **0** |

过程说明：

- 第 7 组首次运行出现 2 项 FAIL，核对设计后确认是测试期望写错（滚动窗口应取 `maxCharacters` 个字符；过小字数应钳制为 4 而非回退 12），修正测试后通过；对应旧日志 `docs/logs/self-test-group7-2026-12-19.log` 仅作留档，最终以全量日志为准。
- 第 6 组分组日志 `docs/logs/self-test-group6-2026-12-19.log`（15 PASS）。
- 全量日志末尾：`自测完成：192 项通过，0 项失败`。

---

### 4. 真实 App 验证

说明：真实 App 验证使用合成短 FLAC 音频与手写 LRC（A_长夜 12 秒 8 行词、B_慢歌 9 秒 2 行词、C_无歌词 8 秒），便于在几十秒内完整观察自动切歌、歌词切换与滚动；D_new 为复制 C_无歌词 的临时文件。自动化辅助工具通过 CGEvent / NX_SYSDEFINED 事件和 System Events 辅助功能读取驱动，不修改工程源码。

#### 4.1 模块 5：状态栏实时歌词

| 验证点 | 操作与观察 | 结果 |
| --- | --- | --- |
| 状态栏项创建 | AX 读到状态栏项 `description=LyricBar 状态栏歌词`，窗口列表出现 layer 25 状态栏窗口 | 通过 |
| 无曲目文案 | 无曲目时状态栏标题 `♪ LyricBar` | 通过 |
| 歌词优先/回退 | A_长夜 播放时显示“第五句用来验证滚动”“第八句”等；B_慢歌显示“慢歌第二句”；C_无歌词 显示 `♪ C_无歌词` | 通过 |
| 曲目切换刷新 | 自动/手动切歌及媒体键切歌后状态栏同步变化，无需重启应用 | 通过 |
| 截断模式 | 设置大字号/8 字/截断后采样状态栏标题：`第五句用来验证…`；预览同步“超长时保留前 7 个字符并追加‘…’” | 通过 |
| 简单滚动 | 设置 8 字/滚动后 0.25s 轮询采样：`\|第五句用来验证滚\|` → `\|五句用来验证滚动\|` → `\|用来验证滚动  \|`，每 0.4s 左移 1 字符并循环 | 通过 |
| 无歌单禁用 | 清空歌单/无曲目时菜单头项“未在播放”，播放/上一首/下一首为禁用态（AX `enabled=false`） | 通过 |
| 状态栏菜单项 | 菜单包含头项、播放/暂停、上一首、下一首、打开主窗口、退出 LyricBar；有曲目时可用 | 通过 |
| 菜单播放控制 | 通过状态栏菜单“播放”起播 A_长夜；菜单“下一首/上一首/打开主窗口”可达 | 通过 |
| 菜单退出 | 第三轮 `AXPress` “退出 LyricBar”，1.2 秒后 `pgrep` 无进程残留 | 通过 |
| 无悬浮歌词窗口 | 窗口列表仅见主窗口、状态栏项与设置窗口；无额外歌词浮窗 | 通过 |

截图证据：

- `docs/images/08-menubar-lyric.png`：菜单栏状态项显示歌词“第八句”；
- `docs/images/09-main-blue-lyrics.png`：蓝色主题主窗口播放 A_长夜，歌词“第八句”高亮；
- `docs/images/03-main-purple-theme.png`：紫色主题下 A_长夜 播放至 0:10，歌词“第七句”紫色高亮，底部“单曲循环”、歌词偏移 `+250 ms`，顶部“添加歌曲/导入文件夹”。

#### 4.2 模块 6：系统媒体中心

| 验证点 | 操作与观察 | 结果 |
| --- | --- | --- |
| Now Playing 日志 | 播放/切歌时输出 `[LyricBar] 系统媒体中心已更新：<曲名> — <歌手>（播放中/已暂停，封面：默认占位封面）`（第二轮、第三轮日志多次记录） | 通过 |
| 控制中心卡片展示 | 打开菜单栏控制中心，Now Playing 卡片显示曲名（如 A_长夜/B_慢歌）、`未知歌手 – 未知专辑`、蓝色渐变音符占位封面、暂停/下一首按钮 | 通过（截图 `docs/images/07-control-center-now-playing.png` 为裁剪后的卡片区域） |
| 控制中心暂停/播放按钮 | 点击卡片暂停按钮 → 23:02:23 日志 `A_长夜（已暂停）`，卡片变播放三角；点击播放按钮 → 23:02:44 日志 `A_长夜（播放中）`，卡片恢复暂停图标 | 通过 |
| 系统媒体键：下一首 | `/tmp/media_key 17` → 日志 `B_慢歌（播放中）`，主窗口显示 B_慢歌 | 通过 |
| 系统媒体键：播放/暂停 | `/tmp/media_key 16` → `B_慢歌（已暂停）`；再次发送 → `B_慢歌（播放中）` | 通过 |
| 系统媒体键：上一首 | `/tmp/media_key 18` → `A_长夜（播放中）`，主窗口切回 A_长夜 | 通过 |
| 自动切歌联动 | A(12s) → B(9s) → C(8s) → A 循环期间日志与卡片同步刷新 | 通过 |
| 内嵌封面路径 | 自测断言覆盖有封面时构造 `MPMediaItemArtwork` 的分支；真实 App 控制中心截图使用的是无封面测试曲的默认占位封面 | 占位封面已真机确认；内嵌封面控制中心显示未单独截图验证 |
| 远程进度拖动命令 | 已注册 `changePlaybackPositionCommand` 并转发 `seek(to:)`；通过自测验证命令注册/启用，未在控制中心 UI 上手动拖拽进度条验证 | 代码与自测覆盖 |

#### 4.3 模块 7：设置面板

| 验证点 | 操作与观察 | 结果 |
| --- | --- | --- |
| 窗口外观与分区 | 窗口标题“LyricBar 设置”，五区“外观/歌词/播放/状态栏/歌单”可见，可滚动 | 通过（`04-settings-overview.png`、`05-settings-configured.png`） |
| 主题预设 | 下拉选“紫罗兰”→ `settings.themeColorHex=#BF5AF2`，hex 标签 `#BF5AF2`，设置预览与主窗口高亮/播放按钮变紫色 | 通过（`03-main-purple-theme.png`、`05-settings-configured.png`） |
| 主题持久化 | 重启后设置窗口回显“紫罗兰”，主窗口保持紫色主题 | 通过 |
| 歌词偏移输入 | 输入 `250` 回车 → `lyrics.offsetMilliseconds=250`、stepper=250、主窗口文本 `+250 ms` | 通过 |
| 偏移按钮 `+100`/`−100`/`归零` | 第三轮：`+100` ×2 → `200`、主窗口 `+200 ms`；`−100` → `100`；`归零` → `0`、主窗口 `0 ms` | 通过 |
| 偏移输入校验 | 自测覆盖 ±60000 钳制、非数字回退；真实 App 覆盖 250 与按钮路径 | 通过 |
| 循环模式 | 下拉选“单曲循环”→ `playback.repeatMode=single`，主窗口显示“单曲循环”；单曲循环下 A_长夜反复播放 | 通过 |
| 状态栏字号 | 选“大”→ `statusBar.textSize=large`，状态栏文字变大，重启后回显 13pt | 通过 |
| 状态栏最大字数 | 选“8 个字”→ `statusBar.maxCharacters=8`，预览与状态栏同步 | 通过 |
| 超长处理 | 截断/简单滚动切换 → `statusBar.overflowMode=truncate/scroll`，预览提示与状态栏行为同步（见 4.1） | 通过 |
| 复选框回显 | 修复后重启回显：`启动时自动恢复上次歌单=1`、`导入文件夹时追加到当前歌单（不替换）=0` | 通过（修复前后对比见开发日志） |
| 歌单按钮禁用态 | 空歌单时“移除所选…/清空歌单…”禁用；有歌单时启用 | 通过（AX 与界面） |
| 双向同步 | 主窗口/设置窗口修改任一设置后，另一侧通知驱动刷新；设置窗口关闭重开读取最新值 | 通过 |

#### 4.4 歌单添加、导入、设置与删除

| 验证点 | 操作与观察 | 结果 |
| --- | --- | --- |
| 启动恢复歌单 | 预置 `library.trackPaths` 3 首，启动日志 `歌单恢复成功：3 首歌曲`，表格 3 行、摘要“共 3 首歌曲 · 2 首带歌词 · LyricBarUiFixtures” | 通过 |
| 添加歌曲 | “添加歌曲”面板多选/单文件 `/tmp/LyricBarExtra/D_new.flac` → 日志 `添加歌曲完成：新增 1 首，已在歌单 0 首，跳过无效 0 首；当前歌单共 4 首`，表格变 4 行，`trackPaths` 4 项 | 通过 |
| 添加重复/无效文件提示 | 自测覆盖 `PlaylistAddSummary` 的 added/duplicate/skipped 计数；界面提示代码路径已接入 | 自测通过；真实 App 未单独触发重复/无效提示面板 |
| Delete 键移除 | 选中第 3 行 C_无歌词 播放中按 Delete → 日志 `从歌单移除：C_无歌词（C_无歌词.flac）；剩余 3 首，本地文件未删除`；自动续播 D_new；`trackPaths=[A,B,D_new]` | 通过 |
| 设置“移除所选…” | 选中 D_new，`⌘,` 打开设置点击“移除所选…” → 日志 `从歌单移除：D_new（D_new.flac）；剩余 2 首，本地文件未删除`；自动切到 B_慢歌 | 通过 |
| 追加导入 | 开启“导入文件夹时追加到当前歌单（不替换）”，选 `/tmp/LyricBarExtra` → 日志 `歌单追加导入完成：LyricBarExtra 内 1 首，带歌词 0 首，带封面 0 首，元数据回退 1 首，耗时 0.00s；当前歌单共 3 首`；B_慢歌保持暂停（日志 `B_慢歌（已暂停）`）；`trackPaths=[A,B,D_new]` | 通过 |
| 替换导入 | 模块 2–4 已验证替换导入；本阶段保留 `setPlaylist` 路径（关闭追加开关时使用），追加开关默认关 | 历史验证 + 自测 |
| 清空歌单 | 设置点击“清空歌单…”→ sheet 文案“清空歌单？将从歌单中移除全部 3 首歌曲。此操作不会删除本地的音频文件与歌词文件。”按钮“取消/清空”；点“清空” → 日志 `歌单已清空：移除 3 首，本地文件未删除`；表格清空显示“还没有音乐”空状态；`defaults read ... library.trackPaths` 为空数组 `()`；本地 `/tmp/LyricBarUiFixtures/*.flac` 与 `/tmp/LyricBarExtra/D_new.flac` 均保留 | 通过（`06-empty-after-clear.png`） |
| 空歌单持久化 | 清空后重开场景由自测覆盖“空数组直接恢复空歌单，不回扫旧目录”；真实 App 已验证清空写入空数组 | 通过 |
| 自动恢复开关 | `library.autoRestoreEnabled=1` 时启动恢复；关闭开关的逻辑接入 `restoreLastPlaylistIfNeeded` | 开启路径真机验证；关闭路径代码/自测覆盖 |
| 表格点击切歌 | 点击行中心 A/B/C 正常切换并起播 | 通过 |
| 表格右键菜单 | 已实现“播放 / 在访达中显示 / 从歌单移除”；本轮未做右键菜单的自动化点击验证 | 代码已实现，未单独自动化验证 |

---

### 5. 已知限制与未验证项（如实记录）

1. **内嵌封面的控制中心显示**：真实 App 中测试曲均无内嵌封面，控制中心显示的是生成的默认占位封面；有内嵌封面时构造 `MPMediaItemArtwork` 的分支由自测覆盖，但未在真实控制中心界面截图确认。
2. **远程进度拖动**：`changePlaybackPositionCommand` 已注册并通过自测断言验证命令启用状态；未在控制中心卡片上手动拖动进度验证。
3. **右键菜单与“在访达中显示”**：已实现菜单及 `NSWorkspace.activateFileViewerSelecting` 调用，但未进行右键点击的自动化验证。
4. **真实音乐听感**：UI 验证使用合成短 FLAC 静音素材，只能证明扫描、元数据、状态机、歌词同步、状态栏、媒体中心、设置与歌单 CRUD 逻辑正常，不能替代真实音乐文件在具体声卡/驱动下的试听。黑苹果环境若无声/爆音/解码失败，优先检查系统音频输出与 AppleALC/layout-id 等驱动。
5. **旧版 `lastFolderPath` 兼容恢复**：自测覆盖“无 `trackPaths` 键时回退 `lastFolderPath` 扫描并补写”；真实 App 启动恢复走的是新 `trackPaths` 路径。
6. **设置窗口内滚动条目**：截图中底部两个复选框未完整露出（窗口默认高度 560×640 下的滚动区域），通过 AX 完整读取并验证其状态为 1/0；实际使用时可滚动查看。
7. **状态栏菜单偶发 AX 索引问题**：状态栏标题随歌词变化时，AppleScript 按标题引用会失效（`-1728`），属于自动化脚本限制，不影响真实点击；已验证使用索引或坐标点击可稳定操作。
8. **黑苹果状态栏/媒体中心兼容**：未在正版 Mac 与其他 macOS 13 机型上交叉验证；当前结论基于本机 macOS 13.7.8（OpenCore 环境）。若外接显示器或菜单栏图标过多导致状态项被系统折叠，属于 macOS 菜单栏行为。

---

### 6. 测试状态清理确认

- 测试实例 PID 47606 / 48172 / 48449 均已结束：`pgrep -fl "LyricBar.app/Contents/MacOS/LyricBar"` 无输出。
- `defaults read com.lyricbar.local` 清理后仅剩：

```text
{
    "NSWindow Frame LyricBar.MainWindow" = "254 128 1040 708 0 0 1368 887 ";
}
```

- 已删除的业务测试键：`library.trackPaths`、`library.lastFolderPath`、`library.autoRestoreEnabled`、`library.appendOnFolderImport`、`lyrics.offsetMilliseconds`、`playback.repeatMode`、`playback.volume`、`settings.themeColorHex`、`statusBar.textSize`、`statusBar.maxCharacters`、`statusBar.overflowMode`；同时删除 `NSNavLastRootDirectory`（曾指向 `/tmp/LyricBarExtra`）、`NSNavPanelExpandedSizeForOpenMode`、`NSWindow Frame GoToSheet`、`NSWindow Frame NSNavPanelAutosaveName` 等系统面板临时键。
- 未删除工程内任何源码、资源、文档或既有截图。
- 自测临时 suite（`LyricBarSelfTest.*`）由测试脚本每次创建并清理。
- `/tmp/LyricBarUiFixtures`、`/tmp/LyricBarExtra`、`/tmp/lyricbar-*.png`、`/tmp/cc-*.png` 为验证临时产物，关键截图与日志已拷贝到 `docs/images` 与 `docs/logs`，临时目录可随时删除。

---

### 7. 证据文件索引

- 构建：`docs/logs/build-modules5-7-2026-12-19.log`
- 自测：`docs/logs/self-test-modules5-7-2026-12-19.log`（最终）、`self-test-group6-2026-12-19.log`、`self-test-group7-2026-12-19.log`（修正前旧版，留档）
- 真实 App 运行：`docs/logs/ui-run-modules5-7-round1-2026-12-19.log`、`ui-run-modules5-7-round2-2026-12-19.log`、`ui-run-modules5-7-round3-2026-12-19.log`
- QuickTime 评估：`docs/logs/quicktime-evaluation-2026-12-19.log`、`docs/QuickTime内核评估.md`
- 截图：`docs/images/01`–`09`
- 设计与过程：`docs/模块5-7设计与实现.md`、`docs/模块5-7开发日志.md`、`README.md`


---

<a id="part-9"></a>

# 第 9 部分：V1.2（第 2 次修改）改动说明与测试报告

> 来源：`docs/V1.2改动说明与测试报告.md`

## V1.2（第 2 次修改）改动说明与测试报告

> 版本：**V1.2（第 2 次修改）** · Build 2 · 2026-12-19
> 基线：V1.0（模块 1–7 + 歌单 CRUD）已交付。
> 技术约束保持：Swift + AppKit + Storyboard，无 SwiftUI，无第三方依赖，部署目标 macOS 13.0，适配 Intel x86_64（本机十代 i5 / 8 GB）。

### 一、本次需求与实现对照

| 用户需求 | 实现结果 |
| --- | --- |
| 官方有没有更美观的播放暂停等控件，优先使用官方控件 | 已核查 SDK：macOS 无可用官方“正在播放”嵌入控件；继续使用原生 `NSButton` + 官方 SF Symbols（上一首/下一首改用 `backward.end.fill` / `forward.end.fill`，带旧符号回退） |
| 播放/暂停、上一曲/下一曲、音量与系统内部联动，系统音量变化应用要抓到并更新 UI，应用拖动音量也调整系统音量 | 新增 `SystemVolumeController`（CoreAudio），应用与系统输出音量**双向同步**；`PlaybackModule` 统一音量入口并广播 `.playbackVolumeDidChange`，主界面播放栏与沉浸页滑块同步刷新 |
| 设置里能调整歌曲/歌词显示宽度（几百像素） | 设置 → 歌词新增“歌词宽度（像素）”滑块 + 数值输入 + “默认”按钮，范围 **260…640 px**，默认 **330 px**，实时生效，保存键 `layout.lyricsPanelWidth` |
| 不要都做成页，进入默认是现有主界面；点底部正在播放封面或区域展开全屏，底层模糊封面，上层圆角封面 + 控件 + 歌词，图左词右 | 默认仍为主界面（左歌单 / 右歌词 / 底播放栏）；点击底部封面/歌曲信息区域展开**覆盖整个窗口**的沉浸播放页：模糊封面背景 + 暗色渐变遮罩，左侧 272×272 圆角（22pt）封面与曲目信息，右侧逐句高亮歌词（自动居中滚动），底部进度/播放控制/音量/循环，顶部支持系统全屏与收起，Esc 也可收起 |
| “关于”里加版本号，第几次修改就 V1.几，这个是第二次 | `MARKETING_VERSION = 1.2`、`CURRENT_PROJECT_VERSION = 2`；“关于 LyricBar”显示 **V1.2（第 2 次修改）（Build 2）**与修改记录；设置窗口副标题同步显示版本 |

### 二、官方媒体控件评估

1. 检查 `/Applications/Xcode.app/.../MacOSX14.2.sdk/System/Library/Frameworks/MediaPlayer.framework/Headers/`：没有 `MPVolumeView`（macOS 不提供 iOS 的可嵌入系统音量/Now Playing 视图）。
2. 检查同一 SDK 的 `AVKit.framework/Headers/`：仅提供 `AVPlayerView`、`AVRoutePickerView`、`AVPictureInPictureController` 等视图，它们面向视频/路由选择，不能嵌入到带歌词列表的 AppKit 音乐播放主界面中。
3. 系统级“正在播放”能力由 `MPNowPlayingInfoCenter` + `MPRemoteCommandCenter` 提供，继续由模块 6 负责：控制中心/媒体键/锁屏样式卡片仍显示曲目、封面与播放状态，并接收播放、暂停、上一首、下一首与进度命令。
4. 应用内按钮统一使用官方 SF Symbols 图标：上一首 `backward.end.fill`、下一首 `forward.end.fill`、播放/暂停 `play.fill` / `pause.fill`、循环 `repeat` / `repeat.1`、音量 `speaker.wave.*`；符号不存在时回退到旧图标，避免旧系统缺符号。

**结论**：不存在可直接替换为官方 Now Playing 控件的 AppKit API；本次采用“官方符号图标 + 原生 AppKit 按钮 + 系统媒体中心并存”的方案，外观更统一，同时保持系统级联动。

### 三、系统音量双向联动设计

#### 3.1 `SystemVolumeController`（新增）

文件：`LyricBar/Modules/Playback/SystemVolumeController.swift`（纯系统框架 `Foundation` + `CoreAudio`）。

- 读取默认输出设备：`kAudioHardwarePropertyDefaultOutputDevice`，并监听设备切换。
- 监听与读写音量：`kAudioDevicePropertyVolumeScalar`（output scope），优先主声道 `kAudioObjectPropertyElementMain`，否则通过 `kAudioDevicePropertyStreamConfiguration` 统计通道并尝试 element 1…N（最多 8 个）。
- 写入前检查 `AudioObjectIsPropertySettable`，设备不支持软件音量时返回失败。
- 属性监听使用 `AudioObjectAddPropertyListenerBlock`（主队列回调），保存监听三元组并在 `stop()` / `deinit` 中移除。
- 提供 `clamped(_:)` 纯函数，将任意浮点钳制到 0…1；`onChange` 回调统一投递到主线程。

#### 3.2 `PlaybackModule` 接入

- 新增通知 `.playbackVolumeDidChange`，`PlaybackUserInfoKey.volume` 携带 0…1 的新音量。
- `init(defaults:enableSystemVolumeSync:)`：生产环境默认开启；独立自测全部显式传 `false`，避免修改宿主机真实音量。
- 启动时 `systemVolume.start()`：
  - 成功读到系统音量：`player.volume = 1.0`（由系统输出设备统一控制音量，避免二次衰减），`fallbackVolume` 与 `playback.volume` 写为系统值，日志 `[LyricBar] 已接入系统音量：当前 xx%（输出设备：…）`。
  - 不可用（无设备/设备无可用软音量）：回退 `player.volume` 与应用内持久化音量（默认 0.8），日志 `[LyricBar] 当前输出设备不支持软件音量控制，回退为应用内音量`。
- `setVolume(_:)`：钳制后优先写入系统音量（成功则 `player.volume = 1.0` 并广播通知），失败或不可用则回退应用内音量；相同值去重（阈值 0.001）避免系统属性回调与 UI 之间循环。
- 系统音量被外部改变时 `handleSystemVolumeChange` 更新 `fallbackVolume`、`defaults[playback.volume]` 并发布通知，主界面 `PlayerBarView` 与 `NowPlayingView` 的滑块、音量图标同步移动。
- 自测与关闭同步路径仍完整保留旧行为：`volume` getter、`setVolume` 持久化与通知。

#### 3.3 黑苹果 / 特殊输出设备兼容标注

- **内置输出（Built-in Output）与大多数 AppleHDA / AppleALC 正常驱动的声卡**：默认设备具备可写 `kAudioDevicePropertyVolumeScalar`，双向联动正常（本机实测 Built-in Output 通过）。
- **HDMI / DisplayPort 数字输出、部分 USB DAC、蓝牙音频、虚拟声卡（如 BlackHole / Soundflower）**：可能没有可写软件音量属性，或只暴露部分通道。代码检测不可写后自动回退应用内 `AVPlayer.volume`，并在日志中提示，不会崩溃或强制假设存在主音量。
- **多输出设备 / 聚合设备 / 切换耳机**：通过默认输出设备监听重新绑定音量监听；若切换后设备不支持软件音量，会按“不可用”回退，此时应用内滑块控制 AVPlayer 音量而非系统音量。
- **权限**：CoreAudio 音量属性读写不需要麦克风/屏幕录制权限；若在“系统设置 → 隐私与安全性”中受限，与 V1.0 的媒体权限说明一致，不额外申请权限。
- **CoreAudio 硬件音量变化存在渐变过程**：极短时间内系统读数可能经历中间值，最终稳定值会由后续属性回调刷新；应用内拖动滑块时直接以写入值为准并去重广播。

### 四、歌词面板宽度设置

- `SettingsModule` 新增：
  - `currentVersion = "V1.2"`、`modificationCount = 2`、`displayVersionText = "V1.2（第 2 次修改）"`、`buildNumber = 2`。
  - `defaultLyricsPanelWidth = 330`、`minLyricsPanelWidth = 260`、`maxLyricsPanelWidth = 640` 与 `clampLyricsPanelWidth(_:)`。
  - 持久化键 `layout.lyricsPanelWidth`；getter 回退默认并钳制；setter 钳制保存并发布 `.settingsLyricsWidthDidChange`（userInfo 携带 `lyricsPanelWidth`）。
- `MainViewController`：
  - 将原固定 `330` 宽度约束改为存储属性 `lyricsPanelWidthConstraint`，优先级 750；同时为歌单区增加最小宽度 240 的必须约束，窗口较窄时歌词面板可自动收窄，避免把歌单挤没。
  - 订阅 `.settingsLyricsWidthDidChange` 实时更新约束并输出日志 `[LyricBar] 歌词面板宽度：xxx px`。
- `SettingsWindowController`：
  - 歌词区新增“歌词宽度（像素）”行：`NSSlider`（260…640，连续触发）、`NSTextField`（回车或失焦提交，非法输入恢复当前值，超范围显示钳制后的值）、`px` 标签与“默认”按钮（恢复 330）。
  - 设置窗口可滚动内容增加一行后仍完整显示；窗口副标题带版本信息。

### 五、全窗口沉浸播放页

新增文件：`LyricBar/App/UI/NowPlayingView.swift`（纯 AppKit + CoreImage，无 SwiftUI）。

- **入口**：`PlayerBarView` 在左侧封面/歌曲信息区域上方覆盖透明 `NSButton`（tooltip“点击展开正在播放视图”），点击回调 `onOpenNowPlaying` → `MainViewController.showNowPlaying()`；默认界面完全不变，没有新增 Tab/页面切换。
- **层级与背景**：
  - 顶层 `NowPlayingView` 覆盖整个主窗口内容区，默认 `isHidden = true`。
  - 底层 `NSImageView` 显示高斯模糊封面：`CIGaussianBlur`（半径 34）在 `clampedToExtent` 后裁剪回原范围，由 `NowPlayingArtworkProvider` 生成并缓存（`NSCache` 仅保留最近 4 张模糊背景，适配 8 GB 内存）；无封面时使用主题色深色渐变 + 音符占位图。
  - 叠加 `ImmersiveDimView` 暗色渐变遮罩（上 0.42 / 中 0.18 / 下 0.58），保证白字与歌词清晰。
- **左侧**：272×272 圆角封面（`cornerRadius = 22`，`masksToBounds`，容器阴影），下方为 23pt 半粗歌名与 13.5pt 歌手·专辑，超长截断。
- **右侧**：`ImmersiveLyricsView`（`NSScrollView + NSTableView`）：
  - 数据源与主界面歌词模块共用 `lyrics.lines`；当前行 20pt 半粗并使用主题色提亮，其余行 15.5pt 白色 62% 透明度。
  - 行高 46pt，当前行变化时使用 `reloadData(forRowIndexes:)` 仅刷新旧/新两行，并平滑居中滚动；空状态区分“未找到同名 LRC（给出示例文件名）”与“LRC 无可显示歌词”。
- **底部控制面板**（半透明圆角面板）：
  - 进度行：当前时间、`SeekSlider`（拖动中只预览时间，松手才 seek）、总时长。
  - 控制行：上一首、播放/暂停（主题色圆形按钮）、下一首、循环图标 + 名称。
  - 右侧：系统音量图标（随音量切换静音/1–3 格）+ 系统音量滑块（与 `PlaybackModule` 双向同步）。
- **顶部**：左侧“正在播放”，右侧系统全屏按钮（`window?.toggleFullScreen(nil)`）与收起按钮；Esc 由 `NowPlayingView.keyDown` / `cancelOperation` 与 `MainViewController.cancelOperation` 兜底。
- **状态同步**：`MainViewController` 在曲目变化、播放状态变化、循环模式变化、进度更新、音量变化、歌词文档/当前行变化、主题色变化时同时刷新主界面与沉浸页；每次展开时也会全量同步一次，避免隐藏期间遗漏通知。
- **展开/收起日志**：`[LyricBar] 展开沉浸播放视图` / `[LyricBar] 收起沉浸播放视图`。

### 六、版本号与“关于”面板

- `project.pbxproj` 两套配置：`MARKETING_VERSION = 1.2`、`CURRENT_PROJECT_VERSION = 2`；`Info.plist` 继续引用 `$(MARKETING_VERSION)` / `$(CURRENT_PROJECT_VERSION)`。
- `AppDelegate.showAbout(_:)` 调用 `NSApp.orderFrontStandardAboutPanel(options:)`，提供：
  - 应用名 `LyricBar`
  - 版本 `V1.2（第 2 次修改）`
  - Build `Build 2`
  - 说明文字“离线本地音乐播放器 · AppKit + Storyboard + AVFoundation / 修改记录：V1.2（第 2 次修改）”
- `Main.storyboard` 中“关于 LyricBar”菜单项 action 由 `orderFrontStandardAboutPanel:` 改为 `showAbout:`（target `AppDelegate`）。
- 设置窗口页头副标题显示“外观、歌词、播放、状态栏与歌单管理 · V1.2（第 2 次修改）”。

### 七、文件变更清单

| 文件 | 变更 |
| --- | --- |
| `LyricBar/Modules/Playback/SystemVolumeController.swift` | 新增：CoreAudio 系统输出音量读取/监听/写入 |
| `LyricBar/Modules/Playback/PlaybackModule.swift` | 接入系统音量、`.playbackVolumeDidChange`、`enableSystemVolumeSync` 参数、启动/回退/去重逻辑 |
| `LyricBar/Modules/Settings/SettingsModule.swift` | 版本常量、歌词宽度范围/默认值/钳制、`layout.lyricsPanelWidth`、`.settingsLyricsWidthDidChange` |
| `LyricBar/Modules/Settings/SettingsWindowController.swift` | 歌词宽度滑块/输入框/默认按钮、通知刷新、页头版本 |
| `LyricBar/App/UI/NowPlayingView.swift` | 新增：沉浸播放页、模糊背景、沉浸歌词、底部控制 |
| `LyricBar/App/UI/PlayerBarView.swift` | 信息区透明点击层、官方 `backward.end.fill` / `forward.end.fill` 与回退、音量图标随值切换、tooltip 改为系统音量 |
| `LyricBar/App/MainViewController.swift` | 宽度约束、通知同步、沉浸页挂载与全部状态同步、音量通知、Esc 收起、展开/收起日志 |
| `LyricBar/App/AppDelegate.swift` | 新增 `showAbout(_:)` |
| `LyricBar/Resources/Base.lproj/Main.storyboard` | 关于菜单连接 `showAbout:` |
| `LyricBar.xcodeproj/project.pbxproj` | 登记两个新 Swift 文件；版本改为 1.2 / Build 2 |
| `Scripts/run_self_test.sh` | 编译加入 `SystemVolumeController.swift` 与 `-framework CoreAudio` |
| `Scripts/SelfTest/SelfTestMain.swift` | 7 处 `PlaybackModule` 自测构造显式关闭系统音量同步；新增第 8 组 11 项测试 |
| `README.md` | 补充 V1.2 说明、使用方式、自测结果、持久化键 |

### 八、构建与测试结果

#### 8.1 编译

| 配置 | 命令 | 结果 | 日志 |
| --- | --- | --- | --- |
| Debug | `xcodebuild -project LyricBar.xcodeproj -scheme LyricBar -configuration Debug -derivedDataPath /tmp/LyricBarDerivedData -jobs 2 build` | **0 error / 0 warning**，BUILD SUCCEEDED | `docs/logs/build-v1.2-debug-2026-12-19.log` |
| Release | 同上 `-configuration Release -derivedDataPath /tmp/LyricBarReleaseDerivedData` | **0 error / 0 warning**，BUILD SUCCEEDED；Universal `x86_64 arm64`；版本 `1.2` / Build `2`；ad-hoc 签名 | `docs/logs/build-v1.2-release-2026-12-19.log` |

第一次 Debug 编译仅有 1 处最小错误：`SettingsWindowController.swift` 对 `NSSlider` 使用了不存在的 `increment` 属性（属 `NSStepper`），已删除该行；另有 3 处并发/可选值警告通过“把宽度提取到 MainActor Task 内计算”和“可选应用图标判空后写入 options”消除。

#### 8.2 独立自测

- 命令：`./Scripts/run_self_test.sh docs/logs/self-test-v1.2-2026-12-19.log --reuse-fixtures`
- 结果：**203 项通过，0 项失败**（原 7 组 192 项 + 新增第 8 组 11 项）。
- 第 8 组覆盖：`clamped` 负数/正常值/超 1 钳制；未启动控制器 `isAvailable == false`、`currentVolume == nil`、`stop()` 空操作安全；`PlaybackModule` 关闭系统同步时 `setVolume(0.42)` 生效并只发一次 `.playbackVolumeDidChange`、相同值去重、`setVolume(1.6)` 钳制到 1 并再次通知。
- 日志：`docs/logs/self-test-v1.2-2026-12-19.log`。

#### 8.3 真实 App 运行验证（Debug）

日志：`docs/logs/ui-run-v1.2-2026-12-19.log`。测试前后记录并恢复用户系统输出音量（26% → 测试 → 26%），未改动歌单与本地音乐文件。

| 验证项 | 操作 | 结果 |
| --- | --- | --- |
| 启动与系统音量接入 | 直接启动 Debug App | 日志 `已接入系统音量：当前 26%（输出设备：Built-in Output）`、`歌词面板宽度：330px`；歌单恢复 148 首 |
| 官方图标播放栏 | 查看主界面底部 | 上一首/下一首显示 `backward.end.fill` / `forward.end.fill` 竖线跳过图标；音量滑块位于 26% 位置 |
| 沉浸页展开（封面） | 播放内嵌封面歌曲，点击底部信息区 | 日志“展开沉浸播放视图”；窗口截图显示模糊封面背景、左侧 272pt 圆角封面 + 歌名/歌手/专辑、右侧歌词区、底部进度/控制/音量面板 |
| 沉浸页歌词 | 播放带同名 LRC 的 24 行歌词歌曲（爱情公寓全体 - 我的未来式） | 右侧显示 24 行，当前句蓝色高亮并自动居中，滚动条可见；歌词头部“歌词 24 行” |
| Esc 收起 | 发送 Esc | 日志“收起沉浸播放视图”；回到原主界面，选中行与播放不中断 |
| 应用音量 → 系统音量 | 点击沉浸页音量滑块约 70% 位置 | 系统 `osascript output volume` 返回 **70**；`playback.volume` 写为 `0.7045454` |
| 系统音量 → 应用 UI | `osascript set volume output volume 42`（随后稳定 41） | `playback.volume` 自动变为 `0.4143216`；主界面与沉浸页音量滑块同步到约 41% 位置（见截图 `v12-collapsed` / `v12-immersive-lyrics`） |
| 歌词宽度滑块 | 设置窗口点击宽度滑块约 80% 位置 | 保存值 `layout.lyricsPanelWidth = 580`；日志 `歌词面板宽度：580px`；主界面截图显示右侧歌词区明显变宽、歌单区收窄 |
| 歌词宽度输入 | 在数值框输入 `420` 回车 | 保存值 `420`；日志 `歌词面板宽度：420px` |
| 宽度上限钳制 | 在数值框输入 `9999` 回车 | 保存值与日志钳制为 `640px` |
| 恢复默认宽度 | 点击“默认”按钮 | 保存值回到 `330`；日志 `歌词面板宽度：330px` |
| 关于版本 | 菜单“LyricBar → 关于 LyricBar” | 面板显示 `LyricBar`、`V1.2（第 2 次修改） (Build 2)`、离线播放器说明与“修改记录：V1.2（第 2 次修改）” |
| 设置窗口版本 | 打开设置窗口 | 页头副标题显示“外观、歌词、播放、状态栏与歌单管理 · V1.2（第 2 次修改）”，歌词区显示宽度行 |

> 说明：验证中点击进度条附近导致当前曲目接近结尾并触发自然结束自动切到下一首（北京欢迎你），反向验证了“播完自动下一首 + 媒体中心更新”路径正常；之后切换回带 LRC 歌曲完成歌词页验证。测试结束已把系统输出音量恢复为 26%，把 `layout.lyricsPanelWidth` 恢复为 330，并退出测试实例。

#### 8.4 Release 冒烟

- 启动 Release App（参数 `-library.autoRestoreEnabled NO` 跳过恢复外部卷歌单），进程存活，日志输出 `已接入系统音量：当前 26%（输出设备：Built-in Output）`、`歌词面板宽度：330px`。
- 日志：`docs/logs/smoke-v1.2-release-2026-12-19.log`。

#### 8.5 截图归档

保存在 `docs/images/`（工程与桌面交付包同步）：

- `10-v1.2-main-external-volume.jpg`：Esc 收起后的主界面，显示新跳过图标、外部系统音量同步到 41%
- `11-v1.2-immersive-cover.jpg`：沉浸页（内嵌封面模糊背景 + 圆角封面）
- `12-v1.2-immersive-lyrics.jpg`：沉浸页（24 行歌词高亮居中 + 圆角占位封面）
- `13-v1.2-settings-width.jpg`：设置窗口（版本副标题、歌词宽度行）
- `14-v1.2-about.jpg`：“关于 LyricBar”版本 V1.2（第 2 次修改）Build 2
- `15-v1.2-lyrics-width-580.jpg`：歌词宽度调为 580 px 的主界面

### 九、已知限制与后续建议

1. **系统音量可用性依赖声卡/设备**：本机 Built-in Output 正常；HDMI、蓝牙、USB DAC、聚合设备或未正确驱动的黑苹果声卡可能无软件音量属性，此时回退应用内音量（日志会写明），属于系统设备能力差异而非应用崩溃。
2. **官方嵌入控件缺失**：macOS 没有 iOS 式 `MPVolumeView` 或可直接嵌入歌词播放页的 Now Playing 视图；已使用官方 SF Symbols 图标，并将系统级能力交给控制中心/媒体键。
3. **全屏按钮**：沉浸页右上角“切换系统全屏”直接调用 `window.toggleFullScreen(nil)`，已编译并存在 UI 入口，但未做自动化点击全屏/退出全屏截图验证（避免抢占全屏空间与多实例内存）。
4. **应用内音量与系统音量的一致性**：系统音量以 CoreAudio 标量读写，系统 UI 百分比取整显示可能存在 ±1 的取整差；应用拖动时以系统写入与系统属性回调后的稳定值为准。
5. **多实例**：仍建议单实例运行；8 GB 环境下 Release 包体积约 2 MB 左右，模糊背景缓存最多 4 张。
6. **打包与签名**：ad-hoc 签名，未沙盒化；用户首次从外部卷读取歌单可能触发系统隐私提示，属 macOS TCC 行为，允许/拒绝后可在“系统设置 → 隐私与安全性”调整。

### 十、回滚与配置恢复

- 若需恢复默认歌词宽度：设置窗口点击“默认”，或 `defaults write com.lyricbar.local layout.lyricsPanelWidth -int 330` 后重启应用。
- 若某一输出设备不希望使用系统音量联动：当前版本未提供开关，代码层 `PlaybackModule(enableSystemVolumeSync: false)` 可关闭（自测路径即此模式）；生产默认开启。
- 版本信息来自工程 `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION`，修改后重新编译 Release 即可更新“关于”与 Finder 显示版本。

### 十一、修改记录

| 次数 | 版本 | Build | 日期 | 主要内容 |
| --- | --- | --- | --- | --- |
| 第 1 次 | V1.0 | 1 | 2026-12-19 | 模块 1–7 与歌单 CRUD 首次完整交付，桌面打包 |
| 第 2 次 | **V1.2** | **2** | 2026-12-19 | 官方控件评估与 SF Symbols 图标、系统音量双向联动、歌词宽度设置、全窗口沉浸播放页、关于/设置版本显示 |


---

<a id="part-10"></a>

# 第 10 部分：V1.3（第 3 次修改）改动说明与测试报告

> 来源：`docs/V1.3改动说明与测试报告.md`

## LyricBar V1.3 改动说明与测试报告（第 3 次修改 / Build 3）

- 版本：`MARKETING_VERSION = 1.3`，`CURRENT_PROJECT_VERSION = 3`
- 版本文案：`V1.3（第 3 次修改）`，关于面板显示 `V1.3（第 3 次修改） (Build 3)`
- 日期：2026-12-20
- 基线：V1.2（第 2 次修改 / Build 2，203 项自测通过）
- 技术约束：Swift 5.9 + AppKit + Storyboard，无 SwiftUI、无第三方依赖，部署目标 macOS 13.0，Intel x86_64 / Apple Silicon arm64 通用二进制

本轮把软件体量已经完整、但还缺“门面”和手感的三处补齐：**应用图标**、**进入/离开全屏沉浸页的过渡动画**、**更接近 Apple Music 观感的进度条与播放/暂停按钮**。功能逻辑（播放、歌词、状态栏、控制中心、歌单、设置）保持原样，只做最小范围改动。

---

### 1. 应用图标：蓝青渐变 + 白色黑胶/歌词条

#### 1.1 设计说明

参考方向是“网易云音乐那种容易记住的音乐符号，但再简洁一点”，同时带一点 Edge 浏览器式的流动曲面感：

- **外形**：macOS Big Sur 之后的圆角方形图标网格，1024 画布内留出透明安全边距，主体 824×824，圆角 186，外圈带向下柔和投影。
- **底色**：左上薄荷青 `#30E3CF` → 中部天蓝 `#2C9BFF` → 右下靛蓝 `#4B4DF7` 的对角渐变，上方叠一层很淡的径向高光。
- **流动曲面**：底部一条半透明白色曲面和一条高光曲线，形成类似 Edge 图标的轻盈波纹，但不抢主体。
- **音乐符号**：左侧是极简黑胶唱片——粗白色圆环 + 中间细环 + 唱片芯圆点；右侧是三条长短不同的白色圆角歌词条（也像声波），把“黑胶/音乐”和“歌词”两个产品关键词放在一个图形里。
- **小尺寸可读性**：16 / 32 / 64 像素下仍以“白环 + 三点”为主，不会糊成一团。图标全套由同一段 CoreGraphics 矢量绘制逻辑按目标像素直接渲染，而不是只缩放一张大图。

#### 1.2 生成方式与文件

- 绘制脚本：`/tmp/make_lyricbar_icon.swift`（CoreGraphics + ImageIO，按像素尺寸直接输出 PNG；临时脚本，不参与 App 编译）。
- 素材目录：`LyricBar/Resources/Assets.xcassets/AppIcon.appiconset/`
  - `Contents.json`：mac 10 个槽位（16/32/128/256/512 的 1x 与 2x）。
  - `icon_16x16.png`、`icon_16x16@2x.png`、`icon_32x32.png`、`icon_32x32@2x.png`、`icon_128x128.png`、`icon_128x128@2x.png`、`icon_256x256.png`、`icon_256x256@2x.png`、`icon_512x512.png`、`icon_512x512@2x.png`。
- 工程配置：`LyricBar.xcodeproj/project.pbxproj` 的 Debug / Release 两套配置都新增 `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;`。
- `LyricBar/Info.plist` 新增 `CFBundleIconName = AppIcon`，与 `actool` 生成的 `AppIcon.icns` 对应。
- 构建产物：`LyricBar.app/Contents/Resources/AppIcon.icns`（约 90 KB）、`Assets.car`；`codesign --verify --deep --strict` 通过。
- 归档预览：`docs/images/16-v1.3-app-icon.png`（1024×1024），以及 `22-v1.3-about.png` 中关于面板实际显示的图标。

#### 1.3 兼容性与限制

- 仅使用 CoreGraphics 的 `CGPath` / `CGGradient` / `CGContext.setShadow`，不依赖 macOS 14 新 API。
- 图标圆角用标准圆角矩形近似 Apple 的连续曲率圆角（squircle），在 Dock 和访达中观感一致；若需要逐像素连续曲率，可后续替换路径，不影响工程配置。
- 图标资源是真实打包进 `Assets.car` 与 `AppIcon.icns` 的，不是只放一张预览图。

---

### 2. 沉浸页展开 / 收起过渡动画

#### 2.1 交互效果

V1.2 里点击底部封面/歌曲信息区域后，`nowPlayingView.isHidden` 直接从 `true` 变成 `false`，是硬切。V1.3 改为：

- **展开（约 0.38 秒，easeOut）**：沉浸页从底部正在播放封面/信息区的中心位置，以 10% 大小、透明、圆角 24pt 的状态开始，整体放大到 100%，同时淡入、圆角收拢到 0。视觉上就是“底部小封面/信息块向上长成整个播放页”。
- **收起（约 0.30 秒，easeIn）**：完全反向，沉浸页缩回底部封面/信息区并淡出，动画结束后才真正 `isHidden = true`，再把键盘焦点还给歌单表格。
- **锚点计算**：`PlayerBarView` 暴露 `infoAreaRect(in:)`，把左侧 `infoStack`（52pt 封面 + 标题/副标题）的窗口坐标换算到沉浸页坐标系；实测窗口 1040×708 时起点为 `(127, 52)`，正是底部封面区域的中心。
- **防重入**：`MainViewController` 新增 `isNowPlayingTransitioning`，过渡期间不响应重复展开/收起；动画完成回调里复位。
- **减弱动态效果**：读取 `NSWorkspace.shared.accessibilityDisplayShouldReduceMotion`，开启时退化为 0.16 秒淡入/淡出，不做缩放，避免眩晕。
- **不新增悬浮歌词窗口**：仍然是覆盖在主界面上的同一个 `NowPlayingView`，状态栏歌词展示位不变。

#### 2.2 实现要点

`LyricBar/App/UI/NowPlayingView.swift` 新增：

- `animatePresent(fromMiniRect:completion:)`
  - 无动画设置 `layer.anchorPoint` 为迷你封面中心在当前视图中的归一化坐标，并同步调整 `layer.position`，保证图层仍在原位；
  - 清除旧动画后添加 `CAAnimationGroup`：`transform`（缩放 0.10 → 1）、`opacity`（0 → 1，0.22s）、`cornerRadius`（24 → 0，0.28s），统一 0.38s easeOut；
  - `CATransaction.setCompletionBlock` 里调用 `resetLayerGeometry()` 恢复默认锚点 `(0.5, 0.5)` 与居中 `position`，不影响后续窗口缩放与 Auto Layout。
- `animateDismiss(toMiniRect:completion:)`
  - 以当前底部封面位置为新锚点，执行反向 `CAAnimationGroup`（0.30s easeIn）；
  - 动画完成后才隐藏视图、复位图层几何并回调 `MainViewController`。
- `anchorPoint(forMiniRect:)`：把全局坐标限制在 3%–97%，避免极端窗口比例下锚点跑出视图。

`LyricBar/App/UI/PlayerBarView.swift`：

- `infoStack` 从局部变量提升为私有属性，新增 `infoAreaRect(in:)`。

`LyricBar/App/MainViewController.swift`：

- `showNowPlaying()`：先同步状态，再 `view.layoutSubtreeIfNeeded()`，取 `playerBar.infoAreaRect(in: nowPlayingView)`，调用 `animatePresent`，日志输出“展开沉浸播放视图（缩放起点 x,y）”。
- `hideNowPlaying()`：调用 `animateDismiss`，完成回调里清过渡标志、还焦点给 `playlistTableView`、打印“收起沉浸播放视图”。
- `cancelOperation` 保持原逻辑，过渡期间由 `isNowPlayingTransitioning` 自动忽略重复触发。

#### 2.3 兼容性说明

- 使用 `CALayer`、`CABasicAnimation`、`CAAnimationGroup`、`CATransaction`，均为 macOS 10.5+ API；`accessibilityDisplayShouldReduceMotion` 为 macOS 10.12+，在 macOS 13 上可用。
- 黑苹果环境若关闭了硬件加速或使用软件渲染，Core Animation 过渡可能退化为逐帧绘制但功能不受影响；若系统开启“减弱动态效果”，会走淡入淡出降级路径。

---

### 3. 进度条与播放/暂停按钮：Apple Music 风格

#### 3.1 先说明“官方控件”的边界

macOS 没有公开的、可直接嵌入第三方 App 的“Apple Music 正在播放”控件：`MediaPlayer` 框架在 macOS SDK 里没有 iOS 的 `MPVolumeView`，`AVKit` 也没有可嵌入歌词页的 Now Playing 模板。因此本轮**不引入私有 API、不引入第三方库**，而是在原生 `NSSlider` / `NSButton` 子类上做 Apple Music 风格外观和交互，保留原生控件的可访问性、键盘调节、目标-动作机制。这与此前“系统级媒体控制交给 `MPNowPlayingInfoCenter` / `MPRemoteCommandCenter`”的分工保持一致。

#### 3.2 `SeekSlider`（`PlayerBarView.swift` 顶部，主界面和沉浸页共用）

V1.2 的 `SeekSlider` 只重写了 `mouseDown` 来包一层回调，外观仍是默认 `NSSliderCell`。V1.3 改为自绘外观 + 自接管鼠标跟踪：

- **外观**：4pt 细圆角轨道（悬停/拖动时变 5pt），未播放部分用 `labelColor` 18% 透明度（深色沉浸页自动变白、浅色主界面自动变黑），已播放部分使用当前主题色；白色圆形滑块默认直径 11pt，悬停/拖动时放大到 14pt 并加深投影。
- **交互**：
  - 鼠标按下即定位到点击位置（和 Apple Music 进度条一致，不必先抓住圆点）；
  - 按住拖动时自己用 `window.nextEvent(matching:)` 消费 `leftMouseDragged` / `leftMouseUp`，不依赖 `NSSliderCell` 的默认轨道几何，圆点始终跟着光标；
  - 拖动过程中通过 `onValuePreview` 只更新时间文字，不打断播放；松手后 `onTrackingEnded` 才真正 seek；
  - 键盘方向键、辅助功能调整仍走原生 target-action，`progressSliderChanged` 立即 seek。
- **主题色**：新增 `fillColor` 属性；`PlayerBarView.applyThemeColor` 与 `NowPlayingView.applyThemeColor` 都会同步 `progressSlider.fillColor`，V1.2 里进度条不跟主题色的问题一并修掉。
- **hover 跟踪**：`NSTrackingArea(.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect)`，窗口失焦时自动退出悬停态。
- **兼容性**：`horizontalInset = 7pt`，保证 14pt 圆点最多贴到控件边缘而不被裁切；`NSSlider` 的 `minValue / maxValue / doubleValue / isEnabled` 语义不变，自测里的播放模块不受影响。

#### 3.3 `CircularPlayButton`（`PlayerBarView.swift`，主界面和沉浸页共用）

- 继承 `NSButton`，保留 `imageOnly` + SF Symbols（`play.fill` / `pause.fill`），内容色纯白。
- 主题色圆形底：主界面 42×42、沉浸页 46×46，圆角由 `layout()` 按当前边长实时计算，避免约束生效前圆角错误。
- **悬停**：底色向白色混合 10%，投影由 5pt 半径加深到 8pt 半径、透明度 0.22 → 0.30。
- **按压**：底色向黑色混合 16%，整体 `alphaValue = 0.92`，松开恢复。
- **禁用**：灰色半透明底、无投影、整体 0.75 透明度；`isEnabled` 变化自动重绘。
- 两个界面分别设置 `identifier`（`playPauseButton` / `immersivePlayPauseButton`），可访问性标签和 tooltip 保持原有语义。

#### 3.4 文件改动清单

| 文件 | 归属与作用 | V1.3 改动 |
| --- | --- | --- |
| `LyricBar/App/UI/PlayerBarView.swift` | 主窗口底部播放栏 + 共用播放控件 | 重写 `SeekSlider`；新增 `CircularPlayButton`；`infoStack` 提升为属性并新增 `infoAreaRect(in:)`；`applyThemeColor` 同步进度条颜色；进度条动作只处理键盘/辅助功能 |
| `LyricBar/App/UI/NowPlayingView.swift` | 全窗口沉浸播放页 | 改用 `CircularPlayButton`；进度条接入 `onValuePreview` 与主题色；新增 `animatePresent` / `animateDismiss` / 锚点计算 / 图层复位 |
| `LyricBar/App/MainViewController.swift` | 主界面控制器 | `isNowPlayingTransitioning` 防重入；`showNowPlaying` / `hideNowPlaying` 接入缩放过渡与日志 |
| `LyricBar/Modules/Settings/SettingsModule.swift` | 设置与版本常量 | `currentVersion = "V1.3"`、`displayVersionText = "V1.3（第 3 次修改）"`、`buildNumber = 3` |
| `LyricBar/App/AppDelegate.swift` | 应用委托与关于面板 | 关于面板修改记录改为 V1.3（第 3 次修改） |
| `LyricBar/Resources/Assets.xcassets/AppIcon.appiconset/` | 应用图标资源 | 新增 10 张 PNG + `Contents.json` |
| `LyricBar/Info.plist` | 应用元数据 | 新增 `CFBundleIconName = AppIcon` |
| `LyricBar.xcodeproj/project.pbxproj` | 工程配置 | 两套配置新增 `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon`；版本升到 1.3 / 3 |

未改动的模块：`PlaybackModule`、`SystemVolumeController`、`LyricsModule`、`LRCParser`、`StatusBarModule`、`MediaCenterModule`、`PlaylistModule`、`MusicLibraryScanner`、`SettingsWindowController`、`Main.storyboard`。

---

### 4. 编译与测试记录

#### 4.1 编译

| 项目 | 命令 / 配置 | 结果 | 日志 |
| --- | --- | --- | --- |
| Debug | `xcodebuild -project LyricBar.xcodeproj -scheme LyricBar -configuration Debug -derivedDataPath /tmp/LyricBarDerivedData -jobs 2 build` | 0 error / 0 warning，`BUILD SUCCEEDED` | `docs/logs/build-v1.3-debug-2026-12-20.log` |
| Release | 同上，`-configuration Release -derivedDataPath /tmp/LyricBarReleaseDerivedData` | 0 error / 0 warning，`BUILD SUCCEEDED` | `docs/logs/build-v1.3-release-2026-12-20.log` |
| UI 测试专用包 | Debug，额外覆盖 `PRODUCT_BUNDLE_IDENTIFIER=com.lyricbar.v13test` | 0 error / 0 warning，用于隔离偏好域做真实界面验证 | `/tmp/lyricbar-v13-testbuild.log` |

Release 产物核对：

- `CFBundleShortVersionString = 1.3`、`CFBundleVersion = 3`、`CFBundleIconName = AppIcon`
- `lipo -archs`：`x86_64 arm64`
- 体积约 3.4 MB（含 `AppIcon.icns` 约 90 KB）
- `codesign --verify --deep --strict --verbose=2`：`valid on disk`、`satisfies its Designated Requirement`
- `Contents/Resources/AppIcon.icns` 存在，`actool` 日志中带 `--app-icon AppIcon`

#### 4.2 自测回归

命令：`./Scripts/run_self_test.sh docs/logs/self-test-v1.3-2026-12-20.log --reuse-fixtures`

- 结果：**203 项通过，0 项失败**
- 覆盖：LRCParser、LyricsModule、MusicLibraryScanner / PlaylistModule、PlaybackModule（含自动切歌与三种循环）、歌单增删改与持久化、MediaCenterModule、状态栏文本格式化与样式、SystemVolumeController 音量钳制与通知。
- 说明：本轮改动集中在 UI 层（`SeekSlider`、`CircularPlayButton`、`NowPlayingView`、`MainViewController`）与资源目录，自测目标不编译这些 UI 文件，因此 203 项结果与 V1.2 一致；自测编译输出里 `SelfTestMain.swift:1363` 的 Swift 6 并发捕获警告为旧测试代码固有，不影响通过。App 目标 Debug / Release 编译均为 0 warning。

#### 4.3 真实 App 界面验证

为避免触碰用户正在使用的歌单与偏好，界面验证采用**独立 Bundle ID 的测试包** `com.lyricbar.v13test`，并使用独立偏好域写入 3 首测试曲目（`/tmp/LyricBarUiFixtures/A_长夜.flac`、`B_慢歌.flac`、`C_无歌词.flac` 及同名 LRC）。窗口 1040×708，位于 `(164, 52)`。

| 验证项 | 操作 | 结果 |
| --- | --- | --- |
| 应用图标 | 编译测试包并打开“关于 LyricBar” | 关于面板显示新图标；版本文案 `V1.3（第 3 次修改） (Build 3)`，见 `22-v1.3-about.png` |
| 主界面新控件 | 点击第一行 `A_长夜` 播放 | 圆形播放按钮变为暂停图标、带主题色底与投影；进度条细轨道 + 蓝色已播放段 + 白色圆点；歌词第二句蓝色高亮，见 `17-v1.3-main-controls.jpg` |
| 展开动画 | 点击底部封面/信息区，快速截图抓取中间帧 | 日志 `展开沉浸播放视图（缩放起点 127,52）`；中间帧可见沉浸页从底部封面区域以圆角矩形缩小状态向外放大，见 `18-v1.3-immersive-expand-transition.jpg`；约 0.4 秒后铺满窗口 |
| 进度条拖动 | 在沉浸页暂停后，从左侧按下并拖到中段 | 暂停状态 `A_长夜` 时间从原位变为 `0:06 / 0:12`，圆点与蓝色进度同步，歌词高亮跳到“第五句用来验证滚动”，见 `19-v1.3-immersive-lyrics-seek.jpg` |
| 收起动画 | 点击右上角收起按钮，快速抓取中间帧 | 沉浸页向底部封面区域缩小并变透明，主界面逐渐露出，见 `20-v1.3-immersive-collapse-transition.jpg`；结束后回到主界面，见 `21-v1.3-main-after-collapse.jpg` |
| Esc 收起 | 再次点击底部封面展开，约 0.7 秒后发送 Esc | 日志依次出现 `展开沉浸播放视图（缩放起点 127,52）`、约 1.4 秒后 `收起沉浸播放视图`，窗口回到主界面 |
| 自动切歌联动 | 播放测试曲目等待单曲自然结束 | 列表循环按预期切到下一首并刷新界面与 Now Playing |
| 系统音量 | 全程未拖动音量滑块 | 启动 56%，结束仍为 56%，说明新控件没有误触发 CoreAudio 写入 |

界面验证日志：`docs/logs/ui-run-v1.3-2026-12-20.log`。

#### 4.4 用户环境核对与清理

- 界面验证进程（PID 51340）已退出，测试偏好域 `com.lyricbar.v13test` 已删除；`pgrep LyricBar` 无残留。
- 用户真实偏好域 `com.lyricbar.local`：`layout.lyricsPanelWidth = 330`、`library.trackPaths` 仍为 148 首真实歌曲，未修改。
- 系统输出音量保持 56%，未修改。
- Release 冒烟（`docs/logs/smoke-v1.3-release-2026-12-20.log`）使用 `-library.autoRestoreEnabled NO` 跳过真实歌单恢复，避免触发可移除宗卷 TCC 提示；日志显示 `已接入系统音量：当前 56%（输出设备：Built-in Output）`、`歌词面板宽度：330px`，进程启动 3 秒后仍存活，随后结束。
- 桌面交付包的 `LyricBar.app`（V1.3 Release，与上条同一产物）再次冒烟，日志见 `docs/logs/smoke-v1.3-desktop-2026-12-20.log`：同样跳过歌单恢复，2.5 秒后进程存活，系统音量保持 56%、歌词宽度保持 330px，验证后无残留进程。

---

### 5. 已知限制与后续可选项

1. **没有 Apple Music 私有控件**：Apple Music 的播放条与播放按钮没有公开可复用控件；当前实现是“原生控件 + Apple Music 风格自绘”，不是私有 API 注入。
2. **展开/收起为整页缩放**：当前缩放的是整个 `NowPlayingView` 图层，起点对准底部封面，但不是 iOS 式“封面元素从小圆角矩形直接连续放大成左侧大封面”的逐元素匹配动画。如果后续想更极致，可以再加一层封面快照过渡；当前效果已明显消除硬切。
3. **图标为圆角矩形近似 squircle**：在 16–32px 下与系统图标观感一致；若需要 100% 连续曲率，可替换 `AppIcon.appiconset` 的源 PNG，不影响配置。
4. **减弱动态效果**：系统开启后动画退化为淡入淡出；这是有意设计，不是失效。
5. **黑苹果兼容**：新动画依赖 Core Animation 合成；核显/独显驱动不完整的黑苹果若出现掉帧，属于系统图形栈问题，不影响逻辑正确性。新图标不涉及权限与音频设备。

---

### 6. 修改记录

| 版本 | 第几次修改 | Build | 日期 | 主要内容 |
| --- | --- | --- | --- | --- |
| V1.0 | 第 1 次修改 | 1 | 2026-12-19 | 模块 1–7 与歌单增删改，基础交付 |
| V1.2 | 第 2 次修改 | 2 | 2026-12-19 | 系统音量双向联动、歌词宽度可调、全窗口沉浸播放页、关于面板版本号 |
| V1.3 | 第 3 次修改 | 3 | 2026-12-20 | 专属应用图标、沉浸页缩放展开/收起过渡动画、Apple Music 风格进度条与圆形播放按钮 |


---

<a id="part-11"></a>

# 第 11 部分：V1.4（第 4 次修改）改动说明与测试报告

> 来源：`docs/V1.4改动说明与测试报告.md`

## LyricBar V1.4 改动说明与测试报告（第 4 次修改 / Build 4）

- 修改日期：2026-12-20
- 版本：`MARKETING_VERSION = 1.4`，`CURRENT_PROJECT_VERSION = 4`
- 关于面板 / 设置页脚：`V1.4（第 4 次修改）`、`Build 4`
- 技术栈：Swift 5.9.2 + AppKit + Storyboard，无 SwiftUI，无第三方依赖，部署目标 macOS 13.0
- 运行环境：macOS 13.7.8（22H730），Intel x86_64（十代 i5 / 8 GB 内存），Xcode 15.2

### 1. 本次迭代目标

V1.4 是一次中小版本迭代，在 V1.3 基础上完成四项改动：

1. 主界面歌词面板与全窗口沉浸页的歌词滚动加入平滑动画；
2. 设置中的主题色增加“使用模式”：**朴素**（保持 V1.3 少量点缀）与 **丰富**（主题色覆盖更多界面区域）；
3. 设置主窗口左上角红色关闭按钮的行为：**挂在后台（保留状态栏歌词）** 或 **完全退出 LyricBar**；
4. 修复应用图标在 Dock、Finder、“关于本机”等位置不显示或仍为通用图标的问题。

沿用硬性约束：只用 Swift + AppKit + Storyboard + 系统框架（AVFoundation、CoreAudio、MediaPlayer、QuartzCore、CoreImage 等）；不引入第三方库；界面全部为传统 AppKit 控件；构建加 `-jobs 2` 控制内存，不并行启动多个实例。

### 2. 需求 1：歌词滚动动画

#### 2.1 改动位置

| 文件 | 方法 / 属性 | 改动 |
| --- | --- | --- |
| `LyricBar/App/UI/LyricsPanelView.swift` | `scrollLineToCenter(_:animated:)` | 从立即 `clipView.scroll(to:)` 改为 0.32 秒 `easeInEaseOut` 动画滚动 |
| 同上 | `scrollGeneration`、`reload`、`applyTheme` | 旧动画完成回调失效机制；切歌回顶；主题切换直接定位 |
| `LyricBar/App/UI/NowPlayingView.swift` | `ImmersiveLyricsView.scrollLineToCenter(_:animated:)` | 沉浸页歌词改为 0.34 秒 `easeInEaseOut` 动画滚动 |
| 同上 | `ImmersiveLyricsView.scrollGeneration`、`reload`、`applyTheme` | 同主界面面板 |

#### 2.2 实现要点

- 使用 `NSAnimationContext.runAnimationGroup`，设置 `duration`（主界面 0.32s / 沉浸页 0.34s）、`CAMediaTimingFunction(name: .easeInEaseOut)`、`allowsImplicitAnimation = true`，通过 `clipView.animator().setBoundsOrigin(targetPoint)` 驱动滚动。
- 动画完成后在 `Task { @MainActor ... }` 中把 `clipView` 校准到精确 `targetPoint` 并调用 `scrollView.reflectScrolledClipView(clipView)` 同步滚动条，避免多次动画产生位置漂移。
- 每次启动动画前递增 `scrollGeneration`；完成回调只在代号仍匹配时校准，快速连续切行时旧动画不会把位置拉回旧目标。
- `reload(lines:track:lyricURL:)`（切歌 / 加载新 LRC）递增代号并立即回到顶部，不播放滚动动画。
- `applyTheme(_:mode:)` 切换主题色 / 模式时调用 `scrollLineToCenter(currentLineIndex, animated: false)`，避免点一下设置界面歌词面板就滑动。
- 目标位置与当前偏移相差不超过 0.5pt 时直接定位；系统开启“减弱动态效果”（`NSWorkspace.shared.accessibilityDisplayShouldReduceMotion`）时退化为直接定位。
- 目标位置算法沿用 V1.0–V1.3：`targetY = clamp(rowRect.midY - visibleHeight / 2, 0, maxOffsetY)`，让当前行垂直居中；由于只修改滚动方式，不改变歌词匹配与高亮逻辑。

#### 2.3 真实界面验证

- 测试素材：独立测试包 `com.lyricbar.v14test`，24 秒 `长夜.m4a` + 24 行同名 LRC（每 0.7 秒一句），歌词面板宽度 420px，主题色紫罗兰 `#BF5AF2`。
- 主界面连续抓帧 14 张（约 40ms 间隔）：第 4 帧可见顶部“第 03 句”被裁掉一半、当前高亮“第 09 句”位于最终居中位置上方，下一帧“第 09 句”稳定居中，证明滚动处于动画中间态而不是瞬移。
- 沉浸页连续抓帧 16 张：抓取到“第 15 句”顶部被裁、当前高亮“第 20 句”正在向中心靠拢的过渡帧，随后一帧稳定居中；滚动条同步移动。
- 结论：主界面与沉浸页的歌词滚动动画均生效，且切歌回顶、主题切换不滑动、Esc 收起后重新展开定位正确。

### 3. 需求 2：主题色使用模式（朴素 / 丰富）

#### 3.1 数据模型与设置界面

- `LyricBar/Modules/Settings/SettingsModule.swift`
  - 新增 `enum ThemeUsageMode: String, CaseIterable`：`.subtle`（朴素（少量点缀））、`.rich`（丰富（全面着色）），各带 `title` 与 `summary` 说明文案。
  - `DefaultsKey.themeUsageMode = "settings.themeUsageMode"`，默认 `.subtle`；非法原始值回退 `.subtle`。
  - `SettingsModule.themeUsageMode`、`setThemeUsageMode(_:)`：值变化时写偏好并发送 `.settingsThemeUsageDidChange`，`userInfo["mode"]` 为原始值；重复设置相同模式不重复发通知。
  - 新增通知 `Notification.Name.settingsThemeUsageDidChange`。
- `LyricBar/Modules/Settings/SettingsWindowController.swift`
  - 外观区在“主题色”行下新增“应用模式”行：`NSSegmentedControl` 两段“朴素（少量点缀）”“丰富（全面着色）”，`trackingMode = .selectOne`，即时生效；`refreshThemeControls()` 同步选中段并更新下方说明文字（“当前模式：… 可在预设与颜色面板中自由选择主题色。”）。
  - 订阅 `.settingsThemeUsageDidChange` 刷新控件状态。

#### 3.2 朴素模式（默认，保持 V1.3 观感）

主题色只用于少数重点区域：

- 底部播放栏：圆形播放/暂停按钮底色、进度条已播放段；
- 主界面歌词面板：当前歌词行文字；
- 歌单空状态：音符列表图标；
- 沉浸页：圆形播放按钮、进度条已播放段、当前歌词行高亮、占位封面与无封面渐变底。

其余文字、底色、时间、循环按钮、音量控件、标题、歌单区域均保持系统默认颜色。真实界面截图 `23-v1.4-main-subtle.jpg`、`28-v1.4-immersive-subtle.jpg` 与 V1.3 保持一致。

#### 3.3 丰富模式（覆盖更多界面区域）

| 区域 | 丰富模式新增主题色应用 |
| --- | --- |
| 顶部标题区（`MainViewController`） | 标题文字改主题色；摘要文字用主题色与次要文字色的混合色；标题区铺 8% 主题色底；底部新增 3pt 主题色强调线（`headerAccentBar`）；“添加歌曲”“导入文件夹”按钮内容色设为主题色 |
| 歌单区域（`MainViewController`） | 歌单表格与滚动视图底色改为 5.5% 主题色底；空状态两个按钮内容色设为主题色（图标已有主题色）；**歌单选中行仍使用系统强调色**，避免破坏系统选中态对比度 |
| 播放栏（`PlayerBarView`） | 整条播放栏铺 7% 主题色底；当前/总时长文字、音量图标、音量滑块已填充段、循环按钮与循环文字改主题色；副标题改为主题色与次要文字色混合色 |
| 歌词面板（`LyricsPanelView`） | 面板内叠加 10% 主题色蒙层（位于毛玻璃材质上方、内容下方）；“歌词”标题、偏移数值、± 按钮、偏移说明用主题色系；普通歌词行改为主题色与次要文字色混合色；当前行仍为纯主题色 |
| 沉浸页（`NowPlayingView`） | 背景暗色渐变上叠加 14% 主题色蒙层（`ImmersiveDimView.themeTintColor`）；顶栏“正在播放”文字、玻璃按钮底色、底栏控制面板底色与边框、时间文字、音量图标/滑块已填充段、循环按钮/文字、副标题、普通歌词行全部改为主题色系；当前行仍为提亮后的主题色 |

- 主题色、模式切换通过 `MainViewController.applyTheme(_:mode:)` 一次应用到 `playerBar`、`lyricsPanel`、`nowPlayingView` 与主界面各区域；中文标签和按钮在丰富模式下的 `contentTintColor` 仅影响模板图标/可着色内容，系统圆角边框按钮的边框仍由系统绘制。
- 旧入口 `applyThemeColor(_:)` 保留为包装方法，内部沿用当前模式，避免遗漏调用方。
- 真实界面截图：`24-v1.4-main-rich.jpg`、`29-v1.4-immersive-rich.jpg`；设置界面 `25-v1.4-settings.jpg`、`26-v1.4-settings-close-quit.jpg`。
- 验证：在独立测试域中从默认（未写键 → 朴素）切到丰富，`defaults read com.lyricbar.v14test settings.themeUsageMode` 返回 `rich`，主界面立即变为紫罗兰丰富着色；再切回朴素返回 `subtle`，界面恢复 V1.3 观感。

### 4. 需求 3：主窗口关闭行为

#### 4.1 模型与窗口逻辑

- `SettingsModule.swift`
  - 新增 `enum WindowCloseAction: String, CaseIterable`：`.keepInBackground`（挂在后台（保留状态栏歌词））、`.quitApp`（完全退出 LyricBar）；`static let defaultsKey = "general.windowCloseAction"`。
  - `SettingsModule.windowCloseAction` 计算属性读写 `general.windowCloseAction`，默认 `.keepInBackground`，非法值回退挂后台。
- `SettingsWindowController.swift`
  - 在“播放”与“状态栏”之间新增“窗口”分区，包含“关闭主窗口时”`NSPopUpButton`（两项）和说明文字；`refreshWindowControls()` 与 `closeActionChanged(_:)` 负责同步与写偏好。
- `MainWindowController.swift`
  - 新增 `windowShouldClose(_:)`：读取 `WindowCloseAction.defaultsKey`；`.keepInBackground` 时记录日志并返回 `true`（窗口正常关闭/隐藏，进程保留）；`.quitApp` 时记录日志，并在 `DispatchQueue.main.async` 中调用 `NSApp.terminate(nil)` 完全退出。
  - 菜单“退出 LyricBar（⌘Q）”、菜单栏状态项“退出”直接调用应用终止流程，不经过 `windowShouldClose`，因此无论设置为何都完全退出。`⌘W` 与点击红色关闭按钮走同一条 `performClose` / `windowShouldClose` 路径。
- `AppDelegate.swift`
  - 新增 `applicationShouldHandleReopen(_:hasVisibleWindows:)`：主窗口不可见时调用 `showMainWindow(nil)` 并记录“收到重新打开事件：显示主窗口”，使挂在后台时点击 Dock 图标或重新 `open` App 能恢复主窗口。
  - `applicationShouldTerminateAfterLastWindowClosed` 继续返回 `false`。

#### 4.2 真实界面验证

| 场景 | 操作 | 结果 |
| --- | --- | --- |
| 默认挂后台 | 全新测试域，点击主窗口红色关闭按钮 | 进程 2137 仍存活，窗口列表为空；日志 `关闭主窗口：窗口隐藏，应用继续挂在后台（状态栏歌词保持运行）` |
| 后台重新打开 | 接着执行 `open /tmp/LyricBarV14TestDerivedData/Build/Products/Debug/LyricBar.app` | 主窗口重新出现，日志 `收到重新打开事件：显示主窗口` |
| 完全退出 | 设置 → 窗口 → 选择“完全退出 LyricBar”，`defaults` 读出 `quitApp`；关闭设置窗口后点击主窗口红色关闭按钮 | 进程退出，窗口列表为空；日志 `关闭主窗口：按设置完全退出应用` |
| 快捷键退出 | 挂后台模式下按 `⌘Q` | 进程退出（沿用系统终止流程） |

截图 `26-v1.4-settings-close-quit.jpg` 显示设置窗口中“关闭主窗口时”下拉选中“完全退出 LyricBar”。

### 5. 需求 4：应用图标显示修复

#### 5.1 根因定位

对 V1.3 桌面 App 与构建产物做了三项检查：

1. `iconutil -c iconset AppIcon.icns` 解包发现 `AppIcon.icns` 只有 4 个 PNG（`16x16`、`16x16@2x`、`128x128`、`128x128@2x`），文件 92,571 字节，缺少 32、64、256@2x、512、512@2x、1024 等代表尺寸；虽然 `AppIcon.appiconset` 源目录有 10 张 PNG，但 Xcode 15.2 的 `actool` 在该工程配置下只产出了部分尺寸。
2. `Info.plist` 源文件虽然写了 `CFBundleIconName = AppIcon`，但构建时 `actool` 会向产物 `Info.plist` 注入 `CFBundleIconFile = AppIcon`，把显式图标文件名覆盖回缩水的 `AppIcon.icns`。
3. 进程启动时没有显式设置 `NSApp.applicationIconImage`；Dock / 切换器在部分情况下会回退到通用占位图标，Finder 与“关于本机”读取不完整 icns 或旧 LaunchServices 缓存时也可能不显示新图标。

#### 5.2 修复方案

- 用 `iconutil -c icns` 把 `AppIcon.appiconset` 的 10 张 PNG 合成完整经典图标文件 `LyricBar/Resources/LyricBar.icns`（1,331,338 字节；解包验证包含全部 10 个代表尺寸，最大 1024×1024）。
- `project.pbxproj`：在 Resources 分组与 `PBXResourcesBuildPhase` 登记 `LyricBar.icns`；移除 Debug / Release 两处 `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;`，避免 `actool` 再生成缩水的 `AppIcon.icns` 与覆盖图标键。
- `Info.plist`：显式写入 `CFBundleIconFile = LyricBar`，移除 `CFBundleIconName`。干净构建产物 `Contents/Resources` 只包含 `Base.lproj` 与 `LyricBar.icns`，`PlistBuddy Print :CFBundleIconFile` 返回 `LyricBar`。
- `AppDelegate.configureApplicationIcon()`：启动时从 Bundle 查找 `LyricBar.icns`（回退 `AppIcon.icns` / `NSImage(named: "AppIcon")`），校验 `isValid` 后赋给 `NSApp.applicationIconImage`，并输出 `[LyricBar] 应用图标已加载：LyricBar.icns`。
- `Assets.xcassets/AppIcon.appiconset` 继续保留为图标源图目录；由于不再指定 App Icon，`Assets.car` 不再编入产物，`AccentColor` 颜色集未被代码引用，无功能影响。
- 桌面交付包整体替换为 V1.4 App 后用 `touch` 刷新修改时间；如旧机器 Dock / Finder 仍显示旧缓存图标，可执行 `lsregister -f` 或重启 Dock / 重新登录，属于系统缓存层操作，不涉及应用代码。

#### 5.3 验证结果

- 测试包启动日志第一行：`[LyricBar] 应用图标已加载：LyricBar.icns`。
- `NSWorkspace.shared.icon(forFile: App路径)` 渲染成功，代表图尺寸列表包含 16、32、64、128、256、512、1024 及系统补充的 18/24/36/48/2048 等；输出预览 `31-v1.4-icon-nsworkspace.png`。
- V1.4 Release 产物 3.6 MB，`codesign --verify --deep --strict` 通过，`CFBundleShortVersionString = 1.4`、`CFBundleVersion = 4`、`CFBundleIconFile = LyricBar`，`file` 显示 `x86_64` + `arm64` Universal。
- 说明：本次没有单独录制 Dock 栏区域的前后对比截图（自动化测试包从 `/tmp` 直接启动，Dock 展示受系统缓存与测试环境影响）；验证覆盖了 icns 内容、产物 Info.plist、`NSWorkspace` 图标渲染与运行中 `applicationIconImage` 加载，这是 Dock / Finder / “关于本机”读取图标的共同数据源。

### 6. 构建、自测与真实 App 验证汇总

#### 6.1 编译结果

| 构建 | 命令要点 | 结果 |
| --- | --- | --- |
| Debug | `xcodebuild -project LyricBar.xcodeproj -scheme LyricBar -configuration Debug -derivedDataPath /tmp/LyricBarDerivedData -jobs 2 build`（清理后重建） | 0 error / 0 warning |
| Release | 同上，`-configuration Release`，`/tmp/LyricBarReleaseDerivedData`（清理后重建） | 0 error / 0 warning；3.6 MB Universal，ad-hoc 签名通过 |
| 独立测试包 | Debug，`PRODUCT_BUNDLE_IDENTIFIER=com.lyricbar.v14test`，`/tmp/LyricBarV14TestDerivedData` | 0 error / 0 warning；Bundle ID 与 `com.lyricbar.local` 隔离 |
| 自测程序 | `Scripts/run_self_test.sh /tmp/lyricbar-v14-self-test.log`（重新生成素材，全量） | 230 PASS / 0 FAIL；编译仅旧测试文件 2 处 Swift 6 并发捕获警告（`SelfTestMain.swift:1367/1425`，与 V1.3 同类，不影响运行） |

Release 冒烟：`LyricBar.app/Contents/MacOS/LyricBar -library.autoRestoreEnabled NO` 启动 2.5 秒内显示主窗口 1040×708，日志显示图标、系统音量 56%、歌词宽度 330px，`⌘Q` 后进程正常退出。

#### 6.2 自测新增内容（第 9 组，27 项）

`Scripts/SelfTest/SelfTestMain.swift` 新增 `V14SettingsTests`，全部在独立 `UserDefaults` suite `V14Settings` 中运行，不触碰真实偏好域：

- 版本常量：`currentVersion == V1.4`、`modificationCount == 4`、`buildNumber == 4`、`displayVersionText == V1.4（第 4 次修改）`；
- 枚举：主题模式 2 种且标题包含“朴素”“丰富”，说明非空；关闭行为 2 种、标题正确、非法原始值返回 `nil`；
- 默认值：全新配置下 `themeUsageMode == .subtle`、`windowCloseAction == .keepInBackground`；
- 主题模式读写：`setThemeUsageMode(.rich)` 更新属性、写入 `settings.themeUsageMode`、发送一次通知且 `userInfo["mode"] == "rich"`；重复设置不重复通知；重新创建 `SettingsModule` 恢复丰富；切回朴素再发一次通知；非法值回退朴素；
- 关闭行为读写：`windowCloseAction = .quitApp` 写入 `general.windowCloseAction`，重新创建后恢复；非法值回退挂后台。

`Scripts/run_self_test.sh` 编译列表增加 `SettingsModule.swift` 与 `SettingsWindowController.swift`（只链接 AppKit，不创建窗口），用 `9` 可单独运行本组。

#### 6.3 真实 App 界面验证（独立测试域）

- 测试 Bundle ID：`com.lyricbar.v14test`，测试素材 `/tmp/LyricBarV14Fixtures/`：`长夜.m4a`（24s，24 行 LRC）、`慢歌.m4a`（10s，3 行 LRC）、`无歌词.m4a`（8s）；测试偏好写入 3 首 `library.trackPaths`、`layout.lyricsPanelWidth = 420`、`settings.themeColorHex = #BF5AF2`，未写主题模式与关闭行为键。
- 启动后验证：日志 `应用图标已加载：LyricBar.icns`、`歌词面板宽度：420px`、`歌单恢复成功：3 首歌曲`。
- 朴素模式：主界面仅播放按钮 / 进度条 / 当前歌词为紫罗兰；沉浸页暗色背景、白色控件，仅当前行、播放按钮、进度条为紫罗兰。
- 丰富模式：设置中点“丰富（全面着色）”后，`settings.themeUsageMode` 为 `rich`；主界面标题、强调线、头部与歌单底色、歌词面板底色与普通歌词、播放栏时间/音量/循环变色；沉浸页背景、底栏与文字全部带紫罗兰倾向。切回“朴素”后 `subtle` 且界面恢复。
- 歌词滚动：主界面抓帧到“第 09 句”滚动中间态（顶部“第 03 句”被裁一半），下一帧居中；沉浸页抓帧到“第 20 句”靠拢中心中间态，下一帧居中。
- 关闭行为：默认挂后台关闭后进程存活、窗口隐藏，`open` 后重新显示；切到完全退出后点击红色关闭按钮进程退出；`⌘Q` 正常退出。
- 清理：测试进程退出，`defaults delete com.lyricbar.v14test`；确认无 LyricBar 进程残留；真实偏好域 `com.lyricbar.local` 仍为 `layout.lyricsPanelWidth = 330`、148 首真实歌单，未写入 `settings.themeUsageMode` / `general.windowCloseAction`（即用户继续使用默认朴素 + 挂后台）；系统输出音量保持 56%。

#### 6.4 本轮截图（`docs/images/`）

| 编号 | 文件 | 内容 |
| --- | --- | --- |
| 23 | `23-v1.4-main-subtle.jpg` | 朴素模式主界面播放《长夜》，紫罗兰只点缀播放按钮、进度条与当前歌词 |
| 24 | `24-v1.4-main-rich.jpg` | 丰富模式主界面播放《慢歌》，标题/强调线/面板底色/时间/音量/循环全面着色 |
| 25 | `25-v1.4-settings.jpg` | V1.4 设置窗口：外观区“应用模式（朴素/丰富）”与新增“窗口”区“关闭主窗口时” |
| 26 | `26-v1.4-settings-close-quit.jpg` | 关闭行为下拉切换为“完全退出 LyricBar”的设置窗口 |
| 27 | `27-v1.4-main-scroll-mid.jpg` | 主界面歌词滚动动画中间帧：“第 03 句”顶部被裁、当前第 09 句正在向中心滚动 |
| 28 | `28-v1.4-immersive-subtle.jpg` | 朴素模式沉浸页：暗色模糊背景、白色控件、紫罗兰仅用于当前行与控制重点 |
| 29 | `29-v1.4-immersive-rich.jpg` | 丰富模式沉浸页：背景主题蒙层、玻璃按钮、底栏面板、时间/音量/循环与普通歌词着色 |
| 30 | `30-v1.4-immersive-scroll-mid.jpg` | 沉浸页歌词滚动动画中间帧：第 15 句顶部被裁、当前第 20 句向中心靠拢 |
| 31 | `31-v1.4-icon-nsworkspace.png` | 通过 `NSWorkspace.shared.icon(forFile:)` 渲染的 V1.4 应用图标（验证系统取到的图标不是通用占位图） |

#### 6.5 本轮日志（`docs/logs/`）

- `build-v1.4-debug-2026-12-20.log`
- `build-v1.4-release-2026-12-20.log`
- `build-v1.4-test-2026-12-20.log`（独立测试包）
- `self-test-v1.4-2026-12-20.log`（230 PASS / 0 FAIL）
- `ui-run-v1.4-2026-12-20.log`（测试实例启动、播放、展开/收起、切换模式、关闭/重开/退出日志合并）
- `smoke-v1.4-release-2026-12-20.log`
- `smoke-v1.4-desktop-2026-12-20.log`

### 7. 修改文件清单

- 修改：`LyricBar/App/AppDelegate.swift`（图标显式加载、关于版本号、`applicationShouldHandleReopen`）
- 修改：`LyricBar/App/MainWindowController.swift`（`windowShouldClose` 关闭行为）
- 修改：`LyricBar/App/MainViewController.swift`（主题模式应用、顶部强调线与丰富着色、通知订阅）
- 修改：`LyricBar/App/UI/PlayerBarView.swift`（主题模式着色）
- 修改：`LyricBar/App/UI/LyricsPanelView.swift`（滚动动画、主题模式着色）
- 修改：`LyricBar/App/UI/NowPlayingView.swift`（沉浸页滚动动画、主题模式着色、背景蒙层）
- 修改：`LyricBar/Modules/Settings/SettingsModule.swift`（`ThemeUsageMode`、`WindowCloseAction`、通知、偏好键、版本 V1.4）
- 修改：`LyricBar/Modules/Settings/SettingsWindowController.swift`（应用模式分段控件、窗口分区、刷新与动作）
- 修改：`LyricBar/Info.plist`（`CFBundleIconFile = LyricBar`，移除 `CFBundleIconName`）
- 修改：`LyricBar.xcodeproj/project.pbxproj`（登记 `LyricBar.icns`；移除 `ASSETCATALOG_COMPILER_APPICON_NAME`；版本 1.4 / 4）
- 新增：`LyricBar/Resources/LyricBar.icns`（10 代表尺寸完整图标）
- 修改：`Scripts/run_self_test.sh`（编译设置模块）、`Scripts/SelfTest/SelfTestMain.swift`（第 9 组 27 项）
- 文档：`README.md`、`docs/V1.4改动说明与测试报告.md`、`docs/images/23–31`、`docs/logs/` 新增 7 份；桌面 `LyricBar完整文档.md` 合并为 11 份。

### 8. 兼容性、限制与备注

- **macOS 13 兼容**：只使用 macOS 13 已有的 API（`NSAnimationContext`、`NSAnimationContext.allowsImplicitAnimation`、`NSClipView.animator().setBoundsOrigin`、`NSSegmentedControl`、`NSPopUpButton`、`NSWorkspace.accessibilityDisplayShouldReduceMotion`、`applicationShouldHandleReopen`），没有新增 macOS 14+ API。
- **减弱动态效果**：开启后歌词滚动不播放动画，直接定位当前行；沉浸页展开/收起沿用 V1.3 的淡入淡出降级。
- **主题模式边界**：“丰富”不修改歌单表格选中行高亮色（保持系统强调色）和系统表头文字色；歌单表头区域只有背景底色受主题色影响。按钮的 `contentTintColor` 只对可着色标题/模板图标生效，系统圆角按钮边框由系统绘制。
- **图标缓存**：已修复 icns 完整性与 `CFBundleIconFile` 指向问题并显式设置运行中图标；若某台机器此前长期缓存旧图标，替换桌面包后仍建议退出旧 LyricBar 再打开，必要时执行 README 中的 `touch` / `lsregister` / 重启 Dock。
- **Dock 点击重开验证方式**：通过 `open App` 触发与点击 Dock 图标相同的 reopen 事件验证，没有用鼠标直接点 Dock 图标。
- **黑苹果环境**：本次改动不涉及音频设备、媒体权限或状态栏兼容新逻辑；原有黑苹果提示继续适用（音频依赖系统 CoreAudio 与声卡驱动；关闭主窗口后挂在后台依赖菜单栏状态项，若菜单栏过满被系统折叠，可用 Dock 或菜单栏“文件 → 打开主窗口（⌘0）”恢复）。
- **测试隔离**：真实偏好域 `com.lyricbar.local` 与真实歌单目录未修改；测试专用域 `com.lyricbar.v14test` 已删除。

### 9. 修改记录

| 版本 | 第几次修改 | Build | 日期 | 主要内容 |
| --- | --- | --- | --- | --- |
| V1.0 | 第 1 次 | 1 | 2026-12-19 | 模块 1–7：脚手架、离线歌单、AVPlayer 播放、LRC 歌词、状态栏歌词、系统媒体中心、设置面板与歌单管理 |
| V1.2 | 第 2 次 | 2 | 2026-12-19 | 官方控件评估与 SF Symbols 图标、系统音量双向联动、歌词宽度设置、全窗口沉浸播放页、关于/设置版本显示 |
| V1.3 | 第 3 次 | 3 | 2026-12-20 | 专属应用图标、沉浸页缩放展开/收起过渡动画、Apple Music 风格进度条与圆形播放按钮 |
| V1.4 | 第 4 次 | 4 | 2026-12-20 | 歌词滚动动画、主题色使用模式（朴素/丰富）、主窗口关闭行为（挂后台/完全退出）、完整 LyricBar.icns 修复图标显示 |

# 第 12 部分：V1.6（第 6 次修改）界面原生控件重构

> 归档说明：以下为 V1.6 改动说明与测试报告全文。


> 说明：V1.6 是对最初 AppKit 主工程的界面重构版本（SwiftUI 试水版已按用户要求删除，不在交付范围内）。

## 1. 本次迭代目标

按 Apple HIG 与用户补充要求，把最初自绘拼装的 AppKit 界面尽量替换为 macOS 原生控件，减少“AI 味”：

- 图标优先使用 SF Symbols，不自绘 SVG、不使用外部图片图标（应用图标除外）。
- 按钮、输入框、列表、滑块、进度条全部使用原生组件（`NSButton` 系统 bezel、`NSTableView`、`NSSlider`、`NSTextField`、`NSSegmentedControl` 等），不再用 `NSView + 圆角矩形` 拼假控件。
- 配色使用系统动态颜色（`labelColor` / `secondaryLabelColor` / `controlBackgroundColor` / `separatorColor` 等），自动跟随深色/浅色模式。
- 动画克制，遵循系统标准时长，不做夸张弹性缩放。
- 留白与间距按 HIG 常见值统一。
- 窗口顶部使用原生 `NSToolbar`，不再自己拼一排按钮。

## 2. 主要改动

### 2.1 原生工具栏 `MainToolbarController`
- 使用 `NSToolbar` + `.unified` 风格；标题文字隐藏，顶部左侧直接展示圆角封面、曲名/歌手，右侧为上一首、播放/暂停、下一首、时间与 `NSSlider` 进度条、循环、系统音量 `NSSlider`、沉浸页/歌单/新建/设置等标准工具项。
- 原生 `.texturedRounded` 工具栏按钮不响应 `contentTintColor`，改用 SF Symbol 的 `paletteColors` 调色板着色（如播放键随主题色变化）。
- 封面统一走 `NowPlayingArtworkProvider.coverImage(for:themeColor:)`：优先读取音频内嵌封面，没有封面时生成主题色渐变占位封面（512px）。

### 2.2 原生曲目列表
- 主歌单改为 `.fullWidth` 风格 `NSTableView`，列为 `#` / `标题` / `歌手` / `专辑` / `格式` / `时长`。
- 标题列使用 `NSTableCellView` 子类 `PlaylistTitleCellView`，左侧 22×22 连续圆角缩略图（`cornerCurve = .continuous`，5pt 圆角），右侧原生 `NSTextField`。
- 行高 30，紧凑密度；保留右键菜单、删除键与原生选中高亮。

### 2.3 沉浸播放页
- 进入沉浸页时隐藏 `NSToolbar`，退出时恢复，避免顶部工具条在沉浸态显得累赘。
- 大封面 18pt 连续圆角；背景为封面高斯模糊 + 暗化层；左侧封面与控制，右侧歌词卡片。
- 播放/暂停与进度控制保持原生风格，播放键使用主题色。

### 2.4 圆角与界面一致性
- 工具栏封面 30×30、圆角 7pt；曲目表缩略图 22×22、圆角 5pt；沉浸页大封面 18pt；全部使用连续圆角曲线。
- 歌词面板、侧边栏、底部摘要栏保持系统材质与动态色。

## 3. 测试与构建

- Debug 构建：0 error / 0 warning。
- 自测：`Scripts/run_self_test.sh docs/logs/self-test-v1.6.log` → 230 项通过，0 项失败。
- Release Universal：`lipo -info` 显示 x86_64 + arm64，约 3.6 MB，ad-hoc 签名并验证通过。
- 真实界面回归截图见 `docs/images/32`–`36`（主界面空白、播放态、展开/收起沉浸页等）；V1.7 主界面截图见 `docs/images/37-v1.7-main-sidebar.png`。

## 4. 改动文件

- `LyricBar/App/UI/MainToolbarController.swift`（新增）
- `LyricBar/App/UI/PlaylistTitleCellView.swift`（新增）
- `LyricBar/App/MainViewController.swift`、`MainWindowController.swift`
- `LyricBar/App/UI/NowPlayingView.swift`、`LyricsPanelView.swift`
- `LyricBar/Modules/Settings/SettingsModule.swift`（版本 V1.6 / Build 6）
- `LyricBar.xcodeproj/project.pbxproj`（MARKETING_VERSION=1.6、CURRENT_PROJECT_VERSION=6）

# 第 13 部分：V1.7（第 7 次修改）侧边栏歌单库、连续位移动画与轻毛玻璃

> 归档说明：以下为 V1.7 改动说明、开发日志与测试报告全文（含追加的毛玻璃与侧边栏圆角修复）。


## 1. 本次迭代目标

1. 删除 SwiftUI 工程副本，统一维护 AppKit 主工程。
2. 主界面新增侧边栏歌单库：新建、重命名、删除、切换歌单。
3. 导入音乐时可选“文件夹 / 文件”，并可选择导入到“新建歌单”或“已有歌单”。
4. 点击封面展开沉浸页改为 Apple Music 风格连续位移动画：封面从顶栏连续移到沉浸页位置，背景淡入，歌词由主界面右侧连续移到沉浸页歌词卡片。
5. “关于”面板加入版权“版权 © 2026 嘻嘻 · 保留所有权利”与“POWERED by DeepSeek”。
6. 主窗口与设置窗口加入系统轻量毛玻璃背景。
7. 修复侧边栏选中行右侧圆角被遮挡的问题，并优化曲目表列宽自适应。

## 2. 详细改动

### 2.1 数据层：多歌单 `PlaylistModule`
- 新增 `LibraryPlaylist`（`id` / `name` / `trackPaths` / `sourceFolderPath`，`Codable`、`Identifiable`、`Sendable`）。
- 新增 `PlaylistImportDestination`：`.newPlaylist(name:)` / `.existing(id:)`。
- 持久化键：`library.playlists.v2`（JSON Data）、`library.selectedPlaylistID`；同时继续同步旧键 `library.trackPaths`、`library.lastFolderPath` 兼容旧版本数据。
- 旧单歌单数据首次启动自动迁移为“我的音乐”。
- 新方法：`ensureDefaultPlaylist`、`createPlaylist(named:)`（重名自动加序号）、`renamePlaylist`、`deletePlaylist`、`selectPlaylist`、`importFolder(_:destination:)`、`addFiles(_:destination:)`；原有 `importFolder(_:appending:)`、`addFiles`、`removeTracks`、`clear`、`restorePlaylist` 保持兼容。

### 2.2 侧边栏与歌单管理
- 左侧 188pt 固定宽侧边栏：`NSVisualEffectView(.sidebar)` + `NSTableView(.sourceList)`，行内容为 `PlaylistSidebarCellView`（SF Symbol `music.note.list` + 歌单名 + 曲目数）。
- 底部四个原生无边框 `NSButton`：新建、重命名、删除、导入。
- 新建/重命名使用 `NSAlert` + 文本框 sheet；删除有确认提示并说明不删除本地文件；删除当前歌单自动切到相邻歌单或补空“我的音乐”。
- 侧边栏滚动视图右侧留出 8pt，选中行左右圆角对称显示，不再被分隔线遮挡。

### 2.3 统一导入流程
- 新增 `ImportOptionsSheet`（`NSAlert` + accessoryView）：`NSSegmentedControl` 选择“文件夹 / 文件”，原生单选框选择“新建歌单 / 已有歌单”，新建时输入名称，已有歌单用 `NSPopUpButton` 选择；随后再弹 `NSOpenPanel` 选择具体文件夹或文件。
- 导入后按目标歌单刷新侧边栏/曲目表，并在当前曲目仍在新歌单时保留播放队列。

### 2.4 Apple Music 风格连续位移动画
- `NowPlayingView` 新增 `transitionCoverLayer` / `transitionLyricsLayer` / `transitionToken`。
- 展开（约 0.46s）：封面 ghost 从工具栏 30×30、7pt 圆角连续移动/放大到大封面矩形与 18pt 连续圆角；歌词 ghost 使用主界面歌词面板快照从右侧矩形平移到沉浸页歌词卡片矩形；背景/顶栏/左栏/控制条/歌词卡片在 0~0.22s 错峰淡入。
- 收起（约 0.36s）：封面回工具栏，歌词卡片快照移回主界面右侧歌词矩形并淡出，其余层淡出。
- 开启“减少动态效果”时退化为 0.18/0.16s 淡入淡出。
- `MainViewController` 在隐藏/恢复工具栏前后缓存目标矩形，`MainToolbarController` 提供 `artworkRectInWindow` 与 `currentArtworkImage`；封面统一使用 `NowPlayingArtworkProvider.coverImage(for:themeColor:)`，保证动画前后为同一张图。

### 2.5 关于面板
- 居中多行 credits：`离线本地音乐播放器 · AppKit + Storyboard + AVFoundation`、`修改记录：V1.7（第 7 次修改）`、`版权 © 2026 嘻嘻 · 保留所有权利`、`POWERED by DeepSeek`。

### 2.6 毛玻璃与界面细节
- 主窗口：`isOpaque = false`、`backgroundColor = .clear`；根部最底层铺一个 `NSVisualEffectView`（`material = .underWindowBackground`、`blendingMode = .behindWindow`、`state = .followsWindowActiveState`）。曲目表取消交替行底色、背景透明，朴素模式完全透出轻毛玻璃；丰富模式铺很淡主题色。
- 设置窗口：同样设置透明窗口背景，内容区底部增加一个 `NSVisualEffectView(.underWindowBackground / .behindWindow)`，只加一层，由系统合成器绘制，CPU 开销很小。
- 曲目表列宽改为 `layoutPlaylistColumns()` 按实际可用宽度分配：序号 30 / 格式 40 / 时长 50 固定，标题/歌手/专辑按约 40% / 20% / 剩余自适应，避免加入侧边栏后时长列被压缩。

### 2.7 清理
- 删除 SwiftUI 工程副本 `/Users/dodo-effort/Doubao/chats/2026-12-19/new-chat-3/LyricBarSwiftUI`。
- 删除桌面 SwiftUI 交付目录 `/Users/dodo-effort/Desktop/LyricBar SwiftUI`。
- 桌面仅保留 AppKit 版 `LyricBar` 文件夹。

## 3. 版本信息
- `SettingsModule.currentVersion = "V1.7"`、`modificationCount = 7`、`buildNumber = 7`、`displayVersionText = "V1.7（第 7 次修改）"`。
- `project.pbxproj`：`MARKETING_VERSION = 1.7`、`CURRENT_PROJECT_VERSION = 7`；Bundle ID `com.lyricbar.local`。

## 4. 测试与构建记录
- Debug 编译：0 error / 0 warning。
- 自测：`bash Scripts/run_self_test.sh docs/logs/self-test-v1.7.log` → 230 项通过，0 项失败（包含版本号断言、旧歌单恢复等）。
- Release Universal 构建：`xcodebuild -configuration Release ARCHS="x86_64 arm64" ONLY_ACTIVE_ARCH=NO` 成功；`lipo -info` 显示 `x86_64 arm64`；`codesign --force --deep --sign -` 签名并 `codesign --verify --deep --strict` 通过；体积约 4.0 MB；版本 1.7 / Build 7。
- 界面验证：V1.7 主界面启动后旧单歌单成功迁移为“我的音乐”（3 首测试曲目），侧边栏选中行、曲目表列宽已截图确认；新建歌单弹窗可正常弹出。按用户“先不用测试”的要求，毛玻璃背景、连续位移动画与导入目标 sheet 未做完整实机逐项验收，留待后续使用中确认。
- 测试结束后已恢复测试前的 `com.lyricbar.local` 偏好（移除测试写入的 `library.playlists.v2` 与 `library.selectedPlaylistID`），并结束测试进程。

## 5. 本轮日志
- `docs/logs/self-test-v1.7.log`
- `docs/logs/build-release-v1.7.log`
- `docs/V1.7开发日志.md`

## 附：V1.7 开发日志


1. 重写 `PlaylistModule` 支持多歌单与导入目标；保持旧单歌单接口兼容。
2. 新增 `PlaylistSidebarCellView.swift`、`ImportOptionsSheet.swift`，登记进 `project.pbxproj`（BuildFile A3/A4，FileRef A5/A6）。
3. 改造 `MainViewController`：188pt 侧边栏、源列表 table、新建/重命名/删除/导入流程、统一导入 sheet、按导入目标切换歌单、`showNowPlaying/hideNowPlaying` 接入连续位移动画。
4. 改造 `MainToolbarController`：导出 `artworkRectInWindow` / `currentArtworkImage`；统一封面 provider。
5. 重写 `NowPlayingView` 展开/收起过渡：封面与歌词 ghost layer 连续位移，背景与控件错峰淡入淡出，支持减少动态效果。
6. `AppDelegate.showAbout` 增加版权与 `POWERED by DeepSeek`。
7. 版本号统一升至 V1.7 / Build 7。
8. 首次 Debug 编译发现 `MainToolbarController.swift` 未使用变量 warning，改为 `if window != nil` 后复编 0 warning。
9. 主界面截图发现两处问题并修复：
   - 加入侧边栏后固定列被压缩：改为 `layoutPlaylistColumns()` 按实际宽度分配列宽。
   - 侧边栏选中行右侧圆角被遮挡：滚动视图右侧留 8pt，列宽 180。
10. 按用户追加要求：主窗口与设置窗口加 `NSVisualEffectView(.underWindowBackground / .behindWindow)` 轻毛玻璃；主曲目表透明化。
11. 运行 `Scripts/run_self_test.sh docs/logs/self-test-v1.7.log`：230 PASS / 0 FAIL。
12. Release Universal 构建、ad-hoc 签名与验证通过（4.0 MB）。
13. 删除 SwiftUI 工程副本与桌面 SwiftUI 交付目录。
14. 恢复测试前偏好，归档文档、日志与截图，更新桌面 `LyricBar` 交付包。

# QuickTime 播放器内核可行性评估

评估日期：2026-12-19  
评估环境：macOS 13.7.8（Intel x86_64 / 十代 i5 / 8 GB），Xcode 15.2  
原始命令输出：`docs/logs/quicktime-evaluation-2026-12-19.log`

## 结论

**不采用 QuickTime Player 内核，保留现有 AVPlayer 方案。**

原因可以概括为一句话：macOS 13 上的 QuickTime Player 是建立在 AVFoundation / AVKit 之上的独立图形应用，不是可以嵌入第三方 App 的播放器框架；它和当前使用的 `AVPlayer` 本来就运行在同一套系统媒体栈上，改成“调用 QuickTime”既没有解码能力上的收益，又会失去状态栏歌词所需的毫秒级时间同步与系统媒体中心控制权。

## 实际验证到的结构

| 检查项 | 命令 | 结果 |
| --- | --- | --- |
| 应用是否存在 | `ls -ld "/System/Applications/QuickTime Player.app"` | 存在，`com.apple.QuickTimePlayerX` |
| 播放器二进制链接的媒体框架 | `otool -L ".../QuickTime Player"` | `AVFoundation`、`AVKit`、`CoreMedia`、`CoreMediaIO`；**没有链接 QTKit** |
| 旧 QuickTime 框架 | `ls -d /System/Library/Frameworks/QTKit.framework` | 目录仍在，但 QuickTime Player 二进制不使用它；`ls /System/Library/Frameworks \| grep -i quicktime` 无 QuickTime 框架 |
| 可编程接口 | `sdef "/System/Applications/QuickTime Player.app"` | 只有文档级 AppleScript 命令（`open URL`、`play`、`pause`、`resume`、`stop`、`trim`、`present` 等），没有“把播放内核嵌入别的窗口”的 API |

## 逐项评估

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

## 哪些“QuickTime 相关能力”仍然值得保留

- **同一系统媒体栈**：`AVPlayer` 与 QuickTime Player 同源，常见格式的播放兼容性与 QuickTime 基本一致。
- **评估结论已写入模块文档**：本项目不再尝试 QTKit / AppleScript 外控方案，模块 3 保持 `AVPlayer`，模块 5 状态栏歌词、模块 6 媒体中心均直接基于现有 `PlaybackModule` 的播放时间与状态通知。

## 备注

- 若未来确实需要“调用系统 QuickTime 播放某个文件的视频窗口”，可以在“用其他应用打开”这类外链功能里用 `NSWorkspace.shared.open(_:)` 一次性打开，但这不属于播放器内核，也不纳入 LyricBar 的播放链路。
- 黑苹果环境提示：无论 AVPlayer 还是 QuickTime，都依赖系统音频输出设备与声卡驱动（AppleALC / layout-id 等）；若出现无声、爆音或解码失败，请先检查系统声音输出与驱动，而不是归因于播放器内核选择。
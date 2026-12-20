//
//  MainWindowController.swift
//  LyricBar
//
//  V1.6：主窗口改用原生 NSToolbar（unified 风格）承载当前播放信息与播放控制，标题文字隐藏，
//  顶部左侧直接展示封面与曲目信息，布局参考原生 macOS 音乐管理器。
//

import Cocoa

@MainActor
final class MainWindowController: NSWindowController, NSWindowDelegate {
    private static let frameAutosaveName = "LyricBar.MainWindow"

    /// V1.6：主窗口原生工具栏控制器（由 MainViewController 绑定回调并推送播放状态）。
    private(set) var toolbarController: MainToolbarController?

    override func windowDidLoad() {
        super.windowDidLoad()

        guard let window else { return }
        window.title = "LyricBar"
        window.minSize = NSSize(width: 960, height: 560)
        window.delegate = self
        window.tabbingMode = .disallowed
        // V1.6：内容视图铺满整个窗口（含标题栏/工具栏区域）。
        // 主界面歌单/歌词通过 safeAreaLayoutGuide 从工具栏下方开始；沉浸播放页可以真正铺满整窗，
        // 并在进入沉浸页时隐藏 NSToolbar，让顶部不再出现多余的工具条。
        window.styleMask.insert(.fullSizeContentView)
        window.titlebarAppearsTransparent = true
        // V1.7：允许整窗 NSVisualEffectView(.underWindowBackground / .behindWindow) 透出桌面。
        window.isOpaque = false
        window.backgroundColor = .clear

        // 首次启动居中；之后恢复上次关闭时的窗口位置和大小。
        if !window.setFrameUsingName(Self.frameAutosaveName) {
            window.center()
        }
        window.setFrameAutosaveName(Self.frameAutosaveName)

        toolbarController = MainToolbarController(window: window)
    }

    /// V1.6：进入沉浸播放页时隐藏主窗口工具栏，收起后恢复显示。
    func setToolbarVisible(_ visible: Bool) {
        guard let toolbar = window?.toolbar else { return }
        if toolbar.isVisible != visible {
            toolbar.isVisible = visible
        }
    }

    /// V1.4：点击左上角红色关闭按钮（或 ⌘W）时按设置决定“挂在后台”还是“完全退出”。
    /// 菜单“退出 LyricBar（⌘Q）”与状态栏“退出”直接调用 NSApp.terminate，不经过这里。
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        let raw = UserDefaults.standard.string(forKey: WindowCloseAction.defaultsKey) ?? ""
        let action = WindowCloseAction(rawValue: raw) ?? .keepInBackground
        switch action {
        case .quitApp:
            NSLog("[LyricBar] 关闭主窗口：按设置完全退出应用")
            // 先让窗口正常关闭，再异步退出应用，避免在 windowShouldClose 内同步终止造成窗口关闭异常。
            DispatchQueue.main.async {
                NSApp.terminate(nil)
            }
        case .keepInBackground:
            NSLog("[LyricBar] 关闭主窗口：窗口隐藏，应用继续挂在后台（状态栏歌词保持运行）")
        }
        return true
    }

    func windowWillClose(_ notification: Notification) {
        // 默认“挂在后台”时，关闭主窗口后播放、状态栏歌词与控制中心继续运行。
    }
}
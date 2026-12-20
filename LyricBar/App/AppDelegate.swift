//
//  AppDelegate.swift
//  LyricBar
//
//  职责：应用生命周期、六个模块的装配与依赖注入，以及主窗口 / 设置窗口的菜单动作。
//

import Cocoa

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    // 六个功能模块的持有者：歌单、播放、歌词、状态栏、系统媒体中心、设置。
    private let playlistModule = PlaylistModule()
    private let playbackModule = PlaybackModule()
    private lazy var lyricsModule = LyricsModule(playback: playbackModule)
    private lazy var statusBarModule = StatusBarModule(playback: playbackModule, lyrics: lyricsModule)
    private lazy var mediaCenterModule = MediaCenterModule(playback: playbackModule)
    private lazy var settingsModule = SettingsModule(
        playback: playbackModule,
        lyrics: lyricsModule,
        playlist: playlistModule
    )

    private var mainWindowController: MainWindowController?
    private weak var mainViewController: MainViewController?

    private var modules: [AppModule] {
        [
            playlistModule,
            playbackModule,
            lyricsModule,
            statusBarModule,
            mediaCenterModule,
            settingsModule
        ]
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // V1.4：显式加载完整尺寸的 LyricBar.icns 赋给 NSApp.applicationIconImage，
        // 修复 Dock / 切换器偶尔显示通用占位图标的问题（Finder 与“关于本机”由 Info.plist 的 CFBundleIconFile 指向同一 icns）。
        configureApplicationIcon()

        // Storyboard 的初始 WindowController 会在启动时自动创建，这里保留引用以便重新打开。
        mainWindowController = NSApp.windows
            .compactMap { $0.windowController as? MainWindowController }
            .first

        // 顺序：播放器准备 AVPlayer → 歌词模块订阅播放器 → 状态栏 / 媒体中心 / 设置。
        modules.forEach { $0.bootstrap() }

        // 模块就绪后向主界面注入依赖并恢复上次歌单。
        if let mainViewController = mainWindowController?.window?.contentViewController as? MainViewController {
            self.mainViewController = mainViewController
            mainViewController.configure(
                playlist: playlistModule,
                playback: playbackModule,
                lyrics: lyricsModule,
                settings: settingsModule
            )
            wireCrossModuleActions(mainViewController: mainViewController)
        }
    }

    /// V1.4：加载打包进 Resources 的完整尺寸 LyricBar.icns（10 个代表尺寸）作为运行中的应用图标。
    private func configureApplicationIcon() {
        for name in ["LyricBar", "AppIcon"] {
            if let url = Bundle.main.url(forResource: name, withExtension: "icns"),
               let image = NSImage(contentsOf: url), image.isValid {
                NSApp.applicationIconImage = image
                NSLog("[LyricBar] 应用图标已加载：%@.icns", name)
                return
            }
        }
        if let assetIcon = NSImage(named: "AppIcon"), assetIcon.isValid {
            NSApp.applicationIconImage = assetIcon
            NSLog("[LyricBar] 应用图标已加载：Assets.car AppIcon")
        } else {
            NSLog("[LyricBar] 警告：未能加载应用图标资源")
        }
    }

    /// 状态栏菜单与设置窗口里的跨模块动作统一由 AppDelegate 路由到主界面。
    private func wireCrossModuleActions(mainViewController: MainViewController) {
        statusBarModule.onOpenMainWindow = { [weak self] in
            self?.showMainWindow(nil)
        }

        settingsModule.onOpenMainWindow = { [weak self] in
            self?.showMainWindow(nil)
        }

        settingsModule.onImportFolder = { [weak self] in
            guard let self else { return }
            self.showMainWindow(nil)
            DispatchQueue.main.async { [weak self] in
                self?.mainViewController?.presentImportFolderPanel()
            }
        }

        settingsModule.onAddFiles = { [weak self] in
            guard let self else { return }
            self.showMainWindow(nil)
            DispatchQueue.main.async { [weak self] in
                self?.mainViewController?.presentAddFilesPanel()
            }
        }

        settingsModule.onRemoveSelectedTrack = { [weak self] in
            guard let self else { return }
            self.showMainWindow(nil)
            DispatchQueue.main.async { [weak self] in
                self?.mainViewController?.removeSelectedPlaylistTrack()
            }
        }

        settingsModule.onClearPlaylist = { [weak self] in
            guard let self else { return }
            self.showMainWindow(nil)
            DispatchQueue.main.async { [weak self] in
                self?.mainViewController?.confirmClearPlaylist()
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // 状态栏常驻：关闭主窗口只隐藏窗口，应用继续在菜单栏显示实时歌词与播放控制。
        false
    }

    /// V1.4：挂在后台时，再次点击 Dock 图标（或重新 open App）可把隐藏的主窗口调回来。
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            NSLog("[LyricBar] 收到重新打开事件：显示主窗口")
            showMainWindow(nil)
        }
        return true
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }

    // MARK: - 菜单动作

    /// 菜单“文件 → 打开主窗口”（⌘0）以及状态栏菜单“打开主窗口”。
    @IBAction func showMainWindow(_ sender: Any?) {
        if mainWindowController == nil {
            mainWindowController = NSApp.windows
                .compactMap { $0.windowController as? MainWindowController }
                .first
        }

        guard let controller = mainWindowController else { return }
        controller.showWindow(sender)
        controller.window?.makeKeyAndOrderFront(sender)
        NSApp.activate(ignoringOtherApps: true)
    }

    /// 菜单“LyricBar → 设置…”（⌘,）。
    @IBAction func showSettings(_ sender: Any?) {
        settingsModule.showSettingsWindow()
    }

    /// 菜单“LyricBar → 关于 LyricBar”：显示 V1.7（第 7 次修改）/ Build 7 版本信息、版权与 POWERED by DeepSeek。
    @IBAction func showAbout(_ sender: Any?) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineSpacing = 2
        let creditsText = [
            "离线本地音乐播放器 · AppKit + Storyboard + AVFoundation",
            "修改记录：V1.7（第 7 次修改）",
            "",
            "版权 © 2026 嘻嘻 · 保留所有权利",
            "POWERED by DeepSeek"
        ].joined(separator: "\n")
        let credits = NSAttributedString(
            string: creditsText,
            attributes: [
                .font: NSFont.systemFont(ofSize: 11, weight: .regular),
                .foregroundColor: NSColor.secondaryLabelColor,
                .paragraphStyle: paragraph
            ]
        )
        var options: [NSApplication.AboutPanelOptionKey: Any] = [
            .applicationName: "LyricBar",
            .applicationVersion: SettingsModule.displayVersionText,
            .version: "Build \(SettingsModule.buildNumber)",
            .credits: credits
        ]
        if let icon = NSApp.applicationIconImage {
            options[.applicationIcon] = icon
        }
        NSApp.orderFrontStandardAboutPanel(options: options)
        NSApp.activate(ignoringOtherApps: true)
    }
}
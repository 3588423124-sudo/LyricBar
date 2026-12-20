//
//  StatusBarModule.swift
//  LyricBar
//
//  职责：模块 5「状态栏实时歌词」。
//  用 NSStatusItem 在菜单栏展示当前播放的一句歌词（超长按设置截断或简单滚动），
//  点击状态栏弹出菜单：播放/暂停、上一首、下一首、打开主窗口、退出。
//  不创建独立悬浮歌词窗口。
//

import AppKit

@MainActor
final class StatusBarModule: NSObject, AppModule, NSMenuDelegate {
    private weak var playback: PlaybackModule?
    private weak var lyrics: LyricsModule?
    private let defaults: UserDefaults

    /// 由 AppDelegate 注入：重新打开主窗口。
    var onOpenMainWindow: (() -> Void)?

    private var statusItem: NSStatusItem?
    private let menu = NSMenu()
    private var nowPlayingItem: NSMenuItem?
    private var playPauseItem: NSMenuItem?
    private var previousItem: NSMenuItem?
    private var nextItem: NSMenuItem?
    private var openWindowItem: NSMenuItem?
    private var quitItem: NSMenuItem?

    private var style = StatusBarStyle.default
    private var observers: [NSObjectProtocol] = []

    /// 当前完整文本（未截断 / 未滚动），由当前歌词或歌曲名计算。
    private var baseText = "♪ LyricBar"
    private var lastDisplayedTitle = ""

    private var scrollTimer: Timer?
    private var scrollOffset = 0

    init(
        playback: PlaybackModule,
        lyrics: LyricsModule,
        defaults: UserDefaults = .standard
    ) {
        self.playback = playback
        self.lyrics = lyrics
        self.defaults = defaults
    }

    func bootstrap() {
        style = StatusBarStyleStore.load(from: defaults)
        configureStatusItem()
        configureMenu()
        registerNotifications()
        refreshContent(resetScroll: true)
        updateMenuState()
    }

    // MARK: - 状态栏实例与菜单

    private func configureStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.title = "♪ LyricBar"
            button.font = NSFont.systemFont(ofSize: style.textSize.pointSize, weight: .regular)
            button.toolTip = "LyricBar 实时歌词"
            button.setAccessibilityLabel("LyricBar 状态栏歌词")
        }
        item.menu = menu
        statusItem = item
    }

    private func configureMenu() {
        menu.autoenablesItems = false
        menu.delegate = self

        let nowPlaying = NSMenuItem(title: "未在播放", action: nil, keyEquivalent: "")
        nowPlaying.isEnabled = false
        nowPlayingItem = nowPlaying

        let playPause = NSMenuItem(title: "播放", action: #selector(togglePlayPause(_:)), keyEquivalent: "")
        playPause.target = self
        playPauseItem = playPause

        let previous = NSMenuItem(title: "上一首", action: #selector(playPrevious(_:)), keyEquivalent: "")
        previous.target = self
        previousItem = previous

        let next = NSMenuItem(title: "下一首", action: #selector(playNext(_:)), keyEquivalent: "")
        next.target = self
        nextItem = next

        let openWindow = NSMenuItem(title: "打开主窗口", action: #selector(openMainWindow(_:)), keyEquivalent: "")
        openWindow.target = self
        openWindowItem = openWindow

        let quit = NSMenuItem(title: "退出 LyricBar", action: #selector(quitApplication(_:)), keyEquivalent: "")
        quit.target = self
        quitItem = quit

        menu.addItem(nowPlaying)
        menu.addItem(.separator())
        menu.addItem(playPause)
        menu.addItem(previous)
        menu.addItem(next)
        menu.addItem(.separator())
        menu.addItem(openWindow)
        menu.addItem(.separator())
        menu.addItem(quit)
    }

    // MARK: - 通知订阅

    private func registerNotifications() {
        let center = NotificationCenter.default

        if let playback {
            observers.append(center.addObserver(
                forName: .playbackTrackDidChange,
                object: playback,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshContent(resetScroll: true)
                    self?.updateMenuState()
                }
            })

            observers.append(center.addObserver(
                forName: .playbackStateDidChange,
                object: playback,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.updateMenuState()
                }
            })
        }

        if let lyrics {
            observers.append(center.addObserver(
                forName: .lyricsDocumentDidChange,
                object: lyrics,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshContent(resetScroll: true)
                }
            })

            observers.append(center.addObserver(
                forName: .lyricsCurrentLineDidChange,
                object: lyrics,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshContent(resetScroll: true)
                }
            })
        }

        observers.append(center.addObserver(
            forName: .statusBarStyleDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.style = StatusBarStyleStore.load(from: self.defaults)
                self.refreshContent(resetScroll: true)
            }
        })
    }

    // MARK: - 文本计算与超长处理

    /// 当前应展示的完整文本：优先当前歌词；前奏 / 间奏 / 无歌词回退为歌曲名；无曲目时显示应用名。
    private func computeBaseText() -> String {
        let currentTrack = playback?.currentTrack

        // 切歌瞬间歌词模块可能尚未完成 loadLyrics，先确认歌词归属同一首歌，避免残留上一首歌词。
        let lyricBelongsToCurrent: Bool
        if let currentTrack, let lyricTrack = lyrics?.currentTrack {
            lyricBelongsToCurrent = lyricTrack.fileURL == currentTrack.fileURL
        } else {
            lyricBelongsToCurrent = currentTrack == nil && lyrics?.currentTrack == nil
        }

        if lyricBelongsToCurrent,
           let line = lyrics?.currentLineText?.trimmingCharacters(in: .whitespacesAndNewlines),
           !line.isEmpty {
            return line
        }
        if let currentTrack {
            return "♪ \(currentTrack.title)"
        }
        return "♪ LyricBar"
    }

    private func refreshContent(resetScroll: Bool) {
        baseText = computeBaseText()
        if resetScroll {
            scrollOffset = 0
        }
        updateDisplayedTitle()
        updateScrollTimer()
    }

    private func updateDisplayedTitle() {
        guard let button = statusItem?.button else { return }
        let display: String
        if StatusBarTextFormatter.needsScrolling(baseText, style: style) {
            display = StatusBarTextFormatter.scrollingWindow(
                baseText,
                maxCharacters: style.maxCharacters,
                offset: scrollOffset
            )
        } else {
            display = StatusBarTextFormatter.truncated(baseText, maxCharacters: style.maxCharacters)
        }

        button.font = NSFont.systemFont(ofSize: style.textSize.pointSize, weight: .regular)
        if display != lastDisplayedTitle {
            button.title = display
            lastDisplayedTitle = display
        }
        button.toolTip = baseText
    }

    private func updateScrollTimer() {
        if StatusBarTextFormatter.needsScrolling(baseText, style: style) {
            guard scrollTimer == nil else { return }
            // 每 0.4 秒移动一个字符；低频定时器，对 8 GB Intel 机器负担很小。
            let timer = Timer(
                timeInterval: 0.4,
                target: self,
                selector: #selector(handleScrollTimer(_:)),
                userInfo: nil,
                repeats: true
            )
            RunLoop.main.add(timer, forMode: .common)
            scrollTimer = timer
        } else {
            scrollTimer?.invalidate()
            scrollTimer = nil
            scrollOffset = 0
        }
    }

    @objc private func handleScrollTimer(_ timer: Timer) {
        guard StatusBarTextFormatter.needsScrolling(baseText, style: style) else {
            updateScrollTimer()
            return
        }
        scrollOffset += 1
        let cycleLength = baseText.count + StatusBarTextFormatter.scrollSeparator.count
        if scrollOffset >= max(1, cycleLength) {
            scrollOffset = 0
        }
        updateDisplayedTitle()
    }

    // MARK: - 菜单状态

    private func updateMenuState() {
        guard let playback else { return }
        let hasTracks = !playback.tracks.isEmpty

        playPauseItem?.title = playback.state == .playing ? "暂停" : "播放"
        playPauseItem?.isEnabled = hasTracks
        previousItem?.isEnabled = hasTracks
        nextItem?.isEnabled = hasTracks
        openWindowItem?.isEnabled = true
        quitItem?.isEnabled = true
        updateNowPlayingHeader()
    }

    private func updateNowPlayingHeader() {
        guard let nowPlayingItem else { return }
        let trackTitle = playback?.currentTrack?.title
        let line = lyrics?.currentLineText?.trimmingCharacters(in: .whitespacesAndNewlines)

        let header: String
        if let trackTitle {
            if let line, !line.isEmpty, lyrics?.currentTrack?.fileURL == playback?.currentTrack?.fileURL {
                header = "\(trackTitle) — \(line)"
            } else {
                header = trackTitle
            }
        } else {
            header = "未在播放"
        }
        nowPlayingItem.title = StatusBarTextFormatter.truncated(header, maxCharacters: 42)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        updateMenuState()
    }

    // MARK: - 菜单动作

    @objc private func togglePlayPause(_ sender: Any?) {
        playback?.togglePlayPause()
        updateMenuState()
    }

    @objc private func playPrevious(_ sender: Any?) {
        playback?.previous()
    }

    @objc private func playNext(_ sender: Any?) {
        playback?.next()
    }

    @objc private func openMainWindow(_ sender: Any?) {
        onOpenMainWindow?()
    }

    @objc private func quitApplication(_ sender: Any?) {
        NSApp.terminate(nil)
    }

    deinit {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        scrollTimer?.invalidate()
        scrollTimer = nil
    }
}
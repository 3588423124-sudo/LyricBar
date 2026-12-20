//
//  MainToolbarController.swift
//  LyricBar
//
//  职责：主窗口原生 NSToolbar 的代理与状态管理（V1.6 UI 重构）。
//  工具栏内全部使用系统原生控件：NSButton（texturedRounded 系统 bezel）、NSSlider、NSTextField 与 SF Symbols，
//  承载“当前播放信息 + 上一首 / 播放暂停 / 下一首 + 进度 + 循环 + 音量 + 沉浸页 / 导入 / 添加 / 设置”。
//  不直接持有播放器，所有操作通过闭包交给 MainViewController，保持与原有模块逻辑解耦。
//

import AppKit

/// 时间格式化工具（原 PlayerBarView.formatTime 迁移到此处，供工具栏与沉浸页共用）。
enum PlayerTimeFormatter {
    static func formatTime(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds > 0 else { return "0:00" }
        let totalSeconds = Int(seconds.rounded(.down))
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let remainingSeconds = totalSeconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, remainingSeconds)
        }
        return String(format: "%d:%02d", minutes, remainingSeconds)
    }
}

/// 原生 NSSlider 子类：保留系统滑块外观，仅补充“拖动结束”回调，避免自绘轨道。
final class NativeSeekSlider: NSSlider {
    /// 一次鼠标拖动结束时触发，由持有方在这里真正执行 seek。
    var onTrackingEnded: (() -> Void)?

    override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
        onTrackingEnded?()
    }
}

/// 工具栏自定义项标识。
private extension NSToolbarItem.Identifier {
    static let nowPlayingInfo = NSToolbarItem.Identifier("LyricBar.toolbar.nowPlayingInfo")
    static let previousTrack = NSToolbarItem.Identifier("LyricBar.toolbar.previousTrack")
    static let playPause = NSToolbarItem.Identifier("LyricBar.toolbar.playPause")
    static let nextTrack = NSToolbarItem.Identifier("LyricBar.toolbar.nextTrack")
    static let seek = NSToolbarItem.Identifier("LyricBar.toolbar.seek")
    static let repeatMode = NSToolbarItem.Identifier("LyricBar.toolbar.repeatMode")
    static let volume = NSToolbarItem.Identifier("LyricBar.toolbar.volume")
    static let immersive = NSToolbarItem.Identifier("LyricBar.toolbar.immersive")
    static let importFolder = NSToolbarItem.Identifier("LyricBar.toolbar.importFolder")
    static let addFiles = NSToolbarItem.Identifier("LyricBar.toolbar.addFiles")
    static let settings = NSToolbarItem.Identifier("LyricBar.toolbar.settings")
}

@MainActor
final class MainToolbarController: NSObject, NSToolbarDelegate {
    // MARK: - 对外回调（由 MainViewController 绑定）

    var onImportFolder: (() -> Void)?
    var onAddFiles: (() -> Void)?
    var onShowSettings: (() -> Void)?
    var onOpenNowPlaying: (() -> Void)?
    var onPlayPause: (() -> Void)?
    var onPrevious: (() -> Void)?
    var onNext: (() -> Void)?
    var onCycleRepeatMode: (() -> Void)?
    var onSeek: ((TimeInterval) -> Void)?
    var onVolumeChange: ((Float) -> Void)?

    // MARK: - 工具栏与子视图

    private(set) var toolbar: NSToolbar!
    private weak var window: NSWindow?

    private let infoContainer = NSView(frame: NSRect(x: 0, y: 0, width: 176, height: 34))
    private let artworkImageView = NSImageView()
    private let infoTitleLabel = NSTextField(labelWithString: "未播放")
    private let infoSubtitleLabel = NSTextField(labelWithString: "选择一首歌曲开始播放")

    private let previousButton = NSButton(frame: .zero)
    private let playPauseButton = NSButton(frame: .zero)
    private let nextButton = NSButton(frame: .zero)
    private let repeatButton = NSButton(frame: .zero)

    private let seekContainer = NSView(frame: NSRect(x: 0, y: 0, width: 232, height: 28))
    private let currentTimeLabel = NSTextField(labelWithString: "0:00")
    private let durationLabel = NSTextField(labelWithString: "0:00")
    private let progressSlider = NativeSeekSlider(frame: .zero)

    private let volumeContainer = NSView(frame: NSRect(x: 0, y: 0, width: 112, height: 28))
    private let volumeIconView = NSImageView()
    private let volumeSlider = NSSlider(frame: .zero)

    private let immersiveButton = NSButton(frame: .zero)
    private let importButton = NSButton(frame: .zero)
    private let addButton = NSButton(frame: .zero)
    private let settingsButton = NSButton(frame: .zero)

    // MARK: - 状态

    private var isScrubbing = false
    private var isPlaying = false
    private var currentRepeatMode: RepeatMode = .list
    private var themeColor: NSColor = .controlAccentColor
    private var themeUsageMode: ThemeUsageMode = .subtle
    private var currentTrackForArtwork: Track? {
        didSet { refreshArtwork() }
    }
    /// 工具栏显示时缓存的“正在播放信息区”窗口坐标；进入沉浸页隐藏工具栏后仍用于收起动画落点。
    private var cachedInfoRectInWindow: NSRect = .zero
    /// V1.7：缓存的 30×30 封面窗口坐标，供 Apple Music 风格连续位移动画作为起点/终点。
    private var cachedArtworkRectInWindow: NSRect = .zero

    // MARK: - 初始化

    init(window: NSWindow) {
        self.window = window
        super.init()
        configureViews()
        configureToolbar(in: window)
    }

    // MARK: - 视图配置

    private func configureViews() {
        configureInfoView()
        configureTransportButton(previousButton, symbols: ["backward.end.fill", "backward.fill"], label: "上一首", action: #selector(previousClicked))
        configureTransportButton(playPauseButton, symbols: ["play.fill", "play"], label: "播放", action: #selector(playPauseClicked))
        configureTransportButton(nextButton, symbols: ["forward.end.fill", "forward.fill"], label: "下一首", action: #selector(nextClicked))
        configureTransportButton(repeatButton, symbols: ["repeat"], label: "列表循环", action: #selector(repeatModeClicked))
        configureSeekView()
        configureVolumeView()
        configureActionButton(immersiveButton, symbols: ["play.rectangle", "play.rectangle.fill"], label: "展开沉浸播放页", action: #selector(immersiveClicked))
        configureActionButton(importButton, symbols: ["folder.badge.plus"], label: "导入音乐文件夹", action: #selector(importFolderClicked))
        configureActionButton(addButton, symbols: ["plus"], label: "添加歌曲文件", action: #selector(addFilesClicked))
        configureActionButton(settingsButton, symbols: ["gearshape", "gear"], label: "设置", action: #selector(settingsClicked))
    }

    private func configureInfoView() {
        infoContainer.toolTip = "点击展开沉浸播放页"
        infoContainer.setAccessibilityLabel("正在播放信息，点击展开沉浸播放页")

        artworkImageView.translatesAutoresizingMaskIntoConstraints = false
        artworkImageView.imageScaling = .scaleAxesIndependently
        artworkImageView.imageFrameStyle = .none
        artworkImageView.wantsLayer = true
        // V1.6：工具栏封面改为 30×30 连续圆角（Apple 风格 squircle），无封面时显示中性占位封面。
        artworkImageView.layer?.cornerRadius = 7
        artworkImageView.layer?.cornerCurve = .continuous
        artworkImageView.layer?.masksToBounds = true
        artworkImageView.layer?.backgroundColor = NSColor.clear.cgColor
        artworkImageView.image = NowPlayingArtworkProvider.neutralCover()

        infoTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        infoTitleLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        infoTitleLabel.textColor = .labelColor
        infoTitleLabel.lineBreakMode = .byTruncatingTail
        infoTitleLabel.maximumNumberOfLines = 1
        infoTitleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        infoSubtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        infoSubtitleLabel.font = .systemFont(ofSize: 10.5, weight: .regular)
        infoSubtitleLabel.textColor = .secondaryLabelColor
        infoSubtitleLabel.lineBreakMode = .byTruncatingTail
        infoSubtitleLabel.maximumNumberOfLines = 1
        infoSubtitleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let textStack = NSStackView(views: [infoTitleLabel, infoSubtitleLabel])
        textStack.orientation = .vertical
        textStack.alignment = .leading
        textStack.spacing = 0
        textStack.translatesAutoresizingMaskIntoConstraints = false

        infoContainer.addSubview(artworkImageView)
        infoContainer.addSubview(textStack)

        NSLayoutConstraint.activate([
            artworkImageView.leadingAnchor.constraint(equalTo: infoContainer.leadingAnchor, constant: 2),
            artworkImageView.centerYAnchor.constraint(equalTo: infoContainer.centerYAnchor),
            artworkImageView.widthAnchor.constraint(equalToConstant: 30),
            artworkImageView.heightAnchor.constraint(equalToConstant: 30),

            textStack.leadingAnchor.constraint(equalTo: artworkImageView.trailingAnchor, constant: 8),
            textStack.trailingAnchor.constraint(equalTo: infoContainer.trailingAnchor, constant: -2),
            textStack.centerYAnchor.constraint(equalTo: infoContainer.centerYAnchor)
        ])

        // 单击信息区展开沉浸播放页（内容区点击手势，不额外绘制假按钮）。
        let click = NSClickGestureRecognizer(target: self, action: #selector(infoClicked))
        infoContainer.addGestureRecognizer(click)
    }

    private func configureTransportButton(
        _ button: NSButton,
        symbols: [String],
        label: String,
        action: Selector
    ) {
        button.translatesAutoresizingMaskIntoConstraints = true
        button.frame = NSRect(x: 0, y: 0, width: 34, height: 28)
        button.isBordered = true
        button.bezelStyle = .texturedRounded
        button.imagePosition = .imageOnly
        button.imageScaling = .scaleProportionallyDown
        button.image = Self.symbol(symbols, pointSize: 14, weight: .medium)
        button.controlSize = .regular
        button.target = self
        button.action = action
        button.toolTip = label
        button.setAccessibilityLabel(label)
    }

    private func configureActionButton(
        _ button: NSButton,
        symbols: [String],
        label: String,
        action: Selector
    ) {
        configureTransportButton(button, symbols: symbols, label: label, action: action)
    }

    private func configureSeekView() {
        let timeFont = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        [currentTimeLabel, durationLabel].forEach { label in
            label.translatesAutoresizingMaskIntoConstraints = false
            label.font = timeFont
            label.textColor = .secondaryLabelColor
            label.alignment = .center
            label.lineBreakMode = .byClipping
        }
        currentTimeLabel.setAccessibilityLabel("当前播放时间")
        durationLabel.setAccessibilityLabel("歌曲总时长")
        durationLabel.stringValue = "0:00"

        progressSlider.translatesAutoresizingMaskIntoConstraints = false
        progressSlider.minValue = 0
        progressSlider.maxValue = 1
        progressSlider.doubleValue = 0
        progressSlider.isContinuous = true
        progressSlider.controlSize = .small
        progressSlider.target = self
        progressSlider.action = #selector(progressSliderChanged(_:))
        progressSlider.toolTip = "播放进度：拖动后松手跳转"
        progressSlider.setAccessibilityLabel("播放进度")
        progressSlider.onTrackingEnded = { [weak self] in
            guard let self else { return }
            let value = self.progressSlider.doubleValue
            if self.isScrubbing {
                self.isScrubbing = false
                self.currentTimeLabel.stringValue = PlayerTimeFormatter.formatTime(value)
                self.onSeek?(value)
            }
        }

        seekContainer.addSubview(currentTimeLabel)
        seekContainer.addSubview(progressSlider)
        seekContainer.addSubview(durationLabel)

        NSLayoutConstraint.activate([
            currentTimeLabel.leadingAnchor.constraint(equalTo: seekContainer.leadingAnchor),
            currentTimeLabel.centerYAnchor.constraint(equalTo: seekContainer.centerYAnchor),
            currentTimeLabel.widthAnchor.constraint(equalToConstant: 42),

            durationLabel.trailingAnchor.constraint(equalTo: seekContainer.trailingAnchor),
            durationLabel.centerYAnchor.constraint(equalTo: seekContainer.centerYAnchor),
            durationLabel.widthAnchor.constraint(equalToConstant: 42),

            progressSlider.leadingAnchor.constraint(equalTo: currentTimeLabel.trailingAnchor, constant: 6),
            progressSlider.trailingAnchor.constraint(equalTo: durationLabel.leadingAnchor, constant: -6),
            progressSlider.centerYAnchor.constraint(equalTo: seekContainer.centerYAnchor)
        ])
    }

    private func configureVolumeView() {
        volumeIconView.translatesAutoresizingMaskIntoConstraints = false
        volumeIconView.imageScaling = .scaleProportionallyDown
        volumeIconView.image = Self.symbol(["speaker.wave.2.fill"], pointSize: 13, weight: .regular)
        volumeIconView.contentTintColor = .secondaryLabelColor
        volumeIconView.setAccessibilityLabel("系统音量")

        volumeSlider.translatesAutoresizingMaskIntoConstraints = false
        volumeSlider.minValue = 0
        volumeSlider.maxValue = 1
        volumeSlider.isContinuous = true
        volumeSlider.controlSize = .small
        volumeSlider.target = self
        volumeSlider.action = #selector(volumeSliderChanged(_:))
        volumeSlider.toolTip = "系统输出音量（与 macOS 双向同步）"
        volumeSlider.setAccessibilityLabel("系统输出音量")

        volumeContainer.addSubview(volumeIconView)
        volumeContainer.addSubview(volumeSlider)

        NSLayoutConstraint.activate([
            volumeIconView.leadingAnchor.constraint(equalTo: volumeContainer.leadingAnchor),
            volumeIconView.centerYAnchor.constraint(equalTo: volumeContainer.centerYAnchor),
            volumeIconView.widthAnchor.constraint(equalToConstant: 16),
            volumeIconView.heightAnchor.constraint(equalToConstant: 16),

            volumeSlider.leadingAnchor.constraint(equalTo: volumeIconView.trailingAnchor, constant: 6),
            volumeSlider.trailingAnchor.constraint(equalTo: volumeContainer.trailingAnchor),
            volumeSlider.centerYAnchor.constraint(equalTo: volumeContainer.centerYAnchor)
        ])
    }

    private func configureToolbar(in window: NSWindow) {
        let toolbar = NSToolbar(identifier: "LyricBar.MainToolbar")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        toolbar.allowsUserCustomization = false
        toolbar.autosavesConfiguration = false
        self.toolbar = toolbar

        window.title = "LyricBar"
        window.titleVisibility = .hidden
        window.toolbarStyle = .unified
        window.toolbar = toolbar
    }

    // MARK: - NSToolbarDelegate

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [
            .nowPlayingInfo,
            .flexibleSpace,
            .previousTrack,
            .playPause,
            .nextTrack,
            .seek,
            .repeatMode,
            .volume,
            .flexibleSpace,
            .immersive,
            .importFolder,
            .addFiles,
            .settings
        ]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar) + [.space]
    }

    func toolbar(
        _ toolbar: NSToolbar,
        itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        let item = NSToolbarItem(itemIdentifier: itemIdentifier)
        switch itemIdentifier {
        case .nowPlayingInfo:
            item.label = "正在播放"
            item.toolTip = "当前歌曲；点击展开沉浸播放页"
            item.view = infoContainer
        case .previousTrack:
            item.label = "上一首"
            item.view = previousButton
        case .playPause:
            item.label = "播放 / 暂停"
            item.view = playPauseButton
        case .nextTrack:
            item.label = "下一首"
            item.view = nextButton
        case .seek:
            item.label = "播放进度"
            item.view = seekContainer
        case .repeatMode:
            item.label = "循环模式"
            item.view = repeatButton
        case .volume:
            item.label = "音量"
            item.view = volumeContainer
        case .immersive:
            item.label = "沉浸播放页"
            item.view = immersiveButton
        case .importFolder:
            item.label = "导入文件夹"
            item.view = importButton
        case .addFiles:
            item.label = "添加歌曲"
            item.view = addButton
        case .settings:
            item.label = "设置"
            item.view = settingsButton
        default:
            return nil
        }
        return item
    }

    // MARK: - 对外更新接口

    func setImporting(_ importing: Bool) {
        importButton.isEnabled = !importing
        addButton.isEnabled = !importing
        importButton.toolTip = importing ? "正在扫描音乐文件…" : "导入音乐文件夹"
    }

    func setTransportEnabled(_ enabled: Bool) {
        previousButton.isEnabled = enabled
        playPauseButton.isEnabled = enabled
        nextButton.isEnabled = enabled
        repeatButton.isEnabled = enabled
        progressSlider.isEnabled = enabled
    }

    func updateTrack(_ track: Track?) {
        currentTrackForArtwork = track
        if let track {
            infoTitleLabel.stringValue = track.title
            infoTitleLabel.toolTip = track.title
            let subtitle = "\(track.artist) · \(track.album)"
            infoSubtitleLabel.stringValue = subtitle
            infoSubtitleLabel.toolTip = subtitle
        } else {
            infoTitleLabel.stringValue = "未播放"
            infoTitleLabel.toolTip = nil
            infoSubtitleLabel.stringValue = "选择一首歌曲开始播放"
            infoSubtitleLabel.toolTip = nil
        }
    }

    private func refreshArtwork() {
        // V1.7：工具栏封面与歌单缩略图、沉浸大封面统一由 NowPlayingArtworkProvider 生成，
        // 保证无内嵌封面的曲目在展开动画中也保持同一张连续封面。
        artworkImageView.image = NowPlayingArtworkProvider.coverImage(
            for: currentTrackForArtwork,
            themeColor: themeColor
        )
        artworkImageView.contentTintColor = nil
    }

    /// 当前工具栏显示的封面图（内嵌封面或主题色占位封面）。
    var currentArtworkImage: NSImage? {
        artworkImageView.image
    }

    func updatePlaybackState(_ state: PlaybackState) {
        isPlaying = state == .playing
        let label = isPlaying ? "暂停" : "播放"
        // V1.6：texturedRounded 原生按钮不响应 contentTintColor，改用 SF Symbols 调色板着色（仍为系统原生图标）。
        playPauseButton.image = Self.coloredSymbol(
            [isPlaying ? "pause.fill" : "play.fill", isPlaying ? "pause" : "play"],
            pointSize: 15,
            weight: .semibold,
            color: themeColor
        )
        playPauseButton.toolTip = label
        playPauseButton.setAccessibilityLabel(label)
    }

    func updateRepeatMode(_ mode: RepeatMode) {
        currentRepeatMode = mode
        let tip = "循环模式：\(mode.title)（点击切换）"
        repeatButton.toolTip = tip
        repeatButton.setAccessibilityLabel(tip)
        applyThemeColors()
    }

    func setTime(current: TimeInterval, duration: TimeInterval) {
        guard !isScrubbing else { return }
        let safeDuration = duration.isFinite ? max(duration, 0) : 0
        let safeCurrent = current.isFinite ? max(current, 0) : 0
        progressSlider.maxValue = safeDuration > 0.01 ? safeDuration : 1
        progressSlider.doubleValue = min(safeCurrent, progressSlider.maxValue)
        currentTimeLabel.stringValue = PlayerTimeFormatter.formatTime(safeCurrent)
        durationLabel.stringValue = PlayerTimeFormatter.formatTime(safeDuration)
    }

    func setVolume(_ volume: Float) {
        let clamped = SystemVolumeController.clamped(volume)
        volumeSlider.doubleValue = Double(clamped)
        updateVolumeIcon(clamped)
    }

    private func updateVolumeIcon(_ volume: Float) {
        let symbolName: String
        switch volume {
        case 0..<0.001: symbolName = "speaker.slash.fill"
        case 0.001..<0.34: symbolName = "speaker.wave.1.fill"
        case 0.34..<0.67: symbolName = "speaker.wave.2.fill"
        default: symbolName = "speaker.wave.3.fill"
        }
        volumeIconView.image = Self.symbol([symbolName, "speaker.wave.2.fill"], pointSize: 13, weight: .regular)
    }

    func applyThemeColor(_ color: NSColor) {
        applyTheme(color, mode: themeUsageMode)
    }

    /// 朴素模式：主题色仅用于播放按钮、进度条等少量点缀；丰富模式：播放信息标题、工具图标、进度条与音量条均使用主题色。
    func applyTheme(_ color: NSColor, mode: ThemeUsageMode) {
        themeColor = color
        themeUsageMode = mode
        applyThemeColors()
        refreshArtwork()
    }

    private func applyThemeColors() {
        let rich = themeUsageMode == .rich
        let color = themeColor

        // 播放键在朴素/丰富模式下都使用主题色；其余图标仅丰富模式着色，朴素模式保持系统原生黑白图标。
        playPauseButton.image = Self.coloredSymbol(
            [isPlaying ? "pause.fill" : "play.fill", isPlaying ? "pause" : "play"],
            pointSize: 15,
            weight: .semibold,
            color: color
        )
        let tint: NSColor? = rich ? color : nil
        previousButton.image = Self.buttonSymbol(["backward.end.fill", "backward.fill"], pointSize: 14, weight: .medium, color: tint)
        nextButton.image = Self.buttonSymbol(["forward.end.fill", "forward.fill"], pointSize: 14, weight: .medium, color: tint)
        repeatButton.image = Self.buttonSymbol(
            [currentRepeatMode.symbolName, "repeat"],
            pointSize: 14,
            weight: .medium,
            color: rich
                ? (currentRepeatMode == .off ? color.withAlphaComponent(0.45) : color)
                : (currentRepeatMode == .off ? .tertiaryLabelColor : nil)
        )
        immersiveButton.image = Self.buttonSymbol(["play.rectangle", "play.rectangle.fill"], pointSize: 14, weight: .medium, color: tint)
        importButton.image = Self.buttonSymbol(["folder.badge.plus"], pointSize: 14, weight: .medium, color: tint)
        addButton.image = Self.buttonSymbol(["plus"], pointSize: 14, weight: .medium, color: tint)
        settingsButton.image = Self.buttonSymbol(["gearshape", "gear"], pointSize: 14, weight: .medium, color: tint)

        progressSlider.trackFillColor = color
        infoTitleLabel.textColor = rich ? color : .labelColor
        infoSubtitleLabel.textColor = rich
            ? (color.blended(withFraction: 0.30, of: .secondaryLabelColor) ?? .secondaryLabelColor)
            : .secondaryLabelColor
        currentTimeLabel.textColor = rich ? color : .secondaryLabelColor
        durationLabel.textColor = rich ? color : .secondaryLabelColor
        volumeIconView.contentTintColor = rich ? color : .secondaryLabelColor
        volumeSlider.trackFillColor = rich ? color : nil
    }

    /// V1.7：工具栏 30×30 封面在窗口坐标系中的矩形；隐藏工具栏后返回最近一次缓存值。
    var artworkRectInWindow: NSRect {
        if artworkImageView.window != nil, toolbar?.isVisible != false {
            let rect = artworkImageView.convert(artworkImageView.bounds, to: nil)
            if rect.width > 1, rect.height > 1 {
                cachedArtworkRectInWindow = rect
                return rect
            }
        }
        if cachedArtworkRectInWindow.width > 1, cachedArtworkRectInWindow.height > 1 {
            return cachedArtworkRectInWindow
        }
        if window != nil {
            let info = infoAreaRectInWindow
            let side: CGFloat = 30
            return NSRect(
                x: info.minX + 2,
                y: info.midY - side / 2,
                width: side,
                height: side
            )
        }
        return .zero
    }

    /// 当前播放信息区在窗口坐标系中的矩形，供沉浸页展开/收起动画作为缩放锚点。
    var infoAreaRectInWindow: NSRect {
        if infoContainer.window != nil, toolbar?.isVisible != false {
            let rect = infoContainer.convert(infoContainer.bounds, to: nil)
            if rect.width > 1, rect.height > 1 {
                cachedInfoRectInWindow = rect
                return rect
            }
        }
        if cachedInfoRectInWindow.width > 1, cachedInfoRectInWindow.height > 1 {
            return cachedInfoRectInWindow
        }
        if let window {
            return NSRect(x: 56, y: window.frame.height - 52, width: 28, height: 28)
        }
        return .zero
    }

    // MARK: - 动作

    @objc private func infoClicked() {
        onOpenNowPlaying?()
    }

    @objc private func playPauseClicked() {
        onPlayPause?()
    }

    @objc private func previousClicked() {
        onPrevious?()
    }

    @objc private func nextClicked() {
        onNext?()
    }

    @objc private func repeatModeClicked() {
        onCycleRepeatMode?()
    }

    @objc private func immersiveClicked() {
        onOpenNowPlaying?()
    }

    @objc private func importFolderClicked() {
        onImportFolder?()
    }

    @objc private func addFilesClicked() {
        onAddFiles?()
    }

    @objc private func settingsClicked() {
        onShowSettings?()
    }

    @objc private func progressSliderChanged(_ sender: NativeSeekSlider) {
        let value = sender.doubleValue
        let mouseDown = (NSEvent.pressedMouseButtons & 1) != 0
        if mouseDown || isScrubbing {
            // 拖动过程中只更新时间预览，松手后由 onTrackingEnded / 最终 action 执行 seek。
            isScrubbing = true
            currentTimeLabel.stringValue = PlayerTimeFormatter.formatTime(value)
            return
        }
        // 键盘方向键、辅助功能等非鼠标调整，立即跳转。
        currentTimeLabel.stringValue = PlayerTimeFormatter.formatTime(value)
        onSeek?(value)
    }

    @objc private func volumeSliderChanged(_ sender: NSSlider) {
        let value = Float(sender.doubleValue)
        updateVolumeIcon(value)
        onVolumeChange?(value)
    }

    // MARK: - SF Symbols 辅助

    static func symbol(_ names: [String], pointSize: CGFloat, weight: NSFont.Weight) -> NSImage? {
        let configuration = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
        for name in names {
            if let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
                .withSymbolConfiguration(configuration) {
                // 模板图像才能被 contentTintColor 正确着色（朴素模式播放键、丰富模式主题色图标）。
                image.isTemplate = true
                return image
            }
        }
        return nil
    }

    static func symbol(_ name: String, pointSize: CGFloat, weight: NSFont.Weight) -> NSImage? {
        symbol([name], pointSize: pointSize, weight: weight)
    }

    /// 生成指定颜色的 SF Symbol（调色板着色，不依赖 contentTintColor），用于原生 bezel 按钮在丰富模式下的主题色图标。
    static func coloredSymbol(
        _ names: [String],
        pointSize: CGFloat,
        weight: NSFont.Weight,
        color: NSColor
    ) -> NSImage? {
        let configuration = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
            .applying(NSImage.SymbolConfiguration(paletteColors: [color]))
        for name in names {
            if let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
                .withSymbolConfiguration(configuration) {
                image.isTemplate = false
                return image
            }
        }
        return nil
    }

    /// color 为 nil 时返回系统默认模板图标（自动适配浅色/深色与选中背景）；否则返回主题色图标。
    static func buttonSymbol(
        _ names: [String],
        pointSize: CGFloat,
        weight: NSFont.Weight,
        color: NSColor?
    ) -> NSImage? {
        if let color {
            return coloredSymbol(names, pointSize: pointSize, weight: weight, color: color)
        }
        return symbol(names, pointSize: pointSize, weight: weight)
    }
}
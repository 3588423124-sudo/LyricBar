//
//  NowPlayingView.swift
//  LyricBar
//
//  职责：全窗口沉浸式“正在播放”视图（V1.2 新增，纯 AppKit + CoreImage）：
//  - 底层：当前专辑封面经高斯模糊铺满背景，并叠加暗色渐变保证文字可读；
//  - 左侧：圆角大封面 + 歌名 + 歌手/专辑；
//  - 右侧：歌词列表（逐句高亮并自动居中滚动）；
//  - 底部：上一首 / 播放暂停 / 下一首 / 循环 / 进度条 / 系统音量滑块（V1.6 全部为原生 NSButton / NSSlider）；
//  - 点击工具栏信息区或沉浸按钮展开，点收起按钮或按 Esc 返回主界面。
//

import AppKit
import CoreImage
import QuartzCore

// MARK: - 背景模糊与占位图生成

enum NowPlayingArtworkProvider {
    private static let cache = NSCache<NSString, NSImage>()
    private static let ciContext = CIContext(options: nil)

    static func backgroundImage(for track: Track?, themeColor: NSColor) -> NSImage {
        let hex = AppTheme.hexString(from: themeColor)
        guard let track, let artwork = ArtworkCache.shared.image(for: track) else {
            return gradientBackground(themeHex: hex, color: themeColor)
        }

        let key = "blur|\(track.fileURL.path)|\(track.artworkData?.count ?? 0)|\(hex)" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }

        var rect = NSRect(origin: .zero, size: artwork.size)
        guard let cgImage = artwork.cgImage(forProposedRect: &rect, context: nil, hints: nil) else {
            return gradientBackground(themeHex: hex, color: themeColor)
        }
        let input = CIImage(cgImage: cgImage)
        let extent = input.extent
        let blurred = input.clampedToExtent()
        let filter = CIFilter(name: "CIGaussianBlur")
        filter?.setValue(blurred, forKey: kCIInputImageKey)
        filter?.setValue(34.0, forKey: kCIInputRadiusKey)

        var outputImage = gradientBackground(themeHex: hex, color: themeColor)
        if let filtered = filter?.outputImage?.cropped(to: extent),
           let rendered = ciContext.createCGImage(filtered, from: extent) {
            outputImage = NSImage(cgImage: rendered, size: NSSize(width: 640, height: 640))
        }
        // 8G 内存限制：只缓存最近 4 张模糊背景，避免大图常驻。
        cache.countLimit = 4
        cache.setObject(outputImage, forKey: key)
        return outputImage
    }

    static func coverImage(for track: Track?, themeColor: NSColor) -> NSImage {
        if let track, let artwork = ArtworkCache.shared.image(for: track) {
            return artwork
        }
        return placeholderCover(themeHex: AppTheme.hexString(from: themeColor), color: themeColor)
    }

    /// 主界面播放栏与沉浸页共用的圆角占位封面：主题色渐变 + 音符符号。
    static func placeholderCover(themeHex: String, color: NSColor) -> NSImage {
        let key = "cover-placeholder|\(themeHex)" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        let rgb = color.usingColorSpace(.sRGB) ?? color
        let top = NSColor(
            srgbRed: min(rgb.redComponent * 0.85 + 0.08, 1),
            green: min(rgb.greenComponent * 0.85 + 0.08, 1),
            blue: min(rgb.blueComponent * 0.85 + 0.08, 1),
            alpha: 1
        )
        let bottom = NSColor(srgbRed: 0.09, green: 0.10, blue: 0.14, alpha: 1)
        let image = NSImage(size: NSSize(width: 512, height: 512), flipped: false) { rect in
            NSGradient(starting: top, ending: bottom)?.draw(in: rect, angle: -90)
            // V1.6：占位封面改用 SF Symbol（music.note），不再手绘文字音符。
            let symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 168, weight: .medium)
                .applying(NSImage.SymbolConfiguration(paletteColors: [NSColor.white.withAlphaComponent(0.86)]))
            if let symbolImage = NSImage(systemSymbolName: "music.note", accessibilityDescription: nil)?
                .withSymbolConfiguration(symbolConfiguration) {
                let symbolSize = symbolImage.size
                let drawRect = NSRect(
                    x: rect.midX - symbolSize.width / 2,
                    y: rect.midY - symbolSize.height / 2,
                    width: symbolSize.width,
                    height: symbolSize.height
                )
                symbolImage.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1)
            }
            return true
        }
        cache.countLimit = 12
        cache.setObject(image, forKey: key)
        return image
    }

    /// V1.6：歌单缩略图与工具栏封面共用的中性占位封面（灰色渐变 + SF Symbol 音符）。
    /// 真实内嵌封面由 NSImageView 的连续圆角（cornerCurve = .continuous）裁切，占位封面也走同一套圆角容器。
    static func neutralCover() -> NSImage {
        let key = "cover-placeholder-neutral" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        let top = NSColor(srgbRed: 0.56, green: 0.58, blue: 0.62, alpha: 1)
        let bottom = NSColor(srgbRed: 0.25, green: 0.27, blue: 0.31, alpha: 1)
        let image = NSImage(size: NSSize(width: 256, height: 256), flipped: false) { rect in
            NSGradient(starting: top, ending: bottom)?.draw(in: rect, angle: -90)
            let symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 84, weight: .medium)
                .applying(NSImage.SymbolConfiguration(paletteColors: [NSColor.white.withAlphaComponent(0.88)]))
            if let symbolImage = NSImage(systemSymbolName: "music.note", accessibilityDescription: nil)?
                .withSymbolConfiguration(symbolConfiguration) {
                let symbolSize = symbolImage.size
                let drawRect = NSRect(
                    x: rect.midX - symbolSize.width / 2,
                    y: rect.midY - symbolSize.height / 2,
                    width: symbolSize.width,
                    height: symbolSize.height
                )
                symbolImage.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1)
            }
            return true
        }
        cache.setObject(image, forKey: key)
        return image
    }

    private static func gradientBackground(themeHex: String, color: NSColor) -> NSImage {
        let key = "bg-gradient|\(themeHex)" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        let rgb = color.usingColorSpace(.sRGB) ?? color
        let tint = NSColor(
            srgbRed: rgb.redComponent * 0.55,
            green: rgb.greenComponent * 0.55,
            blue: rgb.blueComponent * 0.55,
            alpha: 1
        )
        let dark = NSColor(srgbRed: 0.06, green: 0.07, blue: 0.10, alpha: 1)
        let image = NSImage(size: NSSize(width: 640, height: 640), flipped: false) { rect in
            NSGradient(starting: tint, ending: dark)?.draw(in: rect, angle: -70)
            NSColor.black.withAlphaComponent(0.35).setFill()
            rect.fill()
            return true
        }
        cache.setObject(image, forKey: key)
        return image
    }
}

/// 背景暗色渐变遮罩：上下更暗、中间略透，保证白字和歌词在模糊封面上清晰可读。
private final class ImmersiveDimView: NSView {
    /// V1.4：丰富主题模式下叠加的主题色倾向；朴素模式为 nil（保持原有纯暗色渐变）。
    var themeTintColor: NSColor? {
        didSet { needsDisplay = true }
    }

    override func draw(_ dirtyRect: NSRect) {
        let colors = [
            NSColor.black.withAlphaComponent(0.42),
            NSColor.black.withAlphaComponent(0.18),
            NSColor.black.withAlphaComponent(0.58)
        ]
        NSGradient(colors: colors)?.draw(in: bounds, angle: -90)
        if let tint = themeTintColor {
            tint.withAlphaComponent(0.14).setFill()
            bounds.fill()
        }
    }
}

// MARK: - 沉浸式歌词列表

@MainActor
final class ImmersiveLyricsView: NSView {
    private let headerLabel = NSTextField(labelWithString: "歌词")
    private let statusLabel = NSTextField(labelWithString: "")
    private let scrollView = NSScrollView()
    private let tableView = NSTableView()
    private let emptyLabel = NSTextField(labelWithString: "暂无歌词\n同目录同名 .lrc 会自动加载")
    private let columnIdentifier = NSUserInterfaceItemIdentifier("immersiveLyricColumn")

    private var lines: [LyricLine] = []
    private var currentLineIndex: Int?
    private var lastLayoutWidth: CGFloat = 0
    private var themeColor: NSColor = .controlAccentColor
    private var themeUsageMode: ThemeUsageMode = .subtle
    /// V1.4：滚动动画代号，用于丢弃快速切行时过期动画的完成回调。
    private var scrollGeneration = 0

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        configureView()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configureView()
    }

    private func configureView() {
        translatesAutoresizingMaskIntoConstraints = false

        headerLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        headerLabel.textColor = NSColor.white.withAlphaComponent(0.72)
        headerLabel.setContentHuggingPriority(.required, for: .horizontal)

        statusLabel.font = .systemFont(ofSize: 11, weight: .regular)
        statusLabel.textColor = NSColor.white.withAlphaComponent(0.52)
        statusLabel.alignment = .right
        statusLabel.lineBreakMode = .byTruncatingTail
        statusLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let headerRow = NSStackView(views: [headerLabel, statusLabel])
        headerRow.orientation = .horizontal
        headerRow.alignment = .centerY
        headerRow.spacing = 8
        headerRow.translatesAutoresizingMaskIntoConstraints = false

        let column = NSTableColumn(identifier: columnIdentifier)
        column.title = "歌词"
        column.minWidth = 120
        column.width = 380
        column.resizingMask = .autoresizingMask
        tableView.addTableColumn(column)
        tableView.headerView = nil
        tableView.backgroundColor = .clear
        tableView.selectionHighlightStyle = .none
        tableView.intercellSpacing = NSSize(width: 0, height: 0)
        tableView.rowHeight = 46
        tableView.allowsMultipleSelection = false
        tableView.allowsEmptySelection = true
        tableView.usesAlternatingRowBackgroundColors = false
        tableView.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        tableView.dataSource = self
        tableView.delegate = self
        tableView.identifier = NSUserInterfaceItemIdentifier("immersiveLyricsTableView")
        tableView.setAccessibilityLabel("沉浸播放歌词列表")
        tableView.autoresizingMask = [.width]

        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        emptyLabel.font = .systemFont(ofSize: 15, weight: .medium)
        emptyLabel.textColor = NSColor.white.withAlphaComponent(0.58)
        emptyLabel.alignment = .center
        emptyLabel.maximumNumberOfLines = 0
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false

        addSubview(headerRow)
        addSubview(scrollView)
        addSubview(emptyLabel)

        NSLayoutConstraint.activate([
            headerRow.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            headerRow.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            headerRow.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),

            scrollView.topAnchor.constraint(equalTo: headerRow.bottomAnchor, constant: 10),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),

            emptyLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: scrollView.centerYAnchor),
            emptyLabel.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 16),
            emptyLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -16)
        ])

        reload(lines: [], track: nil, lyricURL: nil)
    }

    override func layout() {
        super.layout()
        let targetWidth = max(0, scrollView.contentSize.width)
        guard abs(targetWidth - lastLayoutWidth) > 0.5 else { return }
        lastLayoutWidth = targetWidth
        if abs(tableView.frame.width - targetWidth) > 0.5 {
            var frame = tableView.frame
            frame.size.width = targetWidth
            tableView.frame = frame
        }
        if let column = tableView.tableColumns.first, abs(column.width - targetWidth) > 0.5 {
            column.width = targetWidth
        }
    }

    func reload(lines: [LyricLine], track: Track?, lyricURL: URL?) {
        self.lines = lines
        self.currentLineIndex = nil
        tableView.reloadData()
        // 切歌时取消未完成的滚动动画，直接回到顶部。
        scrollGeneration += 1
        let clipView = scrollView.contentView
        clipView.scroll(to: NSPoint(x: 0, y: 0))
        scrollView.reflectScrolledClipView(clipView)

        let hasLines = !lines.isEmpty
        scrollView.isHidden = !hasLines
        emptyLabel.isHidden = hasLines

        if hasLines {
            statusLabel.stringValue = "\(lines.count) 行"
            statusLabel.toolTip = lyricURL?.lastPathComponent
            return
        }
        statusLabel.toolTip = nil
        statusLabel.stringValue = ""
        if let track {
            if lyricURL != nil {
                emptyLabel.stringValue = "LRC 没有可显示的歌词\n请检查时间标签，例如 [00:12.50] 歌词"
            } else {
                let baseName = track.fileURL.deletingPathExtension().lastPathComponent
                emptyLabel.stringValue = "未找到同名 LRC\n将 \(baseName).lrc 放在歌曲同一文件夹"
            }
        } else {
            emptyLabel.stringValue = "暂无歌词\n选择一首歌曲后显示歌词"
        }
    }

    func updateCurrentLine(index: Int?) {
        let normalized: Int?
        if let index, lines.indices.contains(index) {
            normalized = index
        } else {
            normalized = nil
        }
        guard normalized != currentLineIndex else { return }

        let previous = currentLineIndex
        currentLineIndex = normalized
        var rows = IndexSet()
        if let previous, lines.indices.contains(previous) { rows.insert(previous) }
        if let normalized { rows.insert(normalized) }
        if !rows.isEmpty {
            tableView.reloadData(forRowIndexes: rows, columnIndexes: IndexSet(integer: 0))
        }
        if let normalized {
            scrollLineToCenter(normalized)
        }
    }

    /// 兼容旧调用方：仅传主题色时沿用当前使用模式。
    func applyThemeColor(_ color: NSColor) {
        applyTheme(color, mode: themeUsageMode)
    }

    /// V1.4：应用主题色与使用模式（朴素：仅当前行高亮；丰富：标题/行数/普通歌词也带主题色倾向）。
    func applyTheme(_ color: NSColor, mode: ThemeUsageMode) {
        themeColor = color
        themeUsageMode = mode
        let rich = mode == .rich
        headerLabel.textColor = rich
            ? (color.blended(withFraction: 0.38, of: .white) ?? .white)
            : NSColor.white.withAlphaComponent(0.72)
        statusLabel.textColor = rich
            ? (color.blended(withFraction: 0.48, of: .white) ?? .white)
            : NSColor.white.withAlphaComponent(0.52)
        emptyLabel.textColor = rich
            ? (color.blended(withFraction: 0.28, of: .white) ?? .white)
            : NSColor.white.withAlphaComponent(0.58)
        tableView.reloadData()
        if let currentLineIndex, lines.indices.contains(currentLineIndex) {
            // 主题切换时直接定位，不播放滚动动画。
            scrollLineToCenter(currentLineIndex, animated: false)
        }
    }

    /// V1.4：滚动到当前歌词行并居中；默认 0.34s easeInOut 动画，尊重“减弱动态效果”。
    private func scrollLineToCenter(_ row: Int, animated: Bool = true) {
        guard lines.indices.contains(row) else { return }
        let clipView = scrollView.contentView
        let visibleHeight = clipView.bounds.height
        guard visibleHeight > 0 else { return }
        let rowRect = tableView.rect(ofRow: row)
        let maxOffsetY = max(0, tableView.frame.height - visibleHeight)
        let targetY = min(max(0, rowRect.midY - visibleHeight / 2), maxOffsetY)
        let targetPoint = NSPoint(x: 0, y: targetY)

        scrollGeneration += 1
        let generation = scrollGeneration
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        guard animated, !reduceMotion, abs(targetY - clipView.bounds.origin.y) > 0.5 else {
            clipView.scroll(to: targetPoint)
            scrollView.reflectScrolledClipView(clipView)
            return
        }

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.34
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            context.allowsImplicitAnimation = true
            clipView.animator().setBoundsOrigin(targetPoint)
        }, completionHandler: { [weak self, weak clipView] in
            Task { @MainActor [weak self, weak clipView] in
                guard let self, let clipView, generation == self.scrollGeneration else { return }
                // 动画结束后校准最终位置并刷新滚动条。
                clipView.scroll(to: targetPoint)
                self.scrollView.reflectScrolledClipView(clipView)
            }
        })
    }
}

extension ImmersiveLyricsView: NSTableViewDataSource, NSTableViewDelegate {
    func numberOfRows(in tableView: NSTableView) -> Int {
        lines.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard lines.indices.contains(row) else { return nil }
        let identifier = NSUserInterfaceItemIdentifier("ImmersiveLyricCell")
        let cell: ImmersiveLyricCellView
        if let reused = tableView.makeView(withIdentifier: identifier, owner: self) as? ImmersiveLyricCellView {
            cell = reused
        } else {
            cell = ImmersiveLyricCellView()
            cell.identifier = identifier
        }
        let displayColor = themeColor.blended(withFraction: 0.18, of: .white) ?? themeColor
        let isCurrent = row == currentLineIndex
        let normalColor: NSColor = themeUsageMode == .rich
            ? (themeColor.blended(withFraction: 0.50, of: .white) ?? .white).withAlphaComponent(0.80)
            : NSColor.white.withAlphaComponent(0.62)
        cell.configure(
            text: lines[row].text,
            isCurrent: isCurrent,
            accentColor: displayColor,
            normalColor: normalColor
        )
        return cell
    }
}

@MainActor
private final class ImmersiveLyricCellView: NSTableCellView {
    private let label = NSTextField(labelWithString: "")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        configureView()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configureView()
    }

    private func configureView() {
        label.translatesAutoresizingMaskIntoConstraints = false
        label.alignment = .center
        label.lineBreakMode = .byTruncatingTail
        label.maximumNumberOfLines = 1
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            label.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    func configure(
        text: String,
        isCurrent: Bool,
        accentColor: NSColor,
        normalColor: NSColor = NSColor.white.withAlphaComponent(0.62)
    ) {
        label.stringValue = text
        label.toolTip = text
        label.font = isCurrent
            ? .systemFont(ofSize: 20, weight: .semibold)
            : .systemFont(ofSize: 15.5, weight: .regular)
        label.textColor = isCurrent ? accentColor : normalColor
    }
}

// MARK: - 沉浸式正在播放主视图

/// V1.6：保留原有“模糊封面背景 + 左侧圆角封面 + 右侧歌词 + 底部控制”的沉浸布局与展开/收起动画，
/// 但所有按钮、滑块改为系统原生 NSButton（texturedRounded bezel）/ NSSlider，图标统一使用 SF Symbols；
/// 容器使用 NSVisualEffectView 原生材质，不再使用自绘玻璃按钮与自定义进度条。
@MainActor
final class NowPlayingView: NSView {
    // MARK: 回调
    var onCollapse: (() -> Void)?
    var onPlayPause: (() -> Void)?
    var onPrevious: (() -> Void)?
    var onNext: (() -> Void)?
    var onCycleRepeatMode: (() -> Void)?
    var onSeek: ((TimeInterval) -> Void)?
    var onVolumeChange: ((Float) -> Void)?

    // MARK: 背景与遮罩
    private let backgroundImageView = NSImageView()
    private let dimView = ImmersiveDimView()

    // MARK: 顶栏
    private let topBar = NSView()
    private let captionIconView = NSImageView()
    private let topCaptionLabel = NSTextField(labelWithString: "正在播放")
    private let fullscreenButton = NSButton(frame: .zero)
    private let collapseButton = NSButton(frame: .zero)

    // MARK: 左侧封面与曲目信息
    private let leftColumn = NSView()
    private let coverContainer = NSView()
    private let coverImageView = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "未播放")
    private let subtitleLabel = NSTextField(labelWithString: "选择一首歌曲开始播放")
    private var coverWidthConstraint: NSLayoutConstraint?
    private var coverHeightConstraint: NSLayoutConstraint?
    private var coverSide: CGFloat = 300

    // MARK: 右侧歌词卡片
    private let lyricsCard = NSVisualEffectView()
    private let lyricsView = ImmersiveLyricsView()

    // MARK: 底部控制面板
    private let controlPanel = NSVisualEffectView()
    private let currentTimeLabel = NSTextField(labelWithString: "0:00")
    private let durationLabel = NSTextField(labelWithString: "0:00")
    private let progressSlider = NativeSeekSlider(frame: .zero)
    private let previousButton = NSButton(frame: .zero)
    private let playPauseButton = NSButton(frame: .zero)
    private let nextButton = NSButton(frame: .zero)
    private let repeatButton = NSButton(frame: .zero)
    private let repeatLabel = NSTextField(labelWithString: RepeatMode.list.title)
    private let volumeIconView = NSImageView()
    private let volumeSlider = NSSlider(frame: .zero)

    // MARK: 状态
    private var currentTrack: Track?
    private var isScrubbing = false
    private var isPlaying = false
    private var themeColor: NSColor = .controlAccentColor
    private var themeUsageMode: ThemeUsageMode = .subtle
    private var currentRepeatMode: RepeatMode = .list
    /// V1.7：展开/收起过渡期间覆盖在界面之上的封面与歌词“替身图层”。
    private var transitionCoverLayer: CALayer?
    private var transitionLyricsLayer: CALayer?
    private var transitionToken: UUID?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        configureView()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configureView()
    }

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Esc 收起沉浸视图
            onCollapse?()
            return
        }
        super.keyDown(with: event)
    }

    // MARK: - 布局

    private func configureView() {
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        // 沉浸页始终是深色模糊背景上的内容；固定暗色外观，让原生控件（按钮/滑块/材质）呈现一致的深色形态。
        appearance = NSAppearance(named: .darkAqua)

        configureBackground()
        configureTopBar()
        configureLeftColumn()
        configureLyricsCard()
        configureControlPanel()

        // V1.7：淡入淡出与连续位移动画需要访问各区块的 CALayer。
        [backgroundImageView, dimView, topBar, leftColumn, lyricsCard, controlPanel].forEach {
            $0.wantsLayer = true
        }

        NSLayoutConstraint.activate([
            backgroundImageView.topAnchor.constraint(equalTo: topAnchor),
            backgroundImageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            backgroundImageView.trailingAnchor.constraint(equalTo: trailingAnchor),
            backgroundImageView.bottomAnchor.constraint(equalTo: bottomAnchor),

            dimView.topAnchor.constraint(equalTo: topAnchor),
            dimView.leadingAnchor.constraint(equalTo: leadingAnchor),
            dimView.trailingAnchor.constraint(equalTo: trailingAnchor),
            dimView.bottomAnchor.constraint(equalTo: bottomAnchor),

            topBar.topAnchor.constraint(equalTo: topAnchor),
            topBar.leadingAnchor.constraint(equalTo: leadingAnchor),
            topBar.trailingAnchor.constraint(equalTo: trailingAnchor),
            topBar.heightAnchor.constraint(equalToConstant: 52),

            leftColumn.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 36),
            leftColumn.topAnchor.constraint(equalTo: topBar.bottomAnchor, constant: 4),
            leftColumn.bottomAnchor.constraint(equalTo: controlPanel.topAnchor, constant: -22),

            lyricsCard.leadingAnchor.constraint(equalTo: leftColumn.trailingAnchor, constant: 24),
            lyricsCard.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -36),
            lyricsCard.topAnchor.constraint(equalTo: topBar.bottomAnchor, constant: 10),
            lyricsCard.bottomAnchor.constraint(equalTo: controlPanel.topAnchor, constant: -22),

            controlPanel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 36),
            controlPanel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -36),
            controlPanel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -22),
            controlPanel.heightAnchor.constraint(equalToConstant: 110)
        ])

        let columnWidth = leftColumn.widthAnchor.constraint(equalTo: widthAnchor, multiplier: 0.40)
        columnWidth.priority = NSLayoutConstraint.Priority(750)
        columnWidth.isActive = true
        leftColumn.widthAnchor.constraint(greaterThanOrEqualToConstant: 220).isActive = true

        applyThemeColors()
        refreshArtwork()
    }

    override func layout() {
        super.layout()
        // 封面大小随左侧栏可用空间自适应：宽度与高度取较小值，限制在 140–360pt，保持方形圆角封面。
        let availableWidth = leftColumn.bounds.width
        let availableHeight = leftColumn.bounds.height - 98
        let target = min(max(min(availableWidth, availableHeight), 140), 360).rounded(.down)
        if abs(target - coverSide) > 0.5 {
            coverSide = target
            coverWidthConstraint?.constant = target
            coverHeightConstraint?.constant = target
        }
    }

    private func configureBackground() {
        backgroundImageView.translatesAutoresizingMaskIntoConstraints = false
        backgroundImageView.imageScaling = .scaleAxesIndependently
        backgroundImageView.imageFrameStyle = .none

        dimView.translatesAutoresizingMaskIntoConstraints = false

        addSubview(backgroundImageView)
        addSubview(dimView)
    }

    private func configureTopBar() {
        topBar.translatesAutoresizingMaskIntoConstraints = false

        captionIconView.translatesAutoresizingMaskIntoConstraints = false
        captionIconView.imageScaling = .scaleProportionallyDown
        captionIconView.image = Self.symbol(["waveform"], pointSize: 11.5, weight: .semibold)
        captionIconView.contentTintColor = .secondaryLabelColor

        topCaptionLabel.translatesAutoresizingMaskIntoConstraints = false
        topCaptionLabel.font = .systemFont(ofSize: 12.5, weight: .semibold)
        topCaptionLabel.textColor = .secondaryLabelColor

        let captionStack = NSStackView(views: [captionIconView, topCaptionLabel])
        captionStack.orientation = .horizontal
        captionStack.alignment = .centerY
        captionStack.spacing = 6
        captionStack.translatesAutoresizingMaskIntoConstraints = false

        configureGlassButton(
            collapseButton,
            symbols: ["chevron.down"],
            label: "收起沉浸播放页（Esc）",
            action: #selector(collapseClicked),
            width: 34,
            height: 28
        )
        configureGlassButton(
            fullscreenButton,
            symbols: ["arrow.up.left.and.arrow.down.right", "arrow.up.left.and.arrow.down.right.and.arrow.up.right.and.arrow.down.left"],
            label: "切换全屏",
            action: #selector(fullscreenClicked),
            width: 34,
            height: 28
        )

        topBar.addSubview(captionStack)
        topBar.addSubview(fullscreenButton)
        topBar.addSubview(collapseButton)

        NSLayoutConstraint.activate([
            // V1.6：全窗沉浸页铺满整窗并隐藏工具栏，左上角留给窗口红黄绿按钮，标题从 88pt 开始避免重叠。
            captionStack.leadingAnchor.constraint(equalTo: topBar.leadingAnchor, constant: 88),
            captionStack.centerYAnchor.constraint(equalTo: topBar.centerYAnchor),
            captionIconView.widthAnchor.constraint(equalToConstant: 16),
            captionIconView.heightAnchor.constraint(equalToConstant: 16),

            fullscreenButton.trailingAnchor.constraint(equalTo: topBar.trailingAnchor, constant: -20),
            fullscreenButton.centerYAnchor.constraint(equalTo: topBar.centerYAnchor),

            collapseButton.trailingAnchor.constraint(equalTo: fullscreenButton.leadingAnchor, constant: -8),
            collapseButton.centerYAnchor.constraint(equalTo: topBar.centerYAnchor)
        ])

        addSubview(topBar)
    }

    private func configureLeftColumn() {
        leftColumn.translatesAutoresizingMaskIntoConstraints = false

        coverContainer.translatesAutoresizingMaskIntoConstraints = false
        coverContainer.wantsLayer = true
        coverContainer.layer?.shadowColor = NSColor.black.cgColor
        coverContainer.layer?.shadowOpacity = 0.38
        coverContainer.layer?.shadowRadius = 20
        coverContainer.layer?.shadowOffset = CGSize(width: 0, height: -10)
        coverContainer.layer?.masksToBounds = false

        coverImageView.translatesAutoresizingMaskIntoConstraints = false
        coverImageView.imageScaling = .scaleProportionallyUpOrDown
        coverImageView.imageFrameStyle = .none
        coverImageView.wantsLayer = true
        // V1.6：Apple 风格连续圆角（squircle），大封面圆角 18pt。
        coverImageView.layer?.cornerRadius = 18
        coverImageView.layer?.cornerCurve = .continuous
        coverImageView.layer?.masksToBounds = true
        coverImageView.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.28).cgColor

        coverContainer.addSubview(coverImageView)

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = .systemFont(ofSize: 26, weight: .bold)
        titleLabel.textColor = .labelColor
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.maximumNumberOfLines = 1
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        titleLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)

        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        subtitleLabel.font = .systemFont(ofSize: 14, weight: .regular)
        subtitleLabel.textColor = .secondaryLabelColor
        subtitleLabel.lineBreakMode = .byTruncatingTail
        subtitleLabel.maximumNumberOfLines = 1
        subtitleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        subtitleLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)

        leftColumn.addSubview(coverContainer)
        leftColumn.addSubview(titleLabel)
        leftColumn.addSubview(subtitleLabel)

        let widthConstraint = coverContainer.widthAnchor.constraint(equalToConstant: coverSide)
        let heightConstraint = coverContainer.heightAnchor.constraint(equalToConstant: coverSide)
        coverWidthConstraint = widthConstraint
        coverHeightConstraint = heightConstraint

        NSLayoutConstraint.activate([
            coverImageView.topAnchor.constraint(equalTo: coverContainer.topAnchor),
            coverImageView.leadingAnchor.constraint(equalTo: coverContainer.leadingAnchor),
            coverImageView.trailingAnchor.constraint(equalTo: coverContainer.trailingAnchor),
            coverImageView.bottomAnchor.constraint(equalTo: coverContainer.bottomAnchor),

            coverContainer.topAnchor.constraint(equalTo: leftColumn.topAnchor, constant: 4),
            coverContainer.leadingAnchor.constraint(equalTo: leftColumn.leadingAnchor),
            coverContainer.trailingAnchor.constraint(lessThanOrEqualTo: leftColumn.trailingAnchor),
            widthConstraint,
            heightConstraint,

            titleLabel.topAnchor.constraint(equalTo: coverContainer.bottomAnchor, constant: 20),
            titleLabel.leadingAnchor.constraint(equalTo: leftColumn.leadingAnchor),
            titleLabel.trailingAnchor.constraint(equalTo: leftColumn.trailingAnchor),

            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 6),
            subtitleLabel.leadingAnchor.constraint(equalTo: leftColumn.leadingAnchor),
            subtitleLabel.trailingAnchor.constraint(equalTo: leftColumn.trailingAnchor),
            subtitleLabel.bottomAnchor.constraint(lessThanOrEqualTo: leftColumn.bottomAnchor, constant: -4)
        ])

        addSubview(leftColumn)
    }

    private func configureLyricsCard() {
        lyricsCard.translatesAutoresizingMaskIntoConstraints = false
        lyricsCard.material = .hudWindow
        lyricsCard.blendingMode = .withinWindow
        lyricsCard.state = .followsWindowActiveState
        lyricsCard.wantsLayer = true
        lyricsCard.layer?.cornerRadius = 14
        lyricsCard.layer?.cornerCurve = .continuous
        lyricsCard.layer?.masksToBounds = true
        lyricsCard.layer?.borderWidth = 1
        lyricsCard.layer?.borderColor = NSColor.white.withAlphaComponent(0.10).cgColor

        lyricsCard.addSubview(lyricsView)
        addSubview(lyricsCard)

        NSLayoutConstraint.activate([
            lyricsView.topAnchor.constraint(equalTo: lyricsCard.topAnchor, constant: 10),
            lyricsView.leadingAnchor.constraint(equalTo: lyricsCard.leadingAnchor, constant: 12),
            lyricsView.trailingAnchor.constraint(equalTo: lyricsCard.trailingAnchor, constant: -12),
            lyricsView.bottomAnchor.constraint(equalTo: lyricsCard.bottomAnchor, constant: -10)
        ])
    }

    private func configureControlPanel() {
        controlPanel.translatesAutoresizingMaskIntoConstraints = false
        controlPanel.material = .hudWindow
        controlPanel.blendingMode = .withinWindow
        controlPanel.state = .followsWindowActiveState
        controlPanel.wantsLayer = true
        controlPanel.layer?.cornerRadius = 14
        controlPanel.layer?.cornerCurve = .continuous
        controlPanel.layer?.masksToBounds = true
        controlPanel.layer?.borderWidth = 1
        controlPanel.layer?.borderColor = NSColor.white.withAlphaComponent(0.10).cgColor

        let timeFont = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
        [currentTimeLabel, durationLabel].forEach { label in
            label.translatesAutoresizingMaskIntoConstraints = false
            label.font = timeFont
            label.textColor = .secondaryLabelColor
            label.alignment = .center
            label.lineBreakMode = .byClipping
        }
        currentTimeLabel.setAccessibilityLabel("当前播放时间")
        durationLabel.setAccessibilityLabel("歌曲总时长")

        progressSlider.translatesAutoresizingMaskIntoConstraints = false
        progressSlider.minValue = 0
        progressSlider.maxValue = 1
        progressSlider.doubleValue = 0
        progressSlider.isContinuous = true
        progressSlider.controlSize = .regular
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

        configureGlassButton(
            previousButton,
            symbols: ["backward.end.fill", "backward.fill"],
            label: "上一首",
            action: #selector(previousClicked),
            width: 40,
            height: 30
        )
        configureGlassButton(
            playPauseButton,
            symbols: ["play.fill", "play"],
            label: "播放",
            action: #selector(playPauseClicked),
            width: 50,
            height: 36,
            large: true
        )
        configureGlassButton(
            nextButton,
            symbols: ["forward.end.fill", "forward.fill"],
            label: "下一首",
            action: #selector(nextClicked),
            width: 40,
            height: 30
        )
        configureGlassButton(
            repeatButton,
            symbols: ["repeat"],
            label: "循环模式",
            action: #selector(repeatModeClicked),
            width: 36,
            height: 28
        )

        repeatLabel.translatesAutoresizingMaskIntoConstraints = false
        repeatLabel.font = .systemFont(ofSize: 11.5, weight: .regular)
        repeatLabel.textColor = .secondaryLabelColor
        repeatLabel.setContentHuggingPriority(.required, for: .horizontal)
        repeatLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        let transportStack = NSStackView(views: [previousButton, playPauseButton, nextButton, repeatButton, repeatLabel])
        transportStack.orientation = .horizontal
        transportStack.alignment = .centerY
        transportStack.spacing = 8
        transportStack.setCustomSpacing(14, after: repeatButton)
        transportStack.translatesAutoresizingMaskIntoConstraints = false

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

        let volumeStack = NSStackView(views: [volumeIconView, volumeSlider])
        volumeStack.orientation = .horizontal
        volumeStack.alignment = .centerY
        volumeStack.spacing = 6
        volumeStack.translatesAutoresizingMaskIntoConstraints = false

        controlPanel.addSubview(currentTimeLabel)
        controlPanel.addSubview(progressSlider)
        controlPanel.addSubview(durationLabel)
        controlPanel.addSubview(transportStack)
        controlPanel.addSubview(volumeStack)

        NSLayoutConstraint.activate([
            currentTimeLabel.leadingAnchor.constraint(equalTo: controlPanel.leadingAnchor, constant: 20),
            currentTimeLabel.topAnchor.constraint(equalTo: controlPanel.topAnchor, constant: 14),
            currentTimeLabel.widthAnchor.constraint(equalToConstant: 46),

            durationLabel.trailingAnchor.constraint(equalTo: controlPanel.trailingAnchor, constant: -20),
            durationLabel.centerYAnchor.constraint(equalTo: currentTimeLabel.centerYAnchor),
            durationLabel.widthAnchor.constraint(equalToConstant: 46),

            progressSlider.leadingAnchor.constraint(equalTo: currentTimeLabel.trailingAnchor, constant: 10),
            progressSlider.trailingAnchor.constraint(equalTo: durationLabel.leadingAnchor, constant: -10),
            progressSlider.centerYAnchor.constraint(equalTo: currentTimeLabel.centerYAnchor),

            transportStack.centerXAnchor.constraint(equalTo: controlPanel.centerXAnchor),
            transportStack.topAnchor.constraint(equalTo: progressSlider.bottomAnchor, constant: 12),

            volumeStack.trailingAnchor.constraint(equalTo: controlPanel.trailingAnchor, constant: -20),
            volumeStack.centerYAnchor.constraint(equalTo: transportStack.centerYAnchor),

            volumeIconView.widthAnchor.constraint(equalToConstant: 16),
            volumeIconView.heightAnchor.constraint(equalToConstant: 16),
            volumeSlider.widthAnchor.constraint(equalToConstant: 92)
        ])

        addSubview(controlPanel)
    }

    private func configureGlassButton(
        _ button: NSButton,
        symbols: [String],
        label: String,
        action: Selector,
        width: CGFloat,
        height: CGFloat,
        large: Bool = false
    ) {
        button.translatesAutoresizingMaskIntoConstraints = false
        button.isBordered = true
        button.bezelStyle = .texturedRounded
        button.imagePosition = .imageOnly
        button.imageScaling = .scaleProportionallyDown
        button.image = Self.symbol(symbols, pointSize: large ? 17 : 13.5, weight: large ? .semibold : .medium)
        button.controlSize = large ? .large : .regular
        button.target = self
        button.action = action
        button.toolTip = label
        button.setAccessibilityLabel(label)
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: width),
            button.heightAnchor.constraint(equalToConstant: height)
        ])
    }

    // MARK: - 对外更新接口

    func updateTrack(_ track: Track?) {
        currentTrack = track
        if let track {
            titleLabel.stringValue = track.title
            titleLabel.toolTip = track.title
            let subtitle = "\(track.artist) · \(track.album)"
            subtitleLabel.stringValue = subtitle
            subtitleLabel.toolTip = subtitle
        } else {
            titleLabel.stringValue = "未播放"
            titleLabel.toolTip = nil
            subtitleLabel.stringValue = "选择一首歌曲开始播放"
            subtitleLabel.toolTip = nil
        }
        refreshArtwork()
    }

    private func refreshArtwork() {
        backgroundImageView.image = NowPlayingArtworkProvider.backgroundImage(
            for: currentTrack,
            themeColor: themeColor
        )
        coverImageView.image = NowPlayingArtworkProvider.coverImage(
            for: currentTrack,
            themeColor: themeColor
        )
    }

    func updatePlaybackState(_ state: PlaybackState) {
        isPlaying = state == .playing
        let label = isPlaying ? "暂停" : "播放"
        playPauseButton.image = Self.coloredSymbol(
            [isPlaying ? "pause.fill" : "play.fill", isPlaying ? "pause" : "play"],
            pointSize: 17,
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
        repeatLabel.stringValue = mode.title
        applyThemeColors()
    }

    func setTransportEnabled(_ enabled: Bool) {
        previousButton.isEnabled = enabled
        playPauseButton.isEnabled = enabled
        nextButton.isEnabled = enabled
        repeatButton.isEnabled = enabled
        progressSlider.isEnabled = enabled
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

    /// 兼容旧调用方：仅传主题色时沿用当前使用模式。
    func applyThemeColor(_ color: NSColor) {
        applyTheme(color, mode: themeUsageMode)
    }

    /// V1.6：应用主题色与使用模式。
    /// 朴素：仅播放按钮、进度条、当前歌词与音量填充（丰富时）等少量点缀使用主题色；
    /// 丰富：顶栏文字/按钮图标、曲目信息、歌词卡片描边、时间与音量图标等加入主题色。
    func applyTheme(_ color: NSColor, mode: ThemeUsageMode) {
        themeColor = color
        themeUsageMode = mode
        lyricsView.applyTheme(color, mode: mode)
        dimView.themeTintColor = mode == .rich ? color : nil
        refreshArtwork()
        applyThemeColors()
    }

    private func applyThemeColors() {
        let rich = themeUsageMode == .rich
        let color = themeColor
        let softWhite = color.blended(withFraction: 0.24, of: .white) ?? color
        let secondaryWhite = color.blended(withFraction: 0.46, of: .white) ?? NSColor.white.withAlphaComponent(0.7)

        // V1.6：暗色沉浸页中播放键恒为主题色；其余按钮朴素模式用系统白色图标，丰富模式使用主题色图标。
        playPauseButton.image = Self.coloredSymbol(
            [isPlaying ? "pause.fill" : "play.fill", isPlaying ? "pause" : "play"],
            pointSize: 17,
            weight: .semibold,
            color: color
        )
        let baseColor: NSColor? = rich ? color : nil
        previousButton.image = Self.buttonSymbol(["backward.end.fill", "backward.fill"], pointSize: 13.5, weight: .medium, color: baseColor)
        nextButton.image = Self.buttonSymbol(["forward.end.fill", "forward.fill"], pointSize: 13.5, weight: .medium, color: baseColor)
        repeatButton.image = Self.buttonSymbol(
            [currentRepeatMode.symbolName, "repeat"],
            pointSize: 13.5,
            weight: .medium,
            color: rich
                ? (currentRepeatMode == .off ? color.withAlphaComponent(0.45) : color)
                : (currentRepeatMode == .off ? .tertiaryLabelColor : nil)
        )
        let chromeColor: NSColor? = rich ? color : nil
        collapseButton.image = Self.buttonSymbol(["chevron.down"], pointSize: 13.5, weight: .medium, color: chromeColor)
        fullscreenButton.image = Self.buttonSymbol(
            ["arrow.up.left.and.arrow.down.right", "arrow.up.left.and.arrow.down.right.and.arrow.up.right.and.arrow.down.left"],
            pointSize: 13.5,
            weight: .medium,
            color: chromeColor
        )

        progressSlider.trackFillColor = color
        captionIconView.contentTintColor = rich ? softWhite : .secondaryLabelColor
        topCaptionLabel.textColor = rich ? softWhite : .secondaryLabelColor
        titleLabel.textColor = rich ? softWhite : .labelColor
        subtitleLabel.textColor = rich ? secondaryWhite : .secondaryLabelColor
        repeatLabel.textColor = rich ? secondaryWhite : .secondaryLabelColor
        currentTimeLabel.textColor = rich ? softWhite : .secondaryLabelColor
        durationLabel.textColor = rich ? softWhite : .secondaryLabelColor
        volumeIconView.contentTintColor = rich ? softWhite : .secondaryLabelColor
        volumeSlider.trackFillColor = rich ? color : nil

        let borderColor = rich
            ? color.withAlphaComponent(0.46).cgColor
            : NSColor.white.withAlphaComponent(0.10).cgColor
        lyricsCard.layer?.borderColor = borderColor
        controlPanel.layer?.borderColor = borderColor
    }

    func reloadLyrics(lines: [LyricLine], track: Track?, lyricURL: URL?) {
        lyricsView.reload(lines: lines, track: track, lyricURL: lyricURL)
    }

    func updateCurrentLine(index: Int?) {
        lyricsView.updateCurrentLine(index: index)
    }

    /// 打开沉浸页时同步一次全量状态，避免隐藏期间遗漏通知。
    func sync(
        track: Track?,
        state: PlaybackState,
        repeatMode: RepeatMode,
        currentTime: TimeInterval,
        duration: TimeInterval,
        volume: Float,
        transportEnabled: Bool
    ) {
        updateTrack(track)
        updatePlaybackState(state)
        updateRepeatMode(repeatMode)
        setTime(current: currentTime, duration: duration)
        setVolume(volume)
        setTransportEnabled(transportEnabled)
    }

    // MARK: - V1.7 Apple Music 风格连续位移动画

    /// 展开沉浸页：专辑封面从工具栏 30×30 小封面连续移动到左侧大封面位置，
    /// 主界面歌词栏快照从右侧连续移动到沉浸页歌词卡片位置并淡出，背景与控件分阶段淡入。
    /// - Parameters:
    ///   - fromCoverRect: 工具栏封面在沉浸页坐标系中的起始矩形。
    ///   - fromLyricsRect: 主界面歌词面板在沉浸页坐标系中的起始矩形。
    ///   - coverImage: 当前封面（与工具栏、沉浸页共用同一张图，保证连续）。
    ///   - lyricsSnapshot: 主界面歌词面板的快照，用于位移动画。
    func animatePresent(
        fromCoverRect: NSRect,
        fromLyricsRect: NSRect,
        coverImage: NSImage,
        lyricsSnapshot: NSImage?,
        completion: (() -> Void)? = nil
    ) {
        guard isHidden else {
            completion?()
            return
        }
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
              let rootLayer = layer,
              bounds.width > 1, bounds.height > 1 else {
            presentWithSimpleFade(completion: completion)
            return
        }

        cleanupTransitionLayers()
        let token = UUID()
        transitionToken = token

        // 先让沉浸页参与布局但不显示内容，拿到大封面与歌词卡片的最终位置。
        isHidden = false
        alphaValue = 1
        backgroundImageView.alphaValue = 0
        dimView.alphaValue = 0
        topBar.alphaValue = 0
        leftColumn.alphaValue = 0
        coverImageView.alphaValue = 0
        lyricsCard.alphaValue = 0
        controlPanel.alphaValue = 0
        layoutSubtreeIfNeeded()

        let targetCoverRect = convert(coverImageView.bounds, from: coverImageView)
        let targetLyricsRect = convert(lyricsCard.bounds, from: lyricsCard)
        let duration: CFTimeInterval = 0.46

        // 1. 封面替身：从工具栏小封面持续“飞”到大封面，圆角 7 → 18 同步连续变化。
        if let coverLayer = makeGhostLayer(
            image: coverImage,
            frame: fromCoverRect,
            cornerRadius: 7,
            contentsGravity: .resize
        ) {
            rootLayer.addSublayer(coverLayer)
            transitionCoverLayer = coverLayer
            animateGhostLayer(
                coverLayer,
                from: fromCoverRect,
                to: targetCoverRect,
                fromCornerRadius: 7,
                toCornerRadius: 18,
                duration: duration,
                timing: .easeInEaseOut
            )
        }

        // 2. 歌词替身：主界面右侧歌词栏快照移动到沉浸页歌词卡片位置，尾段淡出、真实卡片淡入。
        if let lyricsLayer = makeGhostLayer(
            image: lyricsSnapshot,
            frame: fromLyricsRect,
            cornerRadius: 0,
            contentsGravity: .resizeAspectFill,
            fallbackBackground: NSColor.black.withAlphaComponent(0.12)
        ) {
            rootLayer.addSublayer(lyricsLayer)
            transitionLyricsLayer = lyricsLayer
            animateGhostLayer(
                lyricsLayer,
                from: fromLyricsRect,
                to: targetLyricsRect,
                fromCornerRadius: 0,
                toCornerRadius: 14,
                duration: duration,
                timing: .easeInEaseOut,
                finalOpacity: 0,
                opacityKeyTimes: [0, 0.56, 1],
                opacityValues: [1, 1, 0]
            )
        }

        // 3. 模糊背景先浮现，顶部栏/控制条/歌词卡片按 Apple Music 的节奏错峰淡入。
        fadeInLayer(backgroundImageView, delay: 0.0, duration: 0.32, timing: .easeOut)
        fadeInLayer(dimView, delay: 0.0, duration: 0.32, timing: .easeOut)
        fadeInLayer(topBar, delay: 0.10, duration: 0.22, timing: .easeOut)
        fadeInLayer(leftColumn, delay: 0.16, duration: 0.24, timing: .easeOut)
        fadeInLayer(controlPanel, delay: 0.16, duration: 0.24, timing: .easeOut)
        fadeInLayer(lyricsCard, delay: 0.22, duration: 0.22, timing: .easeOut)

        DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.02) { [weak self] in
            guard let self, self.transitionToken == token else { return }
            self.finishPresentTransition(completion: completion)
        }
    }

    /// 收起沉浸页：封面从左侧大封面连续移动回工具栏位置并收窄圆角，
    /// 歌词卡片快照向右移动回主界面歌词面板位置并淡出，背景与控件淡出。
    func animateDismiss(
        toCoverRect: NSRect,
        toLyricsRect: NSRect,
        completion: @escaping () -> Void
    ) {
        guard !isHidden else {
            completion()
            return
        }
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion, let rootLayer = layer else {
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.16
                self.animator().alphaValue = 0
            }, completionHandler: { [weak self] in
                self?.isHidden = true
                self?.alphaValue = 1
                completion()
            })
            return
        }

        cleanupTransitionLayers()
        let token = UUID()
        transitionToken = token
        layoutSubtreeIfNeeded()

        let startCoverRect = convert(coverImageView.bounds, from: coverImageView)
        let startLyricsRect = convert(lyricsCard.bounds, from: lyricsCard)
        let coverImage = coverImageView.image
        let lyricsSnapshot = snapshotImage(of: lyricsCard)
        let duration: CFTimeInterval = 0.36

        coverImageView.alphaValue = 0
        lyricsCard.alphaValue = 0

        if let coverLayer = makeGhostLayer(
            image: coverImage,
            frame: startCoverRect,
            cornerRadius: 18,
            contentsGravity: .resize
        ) {
            rootLayer.addSublayer(coverLayer)
            transitionCoverLayer = coverLayer
            animateGhostLayer(
                coverLayer,
                from: startCoverRect,
                to: toCoverRect,
                fromCornerRadius: 18,
                toCornerRadius: 7,
                duration: duration,
                timing: .easeInEaseOut
            )
        }

        if let lyricsLayer = makeGhostLayer(
            image: lyricsSnapshot,
            frame: startLyricsRect,
            cornerRadius: 14,
            contentsGravity: .resizeAspectFill,
            fallbackBackground: NSColor.black.withAlphaComponent(0.18)
        ) {
            rootLayer.addSublayer(lyricsLayer)
            transitionLyricsLayer = lyricsLayer
            animateGhostLayer(
                lyricsLayer,
                from: startLyricsRect,
                to: toLyricsRect,
                fromCornerRadius: 14,
                toCornerRadius: 0,
                duration: duration,
                timing: .easeInEaseOut,
                finalOpacity: 0,
                opacityKeyTimes: [0, 0.55, 1],
                opacityValues: [1, 1, 0]
            )
        }

        fadeOutLayer(backgroundImageView, duration: 0.30, timing: .easeIn)
        fadeOutLayer(dimView, duration: 0.30, timing: .easeIn)
        fadeOutLayer(topBar, duration: 0.16, timing: .easeIn)
        fadeOutLayer(leftColumn, duration: 0.18, timing: .easeIn)
        fadeOutLayer(controlPanel, duration: 0.18, timing: .easeIn)

        DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.02) { [weak self] in
            guard let self, self.transitionToken == token else { return }
            self.finishDismissTransition(completion: completion)
        }
    }

    /// “减弱动态效果”或窗口尚未获得有效尺寸时的退化方案：短暂淡入/淡出。
    private func presentWithSimpleFade(completion: (() -> Void)?) {
        isHidden = false
        alphaValue = 0
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.18
            self.animator().alphaValue = 1
        }, completionHandler: {
            completion?()
        })
    }

    private func finishPresentTransition(completion: (() -> Void)?) {
        transitionToken = nil
        transitionCoverLayer?.removeFromSuperlayer()
        transitionLyricsLayer?.removeFromSuperlayer()
        transitionCoverLayer = nil
        transitionLyricsLayer = nil

        [backgroundImageView, dimView, topBar, leftColumn, lyricsCard, controlPanel].forEach {
            $0.layer?.removeAnimation(forKey: "lyricbar.fade")
            $0.alphaValue = 1
        }
        coverImageView.alphaValue = 1
        layoutSubtreeIfNeeded()
        completion?()
    }

    private func finishDismissTransition(completion: @escaping () -> Void) {
        transitionToken = nil
        transitionCoverLayer?.removeFromSuperlayer()
        transitionLyricsLayer?.removeFromSuperlayer()
        transitionCoverLayer = nil
        transitionLyricsLayer = nil

        isHidden = true
        alphaValue = 1
        [backgroundImageView, dimView, topBar, leftColumn, lyricsCard, controlPanel].forEach {
            $0.layer?.removeAnimation(forKey: "lyricbar.fade")
            $0.alphaValue = 1
        }
        coverImageView.alphaValue = 1
        completion()
    }

    private func cleanupTransitionLayers() {
        transitionCoverLayer?.removeFromSuperlayer()
        transitionLyricsLayer?.removeFromSuperlayer()
        transitionCoverLayer = nil
        transitionLyricsLayer = nil
        [backgroundImageView, dimView, topBar, leftColumn, lyricsCard, controlPanel].forEach {
            $0.layer?.removeAnimation(forKey: "lyricbar.fade")
        }
    }

    private func makeGhostLayer(
        image: NSImage?,
        frame: NSRect,
        cornerRadius: CGFloat,
        contentsGravity: CALayerContentsGravity,
        fallbackBackground: NSColor? = nil
    ) -> CALayer? {
        guard frame.width > 1, frame.height > 1 else { return nil }
        let ghost = CALayer()
        ghost.frame = frame
        ghost.masksToBounds = true
        ghost.cornerCurve = .continuous
        ghost.cornerRadius = cornerRadius
        ghost.contentsGravity = contentsGravity
        if let fallbackBackground {
            ghost.backgroundColor = fallbackBackground.cgColor
        }
        if let image {
            var rect = NSRect(origin: .zero, size: image.size)
            if let cgImage = image.cgImage(forProposedRect: &rect, context: nil, hints: nil) {
                ghost.contents = cgImage
            }
        }
        guard ghost.contents != nil || fallbackBackground != nil else { return nil }
        ghost.actions = [
            "bounds": NSNull(),
            "position": NSNull(),
            "cornerRadius": NSNull(),
            "opacity": NSNull()
        ]
        return ghost
    }

    /// 对替身图层同时动画 bounds / position / cornerRadius / opacity，实现连续位移与形变。
    private func animateGhostLayer(
        _ target: CALayer,
        from fromRect: NSRect,
        to toRect: NSRect,
        fromCornerRadius: CGFloat,
        toCornerRadius: CGFloat,
        duration: CFTimeInterval,
        timing: CAMediaTimingFunctionName,
        finalOpacity: Float = 1,
        opacityKeyTimes: [NSNumber]? = nil,
        opacityValues: [NSNumber]? = nil
    ) {
        let fromBounds = CGRect(origin: .zero, size: fromRect.size)
        let toBounds = CGRect(origin: .zero, size: toRect.size)
        let fromPosition = CGPoint(x: fromRect.midX, y: fromRect.midY)
        let toPosition = CGPoint(x: toRect.midX, y: toRect.midY)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        target.bounds = toBounds
        target.position = toPosition
        target.cornerRadius = toCornerRadius
        target.opacity = finalOpacity
        CATransaction.commit()

        let boundsAnimation = CABasicAnimation(keyPath: "bounds")
        boundsAnimation.fromValue = NSValue(rect: fromBounds)
        boundsAnimation.toValue = NSValue(rect: toBounds)

        let positionAnimation = CABasicAnimation(keyPath: "position")
        positionAnimation.fromValue = NSValue(point: fromPosition)
        positionAnimation.toValue = NSValue(point: toPosition)

        let cornerAnimation = CABasicAnimation(keyPath: "cornerRadius")
        cornerAnimation.fromValue = fromCornerRadius
        cornerAnimation.toValue = toCornerRadius

        var animations: [CAAnimation] = [boundsAnimation, positionAnimation, cornerAnimation]
        if let opacityKeyTimes, let opacityValues {
            let opacityAnimation = CAKeyframeAnimation(keyPath: "opacity")
            opacityAnimation.values = opacityValues
            opacityAnimation.keyTimes = opacityKeyTimes
            animations.append(opacityAnimation)
        }

        let group = CAAnimationGroup()
        group.animations = animations
        group.duration = duration
        group.timingFunction = CAMediaTimingFunction(name: timing)
        group.fillMode = .both
        group.isRemovedOnCompletion = true
        target.add(group, forKey: "lyricbar.transition")
    }

    private func fadeInLayer(
        _ view: NSView,
        delay: CFTimeInterval,
        duration: CFTimeInterval,
        timing: CAMediaTimingFunctionName
    ) {
        view.wantsLayer = true
        guard let target = view.layer else {
            view.alphaValue = 1
            return
        }
        target.removeAnimation(forKey: "lyricbar.fade")
        view.alphaValue = 1
        let animation = CABasicAnimation(keyPath: "opacity")
        animation.fromValue = 0.0
        animation.toValue = 1.0
        animation.duration = duration
        animation.beginTime = CACurrentMediaTime() + delay
        animation.fillMode = .backwards
        animation.timingFunction = CAMediaTimingFunction(name: timing)
        target.add(animation, forKey: "lyricbar.fade")
    }

    private func fadeOutLayer(
        _ view: NSView,
        duration: CFTimeInterval,
        timing: CAMediaTimingFunctionName
    ) {
        view.wantsLayer = true
        guard let target = view.layer else {
            view.alphaValue = 0
            return
        }
        target.removeAnimation(forKey: "lyricbar.fade")
        view.alphaValue = 0
        let animation = CABasicAnimation(keyPath: "opacity")
        animation.fromValue = 1.0
        animation.toValue = 0.0
        animation.duration = duration
        animation.timingFunction = CAMediaTimingFunction(name: timing)
        animation.fillMode = .both
        target.add(animation, forKey: "lyricbar.fade")
    }

    /// 把指定视图（如沉浸歌词卡片）渲染成位图，用于收起时的位移动画。
    private func snapshotImage(of target: NSView) -> NSImage? {
        target.layoutSubtreeIfNeeded()
        let bounds = target.bounds
        guard bounds.width > 1, bounds.height > 1,
              let representation = target.bitmapImageRepForCachingDisplay(in: bounds) else {
            return nil
        }
        target.cacheDisplay(in: bounds, to: representation)
        let image = NSImage(size: bounds.size)
        image.addRepresentation(representation)
        return image
    }

    // MARK: - 按钮动作

    @objc private func collapseClicked() {
        onCollapse?()
    }

    @objc private func fullscreenClicked() {
        window?.toggleFullScreen(nil)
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

    @objc private func progressSliderChanged(_ sender: NativeSeekSlider) {
        let value = sender.doubleValue
        let mouseDown = (NSEvent.pressedMouseButtons & 1) != 0
        if mouseDown || isScrubbing {
            // 拖动过程中只预览时间，松手后由 onTrackingEnded / 最终 action 执行 seek。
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

    // MARK: - 辅助

    private static func symbol(_ name: String, pointSize: CGFloat, weight: NSFont.Weight) -> NSImage? {
        symbol([name], pointSize: pointSize, weight: weight)
    }

    private static func symbol(_ names: [String], pointSize: CGFloat, weight: NSFont.Weight) -> NSImage? {
        let configuration = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
        for name in names {
            if let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
                .withSymbolConfiguration(configuration) {
                // 模板图像才能被 contentTintColor 正确着色。
                image.isTemplate = true
                return image
            }
        }
        return nil
    }

    /// 调色板着色的 SF Symbol（原生 texturedRounded 按钮不响应 contentTintColor，用它给播放键/丰富模式图标上主题色）。
    private static func coloredSymbol(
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

    /// color 为 nil 时使用系统模板图标（暗色外观下显示为白色），否则返回主题色图标。
    private static func buttonSymbol(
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

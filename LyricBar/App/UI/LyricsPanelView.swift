//
//  LyricsPanelView.swift
//  LyricBar
//
//  职责：主窗口右侧歌词面板（纯 AppKit 视图）：
//  显示当前曲目的全部 LRC 歌词、高亮并居中滚动到当前行，
//  底部提供 ±100ms 的歌词时间偏移快捷调整（完整设置面板在模块 7 接入）。
//

import AppKit
import QuartzCore

@MainActor
final class LyricsPanelView: NSVisualEffectView {
    /// 每次点击减号/加号时回调 delta（毫秒），由 MainViewController 转交给 LyricsModule。
    var onOffsetDelta: ((Int) -> Void)?

    private let tintView = NSView()
    private let headerLabel = NSTextField(labelWithString: "歌词")
    private let statusLabel = NSTextField(labelWithString: "未播放")
    private let offsetCaptionLabel = NSTextField(labelWithString: "歌词偏移")
    private let offsetHintLabel = NSTextField(labelWithString: "正值延后")
    private let scrollView = NSScrollView()
    private let tableView = NSTableView()
    private let emptyStack = NSStackView()
    private let emptyTitleLabel = NSTextField(labelWithString: "暂无歌词")
    private let emptyHintLabel = NSTextField(wrappingLabelWithString: "")
    private let minusButton = NSButton(frame: .zero)
    private let plusButton = NSButton(frame: .zero)
    private let offsetValueLabel = NSTextField(labelWithString: "0 ms")

    private var lines: [LyricLine] = []
    private var currentLineIndex: Int?
    private var lyricColumnIdentifier = NSUserInterfaceItemIdentifier("lyricColumn")
    private var isScrollingProgrammatically = false
    private var lastLayoutWidth: CGFloat = 0
    private var themeColor: NSColor = .controlAccentColor
    private var themeUsageMode: ThemeUsageMode = .subtle
    /// V1.4：滚动动画代号；快速连续切行时让过期的动画完成回调失效，避免跳回旧位置。
    private var scrollGeneration = 0

    // MARK: - 初始化

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        configureView()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configureView()
    }

    // MARK: - 布局

    private func configureView() {
        translatesAutoresizingMaskIntoConstraints = false
        material = .sidebar
        blendingMode = .withinWindow
        state = .followsWindowActiveState

        // V1.4：丰富模式下的主题色蒙层（位于歌词内容下方、毛玻璃材质上方）。
        tintView.wantsLayer = true
        tintView.layer?.backgroundColor = NSColor.clear.cgColor
        tintView.translatesAutoresizingMaskIntoConstraints = false

        // 顶部标题与歌词状态
        headerLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        headerLabel.textColor = .labelColor
        headerLabel.setContentHuggingPriority(.required, for: .horizontal)

        statusLabel.font = .systemFont(ofSize: 11, weight: .regular)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.alignment = .right
        statusLabel.lineBreakMode = .byTruncatingTail
        statusLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let headerRow = NSStackView(views: [headerLabel, statusLabel])
        headerRow.orientation = .horizontal
        headerRow.alignment = .centerY
        headerRow.spacing = 8
        headerRow.translatesAutoresizingMaskIntoConstraints = false

        // 歌词列表
        let column = NSTableColumn(identifier: lyricColumnIdentifier)
        column.title = "歌词"
        column.minWidth = 100
        column.width = 330
        column.resizingMask = .autoresizingMask
        tableView.addTableColumn(column)
        tableView.headerView = nil
        tableView.backgroundColor = .clear
        tableView.selectionHighlightStyle = .none
        tableView.intercellSpacing = NSSize(width: 0, height: 0)
        tableView.rowHeight = 38
        tableView.allowsMultipleSelection = false
        tableView.allowsEmptySelection = true
        tableView.usesAlternatingRowBackgroundColors = false
        tableView.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        tableView.dataSource = self
        tableView.delegate = self
        tableView.identifier = NSUserInterfaceItemIdentifier("lyricsTableView")
        tableView.setAccessibilityLabel("歌词列表")
        tableView.autoresizingMask = [.width]

        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        // 无歌词时的占位提示
        emptyTitleLabel.font = .systemFont(ofSize: 14, weight: .medium)
        emptyTitleLabel.textColor = .secondaryLabelColor
        emptyTitleLabel.alignment = .center

        emptyHintLabel.font = .systemFont(ofSize: 12, weight: .regular)
        emptyHintLabel.textColor = .tertiaryLabelColor
        emptyHintLabel.alignment = .center
        emptyHintLabel.lineBreakMode = .byWordWrapping
        emptyHintLabel.maximumNumberOfLines = 0
        emptyHintLabel.preferredMaxLayoutWidth = 250

        emptyStack.orientation = .vertical
        emptyStack.alignment = .centerX
        emptyStack.spacing = 8
        emptyStack.translatesAutoresizingMaskIntoConstraints = false
        emptyStack.addArrangedSubview(emptyTitleLabel)
        emptyStack.addArrangedSubview(emptyHintLabel)

        // 底部歌词偏移快捷控制
        let footerSeparator = NSBox()
        footerSeparator.boxType = .separator
        footerSeparator.translatesAutoresizingMaskIntoConstraints = false

        offsetCaptionLabel.font = .systemFont(ofSize: 11, weight: .regular)
        offsetCaptionLabel.textColor = .secondaryLabelColor

        // V1.6：歌词偏移按钮改为系统原生圆角文字按钮（NSButton.rounded bezel），不再使用无边框自绘样式。
        configureOffsetButton(minusButton, title: "−100", label: "歌词提前 100 毫秒", action: #selector(minusOffsetClicked))
        configureOffsetButton(plusButton, title: "+100", label: "歌词延后 100 毫秒", action: #selector(plusOffsetClicked))

        offsetValueLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        offsetValueLabel.textColor = .labelColor
        offsetValueLabel.alignment = .center
        offsetValueLabel.translatesAutoresizingMaskIntoConstraints = false
        offsetValueLabel.identifier = NSUserInterfaceItemIdentifier("lyricsOffsetValue")
        offsetValueLabel.widthAnchor.constraint(equalToConstant: 62).isActive = true

        offsetHintLabel.font = .systemFont(ofSize: 10, weight: .regular)
        offsetHintLabel.textColor = .tertiaryLabelColor
        offsetHintLabel.toolTip = "正值让歌词延后出现，负值让歌词提前出现（每步 100 ms）"
        offsetValueLabel.toolTip = offsetHintLabel.toolTip

        let footerStack = NSStackView(views: [
            offsetCaptionLabel,
            minusButton,
            offsetValueLabel,
            plusButton,
            offsetHintLabel
        ])
        footerStack.orientation = .horizontal
        footerStack.alignment = .centerY
        footerStack.spacing = 4
        footerStack.setCustomSpacing(7, after: plusButton)
        footerStack.translatesAutoresizingMaskIntoConstraints = false

        addSubview(tintView)
        addSubview(headerRow)
        addSubview(scrollView)
        addSubview(emptyStack)
        addSubview(footerSeparator)
        addSubview(footerStack)

        NSLayoutConstraint.activate([
            tintView.topAnchor.constraint(equalTo: topAnchor),
            tintView.leadingAnchor.constraint(equalTo: leadingAnchor),
            tintView.trailingAnchor.constraint(equalTo: trailingAnchor),
            tintView.bottomAnchor.constraint(equalTo: bottomAnchor),

            headerRow.topAnchor.constraint(equalTo: topAnchor, constant: 16),
            headerRow.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 18),
            headerRow.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -18),

            scrollView.topAnchor.constraint(equalTo: headerRow.bottomAnchor, constant: 10),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: footerSeparator.topAnchor, constant: -6),

            emptyStack.centerXAnchor.constraint(equalTo: centerXAnchor),
            emptyStack.centerYAnchor.constraint(equalTo: scrollView.centerYAnchor),
            emptyStack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 20),
            emptyStack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -20),

            footerStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
            footerStack.centerXAnchor.constraint(equalTo: centerXAnchor),
            footerStack.heightAnchor.constraint(equalToConstant: 24),

            footerSeparator.leadingAnchor.constraint(equalTo: leadingAnchor),
            footerSeparator.trailingAnchor.constraint(equalTo: trailingAnchor),
            footerSeparator.bottomAnchor.constraint(equalTo: footerStack.topAnchor, constant: -8),
            footerSeparator.heightAnchor.constraint(equalToConstant: 1)
        ])

        // 初始为“未播放”空状态。
        reload(lines: [], track: nil, lyricURL: nil)
    }

    private func configureOffsetButton(
        _ button: NSButton,
        title: String,
        label: String,
        action: Selector
    ) {
        button.translatesAutoresizingMaskIntoConstraints = false
        button.isBordered = true
        button.bezelStyle = .rounded
        button.controlSize = .small
        button.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .medium)
        button.title = title
        button.imagePosition = .noImage
        button.target = self
        button.action = action
        button.toolTip = label
        button.setAccessibilityLabel(label)
        button.heightAnchor.constraint(equalToConstant: 22).isActive = true
    }

    override func layout() {
        super.layout()

        // 让 NSTableView 始终贴合滚动区域宽度，单列歌词横向铺满。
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

    // MARK: - 对外接口

    /// 整份歌词更新（切歌、LRC 重新加载时调用）。
    func reload(lines: [LyricLine], track: Track?, lyricURL: URL?) {
        self.lines = lines
        self.currentLineIndex = nil
        tableView.reloadData()

        // 取消未完成的滚动动画，切歌后直接回到歌词顶部。
        scrollGeneration += 1
        let clipView = scrollView.contentView
        clipView.scroll(to: NSPoint(x: 0, y: 0))
        scrollView.reflectScrolledClipView(clipView)

        let hasLines = !lines.isEmpty
        scrollView.isHidden = !hasLines
        emptyStack.isHidden = hasLines

        if hasLines {
            statusLabel.stringValue = "同名 LRC · \(lines.count) 行"
            statusLabel.toolTip = lyricURL?.lastPathComponent
            return
        }

        statusLabel.toolTip = nil
        if let track {
            if let lyricURL {
                statusLabel.stringValue = "LRC 无有效歌词"
                emptyTitleLabel.stringValue = "LRC 没有可显示的歌词"
                emptyHintLabel.stringValue = "请检查 \(lyricURL.lastPathComponent) 的时间标签，例如 [00:12.50] 歌词"
            } else {
                statusLabel.stringValue = "未找到同名 .lrc"
                emptyTitleLabel.stringValue = "未找到同名 LRC"
                let baseName = track.fileURL.deletingPathExtension().lastPathComponent
                emptyHintLabel.stringValue = "将同名 .lrc 文件放在歌曲同一文件夹\n例如：\(baseName).lrc"
            }
        } else {
            statusLabel.stringValue = "未播放"
            emptyTitleLabel.stringValue = "暂无歌词"
            emptyHintLabel.stringValue = "选择一首歌曲后显示歌词\n同目录同名 .lrc 会自动加载"
        }
    }

    /// 高亮并滚动到当前歌词行；传 nil 表示当前处于前奏或间奏，没有命中歌词。
    func updateCurrentLine(index: Int?) {
        let normalized: Int?
        if let index, lines.indices.contains(index) {
            normalized = index
        } else {
            normalized = nil
        }
        guard normalized != currentLineIndex else { return }

        let previousIndex = currentLineIndex
        currentLineIndex = normalized

        var rowsToReload = IndexSet()
        if let previousIndex, lines.indices.contains(previousIndex) {
            rowsToReload.insert(previousIndex)
        }
        if let normalized {
            rowsToReload.insert(normalized)
        }
        if !rowsToReload.isEmpty {
            tableView.reloadData(
                forRowIndexes: rowsToReload,
                columnIndexes: IndexSet(integer: 0)
            )
        }

        if let normalized {
            scrollLineToCenter(normalized)
        }
    }

    func setOffset(milliseconds: Int) {
        offsetValueLabel.stringValue = milliseconds == 0 ? "0 ms" : String(format: "%+d ms", milliseconds)
        offsetValueLabel.toolTip = "当前歌词偏移 \(milliseconds) ms。正值让歌词延后出现，负值让歌词提前出现。"
    }

    /// 应用设置面板选择的主题色（当前歌词行高亮色），兼容旧调用方。
    func applyThemeColor(_ color: NSColor) {
        applyTheme(color, mode: themeUsageMode)
    }

    /// V1.4：同时应用主题色与使用模式（朴素只点缀当前歌词；丰富额外着色标题、面板底色与普通歌词）。
    func applyTheme(_ color: NSColor, mode: ThemeUsageMode) {
        themeColor = color
        themeUsageMode = mode
        let rich = mode == .rich

        tintView.layer?.backgroundColor = rich
            ? color.withAlphaComponent(0.10).cgColor
            : NSColor.clear.cgColor
        headerLabel.textColor = rich ? color : .labelColor
        offsetValueLabel.textColor = rich ? color : .labelColor
        offsetCaptionLabel.textColor = rich
            ? (color.blended(withFraction: 0.30, of: .secondaryLabelColor) ?? .secondaryLabelColor)
            : .secondaryLabelColor
        minusButton.contentTintColor = rich ? color : .secondaryLabelColor
        plusButton.contentTintColor = rich ? color : .secondaryLabelColor

        tableView.reloadData()
        if let currentLineIndex, lines.indices.contains(currentLineIndex) {
            // 主题切换时直接定位，不做滚动动画，避免点一下设置界面歌词面板就滑动。
            scrollLineToCenter(currentLineIndex, animated: false)
        }
    }

    // MARK: - 内部滚动

    /// V1.4：滚动到指定歌词行并垂直居中。
    /// 默认使用 0.32s easeInOut 动画（尊重系统“减弱动态效果”）；animated=false 时立即定位。
    private func scrollLineToCenter(_ row: Int, animated: Bool = true) {
        guard lines.indices.contains(row) else { return }
        isScrollingProgrammatically = true
        defer { isScrollingProgrammatically = false }

        let clipView = scrollView.contentView
        let visibleHeight = clipView.bounds.height
        guard visibleHeight > 0 else { return }

        let rowRect = tableView.rect(ofRow: row)
        let contentBottom = tableView.rect(ofRow: lines.count - 1).maxY
        let maxOffsetY = max(0, contentBottom - visibleHeight)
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
            context.duration = 0.32
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            context.allowsImplicitAnimation = true
            clipView.animator().setBoundsOrigin(targetPoint)
        }, completionHandler: { [weak self, weak clipView] in
            Task { @MainActor [weak self, weak clipView] in
                guard let self, let clipView, generation == self.scrollGeneration else { return }
                // 动画结束后校准到精确位置并同步滚动条，避免累积误差。
                clipView.scroll(to: targetPoint)
                self.scrollView.reflectScrolledClipView(clipView)
            }
        })
    }

    // MARK: - 偏移按钮动作

    @objc private func minusOffsetClicked() {
        onOffsetDelta?(-100)
    }

    @objc private func plusOffsetClicked() {
        onOffsetDelta?(100)
    }
}

// MARK: - NSTableViewDataSource / NSTableViewDelegate

extension LyricsPanelView: NSTableViewDataSource, NSTableViewDelegate {
    func numberOfRows(in tableView: NSTableView) -> Int {
        lines.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard lines.indices.contains(row) else { return nil }

        let identifier = NSUserInterfaceItemIdentifier("LyricLineCell")
        let cell: LyricLineCellView
        if let reused = tableView.makeView(withIdentifier: identifier, owner: self) as? LyricLineCellView {
            cell = reused
        } else {
            cell = LyricLineCellView()
            cell.identifier = identifier
        }
        let isCurrent = row == currentLineIndex
        let normalColor: NSColor = themeUsageMode == .rich
            ? (themeColor.blended(withFraction: 0.42, of: .secondaryLabelColor) ?? .secondaryLabelColor)
            : .secondaryLabelColor
        cell.configure(
            text: lines[row].text,
            isCurrent: isCurrent,
            accentColor: themeColor,
            normalColor: normalColor
        )
        return cell
    }
}

/// 单行歌词单元格：普通行为次要文字色，当前行为强调色 + 半粗字重。
@MainActor
private final class LyricLineCellView: NSTableCellView {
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
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 18),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -18),
            label.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    func configure(
        text: String,
        isCurrent: Bool,
        accentColor: NSColor = .controlAccentColor,
        normalColor: NSColor = .secondaryLabelColor
    ) {
        label.stringValue = text
        label.toolTip = text
        label.font = isCurrent
            ? .systemFont(ofSize: 15, weight: .semibold)
            : .systemFont(ofSize: 13.5, weight: .regular)
        label.textColor = isCurrent ? accentColor : normalColor
    }
}
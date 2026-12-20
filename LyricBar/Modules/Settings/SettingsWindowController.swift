//
//  SettingsWindowController.swift
//  LyricBar
//
//  职责：模块 7 的原生 AppKit 设置窗口：
//  主题色、歌词偏移（毫秒）、循环模式、状态栏文字样式，以及歌单的添加 / 导入 / 设置 / 删除入口。
//

import AppKit

/// 让 NSScrollView 内的文档视图从顶部开始排布。
private final class FlippedDocumentView: NSView {
    override var isFlipped: Bool { true }
}

@MainActor
final class SettingsWindowController: NSWindowController, NSWindowDelegate, NSTextFieldDelegate {
    private let settings: SettingsModule
    private var observers: [NSObjectProtocol] = []

    // 外观
    private let themePopUp = NSPopUpButton()
    private let colorWell = NSColorWell()
    private let themeHexLabel = NSTextField(labelWithString: "#0A84FF")
    private let themeUsageControl = NSSegmentedControl()
    private let themeHintLabel = NSTextField(wrappingLabelWithString: "")

    // V1.4：窗口关闭行为
    private let closeActionPopUp = NSPopUpButton()

    // 歌词
    private let offsetField = NSTextField()
    private let offsetStepper = NSStepper()
    private let offsetMinusButton = NSButton()
    private let offsetPlusButton = NSButton()
    private let offsetResetButton = NSButton()
    // V1.2：主界面右侧歌词面板显示宽度（像素）设置。
    private let lyricsWidthSlider = NSSlider()
    private let lyricsWidthField = NSTextField()
    private let lyricsWidthResetButton = NSButton()

    // 播放
    private let repeatPopUp = NSPopUpButton()

    // 状态栏
    private let statusSizePopUp = NSPopUpButton()
    private let statusCharsPopUp = NSPopUpButton()
    private let statusOverflowControl = NSSegmentedControl()
    private let statusPreviewLabel = NSTextField(labelWithString: "")
    private let statusHintLabel = NSTextField(wrappingLabelWithString: "")

    // 歌单
    private let playlistInfoLabel = NSTextField(labelWithString: "")
    private let addFilesButton = NSButton()
    private let importFolderButton = NSButton()
    private let removeSelectedButton = NSButton()
    private let clearPlaylistButton = NSButton()
    private let autoRestoreCheck = NSButton()
    private let appendImportCheck = NSButton()

    // MARK: - 初始化

    init(settings: SettingsModule) {
        self.settings = settings
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 640),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "LyricBar 设置"
        window.isReleasedWhenClosed = false
        // V1.7：设置窗口同样使用系统轻量毛玻璃背景，透出底层窗口一点点。
        window.isOpaque = false
        window.backgroundColor = .clear
        window.center()
        super.init(window: window)
        window.delegate = self

        buildContent()
        registerNotifications()
        refreshAll()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - 布局

    private func buildContent() {
        guard let contentView = window?.contentView else { return }

        // V1.7：系统官方 NSVisualEffectView（behindWindow）提供淡毛玻璃，只加一层，开销很小。
        let backdrop = NSVisualEffectView()
        backdrop.translatesAutoresizingMaskIntoConstraints = false
        backdrop.material = .underWindowBackground
        backdrop.blendingMode = .behindWindow
        backdrop.state = .followsWindowActiveState
        contentView.addSubview(backdrop)
        NSLayoutConstraint.activate([
            backdrop.topAnchor.constraint(equalTo: contentView.topAnchor),
            backdrop.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            backdrop.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            backdrop.bottomAnchor.constraint(equalTo: contentView.bottomAnchor)
        ])

        let scrollView = NSScrollView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        contentView.addSubview(scrollView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: contentView.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor)
        ])

        let documentView = FlippedDocumentView()
        documentView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.documentView = documentView

        let contentStack = NSStackView()
        contentStack.orientation = .vertical
        contentStack.alignment = .leading
        contentStack.spacing = 14
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        documentView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            documentView.topAnchor.constraint(equalTo: scrollView.contentView.topAnchor),
            documentView.leadingAnchor.constraint(equalTo: scrollView.contentView.leadingAnchor),
            documentView.trailingAnchor.constraint(equalTo: scrollView.contentView.trailingAnchor),
            documentView.widthAnchor.constraint(equalTo: scrollView.contentView.widthAnchor),
            contentStack.topAnchor.constraint(equalTo: documentView.topAnchor, constant: 20),
            contentStack.leadingAnchor.constraint(equalTo: documentView.leadingAnchor, constant: 24),
            contentStack.trailingAnchor.constraint(equalTo: documentView.trailingAnchor, constant: -24),
            contentStack.bottomAnchor.constraint(equalTo: documentView.bottomAnchor, constant: -22)
        ])

        addPageHeader(to: contentStack)
        addFullWidth(makeAppearanceSection(), to: contentStack)
        addFullWidth(makeSeparator(), to: contentStack)
        addFullWidth(makeLyricsSection(), to: contentStack)
        addFullWidth(makeSeparator(), to: contentStack)
        addFullWidth(makePlaybackSection(), to: contentStack)
        addFullWidth(makeSeparator(), to: contentStack)
        addFullWidth(makeWindowSection(), to: contentStack)
        addFullWidth(makeSeparator(), to: contentStack)
        addFullWidth(makeStatusBarSection(), to: contentStack)
        addFullWidth(makeSeparator(), to: contentStack)
        addFullWidth(makePlaylistSection(), to: contentStack)
    }

    private func addPageHeader(to stack: NSStackView) {
        let titleLabel = NSTextField(labelWithString: "设置")
        titleLabel.font = .systemFont(ofSize: 20, weight: .bold)
        titleLabel.textColor = .labelColor

        let subtitleLabel = NSTextField(labelWithString: "外观、歌词、播放、窗口、状态栏与歌单管理 · \(SettingsModule.displayVersionText)")
        subtitleLabel.font = .systemFont(ofSize: 12, weight: .regular)
        subtitleLabel.textColor = .secondaryLabelColor

        let header = NSStackView(views: [titleLabel, subtitleLabel])
        header.orientation = .vertical
        header.alignment = .leading
        header.spacing = 2
        header.translatesAutoresizingMaskIntoConstraints = false
        addFullWidth(header, to: stack)
    }

    private func addFullWidth(_ view: NSView, to stack: NSStackView) {
        view.translatesAutoresizingMaskIntoConstraints = false
        stack.addArrangedSubview(view)
        view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
    }

    private func makeSeparator() -> NSBox {
        let box = NSBox()
        box.boxType = .separator
        box.translatesAutoresizingMaskIntoConstraints = false
        return box
    }

    private func makeSection(title: String, views: [NSView]) -> NSStackView {
        let header = NSTextField(labelWithString: title)
        header.font = .systemFont(ofSize: 12.5, weight: .semibold)
        header.textColor = .secondaryLabelColor

        let section = NSStackView()
        section.orientation = .vertical
        section.alignment = .leading
        section.spacing = 9
        section.translatesAutoresizingMaskIntoConstraints = false
        section.addArrangedSubview(header)

        for view in views {
            view.translatesAutoresizingMaskIntoConstraints = false
            section.addArrangedSubview(view)
            view.widthAnchor.constraint(equalTo: section.widthAnchor).isActive = true
        }
        return section
    }

    private func makeRow(_ labelText: String, controls: [NSView]) -> NSStackView {
        let label = NSTextField(labelWithString: labelText)
        label.font = .systemFont(ofSize: 13, weight: .regular)
        label.textColor = .labelColor
        label.translatesAutoresizingMaskIntoConstraints = false
        label.widthAnchor.constraint(equalToConstant: 136).isActive = true

        let row = NSStackView()
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 8
        row.translatesAutoresizingMaskIntoConstraints = false
        row.addArrangedSubview(label)
        for control in controls {
            control.translatesAutoresizingMaskIntoConstraints = false
            row.addArrangedSubview(control)
        }
        return row
    }

    private func makeHintLabel(_ text: String) -> NSTextField {
        let label = NSTextField(wrappingLabelWithString: text)
        label.font = .systemFont(ofSize: 11, weight: .regular)
        label.textColor = .secondaryLabelColor
        label.maximumNumberOfLines = 0
        label.preferredMaxLayoutWidth = 500
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return label
    }

    // MARK: - 各分区内容

    private func makeAppearanceSection() -> NSStackView {
        themePopUp.removeAllItems()
        for (index, preset) in AppTheme.presets.enumerated() {
            themePopUp.addItem(withTitle: preset.title)
            themePopUp.lastItem?.tag = index
        }
        themePopUp.addItem(withTitle: "自定义")
        themePopUp.lastItem?.tag = AppTheme.presets.count
        themePopUp.target = self
        themePopUp.action = #selector(themePresetChanged(_:))
        themePopUp.widthAnchor.constraint(equalToConstant: 120).isActive = true
        themePopUp.setAccessibilityLabel("主题色预设")

        colorWell.target = self
        colorWell.action = #selector(colorWellChanged(_:))
        colorWell.widthAnchor.constraint(equalToConstant: 46).isActive = true
        colorWell.heightAnchor.constraint(equalToConstant: 26).isActive = true
        colorWell.setAccessibilityLabel("自定义主题色")

        themeHexLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        themeHexLabel.textColor = .secondaryLabelColor
        themeHexLabel.setAccessibilityLabel("主题色十六进制值")

        let labels = ThemeUsageMode.allCases.map(\.title)
        themeUsageControl.segmentCount = labels.count
        for (index, title) in labels.enumerated() {
            themeUsageControl.setLabel(title, forSegment: index)
            themeUsageControl.setWidth(128, forSegment: index)
        }
        themeUsageControl.trackingMode = .selectOne
        themeUsageControl.target = self
        themeUsageControl.action = #selector(themeUsageModeChanged(_:))
        themeUsageControl.setAccessibilityLabel("主题色应用模式")
        themeUsageControl.toolTip = "选择主题色只做少量点缀（朴素），还是在更多界面区域使用主题色（丰富）"

        themeHintLabel.font = .systemFont(ofSize: 11, weight: .regular)
        themeHintLabel.textColor = .secondaryLabelColor
        themeHintLabel.maximumNumberOfLines = 0
        themeHintLabel.preferredMaxLayoutWidth = 500
        themeHintLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        return makeSection(title: "外观", views: [
            makeRow("主题色", controls: [themePopUp, colorWell, themeHexLabel]),
            makeRow("应用模式", controls: [themeUsageControl]),
            themeHintLabel
        ])
    }

    private func makeLyricsSection() -> NSStackView {
        offsetField.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        offsetField.alignment = .right
        offsetField.isEditable = true
        offsetField.isSelectable = true
        offsetField.isBezeled = true
        offsetField.bezelStyle = .squareBezel
        offsetField.delegate = self
        offsetField.target = self
        offsetField.action = #selector(offsetFieldCommitted(_:))
        offsetField.widthAnchor.constraint(equalToConstant: 84).isActive = true
        offsetField.setAccessibilityLabel("歌词偏移毫秒")
        offsetField.toolTip = "输入毫秒数后按回车；范围 -60000 到 60000"

        offsetStepper.minValue = -60_000
        offsetStepper.maxValue = 60_000
        offsetStepper.increment = 100
        offsetStepper.valueWraps = false
        offsetStepper.autorepeat = true
        offsetStepper.target = self
        offsetStepper.action = #selector(offsetStepperChanged(_:))
        offsetStepper.setAccessibilityLabel("歌词偏移步进")

        configureSmallButton(offsetMinusButton, title: "−100", action: #selector(offsetMinus100(_:)), width: 48)
        configureSmallButton(offsetPlusButton, title: "+100", action: #selector(offsetPlus100(_:)), width: 48)
        configureSmallButton(offsetResetButton, title: "归零", action: #selector(offsetReset(_:)), width: 48)

        let minWidth = SettingsModule.minLyricsPanelWidth
        let maxWidth = SettingsModule.maxLyricsPanelWidth
        let widthRangeText = "\(minWidth) 到 \(maxWidth)"

        lyricsWidthSlider.minValue = Double(minWidth)
        lyricsWidthSlider.maxValue = Double(maxWidth)
        lyricsWidthSlider.isContinuous = true
        lyricsWidthSlider.controlSize = .small
        lyricsWidthSlider.target = self
        lyricsWidthSlider.action = #selector(lyricsWidthSliderChanged(_:))
        lyricsWidthSlider.setAccessibilityLabel("歌词面板宽度滑块")
        lyricsWidthSlider.toolTip = "拖动即可实时调整主界面右侧歌词面板宽度（\(widthRangeText) 像素）"
        lyricsWidthSlider.widthAnchor.constraint(equalToConstant: 168).isActive = true

        lyricsWidthField.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        lyricsWidthField.alignment = .right
        lyricsWidthField.isEditable = true
        lyricsWidthField.isSelectable = true
        lyricsWidthField.isBezeled = true
        lyricsWidthField.bezelStyle = .squareBezel
        lyricsWidthField.delegate = self
        lyricsWidthField.target = self
        lyricsWidthField.action = #selector(lyricsWidthFieldCommitted(_:))
        lyricsWidthField.widthAnchor.constraint(equalToConstant: 56).isActive = true
        lyricsWidthField.setAccessibilityLabel("歌词面板宽度像素")
        lyricsWidthField.toolTip = "输入像素数后按回车；范围 \(widthRangeText)"

        let widthUnitLabel = NSTextField(labelWithString: "px")
        widthUnitLabel.font = .systemFont(ofSize: 12, weight: .regular)
        widthUnitLabel.textColor = .secondaryLabelColor

        configureSmallButton(
            lyricsWidthResetButton,
            title: "默认",
            action: #selector(lyricsWidthReset(_:)),
            width: 44
        )
        lyricsWidthResetButton.toolTip = "恢复默认宽度 \(SettingsModule.defaultLyricsPanelWidth) 像素"

        let hint = makeHintLabel("正值让歌词延后出现，负值让歌词提前出现（范围 ±60000 ms）。歌词面板宽度决定主界面右侧歌词区的像素宽度（\(widthRangeText) px），修改后立即生效并自动保存。")
        return makeSection(title: "歌词", views: [
            makeRow("歌词偏移（毫秒）", controls: [
                offsetField,
                offsetStepper,
                offsetMinusButton,
                offsetPlusButton,
                offsetResetButton
            ]),
            makeRow("歌词宽度（像素）", controls: [
                lyricsWidthSlider,
                lyricsWidthField,
                widthUnitLabel,
                lyricsWidthResetButton
            ]),
            hint
        ])
    }

    private func makePlaybackSection() -> NSStackView {
        repeatPopUp.removeAllItems()
        for mode in RepeatMode.allCases {
            repeatPopUp.addItem(withTitle: mode.title)
        }
        repeatPopUp.target = self
        repeatPopUp.action = #selector(repeatModeChanged(_:))
        repeatPopUp.widthAnchor.constraint(equalToConstant: 140).isActive = true
        repeatPopUp.setAccessibilityLabel("循环模式")

        let hint = makeHintLabel("循环模式只影响歌曲自然播放结束后的行为；手动上一首 / 下一首始终首尾循环。")
        return makeSection(title: "播放", views: [
            makeRow("循环模式", controls: [repeatPopUp]),
            hint
        ])
    }

    /// V1.4：左上角红色关闭按钮的行为设置。
    private func makeWindowSection() -> NSStackView {
        closeActionPopUp.removeAllItems()
        for action in WindowCloseAction.allCases {
            closeActionPopUp.addItem(withTitle: action.title)
        }
        closeActionPopUp.target = self
        closeActionPopUp.action = #selector(closeActionChanged(_:))
        closeActionPopUp.widthAnchor.constraint(equalToConstant: 232).isActive = true
        closeActionPopUp.setAccessibilityLabel("关闭主窗口时的行为")
        closeActionPopUp.toolTip = "设置点击主窗口左上角红色关闭按钮时的行为"

        let hint = makeHintLabel("挂在后台：点击红色关闭按钮只隐藏主窗口，播放、状态栏实时歌词与控制中心继续运行，可从菜单栏状态项或 Dock 图标重新打开；完全退出：关闭主窗口的同时退出 LyricBar。菜单“退出 LyricBar（⌘Q）”始终完全退出。")
        return makeSection(title: "窗口", views: [
            makeRow("关闭主窗口时", controls: [closeActionPopUp]),
            hint
        ])
    }

    private func makeStatusBarSection() -> NSStackView {
        statusSizePopUp.removeAllItems()
        for size in StatusBarTextSize.allCases {
            statusSizePopUp.addItem(withTitle: size.title)
        }
        statusSizePopUp.target = self
        statusSizePopUp.action = #selector(statusStyleChanged(_:))
        statusSizePopUp.widthAnchor.constraint(equalToConstant: 100).isActive = true
        statusSizePopUp.setAccessibilityLabel("状态栏文字大小")

        statusCharsPopUp.removeAllItems()
        for count in StatusBarStyle.allowedCharacterCounts {
            statusCharsPopUp.addItem(withTitle: "\(count) 个字")
        }
        statusCharsPopUp.target = self
        statusCharsPopUp.action = #selector(statusStyleChanged(_:))
        statusCharsPopUp.widthAnchor.constraint(equalToConstant: 100).isActive = true
        statusCharsPopUp.setAccessibilityLabel("状态栏最大显示字数")

        let labels = StatusBarOverflowMode.allCases.map(\.title)
        statusOverflowControl.segmentCount = labels.count
        for (index, title) in labels.enumerated() {
            statusOverflowControl.setLabel(title, forSegment: index)
            statusOverflowControl.setWidth(96, forSegment: index)
        }
        statusOverflowControl.trackingMode = .selectOne
        statusOverflowControl.target = self
        statusOverflowControl.action = #selector(statusStyleChanged(_:))
        statusOverflowControl.setAccessibilityLabel("状态栏超长处理方式")

        statusPreviewLabel.font = .systemFont(ofSize: 12, weight: .medium)
        statusPreviewLabel.textColor = .labelColor
        statusPreviewLabel.lineBreakMode = .byTruncatingTail
        statusPreviewLabel.maximumNumberOfLines = 1
        statusPreviewLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        statusHintLabel.font = .systemFont(ofSize: 11, weight: .regular)
        statusHintLabel.textColor = .secondaryLabelColor
        statusHintLabel.maximumNumberOfLines = 0
        statusHintLabel.preferredMaxLayoutWidth = 500
        statusHintLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        return makeSection(title: "状态栏", views: [
            makeRow("文字大小", controls: [statusSizePopUp]),
            makeRow("最多显示", controls: [statusCharsPopUp]),
            makeRow("超长处理", controls: [statusOverflowControl]),
            statusPreviewLabel,
            statusHintLabel
        ])
    }

    private func makePlaylistSection() -> NSStackView {
        playlistInfoLabel.font = .systemFont(ofSize: 12.5, weight: .medium)
        playlistInfoLabel.textColor = .labelColor
        playlistInfoLabel.lineBreakMode = .byTruncatingTail
        playlistInfoLabel.maximumNumberOfLines = 1
        playlistInfoLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        configureSmallButton(addFilesButton, title: "添加歌曲…", action: #selector(addFilesClicked(_:)), width: nil)
        configureSmallButton(importFolderButton, title: "导入文件夹…", action: #selector(importFolderClicked(_:)), width: nil)
        configureSmallButton(removeSelectedButton, title: "移除所选…", action: #selector(removeSelectedClicked(_:)), width: nil)
        configureSmallButton(clearPlaylistButton, title: "清空歌单…", action: #selector(clearPlaylistClicked(_:)), width: nil)

        let buttonRow = NSStackView(views: [
            addFilesButton,
            importFolderButton,
            removeSelectedButton,
            clearPlaylistButton
        ])
        buttonRow.orientation = .horizontal
        buttonRow.alignment = .centerY
        buttonRow.spacing = 8

        autoRestoreCheck.setButtonType(.switch)
        autoRestoreCheck.title = "启动时自动恢复上次歌单"
        autoRestoreCheck.font = .systemFont(ofSize: 12.5)
        autoRestoreCheck.target = self
        autoRestoreCheck.action = #selector(autoRestoreChanged(_:))

        appendImportCheck.setButtonType(.switch)
        appendImportCheck.title = "导入文件夹时追加到当前歌单（不替换）"
        appendImportCheck.font = .systemFont(ofSize: 12.5)
        appendImportCheck.target = self
        appendImportCheck.action = #selector(appendImportChanged(_:))

        let hint = makeHintLabel("添加歌曲支持 mp3、flac、m4a，可多选；导入文件夹可替换或追加；移除 / 清空只影响歌单列表，不会删除本地音频文件。")
        return makeSection(title: "歌单", views: [
            playlistInfoLabel,
            buttonRow,
            autoRestoreCheck,
            appendImportCheck,
            hint
        ])
    }

    private func configureSmallButton(_ button: NSButton, title: String, action: Selector, width: CGFloat?) {
        button.title = title
        button.bezelStyle = .rounded
        button.controlSize = .regular
        button.font = .systemFont(ofSize: 12.5)
        button.target = self
        button.action = action
        if let width {
            button.widthAnchor.constraint(equalToConstant: width).isActive = true
        }
    }

    // MARK: - 通知同步

    private func registerNotifications() {
        let center = NotificationCenter.default

        observers.append(center.addObserver(
            forName: .lyricsOffsetDidChange,
            object: settings.lyrics,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.refreshOffsetControls() }
        })

        observers.append(center.addObserver(
            forName: .playbackRepeatModeDidChange,
            object: settings.playback,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.refreshRepeatControls() }
        })

        observers.append(center.addObserver(
            forName: .playlistDidChange,
            object: settings.playlist,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.refreshPlaylistControls() }
        })

        observers.append(center.addObserver(
            forName: .settingsThemeDidChange,
            object: settings,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.refreshThemeControls() }
        })

        observers.append(center.addObserver(
            forName: .settingsThemeUsageDidChange,
            object: settings,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.refreshThemeControls() }
        })

        observers.append(center.addObserver(
            forName: .statusBarStyleDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.refreshStatusControls() }
        })

        observers.append(center.addObserver(
            forName: .settingsLyricsWidthDidChange,
            object: settings,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.refreshLyricsWidthControls() }
        })
    }

    // MARK: - 刷新界面

    private func refreshAll() {
        refreshThemeControls()
        refreshOffsetControls()
        refreshLyricsWidthControls()
        refreshRepeatControls()
        refreshWindowControls()
        refreshStatusControls()
        refreshPlaylistControls()
    }

    private func refreshThemeControls() {
        colorWell.color = settings.themeColor
        themeHexLabel.stringValue = settings.themeColorHex

        if let preset = AppTheme.matchingPreset(for: settings.themeColor),
           let index = AppTheme.presets.firstIndex(where: { $0.hex == preset.hex }) {
            themePopUp.selectItem(at: index)
        } else {
            themePopUp.selectItem(at: AppTheme.presets.count)
        }

        if let usageIndex = ThemeUsageMode.allCases.firstIndex(of: settings.themeUsageMode) {
            themeUsageControl.selectedSegment = usageIndex
        }
        themeHintLabel.stringValue = "当前模式：\(settings.themeUsageMode.title)。\(settings.themeUsageMode.summary) 可在预设与颜色面板中自由选择主题色。"
    }

    private func refreshWindowControls() {
        if let index = WindowCloseAction.allCases.firstIndex(of: settings.windowCloseAction) {
            closeActionPopUp.selectItem(at: index)
        }
    }

    private func refreshOffsetControls() {
        let milliseconds = settings.lyrics.offsetMilliseconds
        offsetField.stringValue = "\(milliseconds)"
        offsetStepper.integerValue = milliseconds
        offsetField.toolTip = "当前 \(milliseconds) ms；正值延后，负值提前；范围 ±60000 ms"
    }

    private func refreshLyricsWidthControls() {
        let width = settings.lyricsPanelWidth
        lyricsWidthSlider.integerValue = width
        if lyricsWidthField.currentEditor() == nil {
            lyricsWidthField.stringValue = "\(width)"
        }
        lyricsWidthField.toolTip = "当前 \(width) px；范围 \(SettingsModule.minLyricsPanelWidth) 到 \(SettingsModule.maxLyricsPanelWidth) px"
    }

    private func refreshRepeatControls() {
        let mode = settings.playback.repeatMode
        if let index = RepeatMode.allCases.firstIndex(of: mode) {
            repeatPopUp.selectItem(at: index)
        }
    }

    private func refreshStatusControls() {
        let style = settings.statusBarStyle
        if let sizeIndex = StatusBarTextSize.allCases.firstIndex(of: style.textSize) {
            statusSizePopUp.selectItem(at: sizeIndex)
        }
        if let countIndex = StatusBarStyle.allowedCharacterCounts.firstIndex(of: style.maxCharacters) {
            statusCharsPopUp.selectItem(at: countIndex)
        } else {
            // 存储值不在预设档位时回落到默认 12 个字。
            statusCharsPopUp.selectItem(at: 1)
        }
        if let overflowIndex = StatusBarOverflowMode.allCases.firstIndex(of: style.overflowMode) {
            statusOverflowControl.selectedSegment = overflowIndex
        }

        let sample = "风把旧歌轻轻翻开，夜色落在窗台"
        let preview = StatusBarTextFormatter.displayText(for: sample, style: style, scrollOffset: 0)
        statusPreviewLabel.stringValue = "状态栏预览：\(preview)"
        if style.overflowMode == .truncate {
            statusHintLabel.stringValue = "超长时保留前 \(max(4, style.maxCharacters) - 1) 个字符并追加“…”。"
        } else {
            statusHintLabel.stringValue = "超长时在状态栏内每 0.4 秒向左滚动 1 个字符，循环显示。"
        }
    }

    private func refreshPlaylistControls() {
        playlistInfoLabel.stringValue = settings.playlistSummary
        autoRestoreCheck.state = settings.autoRestorePlaylist ? .on : .off
        appendImportCheck.state = settings.appendFolderOnImport ? .on : .off
        let hasTracks = !settings.playlist.tracks.isEmpty
        removeSelectedButton.isEnabled = hasTracks
        clearPlaylistButton.isEnabled = hasTracks
        addFilesButton.isEnabled = true
        importFolderButton.isEnabled = true
    }

    // MARK: - 动作：外观

    @objc private func themePresetChanged(_ sender: NSPopUpButton) {
        let index = sender.indexOfSelectedItem
        guard AppTheme.presets.indices.contains(index) else {
            // 选中“自定义”时只等待用户操作颜色控件，不改变当前颜色。
            return
        }
        settings.setThemeColor(AppTheme.presets[index].color)
    }

    @objc private func colorWellChanged(_ sender: NSColorWell) {
        settings.setThemeColor(sender.color)
    }

    @objc private func themeUsageModeChanged(_ sender: NSSegmentedControl) {
        let index = sender.selectedSegment
        guard ThemeUsageMode.allCases.indices.contains(index) else { return }
        settings.setThemeUsageMode(ThemeUsageMode.allCases[index])
        refreshThemeControls()
    }

    // MARK: - 动作：窗口关闭行为

    @objc private func closeActionChanged(_ sender: NSPopUpButton) {
        let index = sender.indexOfSelectedItem
        guard WindowCloseAction.allCases.indices.contains(index) else { return }
        settings.windowCloseAction = WindowCloseAction.allCases[index]
        refreshWindowControls()
    }

    // MARK: - 动作：歌词偏移

    @objc private func offsetFieldCommitted(_ sender: Any?) {
        commitOffsetField()
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        guard let field = obj.object as? NSTextField else { return }
        if field === offsetField {
            commitOffsetField()
        } else if field === lyricsWidthField {
            commitLyricsWidthField()
        }
    }

    private func commitOffsetField() {
        let text = offsetField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if let value = Int(text) {
            settings.lyrics.setOffset(milliseconds: value)
        }
        // 无论输入是否合法都回写当前生效值（非法输入恢复，超范围显示钳制后的值）。
        refreshOffsetControls()
    }

    @objc private func offsetStepperChanged(_ sender: NSStepper) {
        settings.lyrics.setOffset(milliseconds: sender.integerValue)
    }

    @objc private func offsetMinus100(_ sender: Any?) {
        settings.lyrics.adjustOffset(by: -100)
    }

    @objc private func offsetPlus100(_ sender: Any?) {
        settings.lyrics.adjustOffset(by: 100)
    }

    @objc private func offsetReset(_ sender: Any?) {
        settings.lyrics.setOffset(milliseconds: 0)
    }

    // MARK: - 动作：歌词面板宽度

    @objc private func lyricsWidthSliderChanged(_ sender: NSSlider) {
        let width = SettingsModule.clampLyricsPanelWidth(Int(sender.doubleValue.rounded()))
        settings.lyricsPanelWidth = width
        lyricsWidthField.stringValue = "\(width)"
    }

    @objc private func lyricsWidthFieldCommitted(_ sender: Any?) {
        commitLyricsWidthField()
    }

    private func commitLyricsWidthField() {
        let text = lyricsWidthField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if let value = Int(text) {
            settings.lyricsPanelWidth = value
        }
        // 非法输入恢复当前生效值，超范围值显示钳制后的结果。
        refreshLyricsWidthControls()
    }

    @objc private func lyricsWidthReset(_ sender: Any?) {
        settings.lyricsPanelWidth = SettingsModule.defaultLyricsPanelWidth
        refreshLyricsWidthControls()
    }

    // MARK: - 动作：播放

    @objc private func repeatModeChanged(_ sender: NSPopUpButton) {
        let index = sender.indexOfSelectedItem
        guard RepeatMode.allCases.indices.contains(index) else { return }
        settings.playback.setRepeatMode(RepeatMode.allCases[index])
    }

    // MARK: - 动作：状态栏样式

    @objc private func statusStyleChanged(_ sender: Any?) {
        var style = settings.statusBarStyle

        let sizeIndex = statusSizePopUp.indexOfSelectedItem
        if StatusBarTextSize.allCases.indices.contains(sizeIndex) {
            style.textSize = StatusBarTextSize.allCases[sizeIndex]
        }

        let countIndex = statusCharsPopUp.indexOfSelectedItem
        if StatusBarStyle.allowedCharacterCounts.indices.contains(countIndex) {
            style.maxCharacters = StatusBarStyle.allowedCharacterCounts[countIndex]
        }

        let overflowIndex = statusOverflowControl.selectedSegment
        if StatusBarOverflowMode.allCases.indices.contains(overflowIndex) {
            style.overflowMode = StatusBarOverflowMode.allCases[overflowIndex]
        }

        settings.statusBarStyle = style
        refreshStatusControls()
    }

    // MARK: - 动作：歌单

    @objc private func addFilesClicked(_ sender: Any?) {
        window?.close()
        settings.onAddFiles?()
    }

    @objc private func importFolderClicked(_ sender: Any?) {
        window?.close()
        settings.onImportFolder?()
    }

    @objc private func removeSelectedClicked(_ sender: Any?) {
        window?.close()
        settings.onRemoveSelectedTrack?()
    }

    @objc private func clearPlaylistClicked(_ sender: Any?) {
        window?.close()
        settings.onClearPlaylist?()
    }

    @objc private func autoRestoreChanged(_ sender: NSButton) {
        settings.autoRestorePlaylist = sender.state == .on
    }

    @objc private func appendImportChanged(_ sender: NSButton) {
        settings.appendFolderOnImport = sender.state == .on
    }

    // 关闭设置窗口不退出应用，只是隐藏；窗口控制器由 SettingsModule 持有，下次可再次显示。
    func windowWillClose(_ notification: Notification) {
        // 无需额外处理。
    }

    deinit {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
    }
}
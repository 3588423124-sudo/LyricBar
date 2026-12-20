//
//  MainViewController.swift
//  LyricBar
//
//  职责：主界面控制器与模块协调者。
//  V1.6：顶部导入栏与底部自绘播放栏已移除，播放控制全部迁入原生 NSToolbar（MainToolbarController）；
//  V1.7：新增左侧歌单库侧边栏（NSVisualEffectView + NSTableView.sourceList），支持新建/重命名/删除/切换歌单，
//  以及导入文件夹或文件到新建歌单/已有歌单；展开沉浸页改为 Apple Music 风格连续位移动画。
//

import Cocoa
import UniformTypeIdentifiers

/// 歌单列表 NSTableView 子类：支持按 Delete / Forward Delete 移除选中歌曲。
final class PlaylistTableView: NSTableView {
    var onDeleteKey: (() -> Void)?

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 51 || event.keyCode == 117 { // 51 = Delete，117 = Forward Delete
            onDeleteKey?()
            return
        }
        super.keyDown(with: event)
    }
}

@MainActor
final class MainViewController: NSViewController {
    // MARK: - 模块依赖

    private var playlistModule: PlaylistModule?
    private var playbackModule: PlaybackModule?
    private var lyricsModule: LyricsModule?
    private var settingsModule: SettingsModule?
    private var observers: [NSObjectProtocol] = []

    // MARK: - 视图

    // V1.6：底部状态摘要栏（代替旧顶部自绘标题栏），使用系统材质与原生标签。
    private let windowBackdropView = NSVisualEffectView()
    private let footerBar = NSVisualEffectView()
    private let summaryLabel = NSTextField(labelWithString: "离线本地音乐 · 选择一个文件夹开始")
    private let footerRightLabel = NSTextField(labelWithString: "离线本地音乐")

    // V1.7：左侧歌单库侧边栏（系统侧边栏材质 + sourceList 样式原生 NSTableView）。
    private let sidebarContainer = NSVisualEffectView()
    private let sidebarScrollView = NSScrollView()
    private let sidebarTableView = NSTableView()
    private let sidebarAddButton = NSButton(frame: .zero)
    private let sidebarRenameButton = NSButton(frame: .zero)
    private let sidebarDeleteButton = NSButton(frame: .zero)
    private let sidebarImportButton = NSButton(frame: .zero)

    private let playlistContainer = NSView()
    private let playlistScrollView = NSScrollView()
    private let playlistTableView = PlaylistTableView()
    private let emptyStateView = NSView()
    private let emptyIconView = NSImageView()
    private let emptySelectButton = NSButton(frame: .zero)
    private let emptyAddButton = NSButton(frame: .zero)
    private let scanningStateView = NSView()
    private let scanningSpinner = NSProgressIndicator()
    private let scanningLabel = NSTextField(labelWithString: "正在扫描音乐文件…")

    private let lyricsPanel = LyricsPanelView()
    /// V1.2：全窗口沉浸播放视图，默认隐藏，覆盖在主界面之上，不做成 Tab 页。
    private let nowPlayingView = NowPlayingView()
    private var lyricsPanelWidthConstraint: NSLayoutConstraint?

    // MARK: - 状态

    private var isImporting = false
    private var isSyncingSelection = false
    private var isSyncingSidebarSelection = false
    private var isSwitchingPlaylist = false
    private var contextMenuRow: Int?
    /// V1.7：导入选项面板（NSAlert + 原生控件），需要强引用直到 sheet 回调结束。
    private var importOptionsSheet: ImportOptionsSheet?
    /// V1.3：沉浸页缩放展开/收起动画进行中，防止过渡期间重复触发。
    private var isNowPlayingTransitioning = false
    /// V1.4：当前主题色使用模式，供仅传颜色的旧入口沿用。
    private var currentThemeUsageMode: ThemeUsageMode = .subtle
    /// V1.6：已绑定回调的主窗口工具栏控制器。
    private weak var boundToolbarController: MainToolbarController?

    private var playlistTracks: [Track] {
        playlistModule?.tracks ?? []
    }

    private enum ColumnID {
        static let index = NSUserInterfaceItemIdentifier("index")
        static let title = NSUserInterfaceItemIdentifier("title")
        static let artist = NSUserInterfaceItemIdentifier("artist")
        static let album = NSUserInterfaceItemIdentifier("album")
        static let format = NSUserInterfaceItemIdentifier("format")
        static let duration = NSUserInterfaceItemIdentifier("duration")
    }

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()
        configureLayout()
    }

    /// V1.6：视图进入窗口后补绑一次工具栏，确保 storyboard 加载顺序变化时仍可拿到窗口控制器。
    override func viewDidAppear() {
        super.viewDidAppear()
        bindToolbarIfNeeded()
        updateHeaderSummary()
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        layoutPlaylistColumns()
    }

    /// V1.7：按歌单区域实际宽度分配列宽：序号/格式/时长固定，标题/歌手/专辑按 40% / 20% / 剩余 自适应。
    private func layoutPlaylistColumns() {
        guard isViewLoaded else { return }
        let available = playlistScrollView.contentView.bounds.width
        guard available > 120 else { return }

        let fixedWidth: CGFloat = 30 + 40 + 50
        let flexible = max(available - fixedWidth - 2, 180)
        let titleWidth = max(100, floor(flexible * 0.40))
        let artistWidth = max(56, floor(flexible * 0.20))
        let albumWidth = max(60, flexible - titleWidth - artistWidth)

        let widths: [NSUserInterfaceItemIdentifier: CGFloat] = [
            ColumnID.index: 30,
            ColumnID.title: titleWidth,
            ColumnID.artist: artistWidth,
            ColumnID.album: albumWidth,
            ColumnID.format: 40,
            ColumnID.duration: 50
        ]
        for (identifier, width) in widths {
            if let column = playlistTableView.tableColumn(withIdentifier: identifier),
               abs(column.width - width) > 0.5 {
                column.width = width
            }
        }
    }

    /// AppDelegate 在模块 bootstrap 完成后调用，注入四个模块并恢复上次歌单。
    func configure(
        playlist: PlaylistModule,
        playback: PlaybackModule,
        lyrics: LyricsModule,
        settings: SettingsModule
    ) {
        self.playlistModule = playlist
        self.playbackModule = playback
        self.lyricsModule = lyrics
        self.settingsModule = settings

        // macOS 13 没有 loadViewIfNeeded()，直接访问 view 触发布局加载。
        _ = view
        // V1.7：全新配置时先在内存中放一个默认歌单，让侧边栏与主界面立即有归属。
        _ = playlist.ensureDefaultPlaylist(persisting: false)
        removeObservers()
        registerNotifications()
        bindPlayerCallbacks()
        bindToolbarIfNeeded()
        syncInitialState()
        applyTheme(settings.themeColor, mode: settings.themeUsageMode)
        applyLyricsPanelWidth(settings.lyricsPanelWidth)
        refreshPlaylistUI()
        restoreLastPlaylistIfNeeded()
    }

    // MARK: - 界面搭建

    private func configureLayout() {
        configureWindowBackdrop()
        configureSidebar()
        configurePlaylistArea()
        configureFooterBar()

        let footerSeparator = makeSeparator()
        let sidebarSeparator = makeSeparator()
        let lyricsSeparator = makeSeparator()

        view.addSubview(sidebarContainer)
        view.addSubview(sidebarSeparator)
        view.addSubview(playlistContainer)
        view.addSubview(lyricsSeparator)
        view.addSubview(lyricsPanel)
        view.addSubview(footerSeparator)
        view.addSubview(footerBar)
        view.addSubview(nowPlayingView)

        let initialLyricsWidth = CGFloat(settingsModule?.lyricsPanelWidth ?? SettingsModule.defaultLyricsPanelWidth)
        let widthConstraint = lyricsPanel.widthAnchor.constraint(equalToConstant: initialLyricsWidth)
        widthConstraint.priority = NSLayoutConstraint.Priority(750)
        lyricsPanelWidthConstraint = widthConstraint

        NSLayoutConstraint.activate([
            footerBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            footerBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            footerBar.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            footerBar.heightAnchor.constraint(equalToConstant: 26),

            footerSeparator.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            footerSeparator.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            footerSeparator.bottomAnchor.constraint(equalTo: footerBar.topAnchor),
            footerSeparator.heightAnchor.constraint(equalToConstant: 1),

            // V1.6：窗口使用 fullSizeContentView；主界面内容从安全区（工具栏下方）开始，沉浸页仍覆盖整窗。
            lyricsPanel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            lyricsPanel.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            lyricsPanel.bottomAnchor.constraint(equalTo: footerSeparator.topAnchor),
            widthConstraint,

            // V1.7：左侧歌单库侧边栏（188pt 固定宽）+ 中间曲目表 + 右侧歌词面板。
            sidebarContainer.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            sidebarContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sidebarContainer.bottomAnchor.constraint(equalTo: footerSeparator.topAnchor),
            sidebarContainer.widthAnchor.constraint(equalToConstant: 188),

            sidebarSeparator.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            sidebarSeparator.bottomAnchor.constraint(equalTo: footerSeparator.topAnchor),
            sidebarSeparator.leadingAnchor.constraint(equalTo: sidebarContainer.trailingAnchor),
            sidebarSeparator.widthAnchor.constraint(equalToConstant: 1),

            playlistContainer.widthAnchor.constraint(greaterThanOrEqualToConstant: 240),

            lyricsSeparator.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            lyricsSeparator.bottomAnchor.constraint(equalTo: footerSeparator.topAnchor),
            lyricsSeparator.trailingAnchor.constraint(equalTo: lyricsPanel.leadingAnchor),
            lyricsSeparator.widthAnchor.constraint(equalToConstant: 1),

            playlistContainer.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            playlistContainer.leadingAnchor.constraint(equalTo: sidebarSeparator.trailingAnchor),
            playlistContainer.trailingAnchor.constraint(equalTo: lyricsSeparator.leadingAnchor),
            playlistContainer.bottomAnchor.constraint(equalTo: footerSeparator.topAnchor),

            nowPlayingView.topAnchor.constraint(equalTo: view.topAnchor),
            nowPlayingView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            nowPlayingView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            nowPlayingView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        nowPlayingView.isHidden = true
        updateImportStateUI()
        updateHeaderSummary()
    }

    /// V1.7：整窗轻量毛玻璃背景（NSVisualEffectView + behindWindow，由系统合成器绘制，几乎不占 CPU）。
    /// 主界面的曲目表、歌词面板保持透明，底色只由这一层统一提供，透出桌面一点点。
    private func configureWindowBackdrop() {
        windowBackdropView.translatesAutoresizingMaskIntoConstraints = false
        windowBackdropView.material = .underWindowBackground
        windowBackdropView.blendingMode = .behindWindow
        windowBackdropView.state = .followsWindowActiveState
        view.addSubview(windowBackdropView)
        NSLayoutConstraint.activate([
            windowBackdropView.topAnchor.constraint(equalTo: view.topAnchor),
            windowBackdropView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            windowBackdropView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            windowBackdropView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    /// V1.7：左侧歌单库侧边栏：系统侧边栏材质 + 标准 sourceList 样式 NSTableView + 底部原生图标按钮。
    private func configureSidebar() {
        sidebarContainer.translatesAutoresizingMaskIntoConstraints = false
        sidebarContainer.material = .sidebar
        sidebarContainer.blendingMode = .behindWindow
        sidebarContainer.state = .followsWindowActiveState

        let sidebarColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("playlistSidebar"))
        sidebarColumn.title = ""
        sidebarColumn.width = 180
        sidebarColumn.minWidth = 120
        sidebarColumn.maxWidth = 320
        sidebarColumn.resizingMask = [.autoresizingMask, .userResizingMask]
        sidebarTableView.addTableColumn(sidebarColumn)

        sidebarTableView.dataSource = self
        sidebarTableView.delegate = self
        sidebarTableView.headerView = nil
        sidebarTableView.style = .sourceList
        sidebarTableView.rowHeight = 30
        sidebarTableView.intercellSpacing = NSSize(width: 0, height: 2)
        sidebarTableView.backgroundColor = .clear
        sidebarTableView.selectionHighlightStyle = .regular
        sidebarTableView.allowsMultipleSelection = false
        sidebarTableView.allowsEmptySelection = false
        sidebarTableView.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        sidebarTableView.identifier = NSUserInterfaceItemIdentifier("playlistSidebarTableView")
        sidebarTableView.setAccessibilityLabel("歌单库")
        sidebarTableView.autoresizingMask = [.width]

        sidebarScrollView.translatesAutoresizingMaskIntoConstraints = false
        sidebarScrollView.documentView = sidebarTableView
        sidebarScrollView.hasVerticalScroller = true
        sidebarScrollView.autohidesScrollers = true
        sidebarScrollView.hasHorizontalScroller = false
        sidebarScrollView.drawsBackground = false
        sidebarScrollView.backgroundColor = .clear
        sidebarScrollView.borderType = .noBorder

        configureSidebarButton(
            sidebarAddButton,
            symbol: "plus",
            label: "新建歌单",
            action: #selector(createPlaylistClicked)
        )
        configureSidebarButton(
            sidebarRenameButton,
            symbol: "pencil",
            label: "重命名歌单",
            action: #selector(renamePlaylistClicked)
        )
        configureSidebarButton(
            sidebarDeleteButton,
            symbol: "minus",
            label: "删除歌单",
            action: #selector(deletePlaylistClicked)
        )
        configureSidebarButton(
            sidebarImportButton,
            symbol: "square.and.arrow.down",
            label: "导入音乐到歌单…",
            action: #selector(sidebarImportClicked)
        )

        let buttonStack = NSStackView(views: [
            sidebarAddButton,
            sidebarRenameButton,
            sidebarDeleteButton,
            sidebarImportButton
        ])
        buttonStack.translatesAutoresizingMaskIntoConstraints = false
        buttonStack.orientation = .horizontal
        buttonStack.alignment = .centerY
        buttonStack.spacing = 6

        sidebarContainer.addSubview(sidebarScrollView)
        sidebarContainer.addSubview(buttonStack)

        NSLayoutConstraint.activate([
            sidebarScrollView.topAnchor.constraint(equalTo: sidebarContainer.topAnchor, constant: 4),
            sidebarScrollView.leadingAnchor.constraint(equalTo: sidebarContainer.leadingAnchor),
            sidebarScrollView.trailingAnchor.constraint(equalTo: sidebarContainer.trailingAnchor, constant: -8),
            sidebarScrollView.bottomAnchor.constraint(equalTo: buttonStack.topAnchor, constant: -6),

            buttonStack.leadingAnchor.constraint(equalTo: sidebarContainer.leadingAnchor, constant: 8),
            buttonStack.trailingAnchor.constraint(lessThanOrEqualTo: sidebarContainer.trailingAnchor, constant: -8),
            buttonStack.bottomAnchor.constraint(equalTo: sidebarContainer.bottomAnchor, constant: -6),
            buttonStack.heightAnchor.constraint(equalToConstant: 24)
        ])
    }

    /// 侧边栏底部按钮：原生无边框 NSButton + SF Symbol，是 Finder / 音乐 App 侧边栏底部的标准图标按钮形态。
    private func configureSidebarButton(
        _ button: NSButton,
        symbol: String,
        label: String,
        action: Selector
    ) {
        button.translatesAutoresizingMaskIntoConstraints = false
        button.isBordered = false
        button.bezelStyle = .regularSquare
        button.imagePosition = .imageOnly
        button.imageScaling = .scaleProportionallyDown
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 13, weight: .medium))
        button.contentTintColor = .secondaryLabelColor
        button.target = self
        button.action = action
        button.toolTip = label
        button.setAccessibilityLabel(label)
        button.widthAnchor.constraint(equalToConstant: 26).isActive = true
        button.heightAnchor.constraint(equalToConstant: 24).isActive = true
    }

    /// V1.6：底部状态摘要栏（原生毛玻璃材质 + 系统动态色文字），风格参考音乐管理器的底部统计栏。
    private func configureFooterBar() {
        footerBar.translatesAutoresizingMaskIntoConstraints = false
        footerBar.material = .headerView
        footerBar.blendingMode = .withinWindow
        footerBar.state = .followsWindowActiveState

        summaryLabel.translatesAutoresizingMaskIntoConstraints = false
        summaryLabel.font = .systemFont(ofSize: 11, weight: .regular)
        summaryLabel.textColor = .secondaryLabelColor
        summaryLabel.lineBreakMode = .byTruncatingTail
        summaryLabel.maximumNumberOfLines = 1
        summaryLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        footerRightLabel.translatesAutoresizingMaskIntoConstraints = false
        footerRightLabel.font = .systemFont(ofSize: 11, weight: .regular)
        footerRightLabel.textColor = .tertiaryLabelColor
        footerRightLabel.alignment = .right
        footerRightLabel.lineBreakMode = .byTruncatingTail
        footerRightLabel.maximumNumberOfLines = 1
        footerRightLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        footerRightLabel.setContentHuggingPriority(.required, for: .horizontal)

        footerBar.addSubview(summaryLabel)
        footerBar.addSubview(footerRightLabel)

        NSLayoutConstraint.activate([
            summaryLabel.leadingAnchor.constraint(equalTo: footerBar.leadingAnchor, constant: 12),
            summaryLabel.centerYAnchor.constraint(equalTo: footerBar.centerYAnchor),
            summaryLabel.trailingAnchor.constraint(lessThanOrEqualTo: footerRightLabel.leadingAnchor, constant: -12),

            footerRightLabel.trailingAnchor.constraint(equalTo: footerBar.trailingAnchor, constant: -12),
            footerRightLabel.centerYAnchor.constraint(equalTo: footerBar.centerYAnchor)
        ])
    }

    private func configurePlaylistArea() {
        playlistContainer.translatesAutoresizingMaskIntoConstraints = false

        // V1.6：参考原生音乐管理器的密集列表：序号 / 标题 / 歌手 / 专辑 / 格式 / 时长。
        // 序号、格式、时长为固定窄列；标题、歌手、专辑随窗口宽度自适应。
        // V1.7：列宽改由 layoutPlaylistColumns() 按实际可用宽度分配，固定列（序号/格式/时长）不再被压缩。
        let indexColumn = NSTableColumn(identifier: ColumnID.index)
        indexColumn.title = "#"
        indexColumn.width = 30
        indexColumn.minWidth = 30
        indexColumn.maxWidth = 30
        indexColumn.resizingMask = []

        let titleColumn = NSTableColumn(identifier: ColumnID.title)
        titleColumn.title = "标题"
        titleColumn.width = 160
        titleColumn.minWidth = 100
        titleColumn.maxWidth = 1000
        titleColumn.resizingMask = []

        let artistColumn = NSTableColumn(identifier: ColumnID.artist)
        artistColumn.title = "歌手"
        artistColumn.width = 86
        artistColumn.minWidth = 56
        artistColumn.maxWidth = 500
        artistColumn.resizingMask = []

        let albumColumn = NSTableColumn(identifier: ColumnID.album)
        albumColumn.title = "专辑"
        albumColumn.width = 100
        albumColumn.minWidth = 60
        albumColumn.maxWidth = 500
        albumColumn.resizingMask = []

        let formatColumn = NSTableColumn(identifier: ColumnID.format)
        formatColumn.title = "格式"
        formatColumn.width = 40
        formatColumn.minWidth = 40
        formatColumn.maxWidth = 40
        formatColumn.resizingMask = []

        let durationColumn = NSTableColumn(identifier: ColumnID.duration)
        durationColumn.title = "时长"
        durationColumn.width = 50
        durationColumn.minWidth = 50
        durationColumn.maxWidth = 50
        durationColumn.resizingMask = []

        [indexColumn, titleColumn, artistColumn, albumColumn, formatColumn, durationColumn].forEach {
            playlistTableView.addTableColumn($0)
        }

        playlistTableView.dataSource = self
        playlistTableView.delegate = self
        playlistTableView.headerView = NSTableHeaderView()
        playlistTableView.rowHeight = 30
        playlistTableView.intercellSpacing = NSSize(width: 0, height: 0)
        playlistTableView.usesAlternatingRowBackgroundColors = false
        playlistTableView.allowsMultipleSelection = false
        playlistTableView.allowsEmptySelection = true
        playlistTableView.allowsColumnReordering = false
        playlistTableView.allowsColumnResizing = false
        playlistTableView.columnAutoresizingStyle = .noColumnAutoresizing
        playlistTableView.style = .fullWidth
        playlistTableView.gridStyleMask = [.solidHorizontalGridLineMask]
        playlistTableView.gridColor = .separatorColor
        playlistTableView.backgroundColor = .clear
        playlistTableView.identifier = NSUserInterfaceItemIdentifier("playlistTableView")
        playlistTableView.setAccessibilityLabel("歌单列表")
        playlistTableView.autoresizingMask = [.width]
        playlistTableView.onDeleteKey = { [weak self] in
            self?.removeSelectedPlaylistTrack()
        }

        // 右键菜单：播放 / 在访达中显示 / 从歌单移除（由 NSMenuDelegate 动态更新可用状态）。
        let contextMenu = NSMenu()
        contextMenu.autoenablesItems = false
        contextMenu.delegate = self
        playlistTableView.menu = contextMenu

        playlistScrollView.translatesAutoresizingMaskIntoConstraints = false
        playlistScrollView.documentView = playlistTableView
        playlistScrollView.hasVerticalScroller = true
        playlistScrollView.autohidesScrollers = true
        playlistScrollView.hasHorizontalScroller = false
        playlistScrollView.drawsBackground = false
        playlistScrollView.backgroundColor = .clear
        playlistScrollView.borderType = .noBorder

        // 空歌单提示
        emptyIconView.translatesAutoresizingMaskIntoConstraints = false
        emptyIconView.image = NSImage(
            systemSymbolName: "music.note.list",
            accessibilityDescription: nil
        )?.withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 36, weight: .medium))
        emptyIconView.contentTintColor = settingsModule?.themeColor ?? .controlAccentColor
        emptyIconView.imageScaling = .scaleProportionallyUpOrDown

        let emptyTitleLabel = NSTextField(labelWithString: "还没有音乐")
        emptyTitleLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        emptyTitleLabel.textColor = .labelColor
        emptyTitleLabel.alignment = .center

        let emptyHintLabel = NSTextField(wrappingLabelWithString: "选择本地文件夹或添加歌曲，自动扫描其中的 mp3、flac、m4a 文件\n并读取标题、歌手、专辑与内嵌封面")
        emptyHintLabel.font = .systemFont(ofSize: 12, weight: .regular)
        emptyHintLabel.textColor = .secondaryLabelColor
        emptyHintLabel.alignment = .center
        emptyHintLabel.maximumNumberOfLines = 0
        emptyHintLabel.preferredMaxLayoutWidth = 380

        emptySelectButton.translatesAutoresizingMaskIntoConstraints = false
        emptySelectButton.title = "选择音乐文件夹"
        emptySelectButton.bezelStyle = .rounded
        emptySelectButton.controlSize = .large
        emptySelectButton.target = self
        emptySelectButton.action = #selector(importFolderClicked)
        emptySelectButton.identifier = NSUserInterfaceItemIdentifier("emptyImportButton")

        emptyAddButton.translatesAutoresizingMaskIntoConstraints = false
        emptyAddButton.title = "添加歌曲…"
        emptyAddButton.bezelStyle = .rounded
        emptyAddButton.controlSize = .large
        emptyAddButton.target = self
        emptyAddButton.action = #selector(addFilesClicked)
        emptyAddButton.identifier = NSUserInterfaceItemIdentifier("emptyAddFilesButton")

        let emptyButtonRow = NSStackView(views: [emptySelectButton, emptyAddButton])
        emptyButtonRow.orientation = .horizontal
        emptyButtonRow.alignment = .centerY
        emptyButtonRow.spacing = 10

        let emptyStack = NSStackView(views: [emptyIconView, emptyTitleLabel, emptyHintLabel, emptyButtonRow])
        emptyStack.orientation = .vertical
        emptyStack.alignment = .centerX
        emptyStack.spacing = 8
        emptyStack.setCustomSpacing(14, after: emptyHintLabel)
        emptyStack.translatesAutoresizingMaskIntoConstraints = false

        emptyStateView.translatesAutoresizingMaskIntoConstraints = false
        emptyStateView.addSubview(emptyStack)

        // 扫描中提示
        scanningSpinner.style = .spinning
        scanningSpinner.controlSize = .regular
        scanningSpinner.isDisplayedWhenStopped = false
        scanningSpinner.translatesAutoresizingMaskIntoConstraints = false

        scanningLabel.font = .systemFont(ofSize: 13, weight: .medium)
        scanningLabel.textColor = .secondaryLabelColor

        let scanningStack = NSStackView(views: [scanningSpinner, scanningLabel])
        scanningStack.orientation = .vertical
        scanningStack.alignment = .centerX
        scanningStack.spacing = 12
        scanningStack.translatesAutoresizingMaskIntoConstraints = false

        scanningStateView.translatesAutoresizingMaskIntoConstraints = false
        scanningStateView.addSubview(scanningStack)

        playlistContainer.addSubview(playlistScrollView)
        playlistContainer.addSubview(emptyStateView)
        playlistContainer.addSubview(scanningStateView)

        NSLayoutConstraint.activate([
            emptyIconView.widthAnchor.constraint(equalToConstant: 52),
            emptyIconView.heightAnchor.constraint(equalToConstant: 44),
            emptyStack.centerXAnchor.constraint(equalTo: emptyStateView.centerXAnchor),
            emptyStack.centerYAnchor.constraint(equalTo: emptyStateView.centerYAnchor),
            emptyStack.leadingAnchor.constraint(greaterThanOrEqualTo: emptyStateView.leadingAnchor, constant: 24),
            emptyStack.trailingAnchor.constraint(lessThanOrEqualTo: emptyStateView.trailingAnchor, constant: -24),

            scanningStack.centerXAnchor.constraint(equalTo: scanningStateView.centerXAnchor),
            scanningStack.centerYAnchor.constraint(equalTo: scanningStateView.centerYAnchor)
        ])

        [playlistScrollView, emptyStateView, scanningStateView].forEach { subview in
            subview.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                subview.topAnchor.constraint(equalTo: playlistContainer.topAnchor),
                subview.leadingAnchor.constraint(equalTo: playlistContainer.leadingAnchor),
                subview.trailingAnchor.constraint(equalTo: playlistContainer.trailingAnchor),
                subview.bottomAnchor.constraint(equalTo: playlistContainer.bottomAnchor)
            ])
        }
    }

    private func makeSeparator() -> NSBox {
        let box = NSBox()
        box.boxType = .separator
        box.translatesAutoresizingMaskIntoConstraints = false
        return box
    }

    // MARK: - 回调绑定

    /// V1.6：歌词面板与沉浸页的回调绑定（工具栏回调在 bindToolbarIfNeeded 中单独绑定）。
    private func bindPlayerCallbacks() {
        lyricsPanel.onOffsetDelta = { [weak self] delta in
            self?.lyricsModule?.adjustOffset(by: delta)
        }

        // 沉浸播放页与主界面共用同一套播放模块动作。
        nowPlayingView.onCollapse = { [weak self] in
            self?.hideNowPlaying()
        }
        nowPlayingView.onPlayPause = { [weak self] in
            self?.playbackModule?.togglePlayPause()
        }
        nowPlayingView.onPrevious = { [weak self] in
            self?.playbackModule?.previous()
        }
        nowPlayingView.onNext = { [weak self] in
            self?.playbackModule?.next()
        }
        nowPlayingView.onCycleRepeatMode = { [weak self] in
            self?.playbackModule?.cycleRepeatMode()
        }
        nowPlayingView.onSeek = { [weak self] time in
            self?.playbackModule?.seek(to: time)
        }
        nowPlayingView.onVolumeChange = { [weak self] volume in
            self?.playbackModule?.setVolume(volume)
        }
    }

    /// 拿到主窗口的 MainToolbarController 并绑定回调；窗口或工具栏尚未就绪时安静返回，viewDidAppear 会再次尝试。
    private func bindToolbarIfNeeded() {
        guard isViewLoaded, playbackModule != nil else { return }
        guard let window = view.window,
              let mainWindowController = window.windowController as? MainWindowController,
              let toolbar = mainWindowController.toolbarController else { return }

        if boundToolbarController !== toolbar {
            boundToolbarController = toolbar
            toolbar.onImportFolder = { [weak self] in
                self?.presentImportFolderPanel()
            }
            toolbar.onAddFiles = { [weak self] in
                self?.presentAddFilesPanel()
            }
            toolbar.onShowSettings = {
                (NSApp.delegate as? AppDelegate)?.showSettings(nil)
            }
            toolbar.onOpenNowPlaying = { [weak self] in
                self?.showNowPlaying()
            }
            toolbar.onPlayPause = { [weak self] in
                self?.playbackModule?.togglePlayPause()
            }
            toolbar.onPrevious = { [weak self] in
                self?.playbackModule?.previous()
            }
            toolbar.onNext = { [weak self] in
                self?.playbackModule?.next()
            }
            toolbar.onCycleRepeatMode = { [weak self] in
                self?.playbackModule?.cycleRepeatMode()
            }
            toolbar.onSeek = { [weak self] time in
                self?.playbackModule?.seek(to: time)
            }
            toolbar.onVolumeChange = { [weak self] volume in
                self?.playbackModule?.setVolume(volume)
            }
        }
        syncToolbarState()
    }

    /// 把播放模块当前状态完整推送给工具栏（初始化 / 窗口重新出现时调用）。
    private func syncToolbarState() {
        guard let toolbar = boundToolbarController, let playback = playbackModule else { return }
        toolbar.updateTrack(playback.currentTrack)
        toolbar.updatePlaybackState(playback.state)
        toolbar.updateRepeatMode(playback.repeatMode)
        toolbar.setVolume(playback.volume)
        toolbar.setTime(current: playback.currentTime, duration: playback.duration)
        toolbar.setTransportEnabled(!playlistTracks.isEmpty)
        toolbar.setImporting(isImporting)
        let color = settingsModule?.themeColor ?? AppTheme.defaultColor
        toolbar.applyTheme(color, mode: settingsModule?.themeUsageMode ?? currentThemeUsageMode)
    }

    private func syncInitialState() {
        guard let playback = playbackModule, let lyrics = lyricsModule else { return }

        syncToolbarState()

        lyricsPanel.setOffset(milliseconds: lyrics.offsetMilliseconds)
        lyricsPanel.reload(lines: lyrics.lines, track: lyrics.currentTrack, lyricURL: lyrics.lyricURL)
        lyricsPanel.updateCurrentLine(index: lyrics.currentLineIndex)

        nowPlayingView.setVolume(playback.volume)
        nowPlayingView.updateRepeatMode(playback.repeatMode)
        nowPlayingView.updatePlaybackState(playback.state)
        nowPlayingView.updateTrack(playback.currentTrack)
        nowPlayingView.setTime(current: playback.currentTime, duration: playback.duration)
        nowPlayingView.setTransportEnabled(!playlistTracks.isEmpty)
        nowPlayingView.reloadLyrics(lines: lyrics.lines, track: lyrics.currentTrack, lyricURL: lyrics.lyricURL)
        nowPlayingView.updateCurrentLine(index: lyrics.currentLineIndex)
    }

    // MARK: - 沉浸播放页与歌词宽度

    private func applyLyricsPanelWidth(_ width: Int) {
        let clamped = CGFloat(SettingsModule.clampLyricsPanelWidth(width))
        lyricsPanelWidthConstraint?.constant = clamped
        view.layoutSubtreeIfNeeded()
        NSLog("[LyricBar] 歌词面板宽度：%dpx", Int(clamped))
    }

    /// V1.7：工具栏 30×30 封面在目标视图坐标系中的矩形（隐藏工具栏时使用缓存坐标）。
    private func toolbarCoverRect(in targetView: NSView) -> NSRect {
        if let toolbar = boundToolbarController {
            let rectInWindow = toolbar.artworkRectInWindow
            if rectInWindow.width > 1, rectInWindow.height > 1 {
                return targetView.convert(rectInWindow, from: nil)
            }
        }
        let fallbackInWindow = NSRect(
            x: 62,
            y: (view.window?.frame.height ?? view.bounds.height) - 48,
            width: 30,
            height: 30
        )
        return targetView.convert(fallbackInWindow, from: nil)
    }

    /// V1.7：主界面歌词面板在目标视图坐标系中的矩形（作为歌词位移动画的起点 / 终点）。
    private func mainLyricsRect(in targetView: NSView) -> NSRect {
        view.layoutSubtreeIfNeeded()
        let rectInWindow = lyricsPanel.convert(lyricsPanel.bounds, to: nil)
        return targetView.convert(rectInWindow, from: nil)
    }

    /// V1.7：把主界面歌词面板渲染成快照，用于“右侧歌词栏 → 沉浸歌词卡片”的连续位移动画。
    private func mainLyricsSnapshotImage() -> NSImage? {
        view.layoutSubtreeIfNeeded()
        let bounds = lyricsPanel.bounds
        guard bounds.width > 1, bounds.height > 1,
              let representation = lyricsPanel.bitmapImageRepForCachingDisplay(in: bounds) else {
            return nil
        }
        lyricsPanel.cacheDisplay(in: bounds, to: representation)
        let image = NSImage(size: bounds.size)
        image.addRepresentation(representation)
        return image
    }

    /// 点击工具栏正在播放信息区/沉浸按钮展开全窗口沉浸页，并强制同步一次当前状态。
    /// V1.7：不再是整页从小放大，而是封面从工具栏小封面连续移动到左侧大封面，
    /// 歌词栏从右侧连续移动到沉浸歌词卡片，模糊背景与控件错峰淡入（参考 Apple Music）。
    func showNowPlaying() {
        guard !isNowPlayingTransitioning, nowPlayingView.isHidden else { return }
        guard let playback = playbackModule, let lyrics = lyricsModule else { return }
        nowPlayingView.setVolume(playback.volume)
        nowPlayingView.updateRepeatMode(playback.repeatMode)
        nowPlayingView.updatePlaybackState(playback.state)
        nowPlayingView.updateTrack(playback.currentTrack)
        nowPlayingView.setTime(current: playback.currentTime, duration: playback.duration)
        nowPlayingView.setTransportEnabled(!playlistTracks.isEmpty)
        nowPlayingView.reloadLyrics(lines: lyrics.lines, track: lyrics.currentTrack, lyricURL: lyrics.lyricURL)
        nowPlayingView.updateCurrentLine(index: lyrics.currentLineIndex)

        view.layoutSubtreeIfNeeded()
        // 起点必须在隐藏工具栏之前取：工具栏封面矩形、主界面歌词面板矩形与快照。
        let coverStartRect = toolbarCoverRect(in: nowPlayingView)
        let lyricsStartRect = mainLyricsRect(in: nowPlayingView)
        let lyricsSnapshot = mainLyricsSnapshotImage()
        let coverImage = boundToolbarController?.currentArtworkImage
            ?? NowPlayingArtworkProvider.coverImage(
                for: playback.currentTrack,
                themeColor: settingsModule?.themeColor ?? AppTheme.defaultColor
            )

        // V1.7：沉浸页覆盖整窗时隐藏主窗口工具栏，避免顶部播放栏与沉浸页控件重复。
        (view.window?.windowController as? MainWindowController)?.setToolbarVisible(false)
        view.window?.contentView?.layoutSubtreeIfNeeded()
        view.layoutSubtreeIfNeeded()
        isNowPlayingTransitioning = true
        nowPlayingView.animatePresent(
            fromCoverRect: coverStartRect,
            fromLyricsRect: lyricsStartRect,
            coverImage: coverImage,
            lyricsSnapshot: lyricsSnapshot
        ) { [weak self] in
            self?.isNowPlayingTransitioning = false
        }
        view.window?.makeFirstResponder(nowPlayingView)
        NSLog(
            "[LyricBar] 展开沉浸播放视图（封面连续位移 %.0f,%.0f → 大封面，歌词栏连续位移，主窗口工具栏已隐藏）",
            coverStartRect.midX,
            coverStartRect.midY
        )
    }

    /// 收起沉浸页：封面连续移动回工具栏小封面，歌词卡片快照移回右侧歌词面板并淡出；
    /// 动画结束后恢复主窗口工具栏与歌单焦点。
    func hideNowPlaying() {
        guard !nowPlayingView.isHidden, !isNowPlayingTransitioning else { return }
        view.layoutSubtreeIfNeeded()
        // 隐藏工具栏期间主界面内容已上移；先把歌词快照落点对齐到当前可见的主界面歌词面板。
        let lyricsTargetRect = mainLyricsRect(in: nowPlayingView)
        let coverTargetRect = toolbarCoverRect(in: nowPlayingView)
        isNowPlayingTransitioning = true
        nowPlayingView.animateDismiss(
            toCoverRect: coverTargetRect,
            toLyricsRect: lyricsTargetRect
        ) { [weak self] in
            guard let self else { return }
            self.isNowPlayingTransitioning = false
            (self.view.window?.windowController as? MainWindowController)?.setToolbarVisible(true)
            self.view.window?.contentView?.layoutSubtreeIfNeeded()
            self.view.layoutSubtreeIfNeeded()
            self.view.window?.makeFirstResponder(self.playlistTableView)
            NSLog("[LyricBar] 收起沉浸播放视图（封面连续收回工具栏，主窗口工具栏已恢复）")
        }
    }

    /// Esc 统一收起沉浸页（焦点在按钮/滑块上时也生效）。
    override func cancelOperation(_ sender: Any?) {
        if !nowPlayingView.isHidden {
            hideNowPlaying()
        } else {
            super.cancelOperation(sender)
        }
    }

    // MARK: - 通知订阅：播放 / 歌词 -> 界面

    private func registerNotifications() {
        guard let playback = playbackModule, let lyrics = lyricsModule else { return }
        let center = NotificationCenter.default

        observers.append(center.addObserver(
            forName: .playbackTrackDidChange,
            object: playback,
            queue: .main
        ) { [weak self] notification in
            let track = notification.userInfo?[PlaybackUserInfoKey.track] as? Track
            let index = notification.userInfo?[PlaybackUserInfoKey.index] as? Int ?? -1
            Task { @MainActor [weak self] in
                self?.handleTrackDidChange(track: track, index: index)
            }
        })

        observers.append(center.addObserver(
            forName: .playbackStateDidChange,
            object: playback,
            queue: .main
        ) { [weak self] notification in
            let rawState = notification.userInfo?[PlaybackUserInfoKey.state] as? String ?? ""
            Task { @MainActor [weak self] in
                self?.handlePlaybackStateDidChange(rawState: rawState)
            }
        })

        observers.append(center.addObserver(
            forName: .playbackTimeDidUpdate,
            object: playback,
            queue: .main
        ) { [weak self] notification in
            let currentTime = notification.userInfo?[PlaybackUserInfoKey.currentTime] as? TimeInterval ?? 0
            let duration = notification.userInfo?[PlaybackUserInfoKey.duration] as? TimeInterval ?? 0
            Task { @MainActor [weak self] in
                self?.boundToolbarController?.setTime(current: currentTime, duration: duration)
                self?.nowPlayingView.setTime(current: currentTime, duration: duration)
            }
        })

        observers.append(center.addObserver(
            forName: .playbackVolumeDidChange,
            object: playback,
            queue: .main
        ) { [weak self] notification in
            let volume = notification.userInfo?[PlaybackUserInfoKey.volume] as? Float ?? 0
            Task { @MainActor [weak self] in
                self?.boundToolbarController?.setVolume(volume)
                self?.nowPlayingView.setVolume(volume)
            }
        })

        observers.append(center.addObserver(
            forName: .playbackRepeatModeDidChange,
            object: playback,
            queue: .main
        ) { [weak self] notification in
            let rawMode = notification.userInfo?[PlaybackUserInfoKey.repeatMode] as? String ?? ""
            Task { @MainActor [weak self] in
                self?.handleRepeatModeDidChange(rawMode: rawMode)
            }
        })

        observers.append(center.addObserver(
            forName: .playbackDidFail,
            object: playback,
            queue: .main
        ) { [weak self] notification in
            let error = notification.userInfo?[PlaybackUserInfoKey.error] as? NSError
            Task { @MainActor [weak self] in
                guard let self else { return }
                let reason = error?.localizedDescription ?? "未知播放错误"
                NSLog("[LyricBar] 播放失败：%@", reason)
                self.presentAlert(title: "无法播放这首歌", message: "\(reason)\n\n请确认文件完整且为 macOS 支持的音频编码。")
            }
        })

        observers.append(center.addObserver(
            forName: .lyricsDocumentDidChange,
            object: lyrics,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleLyricsDocumentDidChange()
            }
        })

        observers.append(center.addObserver(
            forName: .lyricsCurrentLineDidChange,
            object: lyrics,
            queue: .main
        ) { [weak self] notification in
            let index = notification.userInfo?[LyricsUserInfoKey.index] as? Int ?? -1
            Task { @MainActor [weak self] in
                let lineIndex = index >= 0 ? index : nil
                self?.lyricsPanel.updateCurrentLine(index: lineIndex)
                self?.nowPlayingView.updateCurrentLine(index: lineIndex)
            }
        })

        observers.append(center.addObserver(
            forName: .lyricsOffsetDidChange,
            object: lyrics,
            queue: .main
        ) { [weak self] notification in
            let milliseconds = notification.userInfo?[LyricsUserInfoKey.offsetMilliseconds] as? Int ?? 0
            Task { @MainActor [weak self] in
                self?.lyricsPanel.setOffset(milliseconds: milliseconds)
            }
        })

        observers.append(center.addObserver(
            forName: .settingsThemeDidChange,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let color = notification.userInfo?["color"] as? NSColor ?? AppTheme.defaultColor
            Task { @MainActor [weak self] in
                self?.applyThemeColor(color)
            }
        })

        // V1.4：主题色使用模式（朴素 / 丰富）切换时，按当前主题色重新应用到全部界面。
        observers.append(center.addObserver(
            forName: .settingsThemeUsageDidChange,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let rawMode = notification.userInfo?["mode"] as? String ?? ThemeUsageMode.subtle.rawValue
            let mode = ThemeUsageMode(rawValue: rawMode) ?? .subtle
            Task { @MainActor [weak self] in
                guard let self else { return }
                let color = self.settingsModule?.themeColor ?? AppTheme.defaultColor
                self.applyTheme(color, mode: mode)
            }
        })

        observers.append(center.addObserver(
            forName: .settingsLyricsWidthDidChange,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let notifiedWidth = notification.userInfo?[SettingsUserInfoKey.lyricsPanelWidth] as? Int
            Task { @MainActor [weak self] in
                let width = notifiedWidth
                    ?? self?.settingsModule?.lyricsPanelWidth
                    ?? SettingsModule.defaultLyricsPanelWidth
                self?.applyLyricsPanelWidth(width)
            }
        })
    }

    /// 兼容旧调用方：仅传颜色时沿用当前使用模式。
    private func applyThemeColor(_ color: NSColor) {
        applyTheme(color, mode: settingsModule?.themeUsageMode ?? currentThemeUsageMode)
    }

    /// V1.6：统一应用主题色与使用模式。
    /// 朴素：仅播放按钮、进度条、当前歌词、空状态图标与沉浸页当前行高亮使用主题色；
    /// 丰富：工具栏图标/信息标题/进度与音量条、歌词面板、歌单底色、底部摘要、沉浸页等更多区域加入主题色。
    private func applyTheme(_ color: NSColor, mode: ThemeUsageMode) {
        currentThemeUsageMode = mode
        let rich = mode == .rich

        boundToolbarController?.applyTheme(color, mode: mode)
        lyricsPanel.applyTheme(color, mode: mode)
        nowPlayingView.applyTheme(color, mode: mode)
        emptyIconView.contentTintColor = color

        summaryLabel.textColor = rich
            ? (color.blended(withFraction: 0.35, of: .secondaryLabelColor) ?? .secondaryLabelColor)
            : .secondaryLabelColor
        footerRightLabel.textColor = rich
            ? color.withAlphaComponent(0.80)
            : .tertiaryLabelColor
        emptySelectButton.contentTintColor = rich ? color : nil
        emptyAddButton.contentTintColor = rich ? color : nil

        // V1.7：朴素模式完全透明以透出整窗毛玻璃；丰富模式铺一层很淡的主题色。
        let tableBackground = rich ? color.withAlphaComponent(0.055) : NSColor.clear
        playlistTableView.backgroundColor = tableBackground
        playlistScrollView.drawsBackground = rich
        playlistScrollView.backgroundColor = tableBackground

        // V1.7：歌单缩略图占位封面统一使用主题色渐变，主题色变化后刷新单元格并保留当前选中行。
        isSyncingSelection = true
        playlistTableView.reloadData()
        isSyncingSelection = false
        if let index = playbackModule?.currentIndex, playlistTracks.indices.contains(index) {
            syncPlaylistSelection(to: index)
        }
    }

    private func handleTrackDidChange(track: Track?, index: Int) {
        boundToolbarController?.updateTrack(track)
        boundToolbarController?.setTime(current: 0, duration: track?.duration ?? 0)
        boundToolbarController?.setTransportEnabled(!playlistTracks.isEmpty)
        updateFooterStatus()
        nowPlayingView.updateTrack(track)
        nowPlayingView.setTime(current: 0, duration: track?.duration ?? 0)
        nowPlayingView.setTransportEnabled(!playlistTracks.isEmpty)
        syncPlaylistSelection(to: playlistTracks.indices.contains(index) ? index : nil)
    }

    private func handlePlaybackStateDidChange(rawState: String) {
        let state = PlaybackState(rawValue: rawState) ?? .stopped
        boundToolbarController?.updatePlaybackState(state)
        nowPlayingView.updatePlaybackState(state)
        updateFooterStatus()
    }

    private func handleRepeatModeDidChange(rawMode: String) {
        if let mode = RepeatMode(rawValue: rawMode) {
            boundToolbarController?.updateRepeatMode(mode)
            nowPlayingView.updateRepeatMode(mode)
        }
    }

    private func handleLyricsDocumentDidChange() {
        guard let lyrics = lyricsModule else { return }
        lyricsPanel.reload(lines: lyrics.lines, track: lyrics.currentTrack, lyricURL: lyrics.lyricURL)
        lyricsPanel.updateCurrentLine(index: lyrics.currentLineIndex)
        nowPlayingView.reloadLyrics(lines: lyrics.lines, track: lyrics.currentTrack, lyricURL: lyrics.lyricURL)
        nowPlayingView.updateCurrentLine(index: lyrics.currentLineIndex)
    }

    private func removeObservers() {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers.removeAll()
    }

    // MARK: - 歌单添加、导入、移除与清空

    @objc private func importFolderClicked() {
        presentImportFolderPanel()
    }

    @objc private func addFilesClicked() {
        presentAddFilesPanel()
    }

    @objc private func sidebarImportClicked() {
        presentImportSheet(initialSource: .files)
    }

    // MARK: - V1.7 侧边栏歌单管理

    @objc private func createPlaylistClicked() {
        presentPlaylistNameAlert(
            title: "新建歌单",
            message: "为歌单起个名字，之后可以把文件夹或音频文件导入到这个歌单。",
            confirmTitle: "创建",
            initialName: "新歌单"
        ) { [weak self] name in
            guard let self, let playlistModule = self.playlistModule else { return }
            let playlist = playlistModule.createPlaylist(named: name)
            Task { @MainActor [weak self] in
                await self?.switchPlaylist(to: playlist.id)
            }
        }
    }

    @objc private func renamePlaylistClicked() {
        guard let playlistModule, let selected = playlistModule.selectedPlaylist else { return }
        presentPlaylistNameAlert(
            title: "重命名歌单",
            message: "输入新的歌单名称。不会影响歌单里的歌曲和本地文件。",
            confirmTitle: "重命名",
            initialName: selected.name
        ) { [weak self] name in
            guard let self, let playlistModule = self.playlistModule else { return }
            if playlistModule.renamePlaylist(id: selected.id, to: name) {
                self.refreshSidebarUI()
                self.updateHeaderSummary()
                NSLog("[LyricBar] 歌单已重命名：%@ → %@", selected.name, playlistModule.selectedPlaylist?.name ?? name)
            }
        }
    }

    @objc private func deletePlaylistClicked() {
        guard let playlistModule, let selected = playlistModule.selectedPlaylist else { return }
        let count = selected.trackPaths.count
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "删除歌单“\(selected.name)”？"
        alert.informativeText = "将从歌单库移除这个歌单及其 \(count) 首歌曲记录。此操作不会删除本地音频文件与歌词文件。"
        alert.addButton(withTitle: "删除")
        alert.addButton(withTitle: "取消")

        let handle: (NSApplication.ModalResponse) -> Void = { [weak self] response in
            guard response == .alertFirstButtonReturn else { return }
            Task { @MainActor [weak self] in
                await self?.deletePlaylist(id: selected.id)
            }
        }
        if let window = view.window, window.attachedSheet == nil {
            alert.beginSheetModal(for: window, completionHandler: handle)
        } else {
            handle(alert.runModal())
        }
    }

    private func deletePlaylist(id: UUID) async {
        guard let playlistModule else { return }
        let removedName = playlistModule.playlists.first(where: { $0.id == id })?.name ?? "歌单"
        let wasActive = playlistModule.selectedPlaylistID == id
        let deleted = await playlistModule.deletePlaylist(id: id)
        guard deleted else { return }
        if wasActive {
            syncPlaybackAfterPlaylistChange()
        }
        refreshPlaylistUI()
        NSLog(
            "[LyricBar] 已删除歌单“%@”；当前歌单：%@（%d 首），本地文件未删除",
            removedName,
            playlistModule.selectedPlaylist?.name ?? "无",
            playlistModule.tracks.count
        )
    }

    /// 在侧边栏切换到某个歌单：从磁盘加载该歌单曲目，当前播放曲目仍在新歌单中时保持不中断。
    private func switchPlaylist(to id: UUID) async {
        guard let playlistModule else { return }
        if playlistModule.selectedPlaylistID == id {
            refreshSidebarUI()
            return
        }
        guard !isSwitchingPlaylist, !isImporting else {
            refreshSidebarUI()
            return
        }
        isSwitchingPlaylist = true
        defer { isSwitchingPlaylist = false }

        let targetName = playlistModule.playlists.first(where: { $0.id == id })?.name ?? "歌单"
        let selected = await playlistModule.selectPlaylist(id: id)
        guard selected else {
            refreshSidebarUI()
            return
        }
        syncPlaybackAfterPlaylistChange()
        refreshPlaylistUI()
        NSLog("[LyricBar] 切换歌单：%@（%d 首）", targetName, playlistModule.tracks.count)
    }

    /// 当前歌单内容变化后同步播放队列：当前歌曲仍在新歌单中则保留播放进度，否则停止并清空当前曲目。
    private func syncPlaybackAfterPlaylistChange() {
        guard let playbackModule, let playlistModule else { return }
        let current = playbackModule.currentTrack
        if let current,
           playlistModule.tracks.contains(where: {
               $0.fileURL.standardizedFileURL == current.fileURL.standardizedFileURL
           }) {
            playbackModule.applyPlaylistEdit(playlistModule.tracks)
        } else {
            playbackModule.setPlaylist(playlistModule.tracks)
        }
    }

    private func presentPlaylistNameAlert(
        title: String,
        message: String,
        confirmTitle: String,
        initialName: String,
        onConfirm: @escaping (String) -> Void
    ) {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: confirmTitle)
        alert.addButton(withTitle: "取消")

        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = initialName
        field.placeholderString = "歌单名称"
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        field.selectText(nil)

        let handle: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .alertFirstButtonReturn else { return }
            let trimmed = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            onConfirm(trimmed.isEmpty ? initialName : trimmed)
        }
        if let window = view.window, window.attachedSheet == nil {
            alert.beginSheetModal(for: window, completionHandler: handle)
        } else {
            handle(alert.runModal())
        }
    }

    // MARK: - V1.7 统一导入入口（文件夹 / 文件 → 新建歌单 / 已有歌单）

    /// 打开导入选项 sheet；工具栏文件夹按钮与设置窗口“导入文件夹”入口使用文件夹预设。
    func presentImportFolderPanel() {
        presentImportSheet(initialSource: .folder)
    }

    /// 打开导入选项 sheet；工具栏加号按钮、侧边栏导入按钮与设置窗口“添加歌曲”入口使用文件预设。
    func presentAddFilesPanel() {
        presentImportSheet(initialSource: .files)
    }

    private func presentImportSheet(initialSource: ImportOptionsSheet.SourceKind) {
        guard !isImporting, let playlistModule else { return }
        let availablePlaylists = playlistModule.playlists.isEmpty
            ? [playlistModule.ensureDefaultPlaylist(persisting: false)]
            : playlistModule.playlists
        let sheet = ImportOptionsSheet()
        importOptionsSheet = sheet
        sheet.run(
            for: view.window,
            playlists: availablePlaylists,
            selectedPlaylistID: playlistModule.selectedPlaylistID,
            initialSource: initialSource
        ) { [weak self] request in
            guard let self else { return }
            self.importOptionsSheet = nil
            guard let request else { return }
            self.presentSourcePanel(for: request)
        }
    }

    /// 用户确认导入选项后，再打开原生的文件夹选择面板或文件多选面板。
    private func presentSourcePanel(for request: ImportOptionsSheet.Request) {
        guard !isImporting else { return }
        let panel = NSOpenPanel()
        panel.prompt = "导入"
        panel.canCreateDirectories = false
        panel.showsHiddenFiles = false
        panel.directoryURL = playlistModule?.sourceFolder
            ?? playlistModule?.persistedFolderURL
            ?? FileManager.default.urls(for: .musicDirectory, in: .userDomainMask).first

        switch request.source {
        case .folder:
            panel.title = "选择音乐文件夹"
            panel.message = "LyricBar 将递归扫描所选文件夹中的 mp3、flac 和 m4a 文件，并导入到所选歌单。"
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
            panel.allowsMultipleSelection = false
        case .files:
            panel.title = "选择音频文件"
            panel.message = "选择要导入的音频文件（mp3、flac、m4a），可多选，全程离线处理。"
            panel.canChooseDirectories = false
            panel.canChooseFiles = true
            panel.allowsMultipleSelection = true
            panel.allowedContentTypes = ["mp3", "flac", "m4a"].compactMap { UTType(filenameExtension: $0) }
        }

        let destination = request.destination
        let source = request.source
        if let window = view.window {
            panel.beginSheetModal(for: window) { [weak self] response in
                guard response == .OK else { return }
                let folderURL = panel.url
                let fileURLs = panel.urls
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    switch source {
                    case .folder:
                        if let folderURL {
                            await self.importFolder(at: folderURL, destination: destination, showErrors: true)
                        }
                    case .files:
                        await self.addFiles(at: fileURLs, destination: destination)
                    }
                }
            }
        } else {
            let response = panel.runModal()
            guard response == .OK else { return }
            let folderURL = panel.url
            let fileURLs = panel.urls
            Task { @MainActor [weak self] in
                guard let self else { return }
                switch source {
                case .folder:
                    if let folderURL {
                        await self.importFolder(at: folderURL, destination: destination, showErrors: true)
                    }
                case .files:
                    await self.addFiles(at: fileURLs, destination: destination)
                }
            }
        }
    }

    private func destinationName(for destination: PlaylistImportDestination, fallback: String = "") -> String {
        switch destination {
        case .newPlaylist(let name):
            return name
        case .existing(let id):
            return playlistModule?.playlists.first(where: { $0.id == id })?.name ?? fallback
        }
    }

    /// 启动时按设置恢复上次保存的歌单（文件路径列表或旧版文件夹记录）。
    private func restoreLastPlaylistIfNeeded() {
        guard let playlistModule,
              let playbackModule,
              let settingsModule,
              settingsModule.autoRestorePlaylist,
              playlistModule.hasPersistedPlaylist else {
            return
        }

        Task { @MainActor [weak self] in
            guard let self, !self.isImporting else { return }
            self.isImporting = true
            self.updateImportStateUI()
            defer {
                self.isImporting = false
                self.updateImportStateUI()
            }

            let restored = await playlistModule.restorePlaylist()
            if restored {
                playbackModule.setPlaylist(playlistModule.tracks)
            }
            self.refreshPlaylistUI()
            NSLog(
                "[LyricBar] 歌单恢复%@：%d 首歌曲",
                restored ? "成功" : "完成（无可恢复曲目）",
                playlistModule.tracks.count
            )
        }
    }

    private func importFolder(
        at folderURL: URL,
        destination: PlaylistImportDestination,
        showErrors: Bool
    ) async {
        guard !isImporting,
              let playlistModule,
              let playbackModule else {
            return
        }

        isImporting = true
        updateImportStateUI()
        defer {
            isImporting = false
            updateImportStateUI()
        }

        let activeBefore = playlistModule.selectedPlaylistID
        let requestedName = destinationName(for: destination)
        do {
            let result = try await playlistModule.importFolder(folderURL, destination: destination)
            switch destination {
            case .existing(let id):
                if id == activeBefore {
                    // 追加到当前歌单：当前曲目仍在列表时保持播放不中断。
                    playbackModule.applyPlaylistEdit(playlistModule.tracks)
                } else {
                    // 导入到非当前歌单：切换过去展示结果，并按当前播放曲目是否仍在其中同步播放队列。
                    _ = await playlistModule.selectPlaylist(id: id)
                    syncPlaybackAfterPlaylistChange()
                }
            case .newPlaylist:
                // 模块已把新建歌单设为当前歌单，这里只同步播放队列。
                syncPlaybackAfterPlaylistChange()
            }
            refreshPlaylistUI()

            let resolvedName = playlistModule.selectedPlaylist?.name ?? requestedName
            let report = result.report
            NSLog(
                "[LyricBar] 文件夹已导入到歌单“%@”：%@ 内 %d 首，带歌词 %d 首，带封面 %d 首，当前歌单共 %d 首",
                resolvedName,
                folderURL.lastPathComponent,
                report.audioFileCount,
                report.lyricFileCount,
                report.artworkFileCount,
                playlistModule.tracks.count
            )
        } catch {
            NSLog("[LyricBar] 歌单导入失败：%@", error.localizedDescription)
            if showErrors {
                presentAlert(title: "导入失败", message: error.localizedDescription)
            }
        }
    }

    /// 扫描并导入用户选择的文件到指定歌单；导入到当前歌单时尽量保留当前播放。
    private func addFiles(at urls: [URL], destination: PlaylistImportDestination) async {
        guard !isImporting,
              !urls.isEmpty,
              let playlistModule,
              let playbackModule else {
            return
        }

        isImporting = true
        updateImportStateUI()
        defer {
            isImporting = false
            updateImportStateUI()
        }

        let activeBefore = playlistModule.selectedPlaylistID
        let requestedName = destinationName(for: destination)
        do {
            let summary = try await playlistModule.addFiles(urls, destination: destination)
            if summary.addedCount > 0 {
                switch destination {
                case .existing(let id):
                    if id == activeBefore {
                        playbackModule.applyPlaylistEdit(playlistModule.tracks)
                    } else {
                        _ = await playlistModule.selectPlaylist(id: id)
                        syncPlaybackAfterPlaylistChange()
                    }
                case .newPlaylist:
                    syncPlaybackAfterPlaylistChange()
                }
            }
            refreshPlaylistUI()

            let resolvedName = playlistModule.selectedPlaylist?.name ?? requestedName
            NSLog(
                "[LyricBar] 音频文件已导入到歌单“%@”：新增 %d 首，已在歌单 %d 首，跳过无效 %d 首；当前歌单共 %d 首",
                resolvedName,
                summary.addedCount,
                summary.duplicateCount,
                summary.skippedCount,
                playlistModule.tracks.count
            )
            if summary.addedCount == 0 {
                let message = summary.duplicateCount > 0
                    ? "所选歌曲都已在歌单“\(resolvedName)”中，没有新增曲目。"
                    : "所选文件中没有受支持的音频文件（.mp3、.flac、.m4a）。"
                presentAlert(title: "没有新增歌曲", message: message)
            }
        } catch {
            NSLog("[LyricBar] 添加歌曲失败：%@", error.localizedDescription)
            presentAlert(title: "添加失败", message: error.localizedDescription)
        }
    }

    /// 从歌单移除当前选中的歌曲（右键菜单、Delete 键、设置窗口入口共用）。
    func removeSelectedPlaylistTrack() {
        guard let playlistModule else { return }
        guard !playlistModule.tracks.isEmpty else { return }

        let selectedRow = playlistTableView.selectedRow
        guard playlistTracks.indices.contains(selectedRow) else {
            presentAlert(title: "未选择歌曲", message: "请先在歌单列表中选择要移除的歌曲。")
            return
        }
        removePlaylistTrack(at: selectedRow)
    }

    private func removePlaylistTrack(at index: Int) {
        guard let playlistModule, let playbackModule,
              playlistModule.tracks.indices.contains(index) else {
            return
        }

        let removed = playlistModule.removeTracks(at: IndexSet(integer: index))
        guard let removedTrack = removed.first else { return }

        playbackModule.applyPlaylistEdit(playlistModule.tracks)
        refreshPlaylistUI()
        NSLog(
            "[LyricBar] 从歌单移除：%@（%@）；剩余 %d 首，本地文件未删除",
            removedTrack.title,
            removedTrack.fileURL.lastPathComponent,
            playlistModule.tracks.count
        )
    }

    /// 清空歌单前弹出确认，明确不会删除本地音频文件。
    func confirmClearPlaylist() {
        guard let playlistModule, !playlistModule.tracks.isEmpty else { return }
        let count = playlistModule.tracks.count

        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "清空歌单？"
        alert.informativeText = "将从歌单中移除全部 \(count) 首歌曲。此操作不会删除本地的音频文件与歌词文件。"
        alert.addButton(withTitle: "清空")
        alert.addButton(withTitle: "取消")

        if let window = view.window, window.attachedSheet == nil {
            alert.beginSheetModal(for: window) { [weak self] response in
                guard response == .alertFirstButtonReturn else { return }
                Task { @MainActor [weak self] in
                    self?.clearPlaylist()
                }
            }
        } else if alert.runModal() == .alertFirstButtonReturn {
            clearPlaylist()
        }
    }

    private func clearPlaylist() {
        guard let playlistModule, let playbackModule else { return }
        let removedCount = playlistModule.clear()
        playbackModule.setPlaylist(playlistModule.tracks)
        refreshPlaylistUI()
        NSLog("[LyricBar] 歌单已清空：移除 %d 首，本地文件未删除", removedCount)
    }

    private func refreshPlaylistUI() {
        isSyncingSelection = true
        playlistTableView.reloadData()
        playlistTableView.deselectAll(nil)
        isSyncingSelection = false

        if let index = playbackModule?.currentIndex, playlistTracks.indices.contains(index) {
            syncPlaylistSelection(to: index)
        }

        refreshSidebarUI()

        let hasTracks = !playlistTracks.isEmpty
        boundToolbarController?.setTransportEnabled(hasTracks)
        nowPlayingView.setTransportEnabled(hasTracks)
        updateHeaderSummary()
        updateImportStateUI()
    }

    /// V1.7：刷新侧边栏歌单列表、选中行与底部按钮可用状态。
    private func refreshSidebarUI() {
        guard isViewLoaded else { return }
        isSyncingSidebarSelection = true
        sidebarTableView.reloadData()
        if let playlists = playlistModule?.playlists,
           let selectedID = playlistModule?.selectedPlaylistID,
           let index = playlists.firstIndex(where: { $0.id == selectedID }) {
            sidebarTableView.selectRowIndexes(IndexSet(integer: index), byExtendingSelection: false)
            sidebarTableView.scrollRowToVisible(index)
        } else {
            sidebarTableView.deselectAll(nil)
        }
        isSyncingSidebarSelection = false

        let hasSelection = playlistModule?.selectedPlaylist != nil
        sidebarAddButton.isEnabled = !isImporting
        sidebarImportButton.isEnabled = !isImporting
        sidebarRenameButton.isEnabled = hasSelection && !isImporting
        sidebarDeleteButton.isEnabled = hasSelection && !isImporting
    }

    private func updateHeaderSummary() {
        let tracks = playlistTracks
        let lyricCount = tracks.filter(\.hasLyrics).count
        let playlistName = playlistModule?.selectedPlaylist?.name ?? "我的音乐"

        if tracks.isEmpty {
            summaryLabel.stringValue = "\(playlistName) · 还没有歌曲，点击导入添加"
            summaryLabel.toolTip = nil
        } else {
            let totalDuration = tracks.reduce(0) { $0 + max($1.duration, 0) }
            let durationText = totalDuration >= 1
                ? " · 总时长 \(PlayerTimeFormatter.formatTime(totalDuration))"
                : ""
            let sourceSuffix: String
            if let source = playlistModule?.sourceFolder {
                sourceSuffix = " · \(source.lastPathComponent)"
                summaryLabel.toolTip = source.path
            } else {
                sourceSuffix = ""
                summaryLabel.toolTip = nil
            }
            summaryLabel.stringValue = "\(playlistName) · 共 \(tracks.count) 首歌曲 · \(lyricCount) 首带歌词\(durationText)\(sourceSuffix)"
        }
        updateFooterStatus()
    }

    /// V1.6：底部摘要栏右侧状态（扫描中 / 正在播放 / 已暂停 / 离线本地音乐）。
    private func updateFooterStatus() {
        if isImporting {
            footerRightLabel.stringValue = "正在扫描…"
            return
        }
        switch playbackModule?.state {
        case .playing?: footerRightLabel.stringValue = "正在播放"
        case .paused?: footerRightLabel.stringValue = "已暂停"
        default: footerRightLabel.stringValue = "离线本地音乐"
        }
    }

    private func updateImportStateUI() {
        let hasTracks = !playlistTracks.isEmpty

        boundToolbarController?.setImporting(isImporting)
        emptySelectButton.isEnabled = !isImporting
        emptyAddButton.isEnabled = !isImporting
        let hasSelectedPlaylist = playlistModule?.selectedPlaylist != nil
        sidebarAddButton.isEnabled = !isImporting
        sidebarImportButton.isEnabled = !isImporting
        sidebarRenameButton.isEnabled = hasSelectedPlaylist && !isImporting
        sidebarDeleteButton.isEnabled = hasSelectedPlaylist && !isImporting
        updateFooterStatus()

        if isImporting {
            scanningSpinner.startAnimation(nil)

            scanningStateView.isHidden = false
            emptyStateView.isHidden = true
            playlistScrollView.isHidden = true
        } else {
            scanningSpinner.stopAnimation(nil)

            scanningStateView.isHidden = true
            emptyStateView.isHidden = hasTracks
            playlistScrollView.isHidden = !hasTracks
        }
    }

    private func syncPlaylistSelection(to index: Int?) {
        guard isViewLoaded else { return }
        isSyncingSelection = true
        defer { isSyncingSelection = false }

        if let index, playlistTracks.indices.contains(index) {
            playlistTableView.selectRowIndexes(IndexSet(integer: index), byExtendingSelection: false)
            playlistTableView.scrollRowToVisible(index)
        } else {
            playlistTableView.deselectAll(nil)
        }
    }

    private func presentAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "好")

        if let window = view.window, window.attachedSheet == nil {
            alert.beginSheetModal(for: window, completionHandler: nil)
        } else {
            alert.runModal()
        }
    }

    deinit {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
    }
}

// MARK: - 歌单 NSTableViewDataSource / NSTableViewDelegate

extension MainViewController: NSTableViewDataSource, NSTableViewDelegate {
    func numberOfRows(in tableView: NSTableView) -> Int {
        if tableView === sidebarTableView {
            return playlistModule?.playlists.count ?? 0
        }
        guard tableView === playlistTableView else { return 0 }
        return playlistTracks.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        // V1.7：侧边栏歌单行（sourceList 原生单元格：SF Symbol + 歌单名 + 数量）。
        if tableView === sidebarTableView {
            guard let playlists = playlistModule?.playlists, playlists.indices.contains(row) else {
                return nil
            }
            let playlist = playlists[row]
            let cell: PlaylistSidebarCellView
            if let reused = tableView.makeView(
                withIdentifier: PlaylistSidebarCellView.reuseIdentifier,
                owner: self
            ) as? PlaylistSidebarCellView {
                cell = reused
            } else {
                cell = PlaylistSidebarCellView()
                cell.identifier = PlaylistSidebarCellView.reuseIdentifier
            }
            cell.configure(with: playlist, isCurrent: playlist.id == playlistModule?.selectedPlaylistID)
            return cell
        }

        guard tableView === playlistTableView,
              let columnID = tableColumn?.identifier,
              playlistTracks.indices.contains(row) else {
            return nil
        }

        let track = playlistTracks[row]
        let isCurrentTrack = playbackModule?.currentIndex == row

        // V1.6：全部列使用标准 NSTableCellView + NSTextField，动态系统文字颜色自动适配浅色/深色与选中高亮。
        switch columnID {
        case ColumnID.index:
            return makeTextCell(
                in: tableView,
                columnID: columnID,
                text: "\(row + 1)",
                alignment: .right,
                font: .monospacedDigitSystemFont(ofSize: 11, weight: .regular),
                textColor: .secondaryLabelColor,
                leadingPadding: 2,
                trailingPadding: 6
            )

        case ColumnID.title:
            // V1.6：标题列内嵌 22×22 连续圆角专辑封面缩略图 + 原生文本标签。
            let cell: PlaylistTitleCellView
            if let reused = tableView.makeView(
                withIdentifier: PlaylistTitleCellView.reuseIdentifier,
                owner: self
            ) as? PlaylistTitleCellView {
                cell = reused
            } else {
                cell = PlaylistTitleCellView()
                cell.identifier = PlaylistTitleCellView.reuseIdentifier
            }
            cell.configure(
                with: track,
                isCurrentTrack: isCurrentTrack,
                themeColor: settingsModule?.themeColor ?? AppTheme.defaultColor
            )
            return cell

        case ColumnID.artist:
            return makeTextCell(
                in: tableView,
                columnID: columnID,
                text: track.artist,
                alignment: .left,
                font: .systemFont(ofSize: 12.5, weight: .regular),
                textColor: .secondaryLabelColor
            )

        case ColumnID.album:
            return makeTextCell(
                in: tableView,
                columnID: columnID,
                text: track.album,
                alignment: .left,
                font: .systemFont(ofSize: 12.5, weight: .regular),
                textColor: .secondaryLabelColor
            )

        case ColumnID.format:
            let formatText = track.fileURL.pathExtension.uppercased()
            return makeTextCell(
                in: tableView,
                columnID: columnID,
                text: formatText.isEmpty ? "—" : formatText,
                alignment: .center,
                font: .systemFont(ofSize: 11, weight: .medium),
                textColor: .secondaryLabelColor,
                leadingPadding: 2,
                trailingPadding: 2
            )

        case ColumnID.duration:
            let durationText = track.duration > 0 ? PlayerTimeFormatter.formatTime(track.duration) : "--:--"
            return makeTextCell(
                in: tableView,
                columnID: columnID,
                text: durationText,
                alignment: .right,
                font: .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular),
                textColor: .secondaryLabelColor,
                leadingPadding: 2,
                trailingPadding: 8
            )

        default:
            return nil
        }
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        guard let tableView = notification.object as? NSTableView else { return }

        // V1.7：点击侧边栏行切换当前歌单。
        if tableView === sidebarTableView {
            guard !isSyncingSidebarSelection else { return }
            let row = sidebarTableView.selectedRow
            guard let playlists = playlistModule?.playlists, playlists.indices.contains(row) else { return }
            let targetID = playlists[row].id
            if targetID != playlistModule?.selectedPlaylistID {
                Task { @MainActor [weak self] in
                    await self?.switchPlaylist(to: targetID)
                }
            }
            return
        }

        guard tableView === playlistTableView, !isSyncingSelection else { return }

        let selectedRow = playlistTableView.selectedRow
        guard playlistTracks.indices.contains(selectedRow) else { return }
        // 单选点击即切换播放。
        playbackModule?.play(trackAt: selectedRow)
    }

    private func makeTextCell(
        in tableView: NSTableView,
        columnID: NSUserInterfaceItemIdentifier,
        text: String,
        alignment: NSTextAlignment,
        font: NSFont,
        textColor: NSColor,
        leadingPadding: CGFloat = 4,
        trailingPadding: CGFloat = 8
    ) -> NSTableCellView {
        let reuseIdentifier = NSUserInterfaceItemIdentifier("PlaylistTextCell.\(columnID.rawValue)")

        if let reused = tableView.makeView(withIdentifier: reuseIdentifier, owner: self) as? NSTableCellView,
           let label = reused.textField {
            label.stringValue = text
            label.toolTip = text
            label.alignment = alignment
            label.font = font
            label.textColor = textColor
            return reused
        }

        let cell = NSTableCellView()
        cell.identifier = reuseIdentifier

        let label = NSTextField(labelWithString: text)
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = font
        label.textColor = textColor
        label.alignment = alignment
        label.lineBreakMode = .byTruncatingTail
        label.maximumNumberOfLines = 1
        label.toolTip = text
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)

        cell.addSubview(label)
        cell.textField = label

        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: leadingPadding),
            label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -trailingPadding),
            label.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
        ])
        return cell
    }
}

// MARK: - 歌单右键菜单

extension MainViewController: NSMenuDelegate {
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let clickedRow = playlistTableView.clickedRow
        let selectedRow = playlistTableView.selectedRow
        let targetRow: Int?
        if playlistTracks.indices.contains(clickedRow) {
            targetRow = clickedRow
        } else if playlistTracks.indices.contains(selectedRow) {
            targetRow = selectedRow
        } else {
            targetRow = nil
        }
        contextMenuRow = targetRow
        let hasRow = targetRow != nil

        let playItem = NSMenuItem(
            title: "播放",
            action: #selector(contextPlaySelected(_:)),
            keyEquivalent: ""
        )
        playItem.target = self
        playItem.isEnabled = hasRow

        let revealItem = NSMenuItem(
            title: "在访达中显示",
            action: #selector(contextRevealSelected(_:)),
            keyEquivalent: ""
        )
        revealItem.target = self
        revealItem.isEnabled = hasRow

        let removeItem = NSMenuItem(
            title: "从歌单移除",
            action: #selector(contextRemoveSelected(_:)),
            keyEquivalent: ""
        )
        removeItem.target = self
        removeItem.isEnabled = hasRow

        menu.addItem(playItem)
        menu.addItem(revealItem)
        menu.addItem(.separator())
        menu.addItem(removeItem)
    }

    @objc private func contextPlaySelected(_ sender: Any?) {
        guard let row = contextMenuRow, playlistTracks.indices.contains(row) else { return }
        playbackModule?.play(trackAt: row)
    }

    @objc private func contextRevealSelected(_ sender: Any?) {
        guard let row = contextMenuRow, playlistTracks.indices.contains(row) else { return }
        NSWorkspace.shared.activateFileViewerSelecting([playlistTracks[row].fileURL])
    }

    @objc private func contextRemoveSelected(_ sender: Any?) {
        guard let row = contextMenuRow, playlistTracks.indices.contains(row) else { return }
        removePlaylistTrack(at: row)
    }
}
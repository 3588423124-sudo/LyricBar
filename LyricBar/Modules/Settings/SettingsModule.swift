//
//  SettingsModule.swift
//  LyricBar
//
//  职责：模块 7「设置面板」的数据与入口。
//  管理主题色、歌单导入偏好、状态栏文字样式；歌词偏移与循环模式复用
//  LyricsModule / PlaybackModule 的持久化接口；负责打开原生 AppKit 设置窗口。
//

import AppKit

extension Notification.Name {
    /// 主题色变化；userInfo["color"] 为 NSColor。
    static let settingsThemeDidChange = Notification.Name("LyricBar.settings.themeDidChange")
    /// V1.4：主题色使用模式变化（朴素 / 丰富）；userInfo["mode"] 为 ThemeUsageMode.rawValue。
    static let settingsThemeUsageDidChange = Notification.Name("LyricBar.settings.themeUsageDidChange")
    /// 歌词面板宽度变化（像素）；userInfo[lyricsPanelWidth] 为 Int。
    static let settingsLyricsWidthDidChange = Notification.Name("LyricBar.settings.lyricsWidthDidChange")
}

enum SettingsUserInfoKey {
    static let lyricsPanelWidth = "lyricsPanelWidth"
}

/// V1.4：主题色应用范围。
/// - subtle（朴素）：沿用 V1.3 的克制风格，主题色只出现在播放按钮、进度条、当前歌词等少数重点区域；
/// - rich（丰富）：主题色扩展到顶部标题与强调线、播放栏、歌词面板、歌单区域与沉浸页背景等更多位置。
enum ThemeUsageMode: String, CaseIterable {
    case subtle
    case rich

    var title: String {
        switch self {
        case .subtle: return "朴素（少量点缀）"
        case .rich: return "丰富（全面着色）"
        }
    }

    var summary: String {
        switch self {
        case .subtle: return "主题色只用于播放按钮、进度条、当前歌词、空状态图标等少数区域。"
        case .rich: return "主题色会额外覆盖顶部标题与强调线、播放栏与歌词面板底色、歌单按钮与表头、沉浸页背景等更多区域。"
        }
    }
}

/// V1.4：点击主窗口左上角红色关闭按钮时的行为。
enum WindowCloseAction: String, CaseIterable {
    /// 用户主窗口关闭设置对应的 UserDefaults 键（MainWindowController 关闭窗口时直接读取）。
    static let defaultsKey = "general.windowCloseAction"

    /// 关闭窗口但继续挂在菜单栏后台（默认，保留 V1.0–V1.3 行为）。
    case keepInBackground
    /// 关闭主窗口的同时完全退出 LyricBar。
    case quitApp

    var title: String {
        switch self {
        case .keepInBackground: return "挂在后台（保留状态栏歌词）"
        case .quitApp: return "完全退出 LyricBar"
        }
    }
}

struct ThemePreset {
    let title: String
    let hex: String

    var color: NSColor {
        AppTheme.color(fromHex: hex) ?? NSColor.controlAccentColor
    }
}

enum AppTheme {
    static let defaultHex = "#0A84FF"

    static let presets: [ThemePreset] = [
        ThemePreset(title: "系统蓝", hex: "#0A84FF"),
        ThemePreset(title: "薄荷绿", hex: "#30D158"),
        ThemePreset(title: "紫罗兰", hex: "#BF5AF2"),
        ThemePreset(title: "暖橙", hex: "#FF9F0A"),
        ThemePreset(title: "玫瑰粉", hex: "#FF375F"),
        ThemePreset(title: "石墨灰", hex: "#8E8E93")
    ]

    static var defaultColor: NSColor {
        color(fromHex: defaultHex) ?? .controlAccentColor
    }

    static func color(fromHex rawHex: String) -> NSColor? {
        let hex = rawHex.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard hex.count == 6, let value = UInt32(hex, radix: 16) else { return nil }
        let red = CGFloat((value >> 16) & 0xFF) / 255.0
        let green = CGFloat((value >> 8) & 0xFF) / 255.0
        let blue = CGFloat(value & 0xFF) / 255.0
        return NSColor(srgbRed: red, green: green, blue: blue, alpha: 1)
    }

    static func hexString(from color: NSColor) -> String {
        let converted = color.usingColorSpace(.sRGB) ?? color
        let red = Int(round(min(max(converted.redComponent, 0), 1) * 255))
        let green = Int(round(min(max(converted.greenComponent, 0), 1) * 255))
        let blue = Int(round(min(max(converted.blueComponent, 0), 1) * 255))
        return String(format: "#%02X%02X%02X", red, green, blue)
    }

    /// 查找与某颜色最接近的预设（按 RGB 距离），用于设置窗口下拉框回显。
    static func matchingPreset(for color: NSColor) -> ThemePreset? {
        let target = color.usingColorSpace(.sRGB) ?? color
        var best: (preset: ThemePreset, distance: CGFloat)?
        for preset in presets {
            let candidate = preset.color.usingColorSpace(.sRGB) ?? preset.color
            let dr = candidate.redComponent - target.redComponent
            let dg = candidate.greenComponent - target.greenComponent
            let db = candidate.blueComponent - target.blueComponent
            let distance = dr * dr + dg * dg + db * db
            if best == nil || distance < best!.distance {
                best = (preset, distance)
            }
        }
        if let best, best.distance < 0.0005 {
            return best.preset
        }
        return nil
    }
}

@MainActor
final class SettingsModule: AppModule {
    /// 版本标识：V1.7 = 第 7 次修改（侧边栏多歌单 + 导入目标选择 + 连续位移动画，显示在“关于”面板与设置窗口页脚）。
    static let currentVersion = "V1.7"
    static let modificationCount = 7
    static let displayVersionText = "V1.7（第 7 次修改）"
    static let buildNumber = 7

    /// 歌词面板宽度（像素）默认值与可选范围，避免宽到挤没歌单或窄到看不清歌词。
    static let defaultLyricsPanelWidth = 330
    static let minLyricsPanelWidth = 260
    static let maxLyricsPanelWidth = 640

    static func clampLyricsPanelWidth(_ width: Int) -> Int {
        min(max(width, minLyricsPanelWidth), maxLyricsPanelWidth)
    }

    let playback: PlaybackModule
    let lyrics: LyricsModule
    let playlist: PlaylistModule

    private let defaults: UserDefaults
    private(set) var themeColor: NSColor
    /// V1.4：主题色使用模式（朴素 / 丰富），默认朴素。
    private(set) var themeUsageMode: ThemeUsageMode
    private var settingsWindowController: SettingsWindowController?

    // 由 AppDelegate 注入，设置窗口里的歌单操作转交主界面执行。
    var onOpenMainWindow: (() -> Void)?
    var onImportFolder: (() -> Void)?
    var onAddFiles: (() -> Void)?
    var onRemoveSelectedTrack: (() -> Void)?
    var onClearPlaylist: (() -> Void)?

    private enum DefaultsKey {
        static let themeHex = "settings.themeColorHex"
        static let themeUsageMode = "settings.themeUsageMode"
        static let autoRestore = "library.autoRestoreEnabled"
        static let appendOnImport = "library.appendOnFolderImport"
        static let lyricsPanelWidth = "layout.lyricsPanelWidth"
    }

    init(
        playback: PlaybackModule,
        lyrics: LyricsModule,
        playlist: PlaylistModule,
        defaults: UserDefaults = .standard
    ) {
        self.playback = playback
        self.lyrics = lyrics
        self.playlist = playlist
        self.defaults = defaults
        let storedHex = defaults.string(forKey: DefaultsKey.themeHex) ?? AppTheme.defaultHex
        self.themeColor = AppTheme.color(fromHex: storedHex) ?? AppTheme.defaultColor
        let storedUsage = defaults.string(forKey: DefaultsKey.themeUsageMode) ?? ""
        self.themeUsageMode = ThemeUsageMode(rawValue: storedUsage) ?? .subtle
    }

    func bootstrap() {
        // 状态栏样式、循环模式、歌词偏移由各自模块启动时读取；主题色由主界面在 configure 时应用。
    }

    // MARK: - 主题色

    var themeColorHex: String {
        AppTheme.hexString(from: themeColor)
    }

    func setThemeColor(_ color: NSColor) {
        let candidate = color.usingColorSpace(.sRGB) ?? color
        // 主题色统一存为不透明纯色，避免颜色面板里误调透明度导致按钮发虚。
        let normalized = NSColor(
            srgbRed: min(max(candidate.redComponent, 0), 1),
            green: min(max(candidate.greenComponent, 0), 1),
            blue: min(max(candidate.blueComponent, 0), 1),
            alpha: 1
        )
        themeColor = normalized
        defaults.set(AppTheme.hexString(from: normalized), forKey: DefaultsKey.themeHex)
        NotificationCenter.default.post(
            name: .settingsThemeDidChange,
            object: self,
            userInfo: ["color": normalized]
        )
    }

    func resetThemeColor() {
        setThemeColor(AppTheme.defaultColor)
    }

    /// V1.4：切换主题色使用模式（朴素 / 丰富）并立即广播，主界面与沉浸页实时刷新。
    func setThemeUsageMode(_ mode: ThemeUsageMode) {
        guard mode != themeUsageMode else { return }
        themeUsageMode = mode
        defaults.set(mode.rawValue, forKey: DefaultsKey.themeUsageMode)
        NotificationCenter.default.post(
            name: .settingsThemeUsageDidChange,
            object: self,
            userInfo: ["mode": mode.rawValue]
        )
    }

    // MARK: - 窗口行为

    /// V1.4：点击主窗口红色关闭按钮时是挂在后台还是完全退出，默认挂在后台。
    var windowCloseAction: WindowCloseAction {
        get {
            let raw = defaults.string(forKey: WindowCloseAction.defaultsKey) ?? ""
            return WindowCloseAction(rawValue: raw) ?? .keepInBackground
        }
        set {
            defaults.set(newValue.rawValue, forKey: WindowCloseAction.defaultsKey)
        }
    }

    // MARK: - 布局设置

    /// 主界面右侧歌词面板宽度（像素），默认 330，可在设置窗口 260…640 间调整。
    var lyricsPanelWidth: Int {
        get {
            guard defaults.object(forKey: DefaultsKey.lyricsPanelWidth) != nil else {
                return Self.defaultLyricsPanelWidth
            }
            return Self.clampLyricsPanelWidth(defaults.integer(forKey: DefaultsKey.lyricsPanelWidth))
        }
        set {
            let clamped = Self.clampLyricsPanelWidth(newValue)
            defaults.set(clamped, forKey: DefaultsKey.lyricsPanelWidth)
            NotificationCenter.default.post(
                name: .settingsLyricsWidthDidChange,
                object: self,
                userInfo: [SettingsUserInfoKey.lyricsPanelWidth: clamped]
            )
        }
    }

    // MARK: - 歌单设置

    /// 启动时是否自动恢复上次歌单，默认开启。
    var autoRestorePlaylist: Bool {
        get {
            if defaults.object(forKey: DefaultsKey.autoRestore) == nil { return true }
            return defaults.bool(forKey: DefaultsKey.autoRestore)
        }
        set {
            defaults.set(newValue, forKey: DefaultsKey.autoRestore)
        }
    }

    /// 导入文件夹时是否追加到当前歌单，默认关闭（即替换当前歌单）。
    var appendFolderOnImport: Bool {
        get { defaults.bool(forKey: DefaultsKey.appendOnImport) }
        set { defaults.set(newValue, forKey: DefaultsKey.appendOnImport) }
    }

    var playlistSummary: String {
        let tracks = playlist.tracks
        guard !tracks.isEmpty else { return "当前歌单为空" }
        let lyricCount = tracks.filter(\.hasLyrics).count
        let name = playlist.sourceFolder?.lastPathComponent ?? "我的歌单"
        return "当前歌单：\(name) · \(tracks.count) 首歌曲 · \(lyricCount) 首带歌词"
    }

    // MARK: - 状态栏文字样式

    var statusBarStyle: StatusBarStyle {
        get { StatusBarStyleStore.load(from: defaults) }
        set {
            StatusBarStyleStore.save(newValue, to: defaults)
            NotificationCenter.default.post(name: .statusBarStyleDidChange, object: self)
        }
    }

    // MARK: - 窗口

    func showSettingsWindow() {
        if settingsWindowController == nil {
            settingsWindowController = SettingsWindowController(settings: self)
        }
        settingsWindowController?.showWindow(nil)
        settingsWindowController?.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
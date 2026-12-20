//
//  StatusBarTextFormatter.swift
//  LyricBar
//
//  职责：模块 5 / 7 共用的状态栏文字样式与格式化工具（纯 Foundation）：
//  字号、最大字数、超长处理方式（截断 / 简单滚动）、UserDefaults 读写。
//

import Foundation

enum StatusBarTextSize: String, CaseIterable, Sendable {
    case small
    case medium
    case large

    var title: String {
        switch self {
        case .small: return "小"
        case .medium: return "标准"
        case .large: return "大"
        }
    }

    var pointSize: CGFloat {
        switch self {
        case .small: return 11
        case .medium: return 12
        case .large: return 13
        }
    }
}

enum StatusBarOverflowMode: String, CaseIterable, Sendable {
    case truncate
    case scroll

    var title: String {
        switch self {
        case .truncate: return "截断（…）"
        case .scroll: return "简单滚动"
        }
    }
}

struct StatusBarStyle: Equatable, Sendable {
    var textSize: StatusBarTextSize = .medium
    var maxCharacters: Int = 12
    var overflowMode: StatusBarOverflowMode = .truncate

    static let `default` = StatusBarStyle()
    static let allowedCharacterCounts = [8, 12, 16, 20]
}

enum StatusBarStyleStore {
    static let textSizeKey = "statusBar.textSize"
    static let maxCharactersKey = "statusBar.maxCharacters"
    static let overflowModeKey = "statusBar.overflowMode"

    static func load(from defaults: UserDefaults) -> StatusBarStyle {
        var style = StatusBarStyle.default
        if let rawSize = defaults.string(forKey: textSizeKey),
           let size = StatusBarTextSize(rawValue: rawSize) {
            style.textSize = size
        }
        if let rawOverflow = defaults.string(forKey: overflowModeKey),
           let overflow = StatusBarOverflowMode(rawValue: rawOverflow) {
            style.overflowMode = overflow
        }
        let storedCount = defaults.integer(forKey: maxCharactersKey)
        if StatusBarStyle.allowedCharacterCounts.contains(storedCount) {
            style.maxCharacters = storedCount
        } else if storedCount > 0 {
            style.maxCharacters = min(max(storedCount, 4), 40)
        }
        return style
    }

    static func save(_ style: StatusBarStyle, to defaults: UserDefaults) {
        defaults.set(style.textSize.rawValue, forKey: textSizeKey)
        defaults.set(min(max(style.maxCharacters, 4), 40), forKey: maxCharactersKey)
        defaults.set(style.overflowMode.rawValue, forKey: overflowModeKey)
    }
}

enum StatusBarTextFormatter {
    /// 滚动时在歌词与开头之间插入的分隔符。
    static let scrollSeparator = "   ·   "

    /// 超长截断：保留前 maxCharacters-1 个字符并追加省略号。
    static func truncated(_ text: String, maxCharacters: Int) -> String {
        let limit = max(4, maxCharacters)
        if text.count <= limit { return text }
        return String(text.prefix(limit - 1)) + "…"
    }

    /// 简单滚动：把文本与分隔符拼成循环带，返回从 offset 开始的 maxCharacters 个字符窗口。
    static func scrollingWindow(_ text: String, maxCharacters: Int, offset: Int) -> String {
        let limit = max(4, maxCharacters)
        if text.count <= limit { return text }

        let characters = Array(text + scrollSeparator)
        guard !characters.isEmpty else { return text }
        let start = ((offset % characters.count) + characters.count) % characters.count

        var result = ""
        result.reserveCapacity(limit)
        for index in 0..<limit {
            result.append(characters[(start + index) % characters.count])
        }
        return result
    }

    static func displayText(for text: String, style: StatusBarStyle, scrollOffset: Int = 0) -> String {
        switch style.overflowMode {
        case .truncate:
            return truncated(text, maxCharacters: style.maxCharacters)
        case .scroll:
            return scrollingWindow(text, maxCharacters: style.maxCharacters, offset: scrollOffset)
        }
    }

    static func needsScrolling(_ text: String, style: StatusBarStyle) -> Bool {
        style.overflowMode == .scroll && text.count > max(4, style.maxCharacters)
    }
}

extension Notification.Name {
    /// 状态栏文字样式变化；StatusBarModule 收到后重新读取 UserDefaults 并刷新。
    static let statusBarStyleDidChange = Notification.Name("LyricBar.statusBar.styleDidChange")
}
//
//  LyricsModule.swift
//  LyricBar
//
//  职责：模块 4「LRC 歌词解析与时间对齐」。监听播放器切歌与时间更新，
//  自动加载同目录同名 .lrc，按当前播放时间定位歌词行，并支持毫秒级时间偏移。
//

import Foundation

extension Notification.Name {
    static let lyricsDocumentDidChange = Notification.Name("LyricBar.lyrics.documentDidChange")
    static let lyricsCurrentLineDidChange = Notification.Name("LyricBar.lyrics.currentLineDidChange")
    static let lyricsOffsetDidChange = Notification.Name("LyricBar.lyrics.offsetDidChange")
}

enum LyricsUserInfoKey {
    static let index = "index"
    static let text = "text"
    static let hasLyrics = "hasLyrics"
    static let lineCount = "lineCount"
    static let offsetMilliseconds = "offsetMilliseconds"
}

@MainActor
final class LyricsModule: AppModule {
    private weak var playback: PlaybackModule?
    private let defaults: UserDefaults
    private var observers: [NSObjectProtocol] = []

    private(set) var lines: [LyricLine] = []
    private(set) var currentLineIndex: Int?
    private(set) var currentTrack: Track?
    private(set) var lyricURL: URL?
    private(set) var offsetMilliseconds = 0

    private enum DefaultsKey {
        static let offsetMilliseconds = "lyrics.offsetMilliseconds"
    }

    /// 偏移上限 ±60 秒，避免误输入导致歌词完全不可见。
    private static let allowedOffsetRange = -60_000...60_000

    init(playback: PlaybackModule, defaults: UserDefaults = .standard) {
        self.playback = playback
        self.defaults = defaults
    }

    func bootstrap() {
        offsetMilliseconds = Self.clampOffset(defaults.integer(forKey: DefaultsKey.offsetMilliseconds))
        guard let playback else { return }

        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: .playbackTrackDidChange,
            object: playback,
            queue: .main
        ) { [weak self] notification in
            let track = notification.userInfo?[PlaybackUserInfoKey.track] as? Track
            Task { @MainActor [weak self] in
                self?.loadLyrics(for: track)
            }
        })

        observers.append(center.addObserver(
            forName: .playbackTimeDidUpdate,
            object: playback,
            queue: .main
        ) { [weak self] notification in
            guard let time = notification.userInfo?[PlaybackUserInfoKey.currentTime] as? TimeInterval else {
                return
            }
            Task { @MainActor [weak self] in
                _ = self?.update(playbackTime: time)
            }
        })
    }

    // MARK: - 只读状态

    var hasLyrics: Bool { !lines.isEmpty }

    var currentLineText: String? {
        guard let index = currentLineIndex, lines.indices.contains(index) else { return nil }
        return lines[index].text
    }

    // MARK: - 加载与定位

    /// 切歌时调用：读取 track.lyricURL 指向的本地 LRC；无歌词时清空歌词列表。
    func loadLyrics(for track: Track?) {
        currentTrack = track
        lyricURL = track?.lyricURL
        lines = lyricURL.map { LRCParser.lines(fromFileAt: $0) } ?? []
        currentLineIndex = nil

        postDocumentDidChange()
        _ = update(playbackTime: playback?.currentTime ?? 0)
    }

    /// 纯时间定位：返回不晚于“播放时间 - 偏移”的最后一行歌词。
    ///
    /// 偏移为正数时歌词延后出现（适合歌词比声音早的情况）；负数时提前出现。
    func lineIndex(atPlaybackTime time: TimeInterval) -> Int? {
        guard !lines.isEmpty, time.isFinite else { return nil }

        let effectiveTime = time - Double(offsetMilliseconds) / 1000.0
        let tolerance = 0.0005

        var lowerBound = 0
        var upperBound = lines.count - 1
        var matchedIndex: Int?

        while lowerBound <= upperBound {
            let middle = (lowerBound + upperBound) / 2
            if lines[middle].time <= effectiveTime + tolerance {
                matchedIndex = middle
                lowerBound = middle + 1
            } else {
                upperBound = middle - 1
            }
        }
        return matchedIndex
    }

    /// 由播放器时间更新触发的入口；当前行变化时广播通知。
    @discardableResult
    func update(playbackTime time: TimeInterval) -> Int? {
        let newIndex = lineIndex(atPlaybackTime: time)
        guard newIndex != currentLineIndex else { return currentLineIndex }

        currentLineIndex = newIndex
        postCurrentLineDidChange()
        return newIndex
    }

    // MARK: - 歌词时间偏移（毫秒）

    func setOffset(milliseconds: Int) {
        let clamped = Self.clampOffset(milliseconds)
        guard clamped != offsetMilliseconds else { return }

        offsetMilliseconds = clamped
        defaults.set(clamped, forKey: DefaultsKey.offsetMilliseconds)
        NotificationCenter.default.post(
            name: .lyricsOffsetDidChange,
            object: self,
            userInfo: [LyricsUserInfoKey.offsetMilliseconds: clamped]
        )

        // 偏移改变后立即按当前播放时间重新定位，不必等到下一次 0.2 秒刷新。
        _ = update(playbackTime: playback?.currentTime ?? 0)
    }

    func adjustOffset(by deltaMilliseconds: Int) {
        setOffset(milliseconds: offsetMilliseconds + deltaMilliseconds)
    }

    // MARK: - 通知

    private func postDocumentDidChange() {
        NotificationCenter.default.post(
            name: .lyricsDocumentDidChange,
            object: self,
            userInfo: [
                LyricsUserInfoKey.hasLyrics: hasLyrics,
                LyricsUserInfoKey.lineCount: lines.count
            ]
        )
    }

    private func postCurrentLineDidChange() {
        var info: [String: Any] = [LyricsUserInfoKey.index: currentLineIndex ?? -1]
        if let currentLineText {
            info[LyricsUserInfoKey.text] = currentLineText
        }
        NotificationCenter.default.post(
            name: .lyricsCurrentLineDidChange,
            object: self,
            userInfo: info
        )
    }

    private static func clampOffset(_ value: Int) -> Int {
        min(max(value, allowedOffsetRange.lowerBound), allowedOffsetRange.upperBound)
    }

    deinit {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
    }
}
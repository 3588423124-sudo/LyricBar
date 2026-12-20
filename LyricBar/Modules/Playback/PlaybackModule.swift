//
//  PlaybackModule.swift
//  LyricBar
//
//  职责：模块 3「音频播放控制」。封装 AVPlayer，提供播放/暂停、上一首/下一首、
//  进度跳转、音量、自动切歌与三种循环模式；通过 NotificationCenter 广播状态。
//

import Foundation
import AVFoundation

enum PlaybackState: String, Sendable {
    case stopped
    case playing
    case paused
}

/// 循环模式：仅影响“当前歌曲自然播放结束”时的行为；手动上一首/下一首始终首尾循环。
enum RepeatMode: String, CaseIterable, Sendable {
    case off
    case list
    case single

    var title: String {
        switch self {
        case .off: return "关闭循环"
        case .list: return "列表循环"
        case .single: return "单曲循环"
        }
    }

    var symbolName: String {
        switch self {
        case .single: return "repeat.1"
        case .off, .list: return "repeat"
        }
    }

    var next: RepeatMode {
        switch self {
        case .off: return .list
        case .list: return .single
        case .single: return .off
        }
    }
}

extension Notification.Name {
    static let playbackTrackDidChange = Notification.Name("LyricBar.playback.trackDidChange")
    static let playbackStateDidChange = Notification.Name("LyricBar.playback.stateDidChange")
    static let playbackTimeDidUpdate = Notification.Name("LyricBar.playback.timeDidUpdate")
    static let playbackRepeatModeDidChange = Notification.Name("LyricBar.playback.repeatModeDidChange")
    static let playbackDidFail = Notification.Name("LyricBar.playback.didFail")
    /// 音量变化（来自系统输出音量监听或应用内调节），userInfo[volume] 为 0…1。
    static let playbackVolumeDidChange = Notification.Name("LyricBar.playback.volumeDidChange")
}

enum PlaybackUserInfoKey {
    static let track = "track"
    static let index = "index"
    static let state = "state"
    static let currentTime = "currentTime"
    static let duration = "duration"
    static let repeatMode = "repeatMode"
    static let error = "error"
    static let volume = "volume"
}

@MainActor
final class PlaybackModule: NSObject, AppModule {
    private let player = AVPlayer()
    private let defaults: UserDefaults
    private let enableSystemVolumeSync: Bool
    /// 系统输出音量桥接（CoreAudio）；设备不支持软件音量时回退到应用内音量。
    private let systemVolume = SystemVolumeController()
    private var fallbackVolume: Float = 0.8
    private var lastPublishedVolume: Float = -1

    private(set) var tracks: [Track] = []
    private(set) var currentIndex: Int?
    private(set) var state: PlaybackState = .stopped
    private(set) var repeatMode: RepeatMode = .list
    private(set) var isCurrentItemFinished = false

    private var timeObserverToken: Any?
    private var itemEndObserver: NSObjectProtocol?
    private var itemFailureObserver: NSObjectProtocol?
    private var itemStatusObservation: NSKeyValueObservation?
    /// 每次加载新曲目递增，用于丢弃旧 AVPlayerItem 迟到的回调。
    private var playbackGeneration = 0

    private enum DefaultsKey {
        static let repeatMode = "playback.repeatMode"
        static let volume = "playback.volume"
    }

    /// enableSystemVolumeSync 默认开启；独立自测传 false，避免修改宿主机的真实系统音量。
    init(defaults: UserDefaults = .standard, enableSystemVolumeSync: Bool = true) {
        self.defaults = defaults
        self.enableSystemVolumeSync = enableSystemVolumeSync
        super.init()
    }

    // MARK: - 只读状态

    var currentTrack: Track? {
        guard let index = currentIndex, tracks.indices.contains(index) else { return nil }
        return tracks[index]
    }

    var currentTime: TimeInterval {
        let seconds = player.currentTime().seconds
        return seconds.isFinite ? max(0, seconds) : 0
    }

    var duration: TimeInterval {
        if let itemDuration = player.currentItem?.duration.seconds,
           itemDuration.isFinite,
           itemDuration > 0 {
            return itemDuration
        }
        return currentTrack?.duration ?? 0
    }

    var volume: Float {
        if enableSystemVolumeSync, let systemCurrent = systemVolume.currentVolume {
            return systemCurrent
        }
        return fallbackVolume
    }

    // MARK: - 生命周期

    func bootstrap() {
        // 本地文件无需缓冲等待，关闭自动等待以降低起播延迟。
        player.automaticallyWaitsToMinimizeStalling = false
        player.actionAtItemEnd = .pause

        if let rawMode = defaults.string(forKey: DefaultsKey.repeatMode),
           let storedMode = RepeatMode(rawValue: rawMode) {
            repeatMode = storedMode
        }

        if enableSystemVolumeSync {
            systemVolume.onChange = { [weak self] newVolume in
                Task { @MainActor [weak self] in
                    self?.handleSystemVolumeChange(newVolume)
                }
            }
            systemVolume.start()
            if let initialSystemVolume = systemVolume.currentVolume {
                fallbackVolume = initialSystemVolume
                player.volume = 1.0
                lastPublishedVolume = initialSystemVolume
                defaults.set(initialSystemVolume, forKey: DefaultsKey.volume)
                NSLog(
                    "[LyricBar] 已接入系统音量：当前 %d%%（输出设备：%@）",
                    Int(round(initialSystemVolume * 100)),
                    systemVolume.outputDeviceName ?? "未知设备"
                )
            } else {
                restoreFallbackVolume()
                NSLog("[LyricBar] 当前输出设备不支持软件音量控制，回退为应用内音量")
            }
        } else {
            restoreFallbackVolume()
        }

        installPeriodicTimeObserver()
    }

    private func restoreFallbackVolume() {
        if defaults.object(forKey: DefaultsKey.volume) != nil {
            fallbackVolume = SystemVolumeController.clamped(defaults.float(forKey: DefaultsKey.volume))
        } else {
            fallbackVolume = 0.8
        }
        player.volume = fallbackVolume
        lastPublishedVolume = fallbackVolume
    }

    /// 系统输出音量被外部（菜单栏 / 键盘 / 控制中心）改变时调用。
    private func handleSystemVolumeChange(_ newVolume: Float) {
        let clamped = SystemVolumeController.clamped(newVolume)
        fallbackVolume = clamped
        if systemVolume.isAvailable {
            player.volume = 1.0
        } else {
            player.volume = clamped
        }
        defaults.set(clamped, forKey: DefaultsKey.volume)
        publishVolumeChangeIfNeeded(clamped)
    }

    private func installPeriodicTimeObserver() {
        guard timeObserverToken == nil else { return }
        // 每 0.2 秒刷新进度与歌词，兼顾逐句同步与低内存/低 CPU 占用。
        let interval = CMTime(seconds: 0.2, preferredTimescale: 600)
        timeObserverToken = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            let seconds = time.seconds
            Task { @MainActor [weak self] in
                self?.handlePeriodicTime(seconds)
            }
        }
    }

    private func handlePeriodicTime(_ seconds: TimeInterval) {
        guard seconds.isFinite else { return }
        postTimeUpdate(currentTime: max(0, seconds), duration: duration)
    }

    // MARK: - 歌单与切歌

    /// 替换歌单并停止当前播放；新歌单不会自动起播，由用户点击歌曲决定。
    func setPlaylist(_ newTracks: [Track]) {
        playbackGeneration += 1
        removeItemObservers()
        player.pause()
        player.replaceCurrentItem(with: nil)

        tracks = newTracks
        currentIndex = nil
        isCurrentItemFinished = false
        state = .stopped

        postTrackDidChange()
        postStateDidChange()
        postTimeUpdate(currentTime: 0, duration: 0)
    }

    /// 歌单局部编辑（添加、追加导入、移除单曲）时更新曲目列表，尽量保留当前播放：
    /// - 当前曲目仍在列表中：只同步索引与选中行，不打断 AVPlayer；
    /// - 当前曲目被移除：加载原位置的相邻曲目，原本播放中则自动续播；
    /// - 歌单被清空：停止播放并清空 AVPlayerItem。
    func applyPlaylistEdit(_ newTracks: [Track]) {
        let previousTrack = currentTrack
        let previousIndex = currentIndex
        let wasPlaying = state == .playing

        guard !newTracks.isEmpty else {
            playbackGeneration += 1
            removeItemObservers()
            player.pause()
            player.replaceCurrentItem(with: nil)

            tracks = []
            currentIndex = nil
            isCurrentItemFinished = false
            state = .stopped

            postTrackDidChange()
            postStateDidChange()
            postTimeUpdate(currentTime: 0, duration: 0)
            return
        }

        if let previousTrack,
           let newIndex = newTracks.firstIndex(where: {
               $0.fileURL.standardizedFileURL == previousTrack.fileURL.standardizedFileURL
           }) {
            tracks = newTracks
            currentIndex = newIndex
            postTrackDidChange()
            postTimeUpdate(currentTime: currentTime, duration: duration)
            return
        }

        tracks = newTracks
        if let previousIndex {
            let targetIndex = min(max(previousIndex, 0), newTracks.count - 1)
            loadTrack(at: targetIndex, autoPlay: wasPlaying)
        } else {
            // 之前没有选中任何曲目：只更新列表，不自动起播。
            postTrackDidChange()
        }
    }

    /// 播放指定行；如果点击的是当前暂停的曲目则继续播放。
    func play(trackAt index: Int) {
        guard tracks.indices.contains(index) else { return }

        if currentIndex == index, player.currentItem != nil {
            switch state {
            case .playing:
                return
            case .paused:
                resume()
            case .stopped:
                if isCurrentItemFinished {
                    state = .playing
                    postStateDidChange()
                    restartCurrentItemAndPlay()
                } else {
                    resume()
                }
            }
            return
        }

        loadTrack(at: index, autoPlay: true)
    }

    func togglePlayPause() {
        switch state {
        case .playing:
            pause()
        case .paused:
            resume()
        case .stopped:
            if player.currentItem != nil {
                resume()
            } else if let index = currentIndex ?? tracks.indices.first {
                loadTrack(at: index, autoPlay: true)
            }
        }
    }

    func pause() {
        guard state == .playing else { return }
        player.pause()
        state = .paused
        postStateDidChange()
        postTimeUpdate(currentTime: currentTime, duration: duration)
    }

    func resume() {
        guard player.currentItem != nil else {
            if let index = currentIndex ?? tracks.indices.first {
                loadTrack(at: index, autoPlay: true)
            }
            return
        }

        if isCurrentItemFinished {
            state = .playing
            postStateDidChange()
            restartCurrentItemAndPlay()
            return
        }

        state = .playing
        player.play()
        postStateDidChange()
    }

    /// 手动下一首：首尾循环，曲目播放中或暂停时点击都会开始播放下一首。
    func next() {
        guard !tracks.isEmpty else { return }
        let target = ((currentIndex ?? -1) + 1) % tracks.count
        loadTrack(at: target, autoPlay: true)
    }

    /// 手动上一首：首尾循环。
    func previous() {
        guard !tracks.isEmpty else { return }
        let target: Int
        if let index = currentIndex {
            target = (index - 1 + tracks.count) % tracks.count
        } else {
            target = 0
        }
        loadTrack(at: target, autoPlay: true)
    }

    // MARK: - 进度、音量与循环模式

    /// 跳转到指定秒数；拖动进度条松手后调用。
    func seek(to seconds: TimeInterval) {
        guard player.currentItem != nil else { return }

        let upperBound = max(duration, 0)
        let target = min(max(seconds.isFinite ? seconds : 0, 0), upperBound)
        if target < upperBound - 0.05 {
            isCurrentItemFinished = false
        }

        let generation = playbackGeneration
        let time = CMTime(seconds: target, preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.playbackGeneration == generation else { return }
                self.postTimeUpdate(currentTime: target, duration: self.duration)
            }
        }
    }

    func setVolume(_ newValue: Float) {
        let clamped = SystemVolumeController.clamped(newValue)
        fallbackVolume = clamped
        defaults.set(clamped, forKey: DefaultsKey.volume)

        if enableSystemVolumeSync, systemVolume.isAvailable, systemVolume.setVolume(clamped) {
            // 音量由系统输出设备统一控制，避免 AVPlayer 二次衰减。
            player.volume = 1.0
        } else {
            player.volume = clamped
        }
        publishVolumeChangeIfNeeded(clamped)
    }

    private func publishVolumeChangeIfNeeded(_ newVolume: Float) {
        let clamped = SystemVolumeController.clamped(newVolume)
        guard lastPublishedVolume < 0 || abs(clamped - lastPublishedVolume) > 0.001 else { return }
        lastPublishedVolume = clamped
        NotificationCenter.default.post(
            name: .playbackVolumeDidChange,
            object: self,
            userInfo: [PlaybackUserInfoKey.volume: clamped]
        )
    }

    func cycleRepeatMode() {
        setRepeatMode(repeatMode.next)
    }

    func setRepeatMode(_ mode: RepeatMode) {
        guard repeatMode != mode else { return }
        repeatMode = mode
        defaults.set(mode.rawValue, forKey: DefaultsKey.repeatMode)
        postRepeatModeDidChange()
    }

    // MARK: - AVPlayerItem 加载与结束处理

    private func loadTrack(at index: Int, autoPlay: Bool) {
        guard tracks.indices.contains(index) else { return }
        let track = tracks[index]

        playbackGeneration += 1
        let generation = playbackGeneration
        removeItemObservers()
        currentIndex = index
        isCurrentItemFinished = false

        let item = AVPlayerItem(url: track.fileURL)
        observe(item: item, generation: generation)
        player.replaceCurrentItem(with: item)

        postTrackDidChange()
        postTimeUpdate(currentTime: 0, duration: track.duration)

        if autoPlay {
            state = .playing
            player.play()
            postStateDidChange()
        } else {
            state = .stopped
            postStateDidChange()
        }
    }

    private func observe(item: AVPlayerItem, generation: Int) {
        itemStatusObservation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            guard item.status == .failed else { return }
            let nsError = (item.error as NSError?) ?? NSError(
                domain: "LyricBar.Playback",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "无法加载这个音频文件。"]
            )
            Task { @MainActor [weak self] in
                self?.handlePlaybackFailure(nsError, generation: generation)
            }
        }

        itemEndObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleItemDidEnd(generation: generation)
            }
        }

        itemFailureObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] notification in
            let nsError = (notification.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? NSError)
                ?? NSError(
                    domain: "LyricBar.Playback",
                    code: -2,
                    userInfo: [NSLocalizedDescriptionKey: "播放过程中发生错误。"]
                )
            Task { @MainActor [weak self] in
                self?.handlePlaybackFailure(nsError, generation: generation)
            }
        }
    }

    /// 当前曲目自然播放结束：按循环模式单曲重播、切下一首或停止。
    private func handleItemDidEnd(generation: Int) {
        guard playbackGeneration == generation,
              let index = currentIndex,
              tracks.indices.contains(index) else {
            return
        }

        isCurrentItemFinished = true

        switch repeatMode {
        case .single:
            restartCurrentItemAndPlay()

        case .list:
            let nextIndex = (index + 1) % tracks.count
            loadTrack(at: nextIndex, autoPlay: true)

        case .off:
            if index + 1 < tracks.count {
                loadTrack(at: index + 1, autoPlay: true)
            } else {
                player.pause()
                state = .stopped
                postStateDidChange()
                // 播放到列表末尾且关闭循环：把播放头归零，保证 currentTime 与界面显示一致。
                let generation = playbackGeneration
                player.currentItem?.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        guard let self, self.playbackGeneration == generation else { return }
                        self.postTimeUpdate(currentTime: 0, duration: self.duration)
                    }
                }
            }
        }
    }

    /// 从 0 秒重新播放当前 AVPlayerItem，用于单曲循环或播放结束后再次点击播放。
    private func restartCurrentItemAndPlay() {
        guard let item = player.currentItem else { return }
        let generation = playbackGeneration
        item.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] finished in
            Task { @MainActor [weak self] in
                guard let self,
                      finished,
                      self.playbackGeneration == generation else {
                    return
                }
                self.isCurrentItemFinished = false
                self.postTimeUpdate(currentTime: 0, duration: self.duration)
                if self.state == .playing {
                    self.player.play()
                }
            }
        }
    }

    private func handlePlaybackFailure(_ error: NSError, generation: Int) {
        guard playbackGeneration == generation else { return }
        player.pause()
        state = .stopped
        postStateDidChange()
        NotificationCenter.default.post(
            name: .playbackDidFail,
            object: self,
            userInfo: [PlaybackUserInfoKey.error: error]
        )
    }

    private func removeItemObservers() {
        itemStatusObservation?.invalidate()
        itemStatusObservation = nil
        if let token = itemEndObserver {
            NotificationCenter.default.removeObserver(token)
            itemEndObserver = nil
        }
        if let token = itemFailureObserver {
            NotificationCenter.default.removeObserver(token)
            itemFailureObserver = nil
        }
    }

    // MARK: - 状态通知

    private func postTrackDidChange() {
        var info: [String: Any] = [PlaybackUserInfoKey.index: currentIndex ?? -1]
        if let currentTrack {
            info[PlaybackUserInfoKey.track] = currentTrack
        }
        NotificationCenter.default.post(name: .playbackTrackDidChange, object: self, userInfo: info)
    }

    private func postStateDidChange() {
        NotificationCenter.default.post(
            name: .playbackStateDidChange,
            object: self,
            userInfo: [PlaybackUserInfoKey.state: state.rawValue]
        )
    }

    private func postTimeUpdate(currentTime: TimeInterval, duration: TimeInterval) {
        NotificationCenter.default.post(
            name: .playbackTimeDidUpdate,
            object: self,
            userInfo: [
                PlaybackUserInfoKey.currentTime: currentTime,
                PlaybackUserInfoKey.duration: duration
            ]
        )
    }

    private func postRepeatModeDidChange() {
        NotificationCenter.default.post(
            name: .playbackRepeatModeDidChange,
            object: self,
            userInfo: [PlaybackUserInfoKey.repeatMode: repeatMode.rawValue]
        )
    }

    deinit {
        if let token = timeObserverToken {
            player.removeTimeObserver(token)
        }
        if let itemEndObserver {
            NotificationCenter.default.removeObserver(itemEndObserver)
        }
        if let itemFailureObserver {
            NotificationCenter.default.removeObserver(itemFailureObserver)
        }
        itemStatusObservation?.invalidate()
        systemVolume.stop()
    }
}
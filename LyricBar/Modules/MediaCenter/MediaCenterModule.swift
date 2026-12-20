//
//  MediaCenterModule.swift
//  LyricBar
//
//  职责：模块 6「系统媒体中心集成」。
//  通过 MPNowPlayingInfoCenter 推送曲名、歌手、专辑、封面、时长、进度与播放状态；
//  通过 MPRemoteCommandCenter 响应系统媒体按键、控制中心的播放/暂停、切歌与进度拖动。
//

import AppKit
import MediaPlayer

@MainActor
final class MediaCenterModule: NSObject, AppModule {
    private weak var playback: PlaybackModule?

    private var observers: [NSObjectProtocol] = []
    private var commandTargets: [(command: MPRemoteCommand, token: Any)] = []

    private var cachedArtworkTrackURL: URL?
    private var cachedArtwork: MPMediaItemArtwork?

    private var lastPublishedTrackURL: URL?
    private var lastPublishedElapsed: TimeInterval = -1

    init(playback: PlaybackModule) {
        self.playback = playback
    }

    func bootstrap() {
        registerRemoteCommands()
        registerNotifications()
        publishNowPlaying()
    }

    // MARK: - 远程命令

    private func registerRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()

        addTarget(center.playCommand) { [weak self] _ in
            Task { @MainActor [weak self] in self?.playback?.resume() }
            return .success
        }

        addTarget(center.pauseCommand) { [weak self] _ in
            Task { @MainActor [weak self] in self?.playback?.pause() }
            return .success
        }

        addTarget(center.togglePlayPauseCommand) { [weak self] _ in
            Task { @MainActor [weak self] in self?.playback?.togglePlayPause() }
            return .success
        }

        addTarget(center.nextTrackCommand) { [weak self] _ in
            Task { @MainActor [weak self] in self?.playback?.next() }
            return .success
        }

        addTarget(center.previousTrackCommand) { [weak self] _ in
            Task { @MainActor [weak self] in self?.playback?.previous() }
            return .success
        }

        addTarget(center.changePlaybackPositionCommand) { [weak self] event in
            guard let positionEvent = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            let position = positionEvent.positionTime
            Task { @MainActor [weak self] in
                self?.playback?.seek(to: position)
            }
            return .success
        }

        updateCommandAvailability()
    }

    private func addTarget(
        _ command: MPRemoteCommand,
        handler: @escaping (MPRemoteCommandEvent) -> MPRemoteCommandHandlerStatus
    ) {
        let token = command.addTarget(handler: handler)
        command.isEnabled = true
        commandTargets.append((command, token))
    }

    private func updateCommandAvailability() {
        let hasTracks = !(playback?.tracks.isEmpty ?? true)
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.isEnabled = hasTracks
        center.pauseCommand.isEnabled = hasTracks
        center.togglePlayPauseCommand.isEnabled = hasTracks
        center.nextTrackCommand.isEnabled = hasTracks
        center.previousTrackCommand.isEnabled = hasTracks
        center.changePlaybackPositionCommand.isEnabled = hasTracks
    }

    // MARK: - 通知订阅

    private func registerNotifications() {
        guard let playback else { return }
        let center = NotificationCenter.default

        observers.append(center.addObserver(
            forName: .playbackTrackDidChange,
            object: playback,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.publishNowPlaying()
            }
        })

        observers.append(center.addObserver(
            forName: .playbackStateDidChange,
            object: playback,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.publishNowPlaying()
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
                self?.handleTimeUpdate(currentTime: currentTime, duration: duration)
            }
        })

        observers.append(center.addObserver(
            forName: .playbackDidFail,
            object: playback,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.publishNowPlaying()
            }
        })
    }

    // MARK: - 推送 Now Playing

    private func publishNowPlaying() {
        let infoCenter = MPNowPlayingInfoCenter.default()
        updateCommandAvailability()

        guard let playback, let track = playback.currentTrack else {
            infoCenter.nowPlayingInfo = nil
            infoCenter.playbackState = .stopped
            lastPublishedTrackURL = nil
            lastPublishedElapsed = 0
            cachedArtworkTrackURL = nil
            cachedArtwork = nil
            return
        }

        let duration = max(playback.duration, track.duration)
        let elapsed = max(0, playback.currentTime)
        let isPlaying = playback.state == .playing
        let hasEmbeddedArtwork = track.hasArtwork

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyAlbumTitle: track.album,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: elapsed,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0
        ]

        if let artwork = artwork(for: track) {
            info[MPMediaItemPropertyArtwork] = artwork
        }

        infoCenter.nowPlayingInfo = info
        switch playback.state {
        case .playing:
            infoCenter.playbackState = .playing
        case .paused:
            infoCenter.playbackState = .paused
        case .stopped:
            infoCenter.playbackState = .stopped
        }

        lastPublishedTrackURL = track.fileURL
        lastPublishedElapsed = elapsed

        NSLog(
            "[LyricBar] 系统媒体中心已更新：%@ — %@（%@，封面：%@）",
            track.title,
            track.artist,
            isPlaying ? "播放中" : (playback.state == .paused ? "已暂停" : "已停止"),
            hasEmbeddedArtwork ? "内嵌封面" : "默认占位封面"
        )
    }

    /// 周期时间更新：播放中最多约每秒刷新一次进度，暂停 / seek / 停止时立即刷新。
    private func handleTimeUpdate(currentTime: TimeInterval, duration: TimeInterval) {
        guard let playback, let track = playback.currentTrack else { return }
        guard lastPublishedTrackURL == track.fileURL else {
            publishNowPlaying()
            return
        }

        let safeTime = max(0, currentTime.isFinite ? currentTime : 0)
        let isPlaying = playback.state == .playing
        if isPlaying, abs(safeTime - lastPublishedElapsed) < 0.95 {
            return
        }

        let infoCenter = MPNowPlayingInfoCenter.default()
        guard var info = infoCenter.nowPlayingInfo else {
            publishNowPlaying()
            return
        }

        let safeDuration = max(duration.isFinite ? duration : 0, track.duration)
        if safeDuration > 0 {
            info[MPMediaItemPropertyPlaybackDuration] = safeDuration
        }
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = safeTime
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        infoCenter.nowPlayingInfo = info
        lastPublishedElapsed = safeTime
    }

    // MARK: - 封面

    private func artwork(for track: Track) -> MPMediaItemArtwork? {
        if cachedArtworkTrackURL == track.fileURL, let cachedArtwork {
            return cachedArtwork
        }

        let image: NSImage
        if let data = track.artworkData, let embedded = NSImage(data: data), embedded.isValid {
            image = embedded
        } else {
            image = Self.makePlaceholderArtwork()
        }

        let artwork = MPMediaItemArtwork(boundsSize: NSSize(width: 512, height: 512)) { _ in
            image
        }
        cachedArtworkTrackURL = track.fileURL
        cachedArtwork = artwork
        return artwork
    }

    /// 无内嵌封面时生成 512×512 的默认封面，避免控制中心显示空白占位。
    private static func makePlaceholderArtwork() -> NSImage {
        let size = NSSize(width: 512, height: 512)
        let image = NSImage(size: size, flipped: false) { rect in
            if let gradient = NSGradient(colors: [
                NSColor(srgbRed: 0.12, green: 0.34, blue: 0.66, alpha: 1),
                NSColor(srgbRed: 0.04, green: 0.12, blue: 0.28, alpha: 1)
            ]) {
                gradient.draw(in: rect, angle: -90)
            } else {
                NSColor(srgbRed: 0.08, green: 0.22, blue: 0.45, alpha: 1).setFill()
                rect.fill()
            }

            let symbol = NSAttributedString(
                string: "♪",
                attributes: [
                    .font: NSFont.systemFont(ofSize: 280, weight: .semibold),
                    .foregroundColor: NSColor.white,
                    .paragraphStyle: {
                        let style = NSMutableParagraphStyle()
                        style.alignment = .center
                        return style
                    }()
                ]
            )
            let symbolSize = symbol.size()
            let origin = NSPoint(
                x: (rect.width - symbolSize.width) / 2,
                y: (rect.height - symbolSize.height) / 2 + 6
            )
            symbol.draw(at: origin)
            return true
        }
        return image
    }

    deinit {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        commandTargets.forEach { entry in
            entry.command.removeTarget(entry.token)
        }
    }
}
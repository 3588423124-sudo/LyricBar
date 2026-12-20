//
//  MusicLibraryScanner.swift
//  LyricBar
//
//  职责：模块 2 的纯本地扫描器。递归遍历文件夹，筛选 mp3 / flac / m4a，
//  用 AVFoundation 读取标题、歌手、专辑、时长、内嵌封面，并查找同目录同名 .lrc。
//

import Foundation
import AVFoundation

/// 一次文件夹导入的统计信息，用于界面摘要、开发日志和自测。
struct ScanReport: Equatable, Sendable {
    let folder: URL
    let audioFileCount: Int
    let lyricFileCount: Int
    let artworkFileCount: Int
    /// 标题等元数据缺失、使用文件名 / 默认值的曲目数量。
    let metadataFallbackCount: Int
    let elapsed: TimeInterval
}

struct MusicLibraryScanResult: Sendable {
    let tracks: [Track]
    let report: ScanReport
}

enum MusicLibraryError: LocalizedError, Equatable {
    case folderNotFound
    case folderUnreadable(String)
    case noSupportedAudioFiles

    var errorDescription: String? {
        switch self {
        case .folderNotFound:
            return "所选文件夹不存在或已被移动。"
        case .folderUnreadable:
            return "没有权限读取所选文件夹，请检查文件夹权限后重试。"
        case .noSupportedAudioFiles:
            return "没有找到支持的音频文件（.mp3、.flac、.m4a）。"
        }
    }
}

enum MusicLibraryScanner {
    static let supportedExtensions: Set<String> = ["mp3", "flac", "m4a"]

    /// 在后台串行扫描文件夹，避免阻塞主线程和一次性占用过多内存。
    static func scan(folder: URL) async throws -> MusicLibraryScanResult {
        try await Task.detached(priority: .userInitiated) {
            try await scanFolder(folder)
        }.value
    }

    /// 扫描一组明确的音频文件（用于「添加歌曲…」与按路径恢复歌单）。
    /// 只保留受支持的常规文件，按输入顺序去重；每个文件仍按同目录同名规则匹配 .lrc。
    static func scanFileURLs(_ urls: [URL]) async throws -> MusicLibraryScanResult {
        try await Task.detached(priority: .userInitiated) {
            let startedAt = Date()
            var seenPaths = Set<String>()
            var audioURLs: [URL] = []

            for rawURL in urls {
                let url = rawURL.standardizedFileURL
                let fileExtension = url.pathExtension.lowercased()
                guard supportedExtensions.contains(fileExtension) else { continue }
                guard seenPaths.insert(url.path).inserted else { continue }

                let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isHiddenKey])
                guard values?.isRegularFile == true, values?.isHidden != true else { continue }
                audioURLs.append(url)
            }

            guard !audioURLs.isEmpty else {
                throw MusicLibraryError.noSupportedAudioFiles
            }

            let folder = audioURLs[0].deletingLastPathComponent()
            return await buildTracks(from: audioURLs, folder: folder, startedAt: startedAt)
        }.value
    }

    // MARK: - 目录遍历

    private static func scanFolder(_ folder: URL) async throws -> MusicLibraryScanResult {
        let startedAt = Date()
        let fileManager = FileManager.default

        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: folder.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            throw MusicLibraryError.folderNotFound
        }
        guard fileManager.isReadableFile(atPath: folder.path) else {
            throw MusicLibraryError.folderUnreadable(folder.path)
        }

        let resourceKeys: [URLResourceKey] = [.isRegularFileKey, .isHiddenKey]
        guard let enumerator = fileManager.enumerator(
            at: folder,
            includingPropertiesForKeys: resourceKeys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants],
            errorHandler: { _, _ in true } // 单个子目录不可读时跳过，继续扫描其余目录。
        ) else {
            throw MusicLibraryError.folderUnreadable(folder.path)
        }

        var audioURLs: [URL] = []
        for case let fileURL as URL in enumerator {
            let fileExtension = fileURL.pathExtension.lowercased()
            guard supportedExtensions.contains(fileExtension) else { continue }

            let values = try? fileURL.resourceValues(forKeys: Set(resourceKeys))
            guard values?.isRegularFile == true, values?.isHidden != true else { continue }
            audioURLs.append(fileURL)
        }

        guard !audioURLs.isEmpty else {
            throw MusicLibraryError.noSupportedAudioFiles
        }

        // 按完整路径做自然排序，保证同一文件夹每次导入的曲目顺序一致。
        audioURLs.sort {
            $0.path.localizedStandardCompare($1.path) == .orderedAscending
        }

        return await buildTracks(from: audioURLs, folder: folder, startedAt: startedAt)
    }

    /// 逐个读取音频元数据并按目录缓存 LRC 索引，供文件夹扫描与文件列表扫描共用。
    private static func buildTracks(
        from audioURLs: [URL],
        folder: URL,
        startedAt: Date
    ) async -> MusicLibraryScanResult {
        let fileManager = FileManager.default
        var lyricIndexCache: [URL: LyricDirectoryIndex] = [:]
        var tracks: [Track] = []
        tracks.reserveCapacity(audioURLs.count)
        var fallbackCount = 0
        var artworkCount = 0

        for audioURL in audioURLs {
            let directory = audioURL.deletingLastPathComponent()
            let lyricIndex: LyricDirectoryIndex
            if let cached = lyricIndexCache[directory] {
                lyricIndex = cached
            } else {
                let built = buildLyricIndex(for: directory, fileManager: fileManager)
                lyricIndexCache[directory] = built
                lyricIndex = built
            }
            let lyricURL = lyricIndex.url(forAudioBaseName: audioURL.deletingPathExtension().lastPathComponent)

            let outcome = await loadTrack(at: audioURL, lyricURL: lyricURL)
            tracks.append(outcome.track)
            if outcome.usedMetadataFallback { fallbackCount += 1 }
            if outcome.track.hasArtwork { artworkCount += 1 }
        }

        let report = ScanReport(
            folder: folder,
            audioFileCount: tracks.count,
            lyricFileCount: tracks.filter(\.hasLyrics).count,
            artworkFileCount: artworkCount,
            metadataFallbackCount: fallbackCount,
            elapsed: Date().timeIntervalSince(startedAt)
        )
        return MusicLibraryScanResult(tracks: tracks, report: report)
    }

    // MARK: - 同名 LRC 查找

    private struct LyricDirectoryIndex {
        let exact: [String: URL]
        let folded: [String: URL]

        func url(forAudioBaseName baseName: String) -> URL? {
            // 优先完全同名；文件系统大小写不敏感时再退回到忽略大小写的匹配。
            exact[baseName] ?? folded[baseName.lowercased()]
        }
    }

    private static func buildLyricIndex(for directory: URL, fileManager: FileManager) -> LyricDirectoryIndex {
        let contents = (try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        )) ?? []

        var exact: [String: URL] = [:]
        var folded: [String: URL] = [:]
        for fileURL in contents {
            guard fileURL.pathExtension.lowercased() == "lrc" else { continue }
            let baseName = fileURL.deletingPathExtension().lastPathComponent
            if exact[baseName] == nil { exact[baseName] = fileURL }
            let foldedName = baseName.lowercased()
            if folded[foldedName] == nil { folded[foldedName] = fileURL }
        }
        return LyricDirectoryIndex(exact: exact, folded: folded)
    }

    // MARK: - 元数据读取

    private struct TrackLoadOutcome {
        let track: Track
        let usedMetadataFallback: Bool
    }

    private static func loadTrack(at url: URL, lyricURL: URL?) async -> TrackLoadOutcome {
        let asset = AVURLAsset(url: url)

        var title = ""
        var artist = ""
        var album = ""
        var artworkData: Data?
        var duration: TimeInterval = 0
        var usedMetadataFallback = false

        // 时长读取失败不影响歌曲进入歌单，播放器仍会尝试播放。
        if let loadedDuration = try? await asset.load(.duration) {
            let seconds = loadedDuration.seconds
            if seconds.isFinite, seconds > 0 {
                duration = seconds
            }
        }

        if let metadata = try? await asset.load(.commonMetadata) {
            for item in metadata {
                guard let commonKey = item.commonKey else { continue }
                switch commonKey {
                case .commonKeyTitle:
                    if title.isEmpty, let value = await stringValue(of: item) {
                        title = value
                    }
                case .commonKeyArtist:
                    if artist.isEmpty, let value = await stringValue(of: item) {
                        artist = value
                    }
                case .commonKeyAlbumName:
                    if album.isEmpty, let value = await stringValue(of: item) {
                        album = value
                    }
                case .commonKeyArtwork:
                    if artworkData == nil, let data = await dataValue(of: item) {
                        artworkData = data
                    }
                default:
                    break
                }
            }
        }

        if title.isEmpty {
            title = url.deletingPathExtension().lastPathComponent
            usedMetadataFallback = true
        }
        if artist.isEmpty { artist = Track.unknownArtist }
        if album.isEmpty { album = Track.unknownAlbum }

        let track = Track(
            fileURL: url,
            title: title,
            artist: artist,
            album: album,
            duration: duration,
            artworkData: artworkData,
            lyricURL: lyricURL
        )
        return TrackLoadOutcome(track: track, usedMetadataFallback: usedMetadataFallback)
    }

    private static func stringValue(of item: AVMetadataItem) async -> String? {
        do {
            guard let value = try await item.load(.stringValue) else { return nil }
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        } catch {
            return nil
        }
    }

    private static func dataValue(of item: AVMetadataItem) async -> Data? {
        do {
            if let data = try await item.load(.dataValue), !data.isEmpty {
                return data
            }
        } catch {
            return nil
        }
        return nil
    }
}
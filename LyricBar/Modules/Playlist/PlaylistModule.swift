//
//  PlaylistModule.swift
//  LyricBar
//
//  职责：模块 2「本地文件夹导入与歌单」的数据入口，并扩展多歌单管理：
//  V1.7 新增侧边栏歌单库（新建 / 重命名 / 删除 / 切换），以及把文件夹或音频文件
//  导入到「新建歌单」或「已有歌单」；同时兼容旧版单歌单偏好数据（library.trackPaths / lastFolderPath）。
//

import Foundation

extension Notification.Name {
    /// 歌单内容或歌单库变化（导入 / 追加 / 添加 / 移除 / 清空 / 恢复 / 新建 / 删除 / 切换）。
    static let playlistDidChange = Notification.Name("LyricBar.playlist.didChange")
}

/// 歌单库中的单个歌单（持久化为 JSON；trackPaths 保存标准化后的本地文件路径）。
struct LibraryPlaylist: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    var name: String
    var trackPaths: [String]
    var sourceFolderPath: String?
}

/// 导入目标：新建歌单或已有歌单。
enum PlaylistImportDestination: Equatable, Sendable {
    case newPlaylist(name: String)
    case existing(id: UUID)
}

enum PlaylistModuleError: LocalizedError, Equatable {
    case playlistNotFound

    var errorDescription: String? {
        switch self {
        case .playlistNotFound:
            return "所选歌单不存在或已被删除。"
        }
    }
}

/// 「添加歌曲…」的结果统计，用于界面提示与日志。
struct PlaylistAddSummary: Equatable, Sendable {
    let addedCount: Int
    let duplicateCount: Int
    let skippedCount: Int
}

@MainActor
final class PlaylistModule: AppModule {
    /// 当前选中歌单已加载的曲目（主界面表格与播放队列使用）。
    private(set) var tracks: [Track] = []
    private(set) var sourceFolder: URL?
    private(set) var lastReport: ScanReport?

    /// V1.7：所有歌单与当前选中歌单。
    private(set) var playlists: [LibraryPlaylist] = []
    private(set) var selectedPlaylistID: UUID?

    private let defaults: UserDefaults
    private static let lastFolderKey = "library.lastFolderPath"
    /// 已保存当前歌单的音频文件路径列表；空数组也表示「用户主动保存过空歌单」（旧版键，继续同步写入以兼容）。
    private static let trackPathsKey = "library.trackPaths"
    /// V1.7：多歌单库持久化键。
    private static let playlistsKey = "library.playlists.v2"
    private static let selectedPlaylistKey = "library.selectedPlaylistID"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func bootstrap() {
        // 上次歌单由主界面在启动后按设置自动恢复，避免启动时阻塞生命周期回调。
    }

    var selectedPlaylist: LibraryPlaylist? {
        guard let selectedPlaylistID else { return nil }
        return playlists.first { $0.id == selectedPlaylistID }
    }

    /// 上次成功导入且仍然存在的本地文件夹；不存在时返回 nil。
    var persistedFolderURL: URL? {
        guard let path = defaults.string(forKey: Self.lastFolderKey), !path.isEmpty else {
            return nil
        }
        let url = URL(fileURLWithPath: path, isDirectory: true)
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            return nil
        }
        return url
    }

    /// 是否存在可恢复的歌单记录（V1.7 多歌单库、旧版路径列表，或更早仅记录的文件夹）。
    var hasPersistedPlaylist: Bool {
        defaults.object(forKey: Self.playlistsKey) != nil
            || defaults.object(forKey: Self.trackPathsKey) != nil
            || persistedFolderURL != nil
    }

    // MARK: - 歌单库管理（V1.7）

    /// 确保至少有一个歌单可用于承载曲目；启动时可在不写偏好的情况下先展示“我的音乐”。
    @discardableResult
    func ensureDefaultPlaylist(persisting: Bool = true) -> LibraryPlaylist {
        if let selected = selectedPlaylist {
            return selected
        }
        if let first = playlists.first {
            selectedPlaylistID = first.id
            if persisting { persistPlaylists() }
            return first
        }
        let playlist = LibraryPlaylist(
            id: UUID(),
            name: uniquePlaylistName(basedOn: "我的音乐"),
            trackPaths: tracks.map { $0.fileURL.standardizedFileURL.path },
            sourceFolderPath: sourceFolder?.path
        )
        playlists = [playlist]
        selectedPlaylistID = playlist.id
        if persisting { persistPlaylists() }
        return playlist
    }

    /// 新建空歌单（重名时自动追加序号），不改变当前选中歌单。
    @discardableResult
    func createPlaylist(named name: String) -> LibraryPlaylist {
        syncActivePlaylistRecord()
        let playlist = LibraryPlaylist(
            id: UUID(),
            name: uniquePlaylistName(basedOn: name),
            trackPaths: [],
            sourceFolderPath: nil
        )
        playlists.append(playlist)
        persistPlaylists()
        notifyPlaylistDidChange()
        return playlist
    }

    /// 重命名歌单；名称为空或歌单不存在时返回 false。
    @discardableResult
    func renamePlaylist(id: UUID, to newName: String) -> Bool {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = playlists.firstIndex(where: { $0.id == id }) else {
            return false
        }
        if playlists[index].name == trimmed { return true }
        playlists[index].name = uniquePlaylistName(basedOn: trimmed, excluding: id)
        persistPlaylists()
        notifyPlaylistDidChange()
        return true
    }

    /// 删除歌单（只删除歌单记录，不删除本地音频文件）。
    /// 若删除的是当前歌单，会自动切换到相邻歌单并加载其曲目；若删除后没有任何歌单，则补一个空的“我的音乐”。
    @discardableResult
    func deletePlaylist(id: UUID) async -> Bool {
        guard let index = playlists.firstIndex(where: { $0.id == id }) else { return false }
        let wasActive = selectedPlaylistID == id

        if wasActive {
            tracks = []
            sourceFolder = nil
            lastReport = nil
            selectedPlaylistID = nil
            playlists.remove(at: index)

            guard !playlists.isEmpty else {
                _ = ensureDefaultPlaylist(persisting: false)
                persistTrackPaths()
                notifyPlaylistDidChange()
                return true
            }
            let nextIndex = min(index, playlists.count - 1)
            let nextID = playlists[nextIndex].id
            selectedPlaylistID = nextID
            persistPlaylists()
            _ = await selectPlaylist(id: nextID)
            return true
        }

        playlists.remove(at: index)
        persistPlaylists()
        notifyPlaylistDidChange()
        return true
    }

    /// 切换当前歌单并从磁盘重新加载其曲目（保留歌单内文件顺序，剔除已不存在的文件）。
    @discardableResult
    func selectPlaylist(id: UUID) async -> Bool {
        guard let target = playlists.first(where: { $0.id == id }) else { return false }
        if selectedPlaylistID != id {
            syncActivePlaylistRecord()
            persistPlaylists()
        }
        selectedPlaylistID = id

        let storedPaths = target.trackPaths
        let storedFolderPath = target.sourceFolderPath
        lastReport = nil

        if storedPaths.isEmpty {
            tracks = []
            sourceFolder = existingDirectoryURL(path: storedFolderPath)
            persistTrackPaths()
            notifyPlaylistDidChange()
            return true
        }

        let urls = storedPaths.map { URL(fileURLWithPath: $0) }
        let result = try? await MusicLibraryScanner.scanFileURLs(urls)
        if selectedPlaylistID != id {
            // 加载期间用户又切到了别的歌单，丢弃这次过期结果。
            return false
        }
        tracks = result?.tracks ?? []
        sourceFolder = existingDirectoryURL(path: storedFolderPath) ?? commonDirectory(of: tracks)
        lastReport = result?.report
        // 把已经不存在 / 不再受支持的文件从该歌单持久化列表里剔除。
        persistTrackPaths()
        notifyPlaylistDidChange()
        return true
    }

    // MARK: - 文件夹导入

    /// 扫描并导入文件夹（替换当前歌单）；只有扫描成功才替换，失败时保留原歌单。
    @discardableResult
    func importFolder(_ folder: URL) async throws -> MusicLibraryScanResult {
        try await importFolder(folder, appending: false)
    }

    /// 扫描并导入文件夹；appending 为 true 时把新曲目追加到当前歌单并按路径去重。
    @discardableResult
    func importFolder(_ folder: URL, appending: Bool) async throws -> MusicLibraryScanResult {
        let result = try await MusicLibraryScanner.scan(folder: folder)

        if appending {
            var existingPaths = Set(tracks.map { $0.fileURL.standardizedFileURL.path })
            var merged = tracks
            for track in result.tracks {
                let path = track.fileURL.standardizedFileURL.path
                if existingPaths.insert(path).inserted {
                    merged.append(track)
                }
            }
            tracks = merged
            if sourceFolder == nil {
                sourceFolder = result.report.folder
            }
        } else {
            tracks = result.tracks
            sourceFolder = result.report.folder
        }

        lastReport = result.report
        defaults.set(folder.path, forKey: Self.lastFolderKey)
        persistTrackPaths()
        notifyPlaylistDidChange()
        return result
    }

    /// V1.7：把文件夹扫描结果导入到指定目标（新建歌单 / 已有歌单，已有歌单采用追加去重）。
    /// 先扫描再创建歌单，扫描失败不会留下空歌单；导入到新建歌单时会把新歌单设为当前选中。
    @discardableResult
    func importFolder(
        _ folder: URL,
        destination: PlaylistImportDestination
    ) async throws -> MusicLibraryScanResult {
        let result = try await MusicLibraryScanner.scan(folder: folder)

        switch destination {
        case .newPlaylist(let name):
            let playlist = createPlaylist(named: name)
            selectedPlaylistID = playlist.id
            tracks = result.tracks
            sourceFolder = result.report.folder
            lastReport = result.report
            defaults.set(folder.path, forKey: Self.lastFolderKey)
            persistTrackPaths()
            notifyPlaylistDidChange()
            return result

        case .existing(let id):
            guard let index = playlists.firstIndex(where: { $0.id == id }) else {
                throw PlaylistModuleError.playlistNotFound
            }
            if id == selectedPlaylistID {
                var existingPaths = Set(tracks.map { $0.fileURL.standardizedFileURL.path })
                var merged = tracks
                for track in result.tracks {
                    let path = track.fileURL.standardizedFileURL.path
                    if existingPaths.insert(path).inserted {
                        merged.append(track)
                    }
                }
                tracks = merged
                if sourceFolder == nil { sourceFolder = result.report.folder }
                lastReport = result.report
                defaults.set(folder.path, forKey: Self.lastFolderKey)
                persistTrackPaths()
                notifyPlaylistDidChange()
            } else {
                var existingPaths = Set(
                    playlists[index].trackPaths.map { URL(fileURLWithPath: $0).standardizedFileURL.path }
                )
                for track in result.tracks {
                    let path = track.fileURL.standardizedFileURL.path
                    if existingPaths.insert(path).inserted {
                        playlists[index].trackPaths.append(path)
                    }
                }
                if playlists[index].sourceFolderPath == nil {
                    playlists[index].sourceFolderPath = result.report.folder.path
                }
                persistPlaylists()
                notifyPlaylistDidChange()
            }
            return result
        }
    }

    // MARK: - 添加文件

    /// 把用户多选的音频文件追加到当前歌单（去重、保持输入顺序），不覆盖来源文件夹。
    @discardableResult
    func addFiles(_ urls: [URL]) async throws -> PlaylistAddSummary {
        let rawCount = urls.count
        let result = try await MusicLibraryScanner.scanFileURLs(urls)

        var existingPaths = Set(tracks.map { $0.fileURL.standardizedFileURL.path })
        var added: [Track] = []
        var duplicateCount = 0
        for track in result.tracks {
            let path = track.fileURL.standardizedFileURL.path
            if existingPaths.insert(path).inserted {
                added.append(track)
            } else {
                duplicateCount += 1
            }
        }

        if !added.isEmpty {
            tracks.append(contentsOf: added)
            persistTrackPaths()
            notifyPlaylistDidChange()
        }

        let skippedCount = max(0, rawCount - result.tracks.count)
        return PlaylistAddSummary(
            addedCount: added.count,
            duplicateCount: duplicateCount,
            skippedCount: skippedCount
        )
    }

    /// V1.7：把选择的音频文件导入到指定目标（新建歌单 / 已有歌单，已有歌单采用追加去重）。
    @discardableResult
    func addFiles(
        _ urls: [URL],
        destination: PlaylistImportDestination
    ) async throws -> PlaylistAddSummary {
        let rawCount = urls.count
        let result = try await MusicLibraryScanner.scanFileURLs(urls)
        let skippedCount = max(0, rawCount - result.tracks.count)

        switch destination {
        case .newPlaylist(let name):
            let playlist = createPlaylist(named: name)
            selectedPlaylistID = playlist.id
            tracks = result.tracks
            sourceFolder = commonDirectory(of: result.tracks)
            lastReport = result.report
            persistTrackPaths()
            notifyPlaylistDidChange()
            return PlaylistAddSummary(
                addedCount: result.tracks.count,
                duplicateCount: 0,
                skippedCount: skippedCount
            )

        case .existing(let id):
            guard let index = playlists.firstIndex(where: { $0.id == id }) else {
                throw PlaylistModuleError.playlistNotFound
            }
            if id == selectedPlaylistID {
                var existingPaths = Set(tracks.map { $0.fileURL.standardizedFileURL.path })
                var added: [Track] = []
                var duplicateCount = 0
                for track in result.tracks {
                    let path = track.fileURL.standardizedFileURL.path
                    if existingPaths.insert(path).inserted {
                        added.append(track)
                    } else {
                        duplicateCount += 1
                    }
                }
                if !added.isEmpty {
                    tracks.append(contentsOf: added)
                    persistTrackPaths()
                    notifyPlaylistDidChange()
                }
                return PlaylistAddSummary(
                    addedCount: added.count,
                    duplicateCount: duplicateCount,
                    skippedCount: skippedCount
                )
            } else {
                var existingPaths = Set(
                    playlists[index].trackPaths.map { URL(fileURLWithPath: $0).standardizedFileURL.path }
                )
                var addedCount = 0
                var duplicateCount = 0
                for track in result.tracks {
                    let path = track.fileURL.standardizedFileURL.path
                    if existingPaths.insert(path).inserted {
                        playlists[index].trackPaths.append(path)
                        addedCount += 1
                    } else {
                        duplicateCount += 1
                    }
                }
                if addedCount > 0 {
                    persistPlaylists()
                    notifyPlaylistDidChange()
                }
                return PlaylistAddSummary(
                    addedCount: addedCount,
                    duplicateCount: duplicateCount,
                    skippedCount: skippedCount
                )
            }
        }
    }

    // MARK: - 移除与清空

    /// 按索引集合移除当前歌单曲目，只影响歌单列表，不删除本地文件；返回被移除的曲目。
    @discardableResult
    func removeTracks(at indexes: IndexSet) -> [Track] {
        let validIndexes = indexes.filter { tracks.indices.contains($0) }.sorted()
        guard !validIndexes.isEmpty else { return [] }

        let removed = validIndexes.map { tracks[$0] }
        for index in validIndexes.reversed() {
            tracks.remove(at: index)
        }

        if tracks.isEmpty {
            sourceFolder = nil
            lastReport = nil
            defaults.removeObject(forKey: Self.lastFolderKey)
        }
        persistTrackPaths()
        notifyPlaylistDidChange()
        return removed
    }

    @discardableResult
    func removeTrack(at index: Int) -> Track? {
        guard tracks.indices.contains(index) else { return nil }
        return removeTracks(at: IndexSet(integer: index)).first
    }

    /// 清空当前歌单，不删除任何本地音频文件；返回清空前的曲目数量。
    @discardableResult
    func clear() -> Int {
        let removedCount = tracks.count
        tracks = []
        sourceFolder = nil
        lastReport = nil
        persistTrackPaths()
        defaults.removeObject(forKey: Self.lastFolderKey)
        notifyPlaylistDidChange()
        return removedCount
    }

    // MARK: - 持久化与恢复

    private func persistTrackPaths() {
        if selectedPlaylistID == nil || !playlists.contains(where: { $0.id == selectedPlaylistID }) {
            if playlists.isEmpty {
                _ = ensureDefaultPlaylist(persisting: false)
            } else {
                selectedPlaylistID = playlists.first?.id
            }
        }
        syncActivePlaylistRecord()
        persistPlaylists()
        let paths = tracks.map { $0.fileURL.standardizedFileURL.path }
        defaults.set(paths, forKey: Self.trackPathsKey)
    }

    private func syncActivePlaylistRecord() {
        guard let selectedPlaylistID,
              let index = playlists.firstIndex(where: { $0.id == selectedPlaylistID }) else {
            return
        }
        playlists[index].trackPaths = tracks.map { $0.fileURL.standardizedFileURL.path }
        playlists[index].sourceFolderPath = sourceFolder?.path
    }

    private func persistPlaylists() {
        if let data = try? JSONEncoder().encode(playlists) {
            defaults.set(data, forKey: Self.playlistsKey)
        }
        if let selectedPlaylistID {
            defaults.set(selectedPlaylistID.uuidString, forKey: Self.selectedPlaylistKey)
        } else {
            defaults.removeObject(forKey: Self.selectedPlaylistKey)
        }
    }

    private func notifyPlaylistDidChange() {
        NotificationCenter.default.post(
            name: .playlistDidChange,
            object: self,
            userInfo: [
                "trackCount": tracks.count,
                "lyricCount": tracks.filter(\.hasLyrics).count
            ]
        )
    }

    private func uniquePlaylistName(basedOn rawName: String, excluding excludedID: UUID? = nil) -> String {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = trimmed.isEmpty ? "新歌单" : trimmed
        let existingNames = Set(
            playlists
                .filter { $0.id != excludedID }
                .map { $0.name.lowercased() }
        )
        if !existingNames.contains(base.lowercased()) {
            return base
        }
        var suffix = 2
        while existingNames.contains("\(base) \(suffix)".lowercased()) {
            suffix += 1
        }
        return "\(base) \(suffix)"
    }

    private func existingDirectoryURL(path: String?) -> URL? {
        guard let path, !path.isEmpty else { return nil }
        let url = URL(fileURLWithPath: path, isDirectory: true)
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            return nil
        }
        return url
    }

    /// 启动时恢复歌单库：优先读取 V1.7 多歌单 JSON；没有时迁移旧版单歌单记录为“我的音乐”。
    /// 返回当前选中歌单是否恢复出非空曲目。
    @discardableResult
    func restorePlaylist() async -> Bool {
        // V1.7 多歌单库
        if let data = defaults.data(forKey: Self.playlistsKey),
           let decoded = try? JSONDecoder().decode([LibraryPlaylist].self, from: data) {
            playlists = decoded
            let storedSelectedID = defaults.string(forKey: Self.selectedPlaylistKey)
                .flatMap { UUID(uuidString: $0) }
            if let storedSelectedID, playlists.contains(where: { $0.id == storedSelectedID }) {
                selectedPlaylistID = storedSelectedID
            } else {
                selectedPlaylistID = playlists.first?.id
            }
            guard let selectedID = selectedPlaylistID else {
                _ = ensureDefaultPlaylist(persisting: false)
                tracks = []
                sourceFolder = nil
                lastReport = nil
                persistTrackPaths()
                notifyPlaylistDidChange()
                return false
            }
            _ = await selectPlaylist(id: selectedID)
            return !tracks.isEmpty
        }

        // 旧版本兼容 1：按保存的路径列表恢复，并迁移为名为“我的音乐”的歌单。
        if let storedPaths = defaults.stringArray(forKey: Self.trackPathsKey) {
            if storedPaths.isEmpty {
                tracks = []
                sourceFolder = nil
                lastReport = nil
                playlists = []
                selectedPlaylistID = nil
                _ = ensureDefaultPlaylist(persisting: false)
                persistTrackPaths()
                notifyPlaylistDidChange()
                return false
            }

            let urls = storedPaths.map { URL(fileURLWithPath: $0) }
            let result = try? await MusicLibraryScanner.scanFileURLs(urls)
            let restoredTracks = result?.tracks ?? []

            tracks = restoredTracks
            sourceFolder = commonDirectory(of: restoredTracks)
            lastReport = result?.report
            playlists = []
            selectedPlaylistID = nil
            _ = ensureDefaultPlaylist(persisting: false)
            // 把已经不存在 / 不再受支持的文件从持久化列表里剔除。
            persistTrackPaths()
            if tracks.isEmpty {
                defaults.removeObject(forKey: Self.lastFolderKey)
            }
            notifyPlaylistDidChange()
            return !tracks.isEmpty
        }

        // 旧版本兼容 2：只有 lastFolderPath 时按文件夹恢复。
        if let folder = persistedFolderURL {
            do {
                let result = try await MusicLibraryScanner.scan(folder: folder)
                tracks = result.tracks
                sourceFolder = result.report.folder
                lastReport = result.report
                playlists = []
                selectedPlaylistID = nil
                _ = ensureDefaultPlaylist(persisting: false)
                persistTrackPaths()
                notifyPlaylistDidChange()
                return !tracks.isEmpty
            } catch {
                return false
            }
        }

        // 全新配置：仅在内存中确保有一个默认歌单，不写入持久化记录，保持 hasPersistedPlaylist 语义。
        if playlists.isEmpty {
            _ = ensureDefaultPlaylist(persisting: false)
        }
        return false
    }

    private func commonDirectory(of tracks: [Track]) -> URL? {
        guard let firstDirectory = tracks.first?.fileURL.deletingLastPathComponent().standardizedFileURL else {
            return nil
        }
        let allSame = tracks.allSatisfy {
            $0.fileURL.deletingLastPathComponent().standardizedFileURL == firstDirectory
        }
        return allSame ? firstDirectory : nil
    }
}
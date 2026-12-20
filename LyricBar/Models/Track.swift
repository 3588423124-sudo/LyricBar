//
//  Track.swift
//  LyricBar
//
//  职责：歌单中一首本地音频的只读模型（路径、元数据、内嵌封面、同名歌词路径）。
//

import Foundation

struct Track: Identifiable, Sendable {
    static let unknownArtist = "未知歌手"
    static let unknownAlbum = "未知专辑"

    /// 音频文件在本地磁盘上的位置，同时作为歌单内的唯一标识。
    let fileURL: URL
    let title: String
    let artist: String
    let album: String
    /// 音频时长（秒）；无法读取时为 0。
    let duration: TimeInterval
    /// 内嵌封面的原始数据；模块 6 推送到系统媒体中心时会复用。
    let artworkData: Data?
    /// 同目录下同名 `.lrc` 的地址；没有时为 nil。
    let lyricURL: URL?

    var id: URL { fileURL }
    var hasLyrics: Bool { lyricURL != nil }
    var hasArtwork: Bool { artworkData.map { !$0.isEmpty } ?? false }

    /// 播放器内只需要按文件路径区分曲目，避免比较较大的封面 Data。
    static func == (lhs: Track, rhs: Track) -> Bool {
        lhs.fileURL == rhs.fileURL
    }
}

extension Track: Equatable {}
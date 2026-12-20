//
//  ArtworkCache.swift
//  LyricBar
//
//  职责：缓存解码后的专辑封面，避免 NSTableView 复用单元格时反复解码同一张图片。
//

import AppKit

final class ArtworkCache {
    static let shared = ArtworkCache()

    private let cache = NSCache<NSString, NSImage>()

    private init() {
        // 8G 内存机器上限制封面缓存数量，防止大图长期占用内存。
        cache.countLimit = 160
    }

    /// 返回曲目内嵌封面；没有封面或数据损坏时返回 nil，由界面显示占位图标。
    func image(for track: Track) -> NSImage? {
        guard let data = track.artworkData, !data.isEmpty else { return nil }

        let key = "\(track.fileURL.path)#\(data.count)" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }

        guard let image = NSImage(data: data) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }
}
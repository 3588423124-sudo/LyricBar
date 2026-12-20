//
//  LRCParser.swift
//  LyricBar
//
//  职责：纯本地解析标准 LRC 文本：支持 [mm:ss.xx] / [mm:ss.xxx] / [mm:ss]、
//  一行多个时间标签、重复时间合并，以及 UTF-8 / GB18030 / UTF-16 解码回退。
//

import Foundation

/// 一行已按时间排序的歌词。
struct LyricLine: Equatable, Sendable {
    /// 相对歌曲开头的时间（秒）。
    let time: TimeInterval
    let text: String
}

enum LRCParser {
    private struct RawLine {
        let time: TimeInterval
        let text: String
        let order: Int
    }

    // [mm:ss.xx]、[mm:ss.xxx]、[mm:ss:xx] 与 [mm:ss] 均可匹配；
    // [ti:...] / [ar:...] / [offset:...] 等元数据标签不会命中。
    private static let timestampRegex = try! NSRegularExpression(
        pattern: #"\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]"#
    )

    /// 解析 LRC 文本，返回按时间升序排列的歌词行。
    static func lines(from content: String) -> [LyricLine] {
        var rawLines: [RawLine] = []
        var order = 0

        for rawLine in content.components(separatedBy: .newlines) {
            let nsLine = rawLine as NSString
            let matches = timestampRegex.matches(
                in: rawLine,
                range: NSRange(location: 0, length: nsLine.length)
            )
            guard let lastMatch = matches.last else { continue }

            // 文本位于最后一个时间标签之后；只有时间标签的空行不进入歌词列表。
            let textStart = lastMatch.range.location + lastMatch.range.length
            let text = nsLine.substring(from: textStart)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { continue }

            for match in matches {
                guard let time = parseTime(from: match, in: nsLine) else { continue }
                rawLines.append(RawLine(time: time, text: text, order: order))
                order += 1
            }
        }

        let sorted = rawLines.sorted {
            if abs($0.time - $1.time) > 0.0005 { return $0.time < $1.time }
            return $0.order < $1.order
        }

        // 同一时间戳的歌词（例如原文与翻译）用斜杠合并，避免只显示其中一行。
        var merged: [LyricLine] = []
        merged.reserveCapacity(sorted.count)
        for item in sorted {
            if let last = merged.last, abs(last.time - item.time) <= 0.0005 {
                merged[merged.count - 1] = LyricLine(
                    time: last.time,
                    text: "\(last.text) / \(item.text)"
                )
            } else {
                merged.append(LyricLine(time: item.time, text: item.text))
            }
        }
        return merged
    }

    /// 从本地文件读取并解析歌词；自动尝试常见中文 LRC 编码。
    static func lines(fromFileAt url: URL) -> [LyricLine] {
        guard let data = try? Data(contentsOf: url),
              !data.isEmpty,
              let content = decode(data) else {
            return []
        }
        return lines(from: content)
    }

    /// 解码 LRC 数据：UTF-8 → GB18030 → UTF-16（含大小端与 BOM）。
    static func decode(_ data: Data) -> String? {
        if data.isEmpty { return "" }

        let candidates: [String.Encoding] = [
            .utf8,
            String.Encoding(rawValue: 0x80000632), // kCFStringEncodingGB_18030_2000
            .utf16,
            .utf16LittleEndian,
            .utf16BigEndian
        ]

        for encoding in candidates {
            guard var text = String(data: data, encoding: encoding) else { continue }
            if text.hasPrefix("\u{FEFF}") {
                text.removeFirst()
            }
            return text
        }
        return nil
    }

    // MARK: - 时间标签解析

    private static func parseTime(from match: NSTextCheckingResult, in line: NSString) -> TimeInterval? {
        guard match.numberOfRanges >= 3,
              let minutes = intValue(for: match.range(at: 1), in: line),
              let seconds = intValue(for: match.range(at: 2), in: line) else {
            return nil
        }

        var fraction = 0.0
        let fractionRange = match.range(at: 3)
        if fractionRange.location != NSNotFound,
           let fractionText = substring(for: fractionRange, in: line),
           let fractionValue = Double(fractionText) {
            // 1 位表示十分之一秒，2 位表示百分之一秒，3 位表示毫秒。
            fraction = fractionValue / pow(10.0, Double(fractionText.count))
        }

        return Double(minutes) * 60.0 + Double(seconds) + fraction
    }

    private static func intValue(for range: NSRange, in line: NSString) -> Int? {
        guard let text = substring(for: range, in: line) else { return nil }
        return Int(text)
    }

    private static func substring(for range: NSRange, in line: NSString) -> String? {
        guard range.location != NSNotFound, range.length > 0 else { return nil }
        return line.substring(with: range)
    }
}
//
//  SelfTestMain.swift
//  LyricBar 模块 2–7 独立自测
//
//  用法：Scripts/run_self_test.sh
//  说明：不依赖 XCTest，直接编译项目中的纯逻辑 / AVFoundation / MediaPlayer 源文件，
//  在 /tmp/LyricBarSelfTestFixtures 生成真实 m4a / flac / mp3 / lrc 素材，
//  覆盖 LRC 解析、歌词偏移、目录扫描、元数据、AVPlayer 播放控制与循环模式、
//  歌单 CRUD 与持久化、MediaCenter Now Playing、状态栏文字样式。
//

import Foundation
import AVFoundation
import MediaPlayer
import Darwin

// MARK: - 测试报告

@MainActor
final class TestReporter {
    private(set) var passed = 0
    private(set) var failed = 0

    func section(_ title: String) {
        print("\n=== \(title) ===")
        fflush(stdout)
    }

    func check(_ condition: Bool, _ name: String, detail: @autoclosure () -> String = "") {
        if condition {
            passed += 1
            print("  [PASS] \(name)")
        } else {
            failed += 1
            let extra = detail()
            print("  [FAIL] \(name)\(extra.isEmpty ? "" : " — \(extra)")")
        }
        fflush(stdout)
    }

    func equal<T: Equatable>(_ actual: T, _ expected: T, _ name: String) {
        check(actual == expected, name, detail: "actual=\(actual), expected=\(expected)")
    }

    func approx(_ actual: Double, _ expected: Double, tolerance: Double, _ name: String) {
        check(
            abs(actual - expected) <= tolerance,
            name,
            detail: "actual=\(actual), expected=\(expected) ± \(tolerance)"
        )
    }

    func printSummary() {
        print("\n========================================")
        print("自测完成：\(passed) 项通过，\(failed) 项失败")
        print("========================================")
    }
}

// MARK: - 测试素材

struct Fixtures {
    let root: URL
    let musicFolder: URL
    let emptyFolder: URL
    let lrcFolder: URL
    let m4aURL: URL
    let flacURL: URL
    let mp3URL: URL
    let pngData: Data
    let alignmentLRCURL: URL
    let gb18030LRCURL: URL
}

enum FixtureError: LocalizedError {
    case command(String)
    case export(String)
    case encoding

    var errorDescription: String? {
        switch self {
        case .command(let message): return message
        case .export(let message): return message
        case .encoding: return "无法生成 GB18030 测试文本"
        }
    }
}

enum FixtureBuilder {
    // 1x1 透明 PNG，用作内嵌封面测试数据。
    private static let pngBase64 = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII="

    static func loadExisting(at root: URL) throws -> Fixtures {
        let fileManager = FileManager.default
        let musicFolder = root.appendingPathComponent("MusicLibrary", isDirectory: true)
        let emptyFolder = root.appendingPathComponent("EmptyFolder", isDirectory: true)
        let lrcFolder = root.appendingPathComponent("LRC", isDirectory: true)
        let m4aURL = musicFolder.appendingPathComponent("01_metadata.m4a")
        guard fileManager.fileExists(atPath: m4aURL.path) else {
            throw FixtureError.export("未找到可复用的测试素材：\(root.path)")
        }
        let pngData = try Data(contentsOf: root.appendingPathComponent("_build/cover.png"))
        return Fixtures(
            root: root,
            musicFolder: musicFolder,
            emptyFolder: emptyFolder,
            lrcFolder: lrcFolder,
            m4aURL: m4aURL,
            flacURL: musicFolder.appendingPathComponent("Sub/02_second.flac"),
            mp3URL: musicFolder.appendingPathComponent("03_third.mp3"),
            pngData: pngData,
            alignmentLRCURL: lrcFolder.appendingPathComponent("alignment.lrc"),
            gb18030LRCURL: lrcFolder.appendingPathComponent("gb18030.lrc")
        )
    }

    static func prepare(at root: URL) async throws -> Fixtures {
        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: root.path) {
            try fileManager.removeItem(at: root)
        }

        let musicFolder = root.appendingPathComponent("MusicLibrary", isDirectory: true)
        let subFolder = musicFolder.appendingPathComponent("Sub", isDirectory: true)
        let emptyFolder = root.appendingPathComponent("EmptyFolder", isDirectory: true)
        let lrcFolder = root.appendingPathComponent("LRC", isDirectory: true)
        let buildFolder = root.appendingPathComponent("_build", isDirectory: true)

        for directory in [musicFolder, subFolder, emptyFolder, lrcFolder, buildFolder] {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        }

        guard let pngData = Data(base64Encoded: pngBase64) else {
            throw FixtureError.encoding
        }
        try pngData.write(to: buildFolder.appendingPathComponent("cover.png"))

        // 1) 带完整元数据与封面的 m4a（1.8 秒静音）
        let metadataWAV = buildFolder.appendingPathComponent("metadata.wav")
        try writeSilentWAV(to: metadataWAV, duration: 1.8)
        let m4aURL = musicFolder.appendingPathComponent("01_metadata.m4a")
        try await exportM4A(
            from: metadataWAV,
            to: m4aURL,
            metadata: [
                makeMetadataItem(identifier: .iTunesMetadataSongName, key: "\u{00A9}nam", value: "测试歌曲" as NSString),
                makeMetadataItem(identifier: .iTunesMetadataArtist, key: "\u{00A9}ART", value: "测试歌手" as NSString),
                makeMetadataItem(identifier: .iTunesMetadataAlbum, key: "\u{00A9}alb", value: "测试专辑" as NSString),
                makeMetadataItem(identifier: .iTunesMetadataCoverArt, key: "covr", value: pngData as NSData)
            ]
        )

        // 2) 无元数据的 flac（1.5 秒静音），由系统 afconvert 编码
        let flacWAV = buildFolder.appendingPathComponent("second.wav")
        try writeSilentWAV(to: flacWAV, duration: 1.5)
        let flacURL = subFolder.appendingPathComponent("02_second.flac")
        let flacStatus = try runProcess(
            executable: "/usr/bin/afconvert",
            arguments: ["-f", "flac", "-d", "flac", flacWAV.path, flacURL.path]
        )
        guard flacStatus == 0, fileManager.fileExists(atPath: flacURL.path) else {
            throw FixtureError.command("afconvert 生成 FLAC 失败，退出码 \(flacStatus)")
        }

        // 3) 合成 MP3 静音帧（50 帧 ≈ 1.30 秒），验证 .mp3 能被收录
        let mp3URL = musicFolder.appendingPathComponent("03_third.mp3")
        try writeSyntheticMP3(to: mp3URL)
        try writeSyntheticMP3(to: musicFolder.appendingPathComponent(".hidden.mp3"), frameCount: 10)
        try "不支持的文件类型".write(
            to: musicFolder.appendingPathComponent("notes.txt"),
            atomically: true,
            encoding: .utf8
        )

        // 4) 同名 LRC：UTF-8、GB18030、UTF-8 BOM 各一份
        try """
        [ti:测试歌曲]
        [ar:测试歌手]
        [00:00.20]第一句
        [00:00.70]第二句
        [00:01.20]第三句
        """.write(to: musicFolder.appendingPathComponent("01_metadata.lrc"), atomically: true, encoding: .utf8)

        let gbContent = "[00:00.10]国标编码第一句\n[00:00.60]国标编码第二句\n"
        try writeGB18030(gbContent, to: subFolder.appendingPathComponent("02_second.lrc"))

        let bomContent = "\u{FEFF}[00:00.10]MP3 第一句\n"
        try Data(bomContent.utf8).write(to: musicFolder.appendingPathComponent("03_third.lrc"))

        // 5) 歌词对齐测试用 LRC
        let alignment = """
        [00:01.00]第一句
        [00:03.50]第二句
        [00:05.123]第三句
        """
        let alignmentLRCURL = lrcFolder.appendingPathComponent("alignment.lrc")
        try alignment.write(to: alignmentLRCURL, atomically: true, encoding: .utf8)

        let gb18030LRCURL = lrcFolder.appendingPathComponent("gb18030.lrc")
        try writeGB18030(gbContent, to: gb18030LRCURL)

        return Fixtures(
            root: root,
            musicFolder: musicFolder,
            emptyFolder: emptyFolder,
            lrcFolder: lrcFolder,
            m4aURL: m4aURL,
            flacURL: flacURL,
            mp3URL: mp3URL,
            pngData: pngData,
            alignmentLRCURL: alignmentLRCURL,
            gb18030LRCURL: gb18030LRCURL
        )
    }

    // MARK: WAV / MP3

    private static func writeSilentWAV(to url: URL, duration: Double, sampleRate: UInt32 = 22_050) throws {
        let frameCount = Int((Double(sampleRate) * duration).rounded())
        let dataSize = UInt32(frameCount * 2)

        var data = Data()
        data.append(contentsOf: Array("RIFF".utf8))
        appendUInt32LE(36 + dataSize, to: &data)
        data.append(contentsOf: Array("WAVE".utf8))
        data.append(contentsOf: Array("fmt ".utf8))
        appendUInt32LE(16, to: &data)
        appendUInt16LE(1, to: &data) // PCM
        appendUInt16LE(1, to: &data) // 单声道
        appendUInt32LE(sampleRate, to: &data)
        appendUInt32LE(sampleRate * 2, to: &data)
        appendUInt16LE(2, to: &data)
        appendUInt16LE(16, to: &data)
        data.append(contentsOf: Array("data".utf8))
        appendUInt32LE(dataSize, to: &data)
        data.append(Data(count: Int(dataSize)))
        try data.write(to: url)
    }

    private static func appendUInt16LE(_ value: UInt16, to data: inout Data) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
    }

    private static func appendUInt32LE(_ value: UInt32, to data: inout Data) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
    }

    private static func writeSyntheticMP3(to url: URL, frameCount: Int = 50) throws {
        // MPEG-1 Layer III, 128 kbps, 44.1 kHz, 417 字节/帧，负载为 0 的静音帧。
        let frame = Data([0xFF, 0xFB, 0x90, 0x64]) + Data(count: 417 - 4)
        var data = Data()
        for _ in 0..<frameCount { data.append(frame) }
        try data.write(to: url)
    }

    // MARK: M4A 元数据导出

    private static func makeMetadataItem(
        identifier: AVMetadataIdentifier,
        key: String,
        value: NSCopying & NSObjectProtocol
    ) -> AVMutableMetadataItem {
        let item = AVMutableMetadataItem()
        item.identifier = identifier
        item.keySpace = .iTunes
        item.key = key as NSString
        item.value = value
        item.extendedLanguageTag = "und"
        return item
    }

    private static func exportM4A(
        from sourceURL: URL,
        to destinationURL: URL,
        metadata: [AVMetadataItem]
    ) async throws {
        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: destinationURL.path) {
            try fileManager.removeItem(at: destinationURL)
        }

        let asset = AVURLAsset(url: sourceURL)
        guard let session = AVAssetExportSession(
            asset: asset,
            presetName: AVAssetExportPresetAppleM4A
        ) else {
            throw FixtureError.export("无法创建 AVAssetExportSession")
        }
        session.outputURL = destinationURL
        session.outputFileType = .m4a
        session.metadata = metadata

        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            session.exportAsynchronously {
                continuation.resume()
            }
        }

        guard session.status == .completed, fileManager.fileExists(atPath: destinationURL.path) else {
            throw FixtureError.export("M4A 导出失败：\(session.error?.localizedDescription ?? "status=\(session.status.rawValue)")")
        }
    }

    // MARK: 工具

    private static func writeGB18030(_ content: String, to url: URL) throws {
        let encoding = String.Encoding(rawValue: 0x80000632)
        guard let data = content.data(using: encoding) else {
            throw FixtureError.encoding
        }
        try data.write(to: url)
    }

    private static func runProcess(executable: String, arguments: [String]) throws -> Int32 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        let errorPipe = Pipe()
        process.standardError = errorPipe
        process.standardOutput = Pipe()
        try process.run()
        process.waitUntilExit()
        if process.terminationStatus != 0 {
            let data = errorPipe.fileHandleForReading.readDataToEndOfFile()
            let message = String(data: data, encoding: .utf8) ?? ""
            print("  [INFO] \(executable) 失败：\(message.trimmingCharacters(in: .whitespacesAndNewlines))")
        }
        return process.terminationStatus
    }
}

// MARK: - 通用等待 / 默认值工具

@MainActor
enum TestSupport {
    static func waitUntil(
        timeout: TimeInterval,
        interval: TimeInterval = 0.05,
        _ condition: @MainActor () -> Bool
    ) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
        }
        return condition()
    }

    static func makeDefaults(label: String) -> (defaults: UserDefaults, suiteName: String) {
        let suiteName = "LyricBarSelfTest.\(label).\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName) ?? .standard
        defaults.removePersistentDomain(forName: suiteName)
        return (defaults, suiteName)
    }
}

@MainActor
final class SignalBox {
    var value = false
}

// MARK: - 自测入口

@main
@MainActor
struct SelfTestRunner {
    static func main() async {
        setvbuf(stdout, nil, _IONBF, 0) // 实时刷新日志，避免异常退出时丢失输出
        let reporter = TestReporter()
        let root = URL(fileURLWithPath: "/tmp/LyricBarSelfTestFixtures", isDirectory: true)

        print("LyricBar 模块 2–7 独立自测")
        print("测试素材目录：\(root.path)")

        // 可选参数：
        //   1/2/3/4/5/6/7/8/9  只跑对应一组（1=LRC，2=LyricsModule，3=扫描/歌单，4=播放，
        //                     5=歌单 CRUD/持久化，6=MediaCenter，7=状态栏格式化，8=V1.2 音量，
        //                     9=V1.4 主题模式 / 窗口关闭行为）；不传则全部运行。
        //   --reuse-fixtures  复用 /tmp/LyricBarSelfTestFixtures 下已生成的素材，跳过导出步骤。
        let arguments = CommandLine.arguments.dropFirst()
        let reuseFixtures = arguments.contains("--reuse-fixtures")
        let fixtures: Fixtures
        do {
            if reuseFixtures {
                fixtures = try FixtureBuilder.loadExisting(at: root)
                print("复用已有测试素材：\(root.path)")
            } else {
                fixtures = try await FixtureBuilder.prepare(at: root)
                print("测试素材生成完成：m4a（含标题/歌手/专辑/封面）、flac、mp3、多编码 lrc")
            }
        } catch {
            print("[FATAL] 生成测试素材失败：\(error.localizedDescription)")
            exit(2)
        }

        let onlySection = arguments.first { !$0.hasPrefix("--") }
        if onlySection == nil || onlySection == "1" {
            await LRCTests.run(fixtures: fixtures, reporter: reporter)
        }
        if onlySection == nil || onlySection == "2" {
            await LyricsModuleTests.run(fixtures: fixtures, reporter: reporter)
        }
        if onlySection == nil || onlySection == "3" {
            await ScannerTests.run(fixtures: fixtures, reporter: reporter)
        }
        if onlySection == nil || onlySection == "4" {
            await PlaybackTests.run(fixtures: fixtures, reporter: reporter)
        }
        if onlySection == nil || onlySection == "5" {
            await PlaylistEditTests.run(fixtures: fixtures, reporter: reporter)
        }
        if onlySection == nil || onlySection == "6" {
            await MediaCenterTests.run(fixtures: fixtures, reporter: reporter)
        }
        if onlySection == nil || onlySection == "7" {
            StatusBarFormatterTests.run(reporter: reporter)
        }
        if onlySection == nil || onlySection == "8" {
            V12VolumeTests.run(reporter: reporter)
        }
        if onlySection == nil || onlySection == "9" {
            V14SettingsTests.run(reporter: reporter)
        }

        reporter.printSummary()
        exit(reporter.failed == 0 ? 0 : 1)
    }
}

// MARK: - 1. LRCParser

@MainActor
enum LRCTests {
    static func run(fixtures: Fixtures, reporter: TestReporter) async {
        reporter.section("1. LRCParser：标准 LRC 格式解析")

        let content = """
        [ti:测试标题]
        [ar:测试歌手]
        [al:测试专辑]
        [offset:500]
        [00:03.50]第三句
        [00:01.00]第一句
        [00:05.123]毫秒精度
        [00:07]整秒
        [00:09.5]十分之一秒
        [00:10.00][00:30.50]副歌
        [00:12.00]原文
        [00:12.00]翻译
        [00:15.00]
        [00:00.00]前奏
        """
        let lines = LRCParser.lines(from: content)

        reporter.equal(lines.count, 9, "解析出 9 行有效歌词（忽略元数据与空时间行）")
        guard lines.count == 9 else { return }

        reporter.approx(lines[0].time, 0.0, tolerance: 0.0001, "第 1 行：[00:00.00] 时间为 0")
        reporter.equal(lines[0].text, "前奏", "第 1 行文本")
        reporter.approx(lines[1].time, 1.0, tolerance: 0.0001, "第 2 行：[00:01.00] 时间为 1.0s")
        reporter.equal(lines[1].text, "第一句", "第 2 行文本")
        reporter.approx(lines[2].time, 3.5, tolerance: 0.0001, "第 3 行：[00:03.50] 时间为 3.5s")
        reporter.approx(lines[3].time, 5.123, tolerance: 0.0001, "第 4 行：[00:05.123] 三位小数解析为毫秒")
        reporter.approx(lines[4].time, 7.0, tolerance: 0.0001, "第 5 行：[00:07] 无小数也可解析")
        reporter.approx(lines[5].time, 9.5, tolerance: 0.0001, "第 6 行：[00:09.5] 一位小数解析为十分之一秒")
        reporter.approx(lines[6].time, 10.0, tolerance: 0.0001, "第 7 行：一行多时间标签第 1 个")
        reporter.equal(lines[6].text, "副歌", "第 7 行文本")
        reporter.approx(lines[7].time, 12.0, tolerance: 0.0001, "第 8 行：同一时间戳合并")
        reporter.equal(lines[7].text, "原文 / 翻译", "同一时间戳的原文与翻译用斜杠合并")
        reporter.approx(lines[8].time, 30.5, tolerance: 0.0001, "第 9 行：一行多时间标签第 2 个")

        let colonFraction = LRCParser.lines(from: "[01:02:34]冒号小数")
        reporter.equal(colonFraction.count, 1, "兼容 [mm:ss:xx] 冒号小数格式")
        if let first = colonFraction.first {
            reporter.approx(first.time, 62.34, tolerance: 0.0001, "[01:02:34] 解析为 62.34s")
        }

        reporter.check(LRCParser.lines(from: "没有时间标签的文本").isEmpty, "无时间标签的普通文本返回空歌词")

        // BOM + CRLF
        let crlfContent = "\u{FEFF}[00:01.00]第一行\r\n[00:02.00]第二行\r\n"
        let decodedCRLF = LRCParser.decode(Data(crlfContent.utf8))
        reporter.check(decodedCRLF?.hasPrefix("\u{FEFF}") == false, "decode 去除 UTF-8 BOM")
        let crlfLines = LRCParser.lines(from: decodedCRLF ?? crlfContent)
        reporter.equal(crlfLines.count, 2, "CRLF 换行符与 BOM 场景解析出 2 行")
        reporter.equal(crlfLines.first?.text, "第一行", "BOM/CRLF 首行文本正确")

        // GB18030 文件
        let gbLines = LRCParser.lines(fromFileAt: fixtures.gb18030LRCURL)
        reporter.equal(gbLines.count, 2, "GB18030 编码 LRC 文件解析出 2 行")
        reporter.equal(gbLines.first?.text, "国标编码第一句", "GB18030 中文解码正确")

        // 无歌词文件
        reporter.check(
            LRCParser.lines(fromFileAt: fixtures.root.appendingPathComponent("not_exists.lrc")).isEmpty,
            "LRC 文件不存在时安全返回空数组"
        )
    }
}

// MARK: - 2. LyricsModule

@MainActor
enum LyricsModuleTests {
    static func run(fixtures: Fixtures, reporter: TestReporter) async {
        reporter.section("2. LyricsModule：逐句对齐、毫秒偏移与持久化")

        let (defaults, suiteName) = TestSupport.makeDefaults(label: "Lyrics")
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let playback = PlaybackModule(defaults: defaults, enableSystemVolumeSync: false)
        playback.bootstrap()
        let lyrics = LyricsModule(playback: playback, defaults: defaults)
        lyrics.bootstrap()

        let dummyURL = fixtures.root.appendingPathComponent("dummy.mp3")
        let track = Track(
            fileURL: dummyURL,
            title: "对齐测试",
            artist: "测试歌手",
            album: "测试专辑",
            duration: 10,
            artworkData: nil,
            lyricURL: fixtures.alignmentLRCURL
        )
        lyrics.loadLyrics(for: track)

        reporter.equal(lyrics.lines.count, 3, "自动加载同名 LRC 并解析出 3 行")
        reporter.check(lyrics.hasLyrics, "加载歌词后 hasLyrics 为 true")
        reporter.equal(lyrics.currentTrack?.fileURL, dummyURL, "currentTrack 指向当前曲目")

        reporter.equal(lyrics.lineIndex(atPlaybackTime: 0.99), nil, "0.99s 处于前奏，无当前行")
        reporter.equal(lyrics.lineIndex(atPlaybackTime: 1.00), 0, "1.00s 命中第 1 行")
        reporter.equal(lyrics.lineIndex(atPlaybackTime: 3.499), 0, "3.499s 仍为第 1 行")
        reporter.equal(lyrics.lineIndex(atPlaybackTime: 3.50), 1, "3.50s 命中第 2 行")
        reporter.equal(lyrics.lineIndex(atPlaybackTime: 5.122), 1, "5.122s 仍为第 2 行")
        reporter.equal(lyrics.lineIndex(atPlaybackTime: 5.123), 2, "5.123s 命中第 3 行")
        reporter.equal(lyrics.lineIndex(atPlaybackTime: 99), 2, "超出最后一行时间后保持最后一行")

        // 正值延后歌词
        lyrics.setOffset(milliseconds: 500)
        reporter.equal(lyrics.offsetMilliseconds, 500, "setOffset(500) 生效")
        reporter.equal(lyrics.lineIndex(atPlaybackTime: 1.49), nil, "+500ms 时 1.49s 尚未出现第 1 行")
        reporter.equal(lyrics.lineIndex(atPlaybackTime: 1.50), 0, "+500ms 时 1.50s 命中第 1 行（整体延后 0.5s）")
        reporter.equal(lyrics.lineIndex(atPlaybackTime: 4.00), 1, "+500ms 时 4.00s 命中第 2 行")

        // 负值提前歌词
        lyrics.setOffset(milliseconds: -500)
        reporter.equal(lyrics.lineIndex(atPlaybackTime: 0.49), nil, "-500ms 时 0.49s 尚未出现第 1 行")
        reporter.equal(lyrics.lineIndex(atPlaybackTime: 0.50), 0, "-500ms 时 0.50s 提前命中第 1 行")
        reporter.equal(lyrics.lineIndex(atPlaybackTime: 3.00), 1, "-500ms 时 3.00s 提前命中第 2 行")

        // 偏移持久化
        let reloaded = LyricsModule(playback: playback, defaults: defaults)
        reloaded.bootstrap()
        reporter.equal(reloaded.offsetMilliseconds, -500, "歌词偏移可从 UserDefaults 恢复")

        // 上限 / 下限保护
        lyrics.setOffset(milliseconds: 999_999)
        reporter.equal(lyrics.offsetMilliseconds, 60_000, "偏移超过 +60000ms 时被钳制")
        lyrics.setOffset(milliseconds: -999_999)
        reporter.equal(lyrics.offsetMilliseconds, -60_000, "偏移超过 -60000ms 时被钳制")
        lyrics.setOffset(milliseconds: 0)

        // 当前行变化通知
        let signal = SignalBox()
        let token = NotificationCenter.default.addObserver(
            forName: .lyricsCurrentLineDidChange,
            object: lyrics,
            queue: .main
        ) { _ in
            Task { @MainActor in signal.value = true }
        }
        defer { NotificationCenter.default.removeObserver(token) }

        signal.value = false
        lyrics.update(playbackTime: 1.0)
        try? await Task.sleep(nanoseconds: 60_000_000)
        reporter.check(signal.value, "当前行变化时发送 lyricsCurrentLineDidChange")
        reporter.equal(lyrics.currentLineIndex, 0, "update(1.0) 后 currentLineIndex = 0")
        reporter.equal(lyrics.currentLineText, "第一句", "currentLineText = 第一句")
        reporter.equal(lyrics.update(playbackTime: 1.6), 0, "同一句内时间推进不切换歌词行")

        signal.value = false
        lyrics.update(playbackTime: 3.6)
        try? await Task.sleep(nanoseconds: 60_000_000)
        reporter.check(signal.value, "跨句后再次发送 lyricsCurrentLineDidChange")
        reporter.equal(lyrics.currentLineIndex, 1, "update(3.6) 后 currentLineIndex = 1")
        reporter.equal(lyrics.currentLineText, "第二句", "currentLineText = 第二句")

        // 无歌词曲目
        let noLyricTrack = Track(
            fileURL: dummyURL,
            title: "无歌词",
            artist: "A",
            album: "B",
            duration: 10,
            artworkData: nil,
            lyricURL: nil
        )
        lyrics.loadLyrics(for: noLyricTrack)
        reporter.check(!lyrics.hasLyrics && lyrics.lines.isEmpty, "无同名 LRC 时歌词为空")
        reporter.check(lyrics.currentLineIndex == nil && lyrics.currentLineText == nil, "无歌词时当前行清空")
    }
}

// MARK: - 3. 扫描器与歌单模块

@MainActor
enum ScannerTests {
    static func run(fixtures: Fixtures, reporter: TestReporter) async {
        reporter.section("3. MusicLibraryScanner / PlaylistModule：离线导入歌单")

        let result: MusicLibraryScanResult
        do {
            result = try await MusicLibraryScanner.scan(folder: fixtures.musicFolder)
        } catch {
            reporter.check(false, "扫描测试文件夹失败", detail: error.localizedDescription)
            return
        }

        let tracks = result.tracks
        reporter.equal(tracks.count, 3, "递归扫描到 3 首音频（m4a / flac / mp3 各 1 首）")
        reporter.check(
            tracks.allSatisfy { ["mp3", "flac", "m4a"].contains($0.fileURL.pathExtension.lowercased()) },
            "只收录 mp3 / flac / m4a"
        )
        reporter.check(
            !tracks.contains { $0.fileURL.lastPathComponent == ".hidden.mp3" || $0.fileURL.lastPathComponent == "notes.txt" },
            "忽略隐藏文件与不支持的 .txt"
        )

        let sortedByPath = zip(tracks, tracks.dropFirst()).allSatisfy {
            $0.fileURL.path.localizedStandardCompare($1.fileURL.path) != .orderedDescending
        }
        reporter.check(sortedByPath, "曲目按路径自然顺序稳定排列")

        let namedPairs = tracks.map { ($0.fileURL.lastPathComponent, $0) }
        let byName = Dictionary(uniqueKeysWithValues: namedPairs)

        if let m4a = byName["01_metadata.m4a"] {
            reporter.equal(m4a.title, "测试歌曲", "m4a 标题元数据")
            reporter.equal(m4a.artist, "测试歌手", "m4a 歌手元数据")
            reporter.equal(m4a.album, "测试专辑", "m4a 专辑元数据")
            reporter.check(m4a.hasArtwork, "m4a 内嵌封面已读取")
            if let artwork = m4a.artworkData {
                reporter.check(
                    artwork.starts(with: [0x89, 0x50, 0x4E, 0x47]),
                    "封面数据为有效 PNG（\(artwork.count) 字节）"
                )
            }
            reporter.check(m4a.duration > 1.5 && m4a.duration < 2.2, "m4a 时长约 1.8s", detail: "实际 \(m4a.duration)")
            reporter.equal(m4a.lyricURL?.lastPathComponent, "01_metadata.lrc", "m4a 自动匹配同名 .lrc")
        } else {
            reporter.check(false, "找到 01_metadata.m4a")
        }

        if let flac = byName["02_second.flac"] {
            reporter.equal(flac.title, "02_second", "flac 无标题元数据时回退为文件名")
            reporter.equal(flac.artist, Track.unknownArtist, "flac 无歌手元数据时回退为未知歌手")
            reporter.equal(flac.album, Track.unknownAlbum, "flac 无专辑元数据时回退为未知专辑")
            reporter.check(flac.duration > 1.2 && flac.duration < 1.9, "flac 时长约 1.5s", detail: "实际 \(flac.duration)")
            reporter.equal(flac.lyricURL?.lastPathComponent, "02_second.lrc", "子目录 flac 自动匹配同目录同名 .lrc")
        } else {
            reporter.check(false, "找到子目录中的 02_second.flac")
        }

        if let mp3 = byName["03_third.mp3"] {
            reporter.equal(mp3.title, "03_third", "mp3 无标题元数据时回退为文件名")
            reporter.equal(mp3.lyricURL?.lastPathComponent, "03_third.lrc", "mp3 自动匹配同名 .lrc")
            reporter.check(mp3.duration > 0.8, "mp3 时长可读取", detail: "实际 \(mp3.duration)")
        } else {
            reporter.check(false, "找到 03_third.mp3")
        }

        let report = result.report
        reporter.equal(report.audioFileCount, 3, "报告：音频文件数 3")
        reporter.equal(report.lyricFileCount, 3, "报告：带歌词文件数 3")
        reporter.equal(report.artworkFileCount, 1, "报告：带封面文件数 1")
        reporter.equal(report.metadataFallbackCount, 2, "报告：元数据回退数 2（flac / mp3 无标题）")
        reporter.check(report.elapsed >= 0, "报告：记录扫描耗时")

        // 错误路径
        do {
            _ = try await MusicLibraryScanner.scan(folder: fixtures.emptyFolder)
            reporter.check(false, "空文件夹应抛出 noSupportedAudioFiles")
        } catch let error as MusicLibraryError {
            reporter.equal(error, .noSupportedAudioFiles, "空文件夹抛出 noSupportedAudioFiles")
        } catch {
            reporter.check(false, "空文件夹错误类型不符", detail: "\(error)")
        }

        do {
            _ = try await MusicLibraryScanner.scan(folder: fixtures.root.appendingPathComponent("NotExists"))
            reporter.check(false, "不存在文件夹应抛出 folderNotFound")
        } catch let error as MusicLibraryError {
            reporter.equal(error, .folderNotFound, "不存在文件夹抛出 folderNotFound")
        } catch {
            reporter.check(false, "不存在文件夹错误类型不符", detail: "\(error)")
        }

        // PlaylistModule：导入、记住文件夹、失败保留旧歌单
        let (defaults, suiteName) = TestSupport.makeDefaults(label: "Playlist")
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let playlist = PlaylistModule(defaults: defaults)
        playlist.bootstrap()

        do {
            let imported = try await playlist.importFolder(fixtures.musicFolder)
            reporter.equal(playlist.tracks.count, 3, "PlaylistModule 导入后持有 3 首曲目")
            reporter.equal(imported.report.audioFileCount, 3, "importFolder 返回扫描结果")
            reporter.check(
                playlist.sourceFolder?.standardizedFileURL == fixtures.musicFolder.standardizedFileURL,
                "PlaylistModule 记录来源文件夹"
            )
            reporter.check(
                playlist.persistedFolderURL?.standardizedFileURL == fixtures.musicFolder.standardizedFileURL,
                "PlaylistModule 记住上次导入文件夹"
            )
        } catch {
            reporter.check(false, "PlaylistModule.importFolder 失败", detail: error.localizedDescription)
        }

        do {
            _ = try await playlist.importFolder(fixtures.emptyFolder)
            reporter.check(false, "导入空文件夹应失败")
        } catch {
            reporter.check(error is MusicLibraryError, "导入失败抛出 MusicLibraryError")
        }
        reporter.equal(playlist.tracks.count, 3, "导入失败后保留原歌单")
        reporter.check(
            playlist.persistedFolderURL?.standardizedFileURL == fixtures.musicFolder.standardizedFileURL,
            "导入失败不覆盖上次成功文件夹"
        )
    }
}

// MARK: - 4. PlaybackModule

@MainActor
enum PlaybackTests {
    static func run(fixtures: Fixtures, reporter: TestReporter) async {
        reporter.section("4. PlaybackModule：AVPlayer 播放控制、自动切歌与循环模式")

        let scanned: MusicLibraryScanResult
        do {
            scanned = try await MusicLibraryScanner.scan(folder: fixtures.musicFolder)
        } catch {
            reporter.check(false, "播放测试前扫描素材失败", detail: error.localizedDescription)
            return
        }
        let byName = Dictionary(uniqueKeysWithValues: scanned.tracks.map { ($0.fileURL.lastPathComponent, $0) })
        guard let m4aTrack = byName["01_metadata.m4a"],
              let flacTrack = byName["02_second.flac"],
              let mp3Track = byName["03_third.mp3"] else {
            reporter.check(false, "播放测试缺少素材曲目")
            return
        }

        let (defaults, suiteName) = TestSupport.makeDefaults(label: "Playback")
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let playback = PlaybackModule(defaults: defaults, enableSystemVolumeSync: false)
        playback.bootstrap()
        playback.setVolume(0) // 自测静音，避免在用户机器上外放测试声音
        let twoTracks = [m4aTrack, flacTrack]
        playback.setPlaylist(twoTracks)

        reporter.check(playback.state == .stopped, "setPlaylist 后状态为 stopped")
        reporter.check(playback.currentIndex == nil && playback.currentTrack == nil, "setPlaylist 后不自动选中曲目")
        reporter.equal(playback.repeatMode, .list, "默认循环模式为列表循环")

        // 播放 / 当前时间推进
        playback.togglePlayPause()
        let started = await TestSupport.waitUntil(timeout: 2.5) {
            playback.state == .playing && playback.currentTime > 0.12
        }
        reporter.check(started, "togglePlayPause 从停止状态开始播放第 1 首")
        reporter.equal(playback.currentIndex, 0, "起播后 currentIndex = 0")
        reporter.equal(playback.currentTrack?.fileURL, m4aTrack.fileURL, "currentTrack 为 m4a 曲目")

        // 暂停 / 继续
        playback.pause()
        reporter.equal(playback.state, .paused, "pause() 后状态为 paused")
        let pausedAt = playback.currentTime
        try? await Task.sleep(nanoseconds: 400_000_000)
        reporter.check(
            abs(playback.currentTime - pausedAt) < 0.12,
            "暂停 0.4s 后播放时间基本不前进",
            detail: "before=\(pausedAt), after=\(playback.currentTime)"
        )
        playback.resume()
        let resumed = await TestSupport.waitUntil(timeout: 2.0) {
            playback.state == .playing && playback.currentTime > pausedAt + 0.12
        }
        reporter.check(resumed, "resume() 后继续播放并推进时间")

        // 暂停状态拖动进度
        playback.pause()
        let beforeSeek = playback.currentTime
        let duration = playback.duration
        let target = beforeSeek > 0.9 ? max(0.2, beforeSeek - 0.45) : min(duration - 0.3, beforeSeek + 0.45)
        playback.seek(to: target)
        let seeked = await TestSupport.waitUntil(timeout: 1.5) {
            abs(playback.currentTime - target) < 0.12
        }
        reporter.check(seeked, "seek(to:) 将播放位置切换到目标时间", detail: "target=\(target), current=\(playback.currentTime)")
        playback.resume()
        _ = await TestSupport.waitUntil(timeout: 1.5) {
            playback.state == .playing && playback.currentTime > target + 0.05
        }

        // 手动下一首 / 上一首（首尾循环）
        playback.next()
        reporter.equal(playback.currentIndex, 1, "next() 从第 1 首切到第 2 首")
        _ = await TestSupport.waitUntil(timeout: 2.0) { playback.state == .playing && playback.currentTime > 0.05 }
        playback.next()
        reporter.equal(playback.currentIndex, 0, "next() 在最后一首回到第 1 首")
        _ = await TestSupport.waitUntil(timeout: 2.0) { playback.state == .playing && playback.currentTime > 0.05 }
        playback.previous()
        reporter.equal(playback.currentIndex, 1, "previous() 在第 1 首回到最后一首")
        _ = await TestSupport.waitUntil(timeout: 2.0) { playback.state == .playing && playback.currentTime > 0.05 }
        playback.previous()
        reporter.equal(playback.currentIndex, 0, "previous() 从第 2 首回到第 1 首")

        // 列表循环：最后一首结束回到第一首
        playback.setRepeatMode(.list)
        playback.play(trackAt: 1)
        _ = await TestSupport.waitUntil(timeout: 2.0) {
            playback.currentIndex == 1 && playback.state == .playing && playback.currentTime > 0.05
        }
        playback.seek(to: max(0.1, playback.duration - 0.25))
        let wrapped = await TestSupport.waitUntil(timeout: 3.0) {
            playback.currentIndex == 0 && playback.state == .playing
        }
        reporter.check(wrapped, "列表循环：最后一首播放结束后自动回到第 1 首")

        // 单曲循环：结束后重新播放同一首
        playback.setRepeatMode(.single)
        playback.play(trackAt: 0)
        _ = await TestSupport.waitUntil(timeout: 2.0) {
            playback.currentIndex == 0 && playback.state == .playing && playback.currentTime > 0.05
        }
        let nearEndTarget = max(0.1, playback.duration - 0.25)
        playback.seek(to: nearEndTarget)
        var sawNearEnd = false
        var restarted = false
        let singleDeadline = Date().addingTimeInterval(3.2)
        while Date() < singleDeadline {
            let time = playback.currentTime
            if playback.currentIndex == 0, playback.state == .playing {
                if time > nearEndTarget - 0.2 { sawNearEnd = true }
                if sawNearEnd, time < 0.9 {
                    restarted = true
                    break
                }
            }
            try? await Task.sleep(nanoseconds: 40_000_000)
        }
        reporter.check(restarted && playback.currentIndex == 0, "单曲循环：播放结束后从 0 秒重播同一首并保持播放")

        // 关闭循环：最后一首结束停止并归零
        playback.setRepeatMode(.off)
        playback.play(trackAt: 1)
        _ = await TestSupport.waitUntil(timeout: 2.0) {
            playback.currentIndex == 1 && playback.state == .playing && playback.currentTime > 0.05
        }
        playback.seek(to: max(0.1, playback.duration - 0.25))
        let stoppedAtEnd = await TestSupport.waitUntil(timeout: 3.0) {
            playback.state == .stopped && playback.currentTime < 0.25
        }
        reporter.check(stoppedAtEnd, "关闭循环：最后一首结束后停止并把播放头归零")
        reporter.check(playback.currentIndex == 1 && playback.isCurrentItemFinished, "停止后仍保留当前曲目并标记已播完")

        // 停止在末尾后再次点击播放 -> 从头重播当前曲目
        playback.togglePlayPause()
        let replayed = await TestSupport.waitUntil(timeout: 2.0) {
            playback.state == .playing && playback.currentIndex == 1 && playback.currentTime > 0.08
        }
        reporter.check(replayed, "末尾停止后再次点击播放，从头重播当前曲目")

        // 关闭循环：非最后一首结束仍自动播放下一首
        playback.play(trackAt: 0)
        _ = await TestSupport.waitUntil(timeout: 2.0) {
            playback.currentIndex == 0 && playback.state == .playing && playback.currentTime > 0.05
        }
        playback.seek(to: max(0.1, playback.duration - 0.25))
        let advanced = await TestSupport.waitUntil(timeout: 3.0) {
            playback.currentIndex == 1 && playback.state == .playing
        }
        reporter.check(advanced, "关闭循环：非最后一首结束后自动播放下一首")

        // 音量、循环模式持久化
        playback.setRepeatMode(.single)
        playback.setVolume(0.33)
        reporter.approx(Double(playback.volume), 0.33, tolerance: 0.01, "setVolume(0.33) 立即生效")

        let restored = PlaybackModule(defaults: defaults, enableSystemVolumeSync: false)
        restored.bootstrap()
        reporter.equal(restored.repeatMode, .single, "循环模式可从 UserDefaults 恢复")
        reporter.approx(Double(restored.volume), 0.33, tolerance: 0.01, "音量可从 UserDefaults 恢复")

        // 损坏 / 缺失文件错误处理
        let (failDefaults, failSuite) = TestSupport.makeDefaults(label: "PlaybackFail")
        defer { failDefaults.removePersistentDomain(forName: failSuite) }
        let failingPlayback = PlaybackModule(defaults: failDefaults, enableSystemVolumeSync: false)
        failingPlayback.bootstrap()
        let failSignal = SignalBox()
        let failToken = NotificationCenter.default.addObserver(
            forName: .playbackDidFail,
            object: failingPlayback,
            queue: .main
        ) { _ in
            Task { @MainActor in failSignal.value = true }
        }
        defer { NotificationCenter.default.removeObserver(failToken) }

        let missingTrack = Track(
            fileURL: fixtures.root.appendingPathComponent("missing_audio.mp3"),
            title: "缺失文件",
            artist: "未知歌手",
            album: "未知专辑",
            duration: 1,
            artworkData: nil,
            lyricURL: nil
        )
        failingPlayback.setPlaylist([missingTrack])
        failingPlayback.play(trackAt: 0)
        let failedGracefully = await TestSupport.waitUntil(timeout: 3.0) {
            failSignal.value && failingPlayback.state == .stopped
        }
        reporter.check(failedGracefully, "文件缺失时发送 playbackDidFail 并回到 stopped 状态")

        // 合成 MP3 仅作播放探测（无真实 MP3 编码器，扫描测试已覆盖 .mp3 收录）
        let (mp3Defaults, mp3Suite) = TestSupport.makeDefaults(label: "MP3Probe")
        defer { mp3Defaults.removePersistentDomain(forName: mp3Suite) }
        let mp3Playback = PlaybackModule(defaults: mp3Defaults, enableSystemVolumeSync: false)
        mp3Playback.bootstrap()
        mp3Playback.setVolume(0)
        mp3Playback.setPlaylist([mp3Track])
        mp3Playback.play(trackAt: 0)
        let mp3Started = await TestSupport.waitUntil(timeout: 2.0) {
            mp3Playback.state == .playing && mp3Playback.currentTime > 0.08
        }
        print("  [INFO] 合成 MP3 静音帧播放探测：\(mp3Started ? "可正常起播" : "未起播（合成帧不含真实编码数据，真机 MP3 请用真实文件验证）")")
        if mp3Started {
            reporter.check(true, "合成 MP3 帧可被 AVPlayer 起播")
        }
    }
}
// MARK: - 5. PlaylistModule 歌单 CRUD 与持久化

@MainActor
enum PlaylistEditTests {
    static func run(fixtures: Fixtures, reporter: TestReporter) async {
        reporter.section("5. PlaylistModule：添加 / 追加导入 / 移除 / 清空 / 持久化恢复")

        let scanned: MusicLibraryScanResult
        do {
            scanned = try await MusicLibraryScanner.scan(folder: fixtures.musicFolder)
        } catch {
            reporter.check(false, "歌单编辑测试扫描素材失败", detail: error.localizedDescription)
            return
        }
        guard scanned.tracks.count == 3 else {
            reporter.check(false, "歌单编辑测试缺少素材曲目", detail: "count=\(scanned.tracks.count)")
            return
        }
        let byName = Dictionary(uniqueKeysWithValues: scanned.tracks.map { ($0.fileURL.lastPathComponent, $0) })
        guard let m4aTrack = byName["01_metadata.m4a"],
              let flacTrack = byName["02_second.flac"],
              let mp3Track = byName["03_third.mp3"] else {
            reporter.check(false, "歌单编辑测试按名称查找素材失败")
            return
        }

        let (defaults, suiteName) = TestSupport.makeDefaults(label: "PlaylistEdit")
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let playlist = PlaylistModule(defaults: defaults)
        playlist.bootstrap()

        // addFiles：多选去重、过滤非音频、保持输入顺序
        let nonAudioURL = fixtures.lrcFolder.appendingPathComponent("alignment.lrc")
        do {
            let summary = try await playlist.addFiles([fixtures.m4aURL, fixtures.flacURL, fixtures.flacURL, nonAudioURL])
            reporter.equal(summary.addedCount, 2, "addFiles 新增 2 首有效音频")
            reporter.equal(summary.duplicateCount, 0, "addFiles 首次添加没有重复")
            reporter.equal(summary.skippedCount, 2, "addFiles 跳过重复输入与非音频文件")
            reporter.equal(playlist.tracks.map(\.fileURL), [fixtures.m4aURL, fixtures.flacURL], "addFiles 保持输入顺序")
            reporter.check(playlist.sourceFolder == nil, "addFiles 不覆盖来源文件夹")
        } catch {
            reporter.check(false, "addFiles 首次添加失败", detail: error.localizedDescription)
        }

        do {
            let duplicate = try await playlist.addFiles([fixtures.m4aURL])
            reporter.equal(duplicate.addedCount, 0, "重复添加已存在歌曲新增 0 首")
            reporter.equal(duplicate.duplicateCount, 1, "重复添加统计 1 首已在歌单")
            reporter.equal(playlist.tracks.count, 2, "重复添加后歌单数量不变")
        } catch {
            reporter.check(false, "重复添加测试失败", detail: error.localizedDescription)
        }

        do {
            _ = try await playlist.addFiles([nonAudioURL])
            reporter.check(false, "只选择非音频文件应抛出 noSupportedAudioFiles")
        } catch {
            reporter.equal(error as? MusicLibraryError, .noSupportedAudioFiles, "addFiles 非法输入抛出 noSupportedAudioFiles")
        }

        // 追加导入文件夹：去重合并，只新增缺少的 mp3
        do {
            let appended = try await playlist.importFolder(fixtures.musicFolder, appending: true)
            reporter.equal(appended.report.audioFileCount, 3, "追加导入仍返回文件夹扫描统计")
            reporter.equal(playlist.tracks.count, 3, "追加导入去重后歌单共 3 首")
            reporter.equal(playlist.tracks.last?.fileURL, mp3Track.fileURL, "追加导入把缺少的 mp3 放在末尾")
            reporter.check(
                playlist.sourceFolder?.standardizedFileURL == fixtures.musicFolder.standardizedFileURL,
                "追加导入在来源为空时记录来源文件夹"
            )
            _ = try await playlist.importFolder(fixtures.musicFolder, appending: true)
            reporter.equal(playlist.tracks.count, 3, "再次追加同一文件夹不产生重复曲目")
        } catch {
            reporter.check(false, "追加导入测试失败", detail: error.localizedDescription)
        }

        // 持久化：保存路径列表并可恢复顺序
        let expectedURLs = playlist.tracks.map(\.fileURL.standardizedFileURL)
        let restored = PlaylistModule(defaults: defaults)
        reporter.check(restored.hasPersistedPlaylist, "导入 / 添加后 hasPersistedPlaylist 为 true")
        do {
            let didRestore = await restored.restorePlaylist()
            reporter.check(didRestore, "restorePlaylist 恢复出非空歌单")
            reporter.equal(restored.tracks.map(\.fileURL.standardizedFileURL), expectedURLs, "按持久化路径恢复并保留顺序")
        }

        // removeTracks / removeTrack
        let removed = playlist.removeTracks(at: IndexSet(integer: 1))
        reporter.equal(removed.count, 1, "removeTracks 移除 1 首")
        reporter.equal(removed.first?.fileURL.standardizedFileURL, flacTrack.fileURL.standardizedFileURL, "removeTracks 返回被移除曲目")
        reporter.equal(playlist.tracks.count, 2, "removeTracks 后歌单剩 2 首")
        reporter.check(playlist.removeTrack(at: 99) == nil, "removeTrack 越界索引返回 nil")
        let restoredAfterRemove = PlaylistModule(defaults: defaults)
        _ = await restoredAfterRemove.restorePlaylist()
        reporter.equal(restoredAfterRemove.tracks.count, 2, "移除后的歌单持久化生效")

        // clear：不删本地文件，记录为空数组，避免下次误回退到文件夹
        let clearedCount = playlist.clear()
        reporter.equal(clearedCount, 2, "clear 返回清空的曲目数量")
        reporter.check(playlist.tracks.isEmpty, "clear 后歌单为空")
        reporter.check(playlist.sourceFolder == nil, "clear 后来源文件夹清空")
        reporter.check(playlist.persistedFolderURL == nil, "clear 后不再记录上次文件夹")
        reporter.check(playlist.hasPersistedPlaylist, "清空后的空歌单仍保留持久化标记")
        reporter.check(FileManager.default.fileExists(atPath: fixtures.m4aURL.path), "clear 不删除本地音频文件")

        // 即使存在旧版 lastFolderPath，空路径数组也不应触发文件夹回扫
        defaults.set(fixtures.musicFolder.path, forKey: "library.lastFolderPath")
        let emptyRestored = PlaylistModule(defaults: defaults)
        let restoredEmptyResult = await emptyRestored.restorePlaylist()
        reporter.check(!restoredEmptyResult && emptyRestored.tracks.isEmpty, "空路径列表恢复时不回退扫描文件夹")

        // 路径失效剔除：缺失文件与非音频文件被移除并写回
        let (pruneDefaults, pruneSuite) = TestSupport.makeDefaults(label: "PlaylistPrune")
        defer { pruneDefaults.removePersistentDomain(forName: pruneSuite) }
        let missingURL = fixtures.root.appendingPathComponent("missing_track.mp3")
        pruneDefaults.set([fixtures.m4aURL.path, missingURL.path, nonAudioURL.path], forKey: "library.trackPaths")
        let prunePlaylist = PlaylistModule(defaults: pruneDefaults)
        let prunedResult = await prunePlaylist.restorePlaylist()
        reporter.check(prunedResult && prunePlaylist.tracks.count == 1, "恢复时剔除缺失与非音频路径")
        reporter.equal(pruneDefaults.stringArray(forKey: "library.trackPaths"), [fixtures.m4aURL.standardizedFileURL.path], "恢复后把有效路径写回持久化")

        // 旧版本兼容：没有 trackPaths 键时按 lastFolderPath 回退恢复
        let (legacyDefaults, legacySuite) = TestSupport.makeDefaults(label: "PlaylistLegacy")
        defer { legacyDefaults.removePersistentDomain(forName: legacySuite) }
        legacyDefaults.set(fixtures.musicFolder.path, forKey: "library.lastFolderPath")
        let legacyPlaylist = PlaylistModule(defaults: legacyDefaults)
        reporter.check(legacyPlaylist.hasPersistedPlaylist, "仅 lastFolderPath 时 hasPersistedPlaylist 为 true")
        let legacyRestored = await legacyPlaylist.restorePlaylist()
        reporter.check(legacyRestored && legacyPlaylist.tracks.count == 3, "旧版 lastFolderPath 回退恢复 3 首")
        reporter.equal(legacyDefaults.stringArray(forKey: "library.trackPaths")?.count, 3, "回退恢复后补齐写入 trackPaths")

        // PlaybackModule.applyPlaylistEdit：保留当前播放 / 当前曲目被移除时切换相邻曲
        let (playbackDefaults, playbackSuite) = TestSupport.makeDefaults(label: "PlaylistEditPlayback")
        defer { playbackDefaults.removePersistentDomain(forName: playbackSuite) }
        let playback = PlaybackModule(defaults: playbackDefaults, enableSystemVolumeSync: false)
        playback.bootstrap()
        playback.setVolume(0)
        let tracks = [m4aTrack, flacTrack, mp3Track]
        playback.setPlaylist(tracks)
        playback.play(trackAt: 0)
        let started = await TestSupport.waitUntil(timeout: 2.5) {
            playback.state == .playing && playback.currentTime > 0.08
        }
        reporter.check(started, "applyPlaylistEdit 测试：第 1 首开始播放")
        let timeBeforeEdit = playback.currentTime
        playback.applyPlaylistEdit([tracks[0], tracks[1]])
        reporter.check(
            playback.currentIndex == 0 && playback.state == .playing && playback.currentTrack?.fileURL == tracks[0].fileURL,
            "applyPlaylistEdit 移除其他曲目时保留当前曲目与播放状态"
        )
        let keptPlaying = await TestSupport.waitUntil(timeout: 1.2) {
            playback.state == .playing && playback.currentTime > timeBeforeEdit + 0.03
        }
        reporter.check(keptPlaying, "applyPlaylistEdit 保留当前曲目时播放进度继续推进（未重新加载）")

        // 移除当前曲目（索引 0）：加载原位置相邻曲目并按原本播放状态续播
        playback.applyPlaylistEdit([tracks[1], tracks[2]])
        let advanced = await TestSupport.waitUntil(timeout: 2.0) {
            playback.currentIndex == 0 && playback.currentTrack?.fileURL == tracks[1].fileURL
                && playback.state == .playing && playback.currentTime > 0.05
        }
        reporter.check(advanced, "applyPlaylistEdit 当前曲目被移除时自动播放相邻曲目")

        // 暂停状态下移除当前曲目：加载相邻曲目但保持 stopped
        playback.pause()
        reporter.equal(playback.state, .paused, "applyPlaylistEdit 测试：pause 后为 paused")
        playback.applyPlaylistEdit([tracks[0]])
        reporter.check(
            playback.currentIndex == 0 && playback.currentTrack?.fileURL == tracks[0].fileURL && playback.state == .stopped,
            "applyPlaylistEdit 暂停中当前曲目被移除时加载相邻曲目且不自动播放"
        )
        playback.applyPlaylistEdit([tracks[0], tracks[1]])
        reporter.check(
            playback.currentIndex == 0 && playback.state == .stopped && playback.tracks.count == 2,
            "applyPlaylistEdit 当前曲目仍在时保持停止状态与索引"
        )

        // 没有当前曲目时只更新列表，不自动选中
        playback.setPlaylist([tracks[0], tracks[1]])
        playback.applyPlaylistEdit([tracks[1]])
        reporter.check(
            playback.currentIndex == nil && playback.currentTrack == nil && playback.tracks.count == 1 && playback.state == .stopped,
            "applyPlaylistEdit 无当前曲目时只更新列表不自动选中"
        )

        // 清空列表：停止播放并释放当前曲目
        playback.play(trackAt: 0)
        _ = await TestSupport.waitUntil(timeout: 2.0) {
            playback.state == .playing && playback.currentTime > 0.05
        }
        playback.applyPlaylistEdit([])
        reporter.check(
            playback.tracks.isEmpty && playback.currentIndex == nil && playback.currentTrack == nil && playback.state == .stopped,
            "applyPlaylistEdit([]) 清空歌单并停止播放"
        )
    }
}

// MARK: - 6. MediaCenterModule

@MainActor
enum MediaCenterTests {
    static func run(fixtures: Fixtures, reporter: TestReporter) async {
        reporter.section("6. MediaCenterModule：Now Playing 信息与远程媒体命令")

        let scanned: MusicLibraryScanResult
        do {
            scanned = try await MusicLibraryScanner.scan(folder: fixtures.musicFolder)
        } catch {
            reporter.check(false, "媒体中心测试扫描素材失败", detail: error.localizedDescription)
            return
        }
        let byName = Dictionary(uniqueKeysWithValues: scanned.tracks.map { ($0.fileURL.lastPathComponent, $0) })
        guard let artworkTrack = byName["01_metadata.m4a"],
              let plainTrack = byName["02_second.flac"] else {
            reporter.check(false, "媒体中心测试缺少素材曲目")
            return
        }

        let (defaults, suiteName) = TestSupport.makeDefaults(label: "MediaCenter")
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let playback = PlaybackModule(defaults: defaults, enableSystemVolumeSync: false)
        playback.bootstrap()
        playback.setVolume(0)

        // 清空命令行进程可能残留的 Now Playing 状态
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil

        let media = MediaCenterModule(playback: playback)
        media.bootstrap()

        let infoCenter = MPNowPlayingInfoCenter.default()
        let commandCenter = MPRemoteCommandCenter.shared()

        reporter.check(infoCenter.nowPlayingInfo == nil, "无曲目时 nowPlayingInfo 为空")
        reporter.check(
            !commandCenter.playCommand.isEnabled && !commandCenter.nextTrackCommand.isEnabled,
            "空歌单时远程媒体命令禁用"
        )

        playback.setPlaylist([artworkTrack, plainTrack])
        let commandsEnabled = await TestSupport.waitUntil(timeout: 1.0) {
            commandCenter.playCommand.isEnabled && commandCenter.pauseCommand.isEnabled
                && commandCenter.togglePlayPauseCommand.isEnabled && commandCenter.nextTrackCommand.isEnabled
                && commandCenter.previousTrackCommand.isEnabled && commandCenter.changePlaybackPositionCommand.isEnabled
        }
        reporter.check(commandsEnabled, "有歌单后 play / pause / toggle / next / previous / seek 远程命令全部启用")

        // 含内嵌封面曲目：播放 -> 推送曲名/歌手/专辑/时长/封面/速率
        playback.play(trackAt: 0)
        let playingPushed = await TestSupport.waitUntil(timeout: 2.5) {
            guard let info = infoCenter.nowPlayingInfo else { return false }
            return (info[MPMediaItemPropertyTitle] as? String) == artworkTrack.title
                && (info[MPNowPlayingInfoPropertyPlaybackRate] as? Double) == 1.0
        }
        reporter.check(playingPushed, "播放后 Now Playing 推送当前曲目且播放速率为 1.0")

        let playInfo = infoCenter.nowPlayingInfo ?? [:]
        reporter.equal(playInfo[MPMediaItemPropertyTitle] as? String, artworkTrack.title, "Now Playing 标题正确")
        reporter.equal(playInfo[MPMediaItemPropertyArtist] as? String, artworkTrack.artist, "Now Playing 歌手正确")
        reporter.equal(playInfo[MPMediaItemPropertyAlbumTitle] as? String, artworkTrack.album, "Now Playing 专辑正确")
        let pushedDuration = playInfo[MPMediaItemPropertyPlaybackDuration] as? Double ?? -1
        reporter.approx(pushedDuration, artworkTrack.duration, tolerance: 0.4, "Now Playing 时长与曲目一致")
        reporter.check(playInfo[MPMediaItemPropertyArtwork] != nil, "含内嵌封面曲目推送真实封面")
        reporter.check(infoCenter.playbackState == .playing, "播放时 playbackState 为 playing")

        // 暂停：速率 0.0、状态 paused
        playback.pause()
        let pausedPushed = await TestSupport.waitUntil(timeout: 1.5) {
            guard let info = infoCenter.nowPlayingInfo else { return false }
            return (info[MPNowPlayingInfoPropertyPlaybackRate] as? Double) == 0.0
                && infoCenter.playbackState == .paused
        }
        reporter.check(pausedPushed, "暂停后 Now Playing 速率 0.0 且 playbackState 为 paused")

        // 暂停中 seek：elapsed 同步更新
        playback.seek(to: 0.6)
        let seekPushed = await TestSupport.waitUntil(timeout: 1.5) {
            guard let elapsed = infoCenter.nowPlayingInfo?[MPNowPlayingInfoPropertyElapsedPlaybackTime] as? Double else {
                return false
            }
            return abs(elapsed - 0.6) < 0.25
        }
        reporter.check(seekPushed, "seek 后 Now Playing 的 elapsed 同步到目标秒数")

        // 切换到无内嵌封面曲目：使用 512×512 默认占位封面
        playback.next()
        let nextPushed = await TestSupport.waitUntil(timeout: 2.5) {
            guard let info = infoCenter.nowPlayingInfo else { return false }
            return (info[MPMediaItemPropertyTitle] as? String) == plainTrack.title
                && (info[MPNowPlayingInfoPropertyPlaybackRate] as? Double) == 1.0
        }
        reporter.check(nextPushed, "切歌后 Now Playing 更新为下一首曲目")
        reporter.check(
            infoCenter.nowPlayingInfo?[MPMediaItemPropertyArtwork] != nil,
            "无内嵌封面曲目自动生成默认占位封面"
        )
        playback.pause()
        _ = await TestSupport.waitUntil(timeout: 1.0) {
            (infoCenter.nowPlayingInfo?[MPNowPlayingInfoPropertyPlaybackRate] as? Double) == 0.0
        }

        // 清空歌单：清空 Now Playing、恢复 stopped、禁用远程命令
        playback.setPlaylist([])
        let cleared = await TestSupport.waitUntil(timeout: 1.5) {
            infoCenter.nowPlayingInfo == nil && !commandCenter.nextTrackCommand.isEnabled
                && infoCenter.playbackState == .stopped
        }
        reporter.check(cleared, "清空歌单后 Now Playing 清空、状态 stopped、远程命令禁用")
    }
}

// MARK: - 7. 状态栏文字格式化与样式存储

@MainActor
enum StatusBarFormatterTests {
    static func run(reporter: TestReporter) {
        reporter.section("7. StatusBarTextFormatter / Store：截断、简单滚动与样式持久化")

        let longLine = "风把旧歌轻轻翻开，夜色落在窗台"
        let truncated = StatusBarTextFormatter.truncated(longLine, maxCharacters: 8)
        reporter.equal(truncated, "风把旧歌轻轻翻…", "截断保留前 N-1 个字符并追加省略号")
        reporter.equal(truncated.count, 8, "截断结果长度等于最大字数")
        reporter.equal(StatusBarTextFormatter.truncated("夜色落在窗台", maxCharacters: 8), "夜色落在窗台", "未超过最大字数时原样显示")
        reporter.equal(StatusBarTextFormatter.truncated("一二三四五", maxCharacters: 2), "一二三…", "最大字数低于 4 时按 4 处理")

        let scrollText = "一二三四五六七八九十"
        reporter.equal(StatusBarTextFormatter.scrollingWindow(scrollText, maxCharacters: 4, offset: 0), "一二三四", "滚动窗口 offset=0 从首字开始")
        reporter.equal(StatusBarTextFormatter.scrollingWindow(scrollText, maxCharacters: 4, offset: 1), "二三四五", "滚动窗口 offset=1 左移 1 个字符")
        reporter.equal(StatusBarTextFormatter.scrollingWindow(scrollText, maxCharacters: 4, offset: 10), "   ·", "滚动窗口超过正文长度后进入分隔符")
        reporter.equal(
            StatusBarTextFormatter.scrollingWindow(scrollText, maxCharacters: 4, offset: scrollText.count + StatusBarTextFormatter.scrollSeparator.count + 1),
            StatusBarTextFormatter.scrollingWindow(scrollText, maxCharacters: 4, offset: 1),
            "滚动 offset 按循环带长度回绕"
        )
        reporter.equal(
            StatusBarTextFormatter.scrollingWindow(scrollText, maxCharacters: 4, offset: -1),
            StatusBarTextFormatter.scrollingWindow(
                scrollText,
                maxCharacters: 4,
                offset: scrollText.count + StatusBarTextFormatter.scrollSeparator.count - 1
            ),
            "滚动 offset 为负数时按循环回绕"
        )

        var truncateStyle = StatusBarStyle.default
        truncateStyle.maxCharacters = 8
        truncateStyle.overflowMode = .truncate
        reporter.equal(StatusBarTextFormatter.displayText(for: longLine, style: truncateStyle), "风把旧歌轻轻翻…", "displayText 截断模式")
        reporter.check(!StatusBarTextFormatter.needsScrolling(longLine, style: truncateStyle), "截断模式不需要开启滚动定时器")

        var scrollStyle = truncateStyle
        scrollStyle.overflowMode = .scroll
        reporter.equal(StatusBarTextFormatter.displayText(for: longLine, style: scrollStyle, scrollOffset: 0), "风把旧歌轻轻翻开", "displayText 滚动模式取 maxCharacters 字符窗口")
        reporter.check(StatusBarTextFormatter.needsScrolling(longLine, style: scrollStyle), "滚动模式下超长文本需要滚动")
        reporter.check(!StatusBarTextFormatter.needsScrolling("短歌词", style: scrollStyle), "滚动模式下未超长文本不需要滚动")

        let (defaults, suiteName) = TestSupport.makeDefaults(label: "StatusBarStyle")
        defer { defaults.removePersistentDomain(forName: suiteName) }

        reporter.equal(StatusBarStyleStore.load(from: defaults), StatusBarStyle.default, "未保存时读取默认状态栏样式")

        let custom = StatusBarStyle(textSize: .large, maxCharacters: 16, overflowMode: .scroll)
        StatusBarStyleStore.save(custom, to: defaults)
        reporter.equal(StatusBarStyleStore.load(from: defaults), custom, "保存后可完整读回状态栏样式")
        reporter.equal(StatusBarTextSize.large.pointSize, 13, "大号状态栏字号为 13pt")
        reporter.equal(StatusBarTextSize.small.pointSize, 11, "小号状态栏字号为 11pt")

        defaults.set("giant", forKey: StatusBarStyleStore.textSizeKey)
        defaults.set("bounce", forKey: StatusBarStyleStore.overflowModeKey)
        defaults.set(2, forKey: StatusBarStyleStore.maxCharactersKey)
        let invalid = StatusBarStyleStore.load(from: defaults)
        reporter.equal(invalid.textSize, .medium, "非法字号回退为 medium")
        reporter.equal(invalid.overflowMode, .truncate, "非法超长模式回退为 truncate")
        reporter.equal(invalid.maxCharacters, 4, "过小的最大字数钳制为 4")

        defaults.set(999, forKey: StatusBarStyleStore.maxCharactersKey)
        reporter.equal(StatusBarStyleStore.load(from: defaults).maxCharacters, 40, "存储的超大字数钳制到 40")
        StatusBarStyleStore.save(StatusBarStyle(textSize: .small, maxCharacters: 1, overflowMode: .truncate), to: defaults)
        reporter.equal(defaults.integer(forKey: StatusBarStyleStore.maxCharactersKey), 4, "保存时把低于 4 的字数钳制到 4")
        reporter.equal(StatusBarStyleStore.load(from: defaults).maxCharacters, 4, "保存后读回钳制值 4")
    }
}

// MARK: - 8. V1.2 系统音量桥接（不触碰宿主机真实音量）

@MainActor
enum V12VolumeTests {
    static func run(reporter: TestReporter) {
        reporter.section("8. V1.2 SystemVolumeController 音量钳制与播放音量通知")

        reporter.approx(Double(SystemVolumeController.clamped(-0.5)), 0, tolerance: 0.0001, "clamped 负数钳制到 0")
        reporter.approx(Double(SystemVolumeController.clamped(0.42)), 0.42, tolerance: 0.0001, "clamped 正常值原样返回")
        reporter.approx(Double(SystemVolumeController.clamped(1.8)), 1, tolerance: 0.0001, "clamped 大于 1 钳制到 1")

        let controller = SystemVolumeController()
        reporter.check(!controller.isAvailable, "未 start 的 SystemVolumeController 默认为不可用")
        reporter.check(controller.currentVolume == nil, "未 start 时 currentVolume 为 nil")
        controller.stop() // 未启动时 stop 也应为安全空操作

        let (defaults, suiteName) = TestSupport.makeDefaults(label: "V12Volume")
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let playback = PlaybackModule(defaults: defaults, enableSystemVolumeSync: false)
        var observed: [Float] = []
        let token = NotificationCenter.default.addObserver(
            forName: .playbackVolumeDidChange,
            object: playback,
            queue: nil
        ) { notification in
            if let value = notification.userInfo?[PlaybackUserInfoKey.volume] as? Float {
                observed.append(value)
            }
        }
        defer { NotificationCenter.default.removeObserver(token) }

        playback.setVolume(0.42)
        reporter.approx(Double(playback.volume), 0.42, tolerance: 0.001, "禁用系统同步时 setVolume 回退到应用内音量")
        reporter.equal(observed.count, 1, "setVolume 发布一次音量变化通知")
        reporter.approx(Double(observed.first ?? -1), 0.42, tolerance: 0.001, "音量通知携带新音量 0.42")

        playback.setVolume(0.42)
        reporter.equal(observed.count, 1, "重复设置相同音量不重复发布通知")

        playback.setVolume(1.6)
        reporter.approx(Double(playback.volume), 1, tolerance: 0.001, "setVolume 超范围值钳制到 1")
        reporter.equal(observed.count, 2, "音量真实变化时再次发布通知")
    }
}


// MARK: - 9. V1.4 主题色使用模式与窗口关闭行为

@MainActor
enum V14SettingsTests {
    static func run(reporter: TestReporter) {
        reporter.section("9. 主题色使用模式 / 窗口关闭行为 / 版本标识（当前 V1.7）")

        reporter.equal(SettingsModule.currentVersion, "V1.7", "当前版本为 V1.7")
        reporter.equal(SettingsModule.modificationCount, 7, "修改次数为 7")
        reporter.equal(SettingsModule.buildNumber, 7, "Build 号为 7")
        reporter.equal(SettingsModule.displayVersionText, "V1.7（第 7 次修改）", "版本显示文案为 V1.7（第 7 次修改）")
        reporter.equal(ThemeUsageMode.allCases.count, 2, "主题模式共 2 种")
        reporter.check(ThemeUsageMode.subtle.title.contains("朴素"), "主题模式包含朴素")
        reporter.check(ThemeUsageMode.rich.title.contains("丰富"), "主题模式包含丰富")
        reporter.check(!ThemeUsageMode.subtle.summary.isEmpty && !ThemeUsageMode.rich.summary.isEmpty, "两种模式都有说明文案")
        reporter.equal(WindowCloseAction.allCases.count, 2, "窗口关闭行为共 2 种")
        reporter.equal(WindowCloseAction.keepInBackground.title, "挂在后台（保留状态栏歌词）", "默认关闭行为标题正确")
        reporter.equal(WindowCloseAction.quitApp.title, "完全退出 LyricBar", "退出行为标题正确")
        reporter.equal(WindowCloseAction(rawValue: "bogus"), nil, "非法关闭行为原始值返回 nil")

        let (defaults, suiteName) = TestSupport.makeDefaults(label: "V14Settings")
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let playback = PlaybackModule(defaults: defaults, enableSystemVolumeSync: false)
        let lyrics = LyricsModule(playback: playback, defaults: defaults)
        let playlist = PlaylistModule(defaults: defaults)
        let first = SettingsModule(playback: playback, lyrics: lyrics, playlist: playlist, defaults: defaults)

        reporter.equal(first.themeUsageMode, .subtle, "全新配置下主题模式默认为朴素")
        reporter.equal(first.windowCloseAction, .keepInBackground, "全新配置下关闭行为默认为挂在后台")

        var observedModes: [String] = []
        let token = NotificationCenter.default.addObserver(
            forName: .settingsThemeUsageDidChange,
            object: first,
            queue: nil
        ) { notification in
            if let mode = notification.userInfo?["mode"] as? String {
                observedModes.append(mode)
            }
        }
        defer { NotificationCenter.default.removeObserver(token) }

        first.setThemeUsageMode(.rich)
        reporter.equal(first.themeUsageMode, .rich, "setThemeUsageMode 更新为丰富")
        reporter.equal(observedModes, ["rich"], "切换到丰富发布一次通知并携带 mode=rich")
        reporter.equal(defaults.string(forKey: "settings.themeUsageMode"), "rich", "丰富模式写入独立偏好域")

        first.setThemeUsageMode(.rich)
        reporter.equal(observedModes.count, 1, "重复设置相同模式不重复发通知")

        let reloaded = SettingsModule(playback: playback, lyrics: lyrics, playlist: playlist, defaults: defaults)
        reporter.equal(reloaded.themeUsageMode, .rich, "重新创建 SettingsModule 后恢复丰富模式")

        first.setThemeUsageMode(.subtle)
        reporter.equal(first.themeUsageMode, .subtle, "setThemeUsageMode 切回朴素")
        reporter.equal(observedModes, ["rich", "subtle"], "切回朴素再发布一次通知")
        reporter.equal(defaults.string(forKey: "settings.themeUsageMode"), "subtle", "朴素模式写回偏好域")

        first.windowCloseAction = .quitApp
        reporter.equal(first.windowCloseAction, .quitApp, "关闭行为可设置为完全退出")
        reporter.equal(defaults.string(forKey: WindowCloseAction.defaultsKey), "quitApp", "关闭行为写入 general.windowCloseAction")
        let reloadedAgain = SettingsModule(playback: playback, lyrics: lyrics, playlist: playlist, defaults: defaults)
        reporter.equal(reloadedAgain.windowCloseAction, .quitApp, "重新创建后恢复完全退出设置")

        defaults.set("not-a-valid-value", forKey: WindowCloseAction.defaultsKey)
        reporter.equal(reloadedAgain.windowCloseAction, .keepInBackground, "非法关闭行为回退为挂在后台")
        defaults.set("not-a-valid-mode", forKey: "settings.themeUsageMode")
        let invalidMode = SettingsModule(playback: playback, lyrics: lyrics, playlist: playlist, defaults: defaults)
        reporter.equal(invalidMode.themeUsageMode, .subtle, "非法主题模式回退为朴素")
    }
}

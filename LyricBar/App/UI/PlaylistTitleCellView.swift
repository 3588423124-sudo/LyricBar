//
//  PlaylistTitleCellView.swift
//  LyricBar
//
//  职责：歌单“标题”列的标准 NSTableCellView（V1.6）。
//  左侧为 22×22 连续圆角专辑封面缩略图（无内嵌封面时显示中性渐变占位封面），右侧为原生 NSTextField 标题；
//  纯文字使用系统动态颜色，选中行由 NSTableView 的系统强调色高亮并自动适配文字颜色。
//

import AppKit

@MainActor
final class PlaylistTitleCellView: NSTableCellView {
    static let reuseIdentifier = NSUserInterfaceItemIdentifier("PlaylistTitleCell")

    private let artworkView = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        configureView()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configureView()
    }

    private func configureView() {
        artworkView.translatesAutoresizingMaskIntoConstraints = false
        artworkView.imageScaling = .scaleAxesIndependently
        artworkView.imageFrameStyle = .none
        artworkView.wantsLayer = true
        // Apple 风格连续圆角（squircle）：22pt 缩略图使用 5pt 圆角。
        artworkView.layer?.cornerRadius = 5
        artworkView.layer?.cornerCurve = .continuous
        artworkView.layer?.masksToBounds = true
        artworkView.layer?.backgroundColor = NSColor.clear.cgColor
        artworkView.setAccessibilityLabel("专辑封面")

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = .systemFont(ofSize: 12.5, weight: .regular)
        titleLabel.textColor = .labelColor
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.maximumNumberOfLines = 1
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        titleLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)

        addSubview(artworkView)
        addSubview(titleLabel)
        textField = titleLabel

        NSLayoutConstraint.activate([
            artworkView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            artworkView.centerYAnchor.constraint(equalTo: centerYAnchor),
            artworkView.widthAnchor.constraint(equalToConstant: 22),
            artworkView.heightAnchor.constraint(equalToConstant: 22),

            titleLabel.leadingAnchor.constraint(equalTo: artworkView.trailingAnchor, constant: 7),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    func configure(with track: Track, isCurrentTrack: Bool, themeColor: NSColor) {
        titleLabel.stringValue = track.title
        titleLabel.toolTip = track.title
        titleLabel.font = .systemFont(ofSize: 12.5, weight: isCurrentTrack ? .semibold : .regular)

        // V1.7：优先显示内嵌专辑封面；无封面时与工具栏/沉浸页共用同一张主题色占位封面，保证展开动画连续。
        artworkView.image = NowPlayingArtworkProvider.coverImage(for: track, themeColor: themeColor)
        artworkView.toolTip = track.album
    }
}
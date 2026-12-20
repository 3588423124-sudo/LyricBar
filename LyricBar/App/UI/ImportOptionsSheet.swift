//
//  ImportOptionsSheet.swift
//  LyricBar
//
//  职责：V1.7 导入选项面板（NSAlert + 原生 NSButton 单选框 / NSSegmentedControl / NSTextField / NSPopUpButton）。
//  用户可以先选择导入「文件夹」还是「文件」，再选择导入到「新建歌单」还是「已有歌单」。
//

import AppKit

@MainActor
final class ImportOptionsSheet: NSObject {
    enum SourceKind {
        case folder
        case files
    }

    struct Request {
        let source: SourceKind
        let destination: PlaylistImportDestination
    }

    private let sourceControl = NSSegmentedControl(
        labels: ["文件夹", "文件"],
        trackingMode: .selectOne,
        target: nil,
        action: nil
    )
    private let newRadio = NSButton(radioButtonWithTitle: "新建歌单", target: nil, action: nil)
    private let existingRadio = NSButton(radioButtonWithTitle: "已有歌单", target: nil, action: nil)
    private let nameField = NSTextField(string: "新歌单")
    private let playlistPopup = NSPopUpButton(frame: .zero, pullsDown: false)

    private var playlists: [LibraryPlaylist] = []
    private var completion: ((Request?) -> Void)?
    private var alert: NSAlert?

    /// 弹出原生 sheet（窗口不可用或已有 sheet 时退化为应用级模态对话框）。
    func run(
        for window: NSWindow?,
        playlists: [LibraryPlaylist],
        selectedPlaylistID: UUID?,
        initialSource: SourceKind,
        completion: @escaping (Request?) -> Void
    ) {
        self.playlists = playlists
        self.completion = completion

        let alert = NSAlert()
        self.alert = alert
        alert.alertStyle = .informational
        alert.messageText = "导入音乐"
        alert.informativeText = "选择要导入的内容，以及要放进新建歌单还是已有歌单。全程离线处理。"
        alert.addButton(withTitle: "选择…")
        alert.addButton(withTitle: "取消")

        let accessory = buildAccessoryView(initialSource: initialSource, selectedPlaylistID: selectedPlaylistID)
        alert.accessoryView = accessory
        alert.window.initialFirstResponder = nameField

        let handler: (NSApplication.ModalResponse) -> Void = { [weak self] response in
            guard let self else { return }
            let request: Request? = response == .alertFirstButtonReturn ? self.makeRequest() : nil
            let callback = self.completion
            self.completion = nil
            self.alert = nil
            callback?(request)
        }

        if let window, window.attachedSheet == nil {
            alert.beginSheetModal(for: window, completionHandler: handler)
        } else {
            let response = alert.runModal()
            handler(response)
        }
    }

    private func buildAccessoryView(initialSource: SourceKind, selectedPlaylistID: UUID?) -> NSView {
        sourceControl.target = self
        sourceControl.action = #selector(sourceChanged(_:))
        sourceControl.selectedSegment = initialSource == .folder ? 0 : 1

        let sourceLabel = NSTextField(labelWithString: "导入内容：")
        sourceLabel.font = .systemFont(ofSize: 13, weight: .regular)
        sourceLabel.textColor = .labelColor
        let sourceRow = NSStackView(views: [sourceLabel, sourceControl])
        sourceRow.orientation = .horizontal
        sourceRow.alignment = .centerY
        sourceRow.spacing = 10

        let destinationLabel = NSTextField(labelWithString: "导入到：")
        destinationLabel.font = .systemFont(ofSize: 13, weight: .regular)
        destinationLabel.textColor = .labelColor

        newRadio.target = self
        newRadio.action = #selector(destinationChanged(_:))
        existingRadio.target = self
        existingRadio.action = #selector(destinationChanged(_:))
        newRadio.widthAnchor.constraint(equalToConstant: 96).isActive = true
        existingRadio.widthAnchor.constraint(equalToConstant: 96).isActive = true

        nameField.translatesAutoresizingMaskIntoConstraints = false
        nameField.placeholderString = "新歌单名称"
        nameField.widthAnchor.constraint(equalToConstant: 232).isActive = true
        nameField.toolTip = "留空时默认使用“新歌单”"

        playlistPopup.translatesAutoresizingMaskIntoConstraints = false
        playlistPopup.widthAnchor.constraint(equalToConstant: 232).isActive = true
        playlistPopup.removeAllItems()
        for playlist in playlists {
            playlistPopup.addItem(withTitle: "\(playlist.name)（\(playlist.trackPaths.count) 首）")
        }
        if let selectedPlaylistID,
           let index = playlists.firstIndex(where: { $0.id == selectedPlaylistID }) {
            playlistPopup.selectItem(at: index)
        } else if !playlists.isEmpty {
            playlistPopup.selectItem(at: 0)
        }

        let hasExisting = !playlists.isEmpty
        existingRadio.isEnabled = hasExisting
        if hasExisting {
            newRadio.state = .off
            existingRadio.state = .on
        } else {
            newRadio.state = .on
            existingRadio.state = .off
        }
        updateDestinationControls()

        let newRow = NSStackView(views: [newRadio, nameField])
        newRow.orientation = .horizontal
        newRow.alignment = .centerY
        newRow.spacing = 8

        let existingRow = NSStackView(views: [existingRadio, playlistPopup])
        existingRow.orientation = .horizontal
        existingRow.alignment = .centerY
        existingRow.spacing = 8

        let stack = NSStackView(views: [sourceRow, destinationLabel, newRow, existingRow])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 9

        let container = NSView(frame: NSRect(x: 0, y: 0, width: 420, height: 142))
        container.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: container.topAnchor, constant: 6),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 4),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: container.trailingAnchor, constant: -4)
        ])
        return container
    }

    @objc private func sourceChanged(_ sender: NSSegmentedControl) {
        // 切换“文件夹 / 文件”时保持当前导入目标选择不变。
    }

    @objc private func destinationChanged(_ sender: NSButton) {
        if sender === newRadio {
            newRadio.state = .on
            existingRadio.state = .off
        } else {
            newRadio.state = .off
            existingRadio.state = .on
        }
        updateDestinationControls()
    }

    private func updateDestinationControls() {
        let isNew = newRadio.state == .on
        nameField.isEnabled = isNew
        playlistPopup.isEnabled = !isNew && !playlists.isEmpty
    }

    private func makeRequest() -> Request? {
        let source: SourceKind = sourceControl.selectedSegment == 0 ? .folder : .files
        if newRadio.state == .on || playlists.isEmpty {
            let trimmed = nameField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            return Request(source: source, destination: .newPlaylist(name: trimmed.isEmpty ? "新歌单" : trimmed))
        }
        let index = playlistPopup.indexOfSelectedItem
        guard playlists.indices.contains(index) else {
            return Request(source: source, destination: .newPlaylist(name: "新歌单"))
        }
        return Request(source: source, destination: .existing(id: playlists[index].id))
    }
}
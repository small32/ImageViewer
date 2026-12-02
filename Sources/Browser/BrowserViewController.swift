import AppKit

final class BrowserViewController: NSViewController {
    private let toolbar = BrowserToolbar()
    private let statusLabel = NSTextField(labelWithString: "")
    private let folderVC = FolderTreeViewController()
    private let thumbVC = ThumbnailViewController()
    private let inspectorVC = InspectorViewController()
    private let split = NSSplitView()

    private var history: [URL] = []
    private var historyIndex = -1
    private var currentFolder: URL?
    private var filterText = ""
    private var didSetInitialSplit = false

    override func loadView() {
        let wrapper = NSView()
        wrapper.addSubview(toolbar)
        wrapper.addSubview(split)
        wrapper.addSubview(statusLabel)
        self.view = wrapper

        toolbar.translatesAutoresizingMaskIntoConstraints = false
        split.translatesAutoresizingMaskIntoConstraints = false
        split.isVertical = true
        split.dividerStyle = .thin
        split.addArrangedSubview(folderVC.view)
        split.addArrangedSubview(thumbVC.view)
        split.addArrangedSubview(inspectorVC.view)
        split.autosaveName = "BrowserSplit"

        statusLabel.font = .systemFont(ofSize: 11)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            toolbar.topAnchor.constraint(equalTo: wrapper.topAnchor),
            toolbar.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor),
            toolbar.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor),
            toolbar.heightAnchor.constraint(equalToConstant: 40),

            split.topAnchor.constraint(equalTo: toolbar.bottomAnchor),
            split.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor),
            split.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor),
            split.bottomAnchor.constraint(equalTo: statusLabel.topAnchor),

            statusLabel.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor, constant: 10),
            statusLabel.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor, constant: -10),
            statusLabel.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor, constant: -4),
            statusLabel.heightAnchor.constraint(equalToConstant: 18)
        ])

        toolbar.delegate = self
        folderVC.onSelectFolder = { [weak self] url in self?.navigate(to: url) }
        thumbVC.onSelectionChanged = { [weak self] items in
            self?.inspectorVC.show(item: items.first)
            self?.updateStatus(items)
        }
        thumbVC.onOpenItem = { [weak self] item, full in
            let all = self?.thumbVC.selectedItems() ?? [item]
            if full { FullScreenWindowController.show(items: all, index: 0) }
            else { ImageViewerWindowController.show(items: all, index: 0) }
        }
        inspectorVC.onHistogram = { url in HistogramWindowController.show(url: url) }

        let initial = AppSettings.shared.lastFolder?.isDirectory() == true
            ? AppSettings.shared.lastFolder! : URL(fileURLWithPath: NSHomeDirectory())
        navigate(to: initial)
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        guard !didSetInitialSplit, split.subviews.count >= 3, split.frame.width > 400 else { return }
        didSetInitialSplit = true
        split.setPosition(220, ofDividerAtIndex: 0)
        let right = max(240, split.frame.width - 220 - 260)
        split.setPosition(220 + right, ofDividerAtIndex: 1)
    }

    private func updateStatus(_ selected: [ImageItem]) {
        if let first = selected.first {
            statusLabel.stringValue = "\(first.name)  —  \(first.url.fileSize) 字节"
        } else {
            statusLabel.stringValue = "\(allItems().count) 个图像"
        }
    }

    func navigate(to folder: URL) {
        guard folder.isDirectory() else { return }
        if historyIndex < history.count - 1 { history = Array(history.prefix(historyIndex + 1)) }
        if history.last != folder { history.append(folder) }
        historyIndex = history.count - 1
        currentFolder = folder
        AppSettings.shared.lastFolder = folder
        AppSettings.shared.addRecentFolder(folder)
        folderVC.select(folder: folder)
        thumbVC.reload(folder: folder)
        view.window?.title = folder.lastPathComponent
    }

    func openFolderPanel() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.beginSheetModal(for: view.window!) { [weak self] response in
            if response == .OK, let url = panel.url { self?.navigate(to: url) }
        }
    }

    func openFiles() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image]
        panel.beginSheetModal(for: view.window!) { [weak self] response in
            guard response == .OK, let self else { return }
            let items = panel.urls.map(ImageItem.init)
            if let first = panel.urls.first { self.navigate(to: first.deletingLastPathComponent()) }
            if !items.isEmpty { ImageViewerWindowController.show(items: items, index: 0) }
        }
    }

    private func currentSelectedItems() -> [ImageItem] { thumbVC.selectedItems() }

    func copyOrMoveToFolder(move: Bool) {
        let items = currentSelectedItems()
        guard !items.isEmpty else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.beginSheetModal(for: view.window!) { response in
            guard response == .OK, let target = panel.url else { return }
            for item in items {
                let destination = target.appendingPathComponent(item.url.lastPathComponent)
                do {
                    if move { try FileManager.default.moveItem(at: item.url, to: destination) }
                    else { try FileManager.default.copyItem(at: item.url, to: destination) }
                } catch { NSAlert(error: error).runModal() }
            }
        }
    }

    func deleteSelected() {
        let items = currentSelectedItems()
        guard !items.isEmpty else { return }
        let alert = NSAlert()
        alert.messageText = "将 \(items.count) 个文件移到废纸篓？"
        alert.addButton(withTitle: "移到废纸篓")
        alert.addButton(withTitle: "取消")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        for item in items {
            try? FileManager.default.trashItem(at: item.url, resultingItemURL: nil)
        }
        thumbVC.refresh()
    }

    func showSlideshow() {
        let items = thumbVC.selectedItems().isEmpty ? allItems() : thumbVC.selectedItems()
        guard !items.isEmpty else { return }
        FullScreenWindowController.show(items: items, index: 0, autoPlaySlideshow: true)
    }

    private func allItems() -> [ImageItem] {
        guard let folder = currentFolder else { return [] }
        return FileManager.default.sortedContents(of: folder)
            .filter { ImageFormatInfo.isSupported($0) }.map(ImageItem.init)
    }

    func showCompare() {
        let items = thumbVC.selectedItems()
        guard items.count >= 2 else {
            let alert = NSAlert()
            alert.messageText = "请按住 Command 键选择 2～4 张图片"
            alert.runModal()
            return
        }
        CompareWindowController.show(items: Array(items.prefix(4)))
    }

    func showBatch() { BatchConvertWindowController.show(initialFiles: currentSelectedItems().map(\.url)) }
    func showViewer() { thumbVC.openSelected() }
    func showFullScreen() {
        let items = thumbVC.selectedItems().isEmpty ? allItems() : thumbVC.selectedItems()
        guard !items.isEmpty else { return }
        FullScreenWindowController.show(items: items, index: 0)
    }

    func toggleFolderTree() {
        AppSettings.shared.showFolderTree.toggle()
        folderVC.view.isHidden = !AppSettings.shared.showFolderTree
    }
    func toggleInspector() {
        AppSettings.shared.showInspector.toggle()
        inspectorVC.view.isHidden = !AppSettings.shared.showInspector
    }
    func setThumbnailSize(_ size: CGFloat) { thumbVC.setThumbnailSize(size) }

    func applyFilter(_ text: String) { filterText = text; thumbVC.refresh() }
}

extension BrowserViewController: BrowserToolbarDelegate {
    func toolbarGoBack() {
        guard historyIndex > 0 else { return }
        historyIndex -= 1
        navigateWithoutHistory(history[historyIndex])
    }
    func toolbarGoForward() {
        guard historyIndex < history.count - 1 else { return }
        historyIndex += 1
        navigateWithoutHistory(history[historyIndex])
    }
    private func navigateWithoutHistory(_ url: URL) {
        currentFolder = url
        folderVC.select(folder: url)
        thumbVC.reload(folder: url)
        view.window?.title = url.lastPathComponent
    }
    func toolbarGoUp() {
        guard let folder = currentFolder else { return }
        navigate(to: folder.deletingLastPathComponent())
    }
    func toolbarRefresh() { thumbVC.refresh() }
    func toolbarOpenFolder() { openFolderPanel() }
    func toolbarOpenViewer() { showViewer() }
    func toolbarFullScreen() { showFullScreen() }
    func toolbarSlideshow() { showSlideshow() }
    func toolbarCompare() { showCompare() }
    func toolbarBatch() { showBatch() }
    func toolbarThumbnailSizeChanged(_ slider: NSSlider) { setThumbnailSize(CGFloat(slider.intValue)) }
    func toolbarSearchChanged(_ field: NSSearchField) { applyFilter(field.stringValue) }
}

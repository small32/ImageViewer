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
            guard let self else { return }
            let selection = self.thumbVC.selectedItems()
            let all = selection.isEmpty ? [item] : selection
            // 从被双击的那张开始，而不是永远从第 0 张开始
            let start = all.firstIndex(of: item) ?? 0
            if full { FullScreenWindowController.show(items: all, index: start) }
            else { ImageViewerWindowController.show(items: all, index: start) }
        }
        inspectorVC.onHistogram = { url in HistogramWindowController.show(url: url) }

        let initial = AppSettings.shared.lastFolder?.isDirectory() == true
            ? AppSettings.shared.lastFolder! : URL(fileURLWithPath: NSHomeDirectory())
        navigate(to: initial)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        NotificationCenter.default.addObserver(self, selector: #selector(fileDidChange),
                                               name: .init("SIVFileChanged"), object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(settingsDidChange),
                                               name: .init("SIVSettingsChanged"), object: nil)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        guard !didSetInitialSplit, split.subviews.count >= 3, split.frame.width > 400 else { return }
        didSetInitialSplit = true
        split.setPosition(AppSettings.shared.showFolderTree ? 220 : 0, ofDividerAtIndex: 0)
        let right = max(240, split.frame.width - 220 - 260)
        split.setPosition(AppSettings.shared.showInspector ? 220 + right : split.frame.width,
                          ofDividerAtIndex: 1)
    }

    @objc private func fileDidChange() { thumbVC.refresh() }

    @objc private func settingsDidChange() {
        thumbVC.setThumbnailSize(AppSettings.shared.thumbnailSize)
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        if let folder = currentFolder { view.window?.title = folder.lastPathComponent }
    }

    private func updateStatus(_ selected: [ImageItem]) {
        if let first = selected.first {
            let size = ByteCountFormatter.string(fromByteCount: first.url.fileSize, countStyle: .file)
            statusLabel.stringValue = selected.count > 1
                ? "已选择 \(selected.count) 项  —  \(size)"
                : "\(first.name)  —  \(size)"
        } else {
            statusLabel.stringValue = "\(thumbVC.itemCount) 个图像"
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
        guard let window = view.window else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.beginSheetModal(for: window) { [weak self] response in
            if response == .OK, let url = panel.url { self?.navigate(to: url) }
        }
    }

    func openFiles() {
        guard let window = view.window else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image]
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let self else { return }
            let items = panel.urls.map(ImageItem.init)
            if let first = panel.urls.first { self.navigate(to: first.deletingLastPathComponent()) }
            if !items.isEmpty { ImageViewerWindowController.show(items: items, index: 0) }
        }
    }

    private func currentSelectedItems() -> [ImageItem] { thumbVC.selectedItems() }

    func copyOrMoveToFolder(move: Bool) {
        let items = currentSelectedItems()
        guard !items.isEmpty, let window = view.window else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.beginSheetModal(for: window) { response in
            guard response == .OK, let target = panel.url else { return }
            var skipped = 0
            for item in items {
                // 目标就是原目录时直接跳过，避免“自己覆盖自己”
                if item.url.deletingLastPathComponent().standardizedFileURL == target.standardizedFileURL {
                    skipped += 1
                    continue
                }
                let destination = target.appendingPathComponent(item.url.lastPathComponent)
                do {
                    if FileManager.default.fileExists(atPath: destination.path) {
                        try FileManager.default.removeItem(at: destination)
                    }
                    if move { try FileManager.default.moveItem(at: item.url, to: destination) }
                    else { try FileManager.default.copyItem(at: item.url, to: destination) }
                } catch { NSAlert(error: error).runModal() }
            }
            if move { thumbVC.refresh() }
            if skipped > 0 {
                let alert = NSAlert()
                alert.messageText = "\(skipped) 个文件已在目标文件夹中，未处理"
                alert.runModal()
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
        if AppSettings.shared.showFolderTree {
            split.setPosition(220, ofDividerAtIndex: 0)
        } else {
            split.setPosition(0, ofDividerAtIndex: 0)
        }
    }
    func toggleInspector() {
        AppSettings.shared.showInspector.toggle()
        if AppSettings.shared.showInspector {
            split.setPosition(max(320, split.bounds.width - 280), ofDividerAtIndex: 1)
        } else {
            split.setPosition(split.bounds.width, ofDividerAtIndex: 1)
        }
    }
    func setThumbnailSize(_ size: CGFloat) { thumbVC.setThumbnailSize(size) }

    func applyFilter(_ text: String) { filterText = text; thumbVC.setFilter(text) }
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

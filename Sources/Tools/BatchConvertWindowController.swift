import AppKit

/// FastStone 的 Batch Convert / Rename 对应实现
final class BatchConvertWindowController: NSWindowController, NSTableViewDataSource, NSTableViewDelegate {
    private var files: [URL]
    private let tableView = NSTableView()
    private let formatPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let qualitySlider = NSSlider(value: 0.92, minValue: 0.1, maxValue: 1, target: nil, action: nil)
    private let outputFolderLabel = NSTextField(labelWithString: "未选择（输出到原文件夹）")
    private let renameField = NSTextField()
    private let widthField = NSTextField()
    private let heightField = NSTextField()
    private let resizeCheck = NSButton(checkboxWithTitle: "调整尺寸", target: nil, action: nil)
    private let progress = NSProgressIndicator()
    private let status = NSTextField(labelWithString: "")

    static func show(initialFiles: [URL]) {
        let controller = BatchConvertWindowController(files: initialFiles)
        WindowRegistry.shared.retain(controller)
        controller.showWindow(nil)
    }

    private init(files: [URL]) {
        self.files = files.filter { ImageFormatInfo.isSupported($0) }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 640),
                              styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        window.title = "批量图像转换 / 重命名"
        window.center()
        super.init(window: window)
        buildUI()
        tableView.reloadData()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func buildUI() {
        guard let root = window?.contentView else { return }

        let scroll = NSScrollView(frame: NSRect(x: 16, y: 260, width: 728, height: 240))
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("File"))
        column.title = "输入文件"
        column.width = 700
        tableView.addTableColumn(column)
        tableView.headerView = nil
        tableView.dataSource = self
        tableView.delegate = self
        scroll.documentView = tableView
        scroll.hasVerticalScroller = true
        root.addSubview(scroll)

        let add = NSButton(title: "添加文件…", target: self, action: #selector(addFiles))
        add.frame = NSRect(x: 16, y: 220, width: 110, height: 28)
        let remove = NSButton(title: "移除选中", target: self, action: #selector(removeSelected))
        remove.frame = NSRect(x: 134, y: 220, width: 100, height: 28)
        let chooseFolder = NSButton(title: "输出文件夹…", target: self, action: #selector(chooseOutput))
        chooseFolder.frame = NSRect(x: 244, y: 220, width: 120, height: 28)
        outputFolderLabel.frame = NSRect(x: 372, y: 224, width: 370, height: 22)
        outputFolderLabel.font = .systemFont(ofSize: 11)
        [add, remove, chooseFolder, outputFolderLabel].forEach { root.addSubview($0) }

        formatPopup.frame = NSRect(x: 120, y: 170, width: 140, height: 24)
        formatPopup.addItems(withTitles: ExportFormat.allCases.map(\.rawValue))
        qualitySlider.frame = NSRect(x: 360, y: 170, width: 180, height: 22)
        root.addSubview(formatPopup)
        root.addSubview(qualitySlider)
        addLabel("格式：", x: 20, y: 174, to: root)
        addLabel("JPEG 质量：", x: 280, y: 174, to: root)

        renameField.frame = NSRect(x: 120, y: 132, width: 420, height: 24)
        renameField.placeholderString = "命名模板，例如 photo_###（### 为序号）"
        root.addSubview(renameField)
        addLabel("重命名：", x: 20, y: 136, to: root)

        resizeCheck.frame = NSRect(x: 20, y: 94, width: 100, height: 22)
        resizeCheck.target = self
        widthField.frame = NSRect(x: 130, y: 94, width: 70, height: 24)
        widthField.placeholderString = "宽"
        heightField.frame = NSRect(x: 208, y: 94, width: 70, height: 24)
        heightField.placeholderString = "高"
        [resizeCheck, widthField, heightField].forEach { root.addSubview($0) }

        progress.frame = NSRect(x: 20, y: 56, width: 500, height: 14)
        progress.minValue = 0
        progress.maxValue = Double(max(1, files.count))
        root.addSubview(progress)
        status.frame = NSRect(x: 530, y: 54, width: 210, height: 20)
        status.font = .systemFont(ofSize: 11)
        root.addSubview(status)

        let start = NSButton(title: "开始转换", target: self, action: #selector(startConvert))
        start.frame = NSRect(x: 600, y: 16, width: 140, height: 32)
        start.bezelStyle = .rounded
        root.addSubview(start)
    }

    private func addLabel(_ text: String, x: CGFloat, y: CGFloat, to root: NSView) {
        let label = NSTextField(labelWithString: text)
        label.frame = NSRect(x: x, y: y, width: 100, height: 20)
        root.addSubview(label)
    }

    func numberOfRows(in tableView: NSTableView) -> Int { files.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let id = NSUserInterfaceItemIdentifier("FileCell")
        let cell = tableView.makeView(withIdentifier: id, owner: self) as? NSTableCellView ?? {
            let c = NSTableCellView()
            c.identifier = id
            let iv = NSImageView()
            iv.frame = NSRect(x: 2, y: 2, width: 28, height: 28)
            iv.imageScaling = .scaleProportionallyUpOrDown
            let tf = NSTextField(labelWithString: "")
            tf.frame = NSRect(x: 36, y: 4, width: 640, height: 22)
            c.addSubview(iv); c.addSubview(tf)
            c.imageView = iv; c.textField = tf
            return c
        }()
        cell.textField?.stringValue = files[row].lastPathComponent
        cell.imageView?.image = nil
        let url = files[row]
        ThumbnailCache.shared.thumbnail(for: url, size: 32) { [weak cell] image in
            guard let cell, (cell.representedObject as? URL) == url else { return }
            cell.imageView?.image = image
        }
        cell.representedObject = url
        return cell
    }

    @objc private func addFiles() {
        guard let window else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image]
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let self else { return }
            self.files.append(contentsOf: panel.urls.filter { ImageFormatInfo.isSupported($0) })
            self.progress.maxValue = Double(max(1, self.files.count))
            self.tableView.reloadData()
        }
    }

    @objc private func removeSelected() {
        let rows = tableView.selectedRowIndexes.sorted(by: >)
        rows.forEach { files.remove(at: $0) }
        progress.maxValue = Double(max(1, files.count))
        tableView.reloadData()
    }

    private var outputFolder: URL?

    @objc private func chooseOutput() {
        guard let window else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            self?.outputFolder = url
            self?.outputFolderLabel.stringValue = url.path
        }
    }

    @objc private func startConvert() {
        guard !files.isEmpty else { return }
        let format = ExportFormat.allCases[formatPopup.indexOfSelectedItem.clamped(to: 0...3)]
        let quality = qualitySlider.doubleValue
        let template = renameField.stringValue
        let doResize = resizeCheck.state == .on
        let size = NSSize(width: CGFloat(widthField.intValue), height: CGFloat(heightField.intValue))
        let targetFolder = outputFolder
        let sources = files
        progress.maxValue = Double(max(1, sources.count))
        progress.doubleValue = 0
        status.stringValue = "0 / \(sources.count)"

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            var failed = 0
            for (i, file) in sources.enumerated() {
                autoreleasepool {
                    guard var image = ImageLoader.fullImage(for: file) else {
                        failed += 1
                        return
                    }
                    if doResize, size.width > 0, size.height > 0 {
                        image = ImageProcessing.resized(image, to: size, mode: .fit)
                    }

                    let baseName: String
                    if template.isEmpty {
                        baseName = file.displayName
                    } else if template.contains("#") {
                        var result = template
                        if let range = result.range(of: "#+", options: .regularExpression) {
                            let digits = result[range].count
                            let number = String(format: "%0\(digits)d", i + 1)
                            result.replaceSubrange(range, with: number)
                        }
                        baseName = result
                    } else {
                        baseName = template + String(format: "_%03d", i + 1)
                    }
                    let name = baseName + "." + format.pathExtension

                    let folder = targetFolder ?? file.deletingLastPathComponent()
                    var destination = folder.appendingPathComponent(name)
                    // 输出到原目录且同名时自动改名，绝不静默覆盖原图
                    if destination.standardizedFileURL == file.standardizedFileURL {
                        destination = folder.appendingPathComponent("\(baseName)_converted.\(format.pathExtension)")
                    }
                    do {
                        try ImageProcessing.write(image, to: destination, format: format, quality: quality)
                    } catch {
                        failed += 1
                    }
                }
                DispatchQueue.main.async {
                    self.progress.doubleValue = Double(i + 1)
                    self.status.stringValue = "\(i + 1) / \(sources.count)"
                }
            }
            DispatchQueue.main.async {
                self.status.stringValue = failed == 0 ? "完成" : "完成，\(failed) 张失败"
                NotificationCenter.default.post(name: .init("SIVFileChanged"), object: nil)
            }
        }
    }
}

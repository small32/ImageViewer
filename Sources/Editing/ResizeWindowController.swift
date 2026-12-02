import AppKit

/// 批量调整尺寸 / 重采样，支持 11 种 Core Graphics 插值质量
final class ResizeWindowController: NSWindowController {
    private let items: [ImageItem]
    private let widthField = NSTextField()
    private let heightField = NSTextField()
    private let modePopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let progress = NSProgressIndicator()
    private let status = NSTextField(labelWithString: "")

    static func show(items: [ImageItem]) {
        let controller = ResizeWindowController(items: items)
        WindowRegistry.shared.retain(controller)
        controller.showWindow(nil)
    }

    private init(items: [ImageItem]) {
        self.items = items
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 460, height: 300),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "调整大小 / 重采样"
        window.center()
        super.init(window: window)
        buildUI()
        if let first = items.first, let image = ImageLoader.fullImage(for: first.url) {
            widthField.intValue = Int32(image.size.width)
            heightField.intValue = Int32(image.size.height)
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    private func buildUI() {
        guard let root = window?.contentView else { return }
        let labels = ["宽度：", "高度：", "模式："]
        for (i, text) in labels.enumerated() {
            let label = NSTextField(labelWithString: text)
            label.frame = NSRect(x: 30, y: 240 - i * 40, width: 60, height: 22)
            root.addSubview(label)
        }
        widthField.frame = NSRect(x: 100, y: 240, width: 120, height: 24)
        heightField.frame = NSRect(x: 100, y: 200, width: 120, height: 24)
        modePopup.frame = NSRect(x: 100, y: 160, width: 220, height: 24)
        modePopup.addItems(withTitles: ResizeMode.allCases.map(\.rawValue))
        [widthField, heightField, modePopup].forEach { root.addSubview($0) }

        progress.frame = NSRect(x: 30, y: 108, width: 400, height: 16)
        progress.isIndeterminate = false
        progress.minValue = 0
        progress.maxValue = Double(items.count)
        root.addSubview(progress)

        status.frame = NSRect(x: 30, y: 74, width: 400, height: 20)
        status.font = .systemFont(ofSize: 11)
        root.addSubview(status)

        let apply = NSButton(title: "应用到 \(items.count) 张图片", target: self, action: #selector(apply))
        apply.frame = NSRect(x: 280, y: 24, width: 150, height: 32)
        root.addSubview(apply)
    }

    @objc private func apply() {
        let size = NSSize(width: CGFloat(widthField.intValue), height: CGFloat(heightField.intValue))
        guard size.width > 0, size.height > 0 else { return }
        let mode = ResizeMode.allCases[modePopup.indexOfSelectedItem.clamped(to: 0...2)]
        let items = self.items
        guard !items.isEmpty else { return }

        // 会直接覆盖原文件，先明确确认
        let confirm = NSAlert()
        confirm.messageText = "将重新采样并覆盖 \(items.count) 个原文件？"
        confirm.informativeText = "此操作不可撤销，建议先备份原图。"
        confirm.addButton(withTitle: "覆盖")
        confirm.addButton(withTitle: "取消")
        confirm.alertStyle = .warning
        guard confirm.runModal() == .alertFirstButtonReturn else { return }

        var failed = 0
        progress.maxValue = Double(max(1, items.count))
        progress.doubleValue = 0
        status.stringValue = "0 / \(items.count)"
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            for (i, item) in items.enumerated() {
                autoreleasepool {
                    guard let image = ImageLoader.fullImage(for: item.url),
                          let type = ImageProcessing.writableTypeIdentifier(for: item.url) else {
                        failed += 1
                        return
                    }
                    let output = ImageProcessing.resized(image, to: size, mode: mode)
                    let temp = item.url.deletingLastPathComponent()
                        .appendingPathComponent(".\(UUID().uuidString).\(item.url.pathExtension)")
                    do {
                        try ImageProcessing.write(output, to: temp, typeIdentifier: type)
                        _ = try FileManager.default.replaceItemAt(item.url, withItemAt: temp, resultingItemURL: nil)
                        ThumbnailCache.shared.invalidate(url: item.url)
                    } catch {
                        try? FileManager.default.removeItem(at: temp)
                        failed += 1
                    }
                }
                DispatchQueue.main.async {
                    self.progress.doubleValue = Double(i + 1)
                    self.status.stringValue = "\(i + 1) / \(items.count)"
                }
            }
            DispatchQueue.main.async {
                self.status.stringValue = failed == 0 ? "完成" : "完成，\(failed) 张失败"
                NotificationCenter.default.post(name: .init("SIVFileChanged"), object: nil)
            }
        }
    }
}

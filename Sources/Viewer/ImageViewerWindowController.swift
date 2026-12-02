import AppKit

final class ImageViewerWindowController: NSWindowController, ZoomImageViewDelegate {
    private var items: [ImageItem]
    private var index: Int
    private let zoomView = ZoomImageView()
    private let zoomLabel = NSTextField(labelWithString: "100%")
    private let nameLabel = NSTextField(labelWithString: "")
    private var filmstrip: NSCollectionView?
    private var slideshowTimer: Timer?

    static var active: ImageViewerWindowController?

    static func show(items: [ImageItem], index: Int) {
        let controller = ImageViewerWindowController(items: items, index: index)
        controller.showWindow(nil)
        active = controller
    }

    private init(items: [ImageItem], index: Int) {
        self.items = items
        self.index = index
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1100, height: 760),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.title = "看图窗口"
        window.center()
        window.minSize = NSSize(width: 600, height: 400)
        super.init(window: window)
        buildUI()
        loadCurrent()
    }

    required init?(coder: NSCoder) { fatalError() }

    deinit { slideshowTimer?.invalidate() }

    private func buildUI() {
        let root = NSView()
        let toolbar = makeToolbar()
        let bottom = NSView()

        zoomView.delegate = self
        zoomView.translatesAutoresizingMaskIntoConstraints = false
        toolbar.translatesAutoresizingMaskIntoConstraints = false
        bottom.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = .systemFont(ofSize: 12)
        nameLabel.lineBreakMode = .byTruncatingMiddle
        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        zoomLabel.font = .systemFont(ofSize: 12)
        zoomLabel.alignment = .right
        zoomLabel.translatesAutoresizingMaskIntoConstraints = false

        bottom.addSubview(nameLabel)
        bottom.addSubview(zoomLabel)
        root.addSubview(toolbar)
        root.addSubview(zoomView)
        root.addSubview(bottom)

        NSLayoutConstraint.activate([
            toolbar.topAnchor.constraint(equalTo: root.topAnchor),
            toolbar.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            toolbar.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            toolbar.heightAnchor.constraint(equalToConstant: 42),

            zoomView.topAnchor.constraint(equalTo: toolbar.bottomAnchor),
            zoomView.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            zoomView.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            zoomView.bottomAnchor.constraint(equalTo: bottom.topAnchor),

            bottom.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            bottom.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            bottom.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            bottom.heightAnchor.constraint(equalToConstant: 26),

            nameLabel.leadingAnchor.constraint(equalTo: bottom.leadingAnchor, constant: 10),
            nameLabel.centerYAnchor.constraint(equalTo: bottom.centerYAnchor),
            nameLabel.trailingAnchor.constraint(equalTo: zoomLabel.leadingAnchor, constant: -10),
            zoomLabel.trailingAnchor.constraint(equalTo: bottom.trailingAnchor, constant: -10),
            zoomLabel.centerYAnchor.constraint(equalTo: bottom.centerYAnchor),
            zoomLabel.widthAnchor.constraint(equalToConstant: 70)
        ])
        window?.contentView = root
    }

    private func button(_ symbol: String, tooltip: String, action: Selector) -> NSButton {
        let b = NSButton(image: symbolImage(symbol),
                         target: self, action: action)
        b.bezelStyle = .texturedRounded
        b.toolTip = tooltip
        b.translatesAutoresizingMaskIntoConstraints = false
        b.widthAnchor.constraint(equalToConstant: 30).isActive = true
        return b
    }

    private func makeToolbar() -> NSView {
        let view = NSView()
        let stack = NSStackView(views: [
            button("chevron.left", tooltip: "上一张", action: #selector(previous)),
            button("chevron.right", tooltip: "下一张", action: #selector(next)),
            button("arrow.clockwise", tooltip: "刷新", action: #selector(refresh)),
            button("minus", tooltip: "缩小", action: #selector(zoomOut)),
            button("plus", tooltip: "放大", action: #selector(zoomIn)),
            button("arrow.up.left.and.arrow.down.right", tooltip: "适合窗口", action: #selector(fit)),
            button("1.circle", tooltip: "实际大小", action: #selector(actualSize)),
            button("rotate.left", tooltip: "向左旋转", action: #selector(rotateLeft)),
            button("rotate.right", tooltip: "向右旋转", action: #selector(rotateRight)),
            button("crop", tooltip: "裁剪", action: #selector(crop)),
            button("slider.horizontal.3", tooltip: "颜色调整", action: #selector(adjust)),
            button("play.circle", tooltip: "幻灯片", action: #selector(toggleSlideshow)),
            button("square.on.square", tooltip: "全屏", action: #selector(fullScreen)),
            button("info.circle", tooltip: "图像属性", action: #selector(showInfo)),
            button("square.and.arrow.down", tooltip: "另存为", action: #selector(saveAs)),
            button("xmark", tooltip: "关闭", action: #selector(closeWindow))
        ])
        stack.orientation = .horizontal
        stack.spacing = 4
        stack.edgeInsets = NSEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.topAnchor),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        return view
    }

    private func loadCurrent() {
        guard items.indices.contains(index) else { return }
        let item = items[index]
        zoomView.image = ImageLoader.fullImage(for: item.url)
        zoomView.caption = item.name
        nameLabel.stringValue = "\(index + 1) / \(items.count)  —  \(item.name)"
        window?.title = item.name
    }

    func navigate(_ step: Int) {
        guard !items.isEmpty else { return }
        let target = index + step
        if target < 0 || target >= items.count {
            let parent = items[0].url.deletingLastPathComponent()
            if let next = siblingFolder(from: parent, step: step) {
                let urls = FileManager.default.sortedContents(of: next).filter { ImageFormatInfo.isSupported($0) }
                if !urls.isEmpty { items = urls.map(ImageItem.init); index = step > 0 ? 0 : urls.count - 1 }
            }
            return
        }
        index = target
        loadCurrent()
    }

    private func siblingFolder(from folder: URL, step: Int) -> URL? {
        let parent = folder.deletingLastPathComponent()
        let folders = FileManager.default.subfolders(of: parent)
        guard let current = folders.firstIndex(where: { $0 == folder }) else { return nil }
        let target = current + step
        return folders.indices.contains(target) ? folders[target] : nil
    }

    // MARK: - ZoomImageViewDelegate

    func zoomView(_ view: ZoomImageView, didNavigate step: Int) { navigate(step) }
    func zoomViewDidRequestClose(_ view: ZoomImageView) { closeWindow() }
    func zoomView(_ view: ZoomImageView, scaleDidChange scale: CGFloat) {
        zoomLabel.stringValue = String(format: "%.0f%%", scale * 100)
    }

    // MARK: - Actions

    @objc func previous() { navigate(-1) }
    @objc func next() { navigate(1) }
    @objc func refresh() { loadCurrent() }
    @objc func zoomIn() { zoomView.zoomIn() }
    @objc func zoomOut() { zoomView.zoomOut() }
    @objc func fit() { zoomView.setMode(.fit) }
    @objc func actualSize() { zoomView.setMode(.actual) }
    @objc func fullScreen() {
        FullScreenWindowController.show(items: items, index: index)
        close()
    }
    @objc func rotateLeft() { editCurrent { ImageProcessing.rotated($0, degrees: -90) } }
    @objc func rotateRight() { editCurrent { ImageProcessing.rotated($0, degrees: 90) } }

    private func editCurrent(_ transform: (NSImage) -> NSImage) {
        guard items.indices.contains(index), let image = zoomView.image else { return }
        zoomView.image = transform(image)
    }

    @objc func crop() {
        guard items.indices.contains(index) else { return }
        CropWindowController.show(item: items[index]) { [weak self] image in
            self?.zoomView.image = image
        }
    }

    @objc func adjust() {
        AdjustmentsWindowController.show(image: zoomView.image) { [weak self] image in
            self?.zoomView.image = image
        }
    }

    @objc func showInfo() {
        guard items.indices.contains(index) else { return }
        let metadata = ImageMetadata.read(from: items[index].url)
        let alert = NSAlert()
        alert.messageText = "图像属性 — \(items[index].name)"
        alert.informativeText = metadata.rows.map { "\($0.0): \($0.1)" }.joined(separator: "\n")
        alert.runModal()
    }

    @objc func saveAs() {
        guard let image = zoomView.image else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = items[index].displayName + ".jpg"
        panel.allowedContentTypes = [.jpeg, .png, .tiff]
        panel.beginSheetModal(for: window!) { response in
            guard response == .OK, let url = panel.url else { return }
            let format: ExportFormat = url.pathExtension.lowercased() == "png" ? .png : .jpeg
            try? ImageProcessing.write(image, to: url, format: format)
        }
    }

    @objc func toggleSlideshow() {
        if slideshowTimer != nil {
            slideshowTimer?.invalidate()
            slideshowTimer = nil
            return
        }
        slideshowTimer = Timer.scheduledTimer(withTimeInterval: AppSettings.shared.slideInterval,
                                              repeats: true) { [weak self] _ in
            self?.navigate(1)
        }
    }

    @objc func closeWindow() { close() }
}

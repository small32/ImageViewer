import AppKit
import AVFoundation

final class FullScreenWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class FullScreenContentView: NSView {
    var onMouseMove: ((NSPoint) -> Void)?
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach { removeTrackingArea($0) }
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseMoved, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }
    override func mouseMoved(with event: NSEvent) {
        onMouseMove?(convert(event.locationInWindow, from: nil))
    }
}

final class FullScreenWindowController: NSWindowController, ZoomImageViewDelegate, NSWindowDelegate {
    private var items: [ImageItem]
    private var index: Int
    private let container = FullScreenContentView()
    private let zoomView = ZoomImageView()
    private let topStrip = NSScrollView()
    private let topStack = NSStackView()
    private let bottomBar = NSView()
    private let leftPanel = NSView()
    private let rightPanel = NSView()
    private let infoText = NSTextView()
    private var slideshowTimer: Timer?
    private var audioPlayer: AVAudioPlayer?
    private var panelsVisible = true
    private var hideWorkItem: DispatchWorkItem?
    private var isDirty = false

    static var active: FullScreenWindowController?

    static func show(items: [ImageItem], index: Int, autoPlaySlideshow: Bool = false) {
        active?.close()
        let controller = FullScreenWindowController(items: items, index: index)
        controller.showWindow(nil)
        active = controller
        if autoPlaySlideshow { controller.startSlideshow() }
    }

    private init(items: [ImageItem], index: Int) {
        self.items = items
        self.index = index
        let screen = NSScreen.main ?? NSScreen.screens[0]
        let window = FullScreenWindow(contentRect: screen.frame,
                                      styleMask: [.borderless], backing: .buffered, defer: false)
        window.level = .normal
        window.isOpaque = true
        super.init(window: window)
        window.delegate = self
        buildUI()
        loadCurrent(animated: false)
        window.makeFirstResponder(zoomView)
    }

    required init?(coder: NSCoder) { fatalError() }

    /// Cmd+W 等标准关闭路径也要先处理未保存的修改
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard confirmDiscardIfNeeded() else { return false }
        stopSlideshow()
        FullScreenWindowController.active = nil
        return true
    }

    deinit {
        slideshowTimer?.invalidate()
        hideWorkItem?.cancel()
    }

    private func buildUI() {
        container.frame = window?.frame ?? NSScreen.main!.frame
        container.autoresizingMask = [.width, .height]
        window?.contentView = container

        zoomView.autoresizingMask = [.width, .height]
        zoomView.frame = container.bounds
        zoomView.delegate = self
        zoomView.showsCaption = true
        container.addSubview(zoomView)

        buildTopStrip()
        buildBottomBar()
        buildLeftPanel()
        buildRightPanel()

        container.onMouseMove = { [weak self] point in
            guard let self else { return }
            let frame = self.container.frame
            let top = point.y > frame.height - 90
            let bottom = point.y < 90
            let left = point.x < 90
            let right = point.x > frame.width - 90
            let shouldShow = top || bottom || left || right
            if shouldShow { self.showPanels() }
            else { self.scheduleHidePanels() }
        }
    }

    private func buildTopStrip() {
        topStack.orientation = .horizontal
        topStack.spacing = 6
        topStack.edgeInsets = NSEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        // documentView 必须使用 frame 布局，关掉自动转换，宽度在 rebuild 时按图片数量算
        topStack.translatesAutoresizingMaskIntoConstraints = true
        topStack.frame = NSRect(x: 0, y: 0, width: 100, height: 100)
        topStrip.documentView = topStack
        topStrip.hasHorizontalScroller = true
        topStrip.drawsBackground = true
        topStrip.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(0.92)
        topStrip.frame = NSRect(x: 0, y: (window?.frame.height ?? 900) - 110, width: window?.frame.width ?? 1400, height: 110)
        topStrip.autoresizingMask = [.width, .minYMargin]
        container.addSubview(topStrip)
    }

    private func rebuildTopStrip() {
        topStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (i, item) in items.enumerated() {
            let button = NSButton(image: nil, target: self, action: #selector(stripTapped(_:)))
            button.tag = i
            button.bezelStyle = .texturedRounded
            button.imageScaling = .scaleProportionallyUpOrDown
            button.translatesAutoresizingMaskIntoConstraints = false
            button.widthAnchor.constraint(equalToConstant: 84).isActive = true
            button.heightAnchor.constraint(equalToConstant: 76).isActive = true
            // 缩略图异步生成，避免图片多时整条卡住
            ThumbnailCache.shared.thumbnail(for: item.url, size: 76) { [weak button] image in
                button?.image = image
            }
            topStack.addArrangedSubview(button)
        }
        topStack.frame = NSRect(x: 0, y: 0,
                                width: max(1, CGFloat(items.count) * 90 + 16), height: 100)
        topStrip.flashScrollers()
    }

    @objc private func stripTapped(_ sender: NSButton) {
        index = sender.tag
        loadCurrent(animated: false)
    }

    private func makeButton(_ symbol: String, _ tooltip: String, _ action: Selector) -> NSButton {
        let b = NSButton(image: symbolImage(symbol),
                         target: self, action: action)
        b.bezelStyle = .texturedRounded
        b.toolTip = tooltip
        b.translatesAutoresizingMaskIntoConstraints = false
        b.widthAnchor.constraint(equalToConstant: 32).isActive = true
        return b
    }

    private func buildBottomBar() {
        let stack = NSStackView(views: [
            makeButton("chevron.left", "上一张", #selector(previous)),
            makeButton("chevron.right", "下一张", #selector(next)),
            makeButton("play.circle", "幻灯片", #selector(toggleSlideshow)),
            makeButton("minus", "缩小", #selector(zoomOut)),
            makeButton("plus", "放大", #selector(zoomIn)),
            makeButton("arrow.up.left.and.arrow.down.right", "适合窗口", #selector(fit)),
            makeButton("1.circle", "实际大小", #selector(actualSize)),
            makeButton("rotate.left", "左转", #selector(rotateLeft)),
            makeButton("rotate.right", "右转", #selector(rotateRight)),
            makeButton("crop", "裁剪", #selector(crop)),
            makeButton("pencil.tip", "标注", #selector(draw)),
            makeButton("doc.on.doc", "复制到文件夹", #selector(copyTo)),
            makeButton("folder", "移到文件夹", #selector(moveTo)),
            makeButton("info.circle", "属性", #selector(toggleInfo)),
            makeButton("xmark", "退出全屏", #selector(closeWindow))
        ])
        stack.orientation = .horizontal
        stack.spacing = 4
        stack.edgeInsets = NSEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
        stack.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(stack)
        bottomBar.wantsLayer = true
        bottomBar.layer?.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(0.92).cgColor
        bottomBar.frame = NSRect(x: 0, y: 0, width: window?.frame.width ?? 1400, height: 60)
        bottomBar.autoresizingMask = [.width, .maxYMargin]
        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: bottomBar.centerYAnchor),
            stack.centerXAnchor.constraint(equalTo: bottomBar.centerXAnchor)
        ])
        container.addSubview(bottomBar)
    }

    private func buildLeftPanel() {
        let stack = NSStackView(views: [
            makeButton("arrow.turn.up.left", "左转", #selector(rotateLeft)),
            makeButton("arrow.turn.up.right", "右转", #selector(rotateRight)),
            makeButton("crop", "裁剪", #selector(crop)),
            makeButton("pencil.tip", "标注", #selector(draw)),
            makeButton("slider.horizontal.3", "调色", #selector(adjust)),
            makeButton("trash", "删除", #selector(deleteCurrent))
        ])
        stack.orientation = .vertical
        stack.spacing = 10
        leftPanel.addSubview(stack)
        leftPanel.wantsLayer = true
        leftPanel.layer?.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(0.9).cgColor
        leftPanel.frame = NSRect(x: 0, y: 80, width: 56, height: 300)
        leftPanel.autoresizingMask = [.height, .maxXMargin]
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: leftPanel.topAnchor, constant: 10),
            stack.centerXAnchor.constraint(equalTo: leftPanel.centerXAnchor)
        ])
        container.addSubview(leftPanel)
    }

    private func buildRightPanel() {
        rightPanel.frame = NSRect(x: (window?.frame.width ?? 1400) - 300, y: 80,
                                  width: 290, height: (window?.frame.height ?? 900) - 260)
        rightPanel.autoresizingMask = [.minXMargin, .height]
        rightPanel.wantsLayer = true
        rightPanel.layer?.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(0.92).cgColor

        infoText.frame = rightPanel.bounds
        infoText.isEditable = false
        infoText.font = .systemFont(ofSize: 11)
        infoText.autoresizingMask = [.width, .height]
        let scroll = NSScrollView(frame: rightPanel.bounds)
        scroll.documentView = infoText
        scroll.hasVerticalScroller = true
        scroll.autoresizingMask = [.width, .height]
        rightPanel.addSubview(scroll)
        container.addSubview(rightPanel)
    }

    private func loadCurrent(animated: Bool) {
        guard items.indices.contains(index) else { return }
        isDirty = false
        let item = items[index]
        if animated {
            let transition = CATransition()
            transition.type = transitionType(AppSettings.shared.slideTransition)
            transition.subtype = .fromRight
            transition.duration = 0.5
            zoomView.layer?.add(transition, forKey: "slideTransition")
        }
        zoomView.image = ImageLoader.fullImage(for: item.url)
        zoomView.caption = AppSettings.shared.showFilenameInFullScreen ? item.name : nil
        let metadata = ImageMetadata.read(from: item.url)
        infoText.string = metadata.rows.map { "\($0.0)：\($0.1)" }.joined(separator: "\n")
        window?.title = item.name
        rebuildTopStrip()
    }

    private func transitionType(_ name: String) -> CATransitionType {
        switch name {
        case "push": return .push
        case "reveal": return .reveal
        case "moveIn": return .moveIn
        case "fade": return .fade
        default: return .fade
        }
    }

    // MARK: - 面板显隐

    private func showPanels() {
        hideWorkItem?.cancel()
        guard !panelsVisible else { return }
        panelsVisible = true
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.18
            [topStrip, bottomBar, leftPanel, rightPanel].forEach { $0.animator().alphaValue = 1 }
        }
    }

    private func scheduleHidePanels() {
        guard panelsVisible else { return }
        hideWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.panelsVisible = false
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.25
                [self.topStrip, self.bottomBar, self.leftPanel, self.rightPanel].forEach { $0.animator().alphaValue = 0 }
            }
        }
        hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: work)
    }

    // MARK: - ZoomImageViewDelegate

    func zoomView(_ view: ZoomImageView, didNavigate step: Int) { navigate(step) }
    func zoomViewDidRequestClose(_ view: ZoomImageView) { closeWindow() }
    func zoomView(_ view: ZoomImageView, scaleDidChange scale: CGFloat) {}

    // MARK: - Actions

    @objc func previous() { navigate(-1) }
    @objc func next() { navigate(1) }
    @objc func zoomIn() { zoomView.zoomIn() }
    @objc func zoomOut() { zoomView.zoomOut() }
    @objc func fit() { zoomView.setMode(.fit) }
    @objc func actualSize() { zoomView.setMode(.actual) }

    private func navigate(_ step: Int) {
        guard !items.isEmpty else { return }
        // 用户手动翻页时先处理未保存的修改；幻灯片自动播放不打断
        if isDirty, slideshowTimer == nil, !confirmDiscardIfNeeded() { return }
        let target = index + step
        if target < 0 || target >= items.count {
            if AppSettings.shared.loopSlideshow { index = (target + items.count) % items.count }
            else { return }
        } else { index = target }
        loadCurrent(animated: slideshowTimer != nil)
    }

    @objc func toggleSlideshow() {
        if slideshowTimer != nil { stopSlideshow(); return }
        startSlideshow()
    }

    private func startSlideshow() {
        if let path = AppSettings.shared.slideMusicPath, !path.isEmpty {
            let url = path.hasPrefix("file:") ? (URL(string: path) ?? URL(fileURLWithPath: path))
                                             : URL(fileURLWithPath: path)
            audioPlayer = try? AVAudioPlayer(contentsOf: url)
            audioPlayer?.numberOfLoops = -1
            audioPlayer?.play()
        }
        slideshowTimer = Timer.scheduledTimer(withTimeInterval: AppSettings.shared.slideInterval,
                                              repeats: true) { [weak self] _ in self?.navigate(1) }
    }

    private func stopSlideshow() {
        slideshowTimer?.invalidate()
        slideshowTimer = nil
        audioPlayer?.stop()
        audioPlayer = nil
    }

    @objc func rotateLeft() { transform { ImageProcessing.rotated($0, degrees: -90) } }
    @objc func rotateRight() { transform { ImageProcessing.rotated($0, degrees: 90) } }
    private func transform(_ block: (NSImage) -> NSImage) {
        guard let image = zoomView.image else { return }
        zoomView.image = block(image)
        isDirty = true
    }

    @objc func crop() {
        guard items.indices.contains(index) else { return }
        CropWindowController.show(item: items[index]) { [weak self] image in
            self?.zoomView.image = image
            self?.isDirty = true
        }
    }
    @objc func draw() {
        DrawBoardWindowController.show(image: zoomView.image) { [weak self] image in
            self?.zoomView.image = image
            self?.isDirty = true
        }
    }
    @objc func adjust() {
        AdjustmentsWindowController.show(image: zoomView.image) { [weak self] image in
            self?.zoomView.image = image
            self?.isDirty = true
        }
    }
    @objc func toggleInfo() { rightPanel.isHidden.toggle() }
    @objc func copyTo() { transferCurrent(move: false) }
    @objc func moveTo() { transferCurrent(move: true) }

    private func transferCurrent(move: Bool) {
        guard items.indices.contains(index), let window else { return }
        let item = items[index]
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.beginSheetModal(for: window) { response in
            guard response == .OK, let target = panel.url else { return }
            // 目标就是原目录时直接返回，避免自己覆盖自己
            if item.url.deletingLastPathComponent().standardizedFileURL == target.standardizedFileURL { return }
            let dest = target.appendingPathComponent(item.name)
            do {
                if FileManager.default.fileExists(atPath: dest.path) {
                    try FileManager.default.removeItem(at: dest)
                }
                if move { try FileManager.default.moveItem(at: item.url, to: dest) }
                else { try FileManager.default.copyItem(at: item.url, to: dest) }
            } catch { NSAlert(error: error).runModal() }
        }
    }

    @objc func deleteCurrent() {
        guard items.indices.contains(index) else { return }
        let item = items[index]
        let alert = NSAlert()
        alert.messageText = "把 \(item.name) 移到废纸篓？"
        alert.addButton(withTitle: "移到废纸篓")
        alert.addButton(withTitle: "取消")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        try? FileManager.default.trashItem(at: item.url, resultingItemURL: nil)
        items.remove(at: index)
        if items.isEmpty {
            closeWindow()
            return
        }
        index = min(index, items.count - 1)
        isDirty = false
        loadCurrent(animated: false)
    }

    /// 把内存中的修改写回原文件
    @discardableResult
    private func saveEdits() -> Bool {
        guard items.indices.contains(index), let image = zoomView.image else { return true }
        let url = items[index].url
        guard let type = ImageProcessing.writableTypeIdentifier(for: url) else {
            let alert = NSAlert()
            alert.messageText = "该格式不支持原地保存"
            alert.informativeText = "请在看图窗口中通过“另存为”保存修改。"
            alert.runModal()
            return false
        }
        let temp = url.deletingLastPathComponent()
            .appendingPathComponent(".\(UUID().uuidString).\(url.pathExtension)")
        do {
            try ImageProcessing.write(image, to: temp, typeIdentifier: type)
            _ = try FileManager.default.replaceItemAt(url, withItemAt: temp, resultingItemURL: nil)
            ThumbnailCache.shared.invalidate(url: url)
            NotificationCenter.default.post(name: .init("SIVFileChanged"), object: nil)
            isDirty = false
            return true
        } catch {
            try? FileManager.default.removeItem(at: temp)
            NSAlert(error: error).runModal()
            return false
        }
    }

    private func confirmDiscardIfNeeded() -> Bool {
        guard isDirty else { return true }
        let alert = NSAlert()
        alert.messageText = "保存对图片的修改？"
        alert.informativeText = "修改尚未写入文件，退出后将会丢失。"
        alert.addButton(withTitle: "保存")
        alert.addButton(withTitle: "不保存")
        alert.addButton(withTitle: "取消")
        switch alert.runModal() {
        case .alertFirstButtonReturn: return saveEdits()
        case .alertSecondButtonReturn: return true
        default: return false
        }
    }

    @objc func closeWindow() {
        guard confirmDiscardIfNeeded() else { return }
        stopSlideshow()
        FullScreenWindowController.active = nil
        close()
    }

}

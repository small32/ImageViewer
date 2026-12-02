import AppKit

final class CropView: NSView {
    var image: NSImage? { didSet { cropRect = .zero; needsDisplay = true } }
    var cropRect: NSRect = .zero { didSet { needsDisplay = true } }
    private var dragStart: NSPoint?

    private var imageRect: NSRect {
        guard let image else { return .zero }
        let scale = min(bounds.width / image.size.width, bounds.height / image.size.height)
        let size = NSSize(width: image.size.width * scale, height: image.size.height * scale)
        return NSRect(x: (bounds.width - size.width) / 2,
                      y: (bounds.height - size.height) / 2,
                      width: size.width, height: size.height)
    }

    private func imagePoint(from viewPoint: NSPoint) -> NSPoint {
        let rect = imageRect
        let scale = rect.width / (image?.size.width ?? 1)
        return NSPoint(x: (viewPoint.x - rect.minX) / scale, y: (viewPoint.y - rect.minY) / scale)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.setFill(); bounds.fill()
        guard let image else { return }
        let rect = imageRect
        image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1)

        if cropRect.width > 0, cropRect.height > 0 {
            let scale = rect.width / image.size.width
            let sel = NSRect(x: rect.minX + cropRect.minX * scale,
                             y: rect.minY + cropRect.minY * scale,
                             width: cropRect.width * scale, height: cropRect.height * scale)
            NSColor.black.withAlphaComponent(0.55).setFill()
            bounds.fill()
            image.draw(in: sel, from: cropRect, operation: .sourceOver, fraction: 1)
            NSColor.systemYellow.setStroke()
            let path = NSBezierPath(rect: sel)
            path.lineWidth = 2
            path.stroke()
        }
    }

    override func mouseDown(with event: NSEvent) {
        dragStart = imagePoint(from: convert(event.locationInWindow, from: nil))
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = dragStart else { return }
        let current = imagePoint(from: convert(event.locationInWindow, from: nil))
        let size = image?.size ?? .zero
        let x = min(max(0, min(start.x, current.x)), size.width)
        let y = min(max(0, min(start.y, current.y)), size.height)
        let w = min(abs(current.x - start.x), size.width - x)
        let h = min(abs(current.y - start.y), size.height - y)
        cropRect = NSRect(x: x, y: y, width: w, height: h)
    }
}

final class CropWindowController: NSWindowController {
    private let cropView = CropView()
    private let item: URL?
    private let completion: ((NSImage) -> Void)?
    private let widthField = NSTextField()
    private let heightField = NSTextField()

    static func show(item: ImageItem, completion: ((NSImage) -> Void)? = nil) {
        let controller = CropWindowController(item: item, completion: completion)
        WindowRegistry.shared.retain(controller)
        controller.showWindow(nil)
    }

    private init(item: ImageItem, completion: ((NSImage) -> Void)?) {
        self.item = item.url
        self.completion = completion
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 680),
                              styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        window.title = "裁剪 — \(item.name)"
        window.center()
        super.init(window: window)
        buildUI()
        cropView.image = ImageLoader.fullImage(for: item.url)
    }

    required init?(coder: NSCoder) { fatalError() }

    private func buildUI() {
        cropView.frame = NSRect(x: 0, y: 60, width: 900, height: 580)
        cropView.autoresizingMask = [.width, .height]
        window?.contentView?.addSubview(cropView)

        let apply = NSButton(title: "裁剪并应用", target: self, action: #selector(applyCrop))
        apply.frame = NSRect(x: 740, y: 14, width: 140, height: 32)
        let cancel = NSButton(title: "取消", target: self, action: #selector(closeWindow))
        cancel.frame = NSRect(x: 640, y: 14, width: 90, height: 32)
        widthField.frame = NSRect(x: 20, y: 20, width: 80, height: 24)
        heightField.frame = NSRect(x: 110, y: 20, width: 80, height: 24)
        widthField.placeholderString = "宽度"
        heightField.placeholderString = "高度"
        [apply, cancel, widthField, heightField].forEach { window?.contentView?.addSubview($0) }
    }

    @objc private func applyCrop() {
        guard let image = cropView.image else { return }
        // 没有拖出选区时以整图为基准，手动填宽高才有意义
        var rect = cropView.cropRect
        if rect.width < 1 || rect.height < 1 {
            rect = NSRect(origin: .zero, size: image.size)
        }
        if let w = Int(widthField.stringValue), w > 0 { rect.size.width = CGFloat(w) }
        if let h = Int(heightField.stringValue), h > 0 { rect.size.height = CGFloat(h) }
        rect = rect.intersection(NSRect(origin: .zero, size: image.size))
        guard rect.width > 1, rect.height > 1 else { return }
        let result = ImageProcessing.cropped(image, to: rect)

        // 只有从浏览器直接打开（没有回调）时才落盘；看图窗口里裁剪只改内存，关闭时统一保存
        if completion == nil, let item, let type = ImageProcessing.writableTypeIdentifier(for: item) {
            let temp = item.deletingLastPathComponent()
                .appendingPathComponent(".\(UUID().uuidString).\(item.pathExtension)")
            do {
                try ImageProcessing.write(result, to: temp, typeIdentifier: type)
                _ = try FileManager.default.replaceItemAt(item, withItemAt: temp, resultingItemURL: nil)
                ThumbnailCache.shared.invalidate(url: item)
                NotificationCenter.default.post(name: .init("SIVFileChanged"), object: nil)
            } catch {
                try? FileManager.default.removeItem(at: temp)
                NSAlert(error: error).runModal()
                return
            }
        }
        completion?(result)
        close()
    }

    @objc private func closeWindow() { close() }
}

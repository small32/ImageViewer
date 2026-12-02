import AppKit

enum DrawTool: String, CaseIterable {
    case line = "直线", rectangle = "矩形", ellipse = "椭圆", highlight = "高亮", text = "文字"
}

struct DrawShape {
    var tool: DrawTool
    var rect: NSRect
    var text: String = ""
    var color: NSColor = .systemRed
}

final class DrawBoardView: NSView {
    var image: NSImage? { didSet { needsDisplay = true } }
    var tool: DrawTool = .rectangle
    var color: NSColor = .systemRed
    var shapes: [DrawShape] = [] { didSet { needsDisplay = true } }
    private var start: NSPoint?
    private var current: DrawShape?

    private var imageRect: NSRect {
        guard let image else { return .zero }
        let scale = min(bounds.width / image.size.width, bounds.height / image.size.height)
        let size = NSSize(width: image.size.width * scale, height: image.size.height * scale)
        return NSRect(x: (bounds.width - size.width) / 2,
                      y: (bounds.height - size.height) / 2,
                      width: size.width, height: size.height)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.setFill(); bounds.fill()
        guard let image else { return }
        let rect = imageRect
        image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1)
        for shape in shapes + (current.map { [$0] } ?? []) { draw(shape, in: rect) }
    }

    private func draw(_ shape: DrawShape, in imageRect: NSRect) {
        let scale = imageRect.width / (image?.size.width ?? 1)
        let r = NSRect(x: imageRect.minX + shape.rect.minX * scale,
                       y: imageRect.minY + shape.rect.minY * scale,
                       width: shape.rect.width * scale, height: shape.rect.height * scale)
        switch shape.tool {
        case .line:
            let path = NSBezierPath()
            path.move(to: NSPoint(x: r.minX, y: r.minY))
            path.line(to: NSPoint(x: r.maxX, y: r.maxY))
            path.lineWidth = 3
            shape.color.setStroke(); path.stroke()
        case .rectangle:
            shape.color.setStroke()
            let rectPath = NSBezierPath(rect: r)
            rectPath.lineWidth = 3
            rectPath.stroke()
        case .ellipse:
            shape.color.setStroke()
            let ellipsePath = NSBezierPath(ellipseIn: r)
            ellipsePath.lineWidth = 3
            ellipsePath.stroke()
        case .highlight:
            NSColor.systemYellow.withAlphaComponent(0.4).setFill()
            NSBezierPath(rect: r).fill()
        case .text:
            let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.boldSystemFont(ofSize: 18), .foregroundColor: shape.color]
            NSString(string: shape.text).draw(at: NSPoint(x: r.minX, y: r.minY), withAttributes: attrs)
        }
    }

    private func imagePoint(_ viewPoint: NSPoint) -> NSPoint {
        let rect = imageRect
        let scale = rect.width / (image?.size.width ?? 1)
        return NSPoint(x: (viewPoint.x - rect.minX) / scale, y: (viewPoint.y - rect.minY) / scale)
    }

    override func mouseDown(with event: NSEvent) {
        let point = imagePoint(convert(event.locationInWindow, from: nil))
        start = point
        if tool == .text {
            let alert = NSAlert()
            alert.messageText = "输入文字"
            let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
            alert.accessoryView = field
            alert.addButton(withTitle: "确定")
            alert.addButton(withTitle: "取消")
            if alert.runModal() == .alertFirstButtonReturn {
                shapes.append(DrawShape(tool: .text, rect: NSRect(origin: point, size: NSSize(width: 80, height: 24)),
                                        text: field.stringValue, color: color))
            }
            start = nil
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start else { return }
        let point = imagePoint(convert(event.locationInWindow, from: nil))
        current = DrawShape(tool: tool,
                            rect: NSRect(x: min(start.x, point.x), y: min(start.y, point.y),
                                         width: abs(point.x - start.x), height: abs(point.y - start.y)),
                            text: "", color: color)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        if let current, current.rect.width > 2 || current.rect.height > 2 { shapes.append(current) }
        self.current = nil
        start = nil
        needsDisplay = true
    }
}

final class DrawBoardWindowController: NSWindowController {
    private let board = DrawBoardView()
    private let completion: (NSImage) -> Void

    static func show(image: NSImage?, completion: @escaping (NSImage) -> Void) {
        let controller = DrawBoardWindowController(image: image, completion: completion)
        WindowRegistry.shared.retain(controller)
        controller.showWindow(nil)
    }

    private init(image: NSImage?, completion: @escaping (NSImage) -> Void) {
        self.completion = completion
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 700),
                              styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        window.title = "画板 / 标注"
        window.center()
        super.init(window: window)
        board.frame = NSRect(x: 0, y: 50, width: 900, height: 620)
        board.autoresizingMask = [.width, .height]
        board.image = image
        window.contentView?.addSubview(board)
        buildToolbar()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func buildToolbar() {
        var x: CGFloat = 16
        for tool in DrawTool.allCases {
            let button = NSButton(title: tool.rawValue, target: self, action: #selector(selectTool(_:)))
            button.tag = DrawTool.allCases.firstIndex(of: tool)!
            button.bezelStyle = .rounded
            button.frame = NSRect(x: x, y: 10, width: 60, height: 28)
            x += 66
            window?.contentView?.addSubview(button)
        }
        let colorWell = NSColorWell(frame: NSRect(x: x + 10, y: 8, width: 46, height: 30))
        colorWell.color = .systemRed
        colorWell.target = self
        colorWell.action = #selector(colorChanged(_:))
        window?.contentView?.addSubview(colorWell)

        let apply = NSButton(title: "应用", target: self, action: #selector(apply))
        apply.frame = NSRect(x: 780, y: 10, width: 100, height: 28)
        window?.contentView?.addSubview(apply)
    }

    @objc private func selectTool(_ sender: NSButton) { board.tool = DrawTool.allCases[sender.tag] }
    @objc private func colorChanged(_ sender: NSColorWell) { board.color = sender.color }

    @objc private func apply() {
        guard let image = board.image else { return }
        // 输出按像素尺寸渲染，避免 Retina / 高 dpi 图在标注后掉分辨率
        let pixels = image.cgImageValue.map { NSSize(width: CGFloat($0.width), height: CGFloat($0.height)) } ?? image.size
        let output = NSImage(size: pixels)
        output.lockFocus()
        image.draw(in: NSRect(origin: .zero, size: pixels), from: .zero, operation: .sourceOver, fraction: 1)
        // shape.rect 是图片坐标（原点左下），按 像素/视图 比例缩放
        let scale = board.imageRect.width > 0 ? pixels.width / board.imageRect.width : 1
        for shape in board.shapes {
            let r = NSRect(x: shape.rect.minX * scale, y: shape.rect.minY * scale,
                           width: shape.rect.width * scale, height: shape.rect.height * scale)
            switch shape.tool {
            case .line:
                let path = NSBezierPath()
                path.move(to: NSPoint(x: r.minX, y: r.minY)); path.line(to: NSPoint(x: r.maxX, y: r.maxY))
                path.lineWidth = max(1, 3 * scale); shape.color.setStroke(); path.stroke()
            case .rectangle:
                shape.color.setStroke()
                let path = NSBezierPath(rect: r)
                path.lineWidth = max(1, 2 * scale)
                path.stroke()
            case .ellipse:
                shape.color.setStroke()
                let path = NSBezierPath(ellipseIn: r)
                path.lineWidth = max(1, 2 * scale)
                path.stroke()
            case .highlight:
                NSColor.systemYellow.withAlphaComponent(0.4).setFill(); NSBezierPath(rect: r).fill()
            case .text:
                NSString(string: shape.text).draw(at: NSPoint(x: r.minX, y: r.minY),
                                                  withAttributes: [.font: NSFont.boldSystemFont(ofSize: 18 * scale),
                                                                   .foregroundColor: shape.color])
            }
        }
        output.unlockFocus()
        completion(output)
        close()
    }
}

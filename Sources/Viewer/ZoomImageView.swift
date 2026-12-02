import AppKit

@objc protocol ZoomImageViewDelegate: AnyObject {
    @objc optional func zoomView(_ view: ZoomImageView, didNavigate step: Int)
    @objc optional func zoomViewDidRequestClose(_ view: ZoomImageView)
    @objc optional func zoomView(_ view: ZoomImageView, scaleDidChange scale: CGFloat)
}

enum ZoomMode {
    case fit
    case actual
    case custom
}

final class ZoomImageView: NSView {
    weak var delegate: (any ZoomImageViewDelegate)?
    /// 缩放变化的外部回调（多图比较时用于同步），与 delegate 互不影响
    var onScaleChanged: ((CGFloat) -> Void)?
    var image: NSImage? { didSet { reset(); needsDisplay = true } }
    var caption: String?
    var showsCaption = false
    var showsMagnifier = true

    private(set) var mode: ZoomMode = .fit
    private var customScale: CGFloat = 1
    private var offset: NSPoint = .zero
    private var magnifierPoint: NSPoint?
    private var isPanning = false
    private var lastMouse: NSPoint = .zero
    private var selectionRect: NSRect?
    private var selectionStart: NSPoint = .zero

    override var acceptsFirstResponder: Bool { true }
    override func becomeFirstResponder() -> Bool {
        needsDisplay = true
        return super.becomeFirstResponder()
    }

    private var trackingAreaRef: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingAreaRef { removeTrackingArea(trackingAreaRef) }
        let area = NSTrackingArea(rect: bounds,
                                  options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        trackingAreaRef = area
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
    }
    required init?(coder: NSCoder) { fatalError() }

    private var fitScale: CGFloat {
        guard let image, image.size.width > 0, image.size.height > 0 else { return 1 }
        return min(bounds.width / image.size.width, bounds.height / image.size.height)
    }

    var scale: CGFloat {
        switch mode {
        case .fit: return fitScale
        case .actual: return 1
        case .custom: return customScale
        }
    }

    private var imageRect: NSRect {
        guard let image else { return .zero }
        let size = NSSize(width: image.size.width * scale, height: image.size.height * scale)
        return NSRect(x: (bounds.width - size.width) / 2 + offset.x,
                      y: (bounds.height - size.height) / 2 + offset.y,
                      width: size.width, height: size.height)
    }

    func reset() {
        mode = .fit
        customScale = 1
        offset = .zero
        selectionRect = nil
        delegate?.zoomView?(self, scaleDidChange: scale)
        onScaleChanged?(scale)
    }

    func setMode(_ newMode: ZoomMode) {
        mode = newMode
        if newMode != .custom { offset = .zero }
        needsDisplay = true
        delegate?.zoomView?(self, scaleDidChange: scale)
        onScaleChanged?(scale)
    }

    func zoomTo(_ value: CGFloat) {
        customScale = value.clamped(to: 0.05...32)
        mode = .custom
        needsDisplay = true
        delegate?.zoomView?(self, scaleDidChange: scale)
        onScaleChanged?(scale)
    }

    func zoomIn() { zoomTo(scale * 1.25) }
    func zoomOut() { zoomTo(scale / 1.25) }

    func setPreset(_ number: Int) { zoomTo(CGFloat(number)) }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.setFill()
        bounds.fill()

        guard let image else { return }
        let rect = imageRect
        NSGraphicsContext.saveGraphicsState()
        image.draw(in: rect, from: NSRect(origin: .zero, size: image.size),
                   operation: .sourceOver, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()

        if let selection = selectionRect {
            NSColor.systemBlue.withAlphaComponent(0.2).setFill()
            selection.fill()
            NSColor.systemBlue.setStroke()
            let path = NSBezierPath(rect: selection)
            path.lineWidth = 1
            path.stroke()
        }

        if let point = magnifierPoint, showsMagnifier, mode == .fit {
            drawMagnifier(at: point, image: image)
        }

        if showsCaption, let caption {
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 13, weight: .medium),
                .foregroundColor: NSColor.white
            ]
            let text = NSString(string: caption)
            let size = text.size(withAttributes: attributes)
            let bg = NSRect(x: (bounds.width - size.width) / 2 - 10,
                            y: 16, width: size.width + 20, height: size.height + 10)
            NSColor.black.withAlphaComponent(0.6).setFill()
            NSBezierPath(roundedRect: bg, xRadius: 6, yRadius: 6).fill()
            text.draw(at: NSPoint(x: bg.origin.x + 10, y: bg.origin.y + 5), withAttributes: attributes)
        }
    }

    private func drawMagnifier(at point: NSPoint, image: NSImage) {
        let diameter = AppSettings.shared.magnifierSize
        let circle = NSRect(x: point.x - diameter / 2, y: point.y - diameter / 2,
                            width: diameter, height: diameter)
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(ellipseIn: circle).addClip()
        NSColor.white.setFill()
        circle.fill()
        let zoom = AppSettings.shared.magnifierRatio
        let srcWidth = diameter / (scale * zoom)
        let srcRect = NSRect(x: (point.x - imageRect.origin.x) / scale - srcWidth / 2,
                             y: (point.y - imageRect.origin.y) / scale - srcWidth / 2,
                             width: srcWidth, height: srcWidth)
        image.draw(in: circle, from: srcRect, operation: .sourceOver, fraction: 1)
        NSColor.darkGray.setStroke()
        let path = NSBezierPath(ellipseIn: circle)
        path.lineWidth = 2
        path.stroke()
        NSGraphicsContext.restoreGraphicsState()
    }

    // MARK: - 鼠标

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        selectionStart = point
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

        if flags.contains(.control) {
            selectionRect = .zero
            needsDisplay = true
            return
        }

        if imageRect.width > bounds.width || imageRect.height > bounds.height {
            isPanning = true
            lastMouse = point
            NSCursor.closedHand.set()
        } else if showsMagnifier {
            magnifierPoint = point
            needsDisplay = true
        }
    }

    override func mouseDragged(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if selectionRect != nil {
            selectionRect = NSRect(x: min(selectionStart.x, point.x), y: min(selectionStart.y, point.y),
                                   width: abs(point.x - selectionStart.x), height: abs(point.y - selectionStart.y))
            needsDisplay = true
        } else if isPanning {
            offset = NSPoint(x: offset.x + point.x - lastMouse.x,
                             y: offset.y + point.y - lastMouse.y)
            lastMouse = point
            needsDisplay = true
        } else if magnifierPoint != nil {
            magnifierPoint = point
            needsDisplay = true
        }
    }

    override func mouseUp(with event: NSEvent) {
        if let rect = selectionRect, rect.width > 8, rect.height > 8, let image {
            let factor = min(bounds.width / rect.width, bounds.height / rect.height)
            let newScale = (scale * factor).clamped(to: 0.05...32)
            let pointInImage = NSPoint(x: (rect.midX - imageRect.minX) / scale,
                                       y: (rect.midY - imageRect.minY) / scale)
            customScale = newScale
            mode = .custom
            let newSize = NSSize(width: image.size.width * newScale, height: image.size.height * newScale)
            offset = NSPoint(x: bounds.midX - (bounds.width - newSize.width) / 2 - pointInImage.x * newScale,
                             y: bounds.midY - (bounds.height - newSize.height) / 2 - pointInImage.y * newScale)
            delegate?.zoomView?(self, scaleDidChange: scale)
        onScaleChanged?(scale)
        }
        selectionRect = nil
        magnifierPoint = nil
        isPanning = false
        NSCursor.arrow.set()
        needsDisplay = true
    }

    override func mouseMoved(with event: NSEvent) {
        if magnifierPoint != nil {
            magnifierPoint = convert(event.locationInWindow, from: nil)
            needsDisplay = true
        }
    }

    override func scrollWheel(with event: NSEvent) {
        if event.modifierFlags.contains(.control) {
            if event.scrollingDeltaY > 0 { zoomIn() } else { zoomOut() }
            return
        }
        // 放大到超出窗口后，滚轮改为平移，符合看图习惯
        if imageRect.width > bounds.width || imageRect.height > bounds.height {
            offset = NSPoint(x: offset.x - event.scrollingDeltaX,
                             y: offset.y - event.scrollingDeltaY)
            needsDisplay = true
            return
        }
        if abs(event.scrollingDeltaY) > 0 {
            delegate?.zoomView?(self, didNavigate: event.scrollingDeltaY > 0 ? -1 : 1)
        }
    }

    override func keyDown(with event: NSEvent) {
        let characters = event.characters ?? ""
        switch characters {
        case " ": delegate?.zoomView?(self, didNavigate: 1)
        case "\u{7F}", "\u{F702}", "\u{F72C}": delegate?.zoomView?(self, didNavigate: -1)
        case "\u{F703}", "\u{F72D}": delegate?.zoomView?(self, didNavigate: 1)
        case "a", "A": setMode(.actual)
        case "b", "B", "*": setMode(.fit)
        case "+", "=": zoomIn()
        case "-": zoomOut()
        case "\u{1B}": delegate?.zoomViewDidRequestClose?(self)
        default:
            if let number = Int(characters), (1...9).contains(number) {
                setPreset(number)
            } else {
                super.keyDown(with: event)
            }
        }
    }
}

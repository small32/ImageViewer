import AppKit

/// 最多 4 张图片并排比较，缩放同步
final class CompareWindowController: NSWindowController {
    private let items: [ImageItem]
    private var views: [ZoomImageView] = []
    private var syncingScale = false

    static func show(items: [ImageItem]) {
        let controller = CompareWindowController(items: items)
        WindowRegistry.shared.retain(controller)
        controller.showWindow(nil)
    }

    private init(items: [ImageItem]) {
        self.items = Array(items.prefix(4))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1200, height: 800),
                              styleMask: [.titled, .closable, .resizable, .miniaturizable],
                              backing: .buffered, defer: false)
        window.title = "图像比较"
        window.center()
        window.minSize = NSSize(width: 640, height: 480)
        super.init(window: window)
        buildUI()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func buildUI() {
        let rows: [[NSView]] = stride(from: 0, to: items.count, by: 2).map { start in
            (start..<min(start + 2, items.count)).map { i in
                let box = NSBox()
                box.boxType = .secondary
                box.title = items[i].name
                box.translatesAutoresizingMaskIntoConstraints = false

                let view = ZoomImageView()
                view.showsMagnifier = false
                view.image = ImageLoader.fullImage(for: items[i].url)
                view.frame = NSRect(x: 0, y: 0, width: 500, height: 350)
                view.autoresizingMask = [.width, .height]
                box.contentView = view
                view.onScaleChanged = { [weak self, weak view] scale in
                    guard let self, let view else { return }
                    self.syncScale(scale, from: view)
                }
                views.append(view)

                NSLayoutConstraint.activate([
                    box.widthAnchor.constraint(greaterThanOrEqualToConstant: 260),
                    box.heightAnchor.constraint(greaterThanOrEqualToConstant: 180)
                ])
                return box
            }
        }
        let grid = NSGridView(views: rows)
        grid.rowSpacing = 12
        grid.columnSpacing = 12
        grid.translatesAutoresizingMaskIntoConstraints = false
        let root = NSView()
        root.addSubview(grid)
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: root.topAnchor, constant: 16),
            grid.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 16),
            grid.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -16),
            grid.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -16)
        ])
        window?.contentView = root
    }

    /// 同步缩放：传进来的 scale 是“图像像素 → 视图点”的比例，各图尺寸不同，
    /// 因此换算成各自的相对倍率（相对 fit），保证视觉大小一致。
    private func syncScale(_ scale: CGFloat, from source: ZoomImageView) {
        guard !syncingScale else { return }
        syncingScale = true
        defer { syncingScale = false }
        let sourceFit = source.image.map { fitScale(for: $0, in: source.bounds.size) } ?? 1
        let ratio = sourceFit > 0 ? scale / sourceFit : 1
        for view in views where view !== source {
            guard let image = view.image else { continue }
            let fit = fitScale(for: image, in: view.bounds.size)
            view.zoomTo((fit * ratio).clamped(to: 0.05...32))
        }
    }

    private func fitScale(for image: NSImage, in canvas: NSSize) -> CGFloat {
        guard image.size.width > 0, image.size.height > 0, canvas.width > 0, canvas.height > 0 else { return 1 }
        return min(canvas.width / image.size.width, canvas.height / image.size.height)
    }
}

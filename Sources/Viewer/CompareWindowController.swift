import AppKit

/// 最多 4 张图片并排比较，缩放同步
final class CompareWindowController: NSWindowController {
    private let items: [ImageItem]
    private var views: [ZoomImageView] = []

    static func show(items: [ImageItem]) {
        let controller = CompareWindowController(items: items)
        controller.showWindow(nil)
    }

    private init(items: [ImageItem]) {
        self.items = Array(items.prefix(4))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1200, height: 800),
                              styleMask: [.titled, .closable, .resizable, .miniaturizable],
                              backing: .buffered, defer: false)
        window.title = "图像比较"
        window.center()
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
                let view = ZoomImageView()
                view.image = ImageLoader.fullImage(for: items[i].url)
                view.frame = NSRect(x: 0, y: 0, width: 500, height: 350)
                box.contentView = view
                views.append(view)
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
}

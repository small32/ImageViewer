import AppKit

final class HistogramView: NSView {
    var data: (r: [Int], g: [Int], b: [Int]) = ([], [], []) {
        didSet { needsDisplay = true }
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.controlBackgroundColor.setFill()
        bounds.fill()
        guard !data.r.isEmpty else { return }
        let maxValue = max(1, (data.r + data.g + data.b).max() ?? 1)
        let width = bounds.width / CGFloat(data.r.count)
        for i in 0..<data.r.count {
            let x = CGFloat(i) * width
            let colors: [(NSColor, Int)] = [(.systemRed, data.r[i]), (.systemGreen, data.g[i]), (.systemBlue, data.b[i])]
            let barWidth = width / 3
            for (index, pair) in colors.enumerated() {
                let height = CGFloat(pair.1) / CGFloat(maxValue) * (bounds.height - 40)
                pair.0.withAlphaComponent(0.65).setFill()
                NSRect(x: x + CGFloat(index) * barWidth, y: 20, width: max(1, barWidth - 1), height: height).fill()
            }
        }
    }
}

final class HistogramWindowController: NSWindowController {
    private let url: URL
    private let histogram = HistogramView()

    static func show(url: URL) {
        let controller = HistogramWindowController(url: url)
        WindowRegistry.shared.retain(controller)
        controller.showWindow(nil)
    }

    private init(url: URL) {
        self.url = url
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 620, height: 360),
                              styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        window.title = "直方图 — \(url.lastPathComponent)"
        window.center()
        super.init(window: window)
        histogram.frame = NSRect(x: 16, y: 40, width: 588, height: 300)
        histogram.autoresizingMask = [.width, .height]
        window.contentView?.addSubview(histogram)
        // 大图解码 + 统计放到后台，窗口先出来
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self, let image = ImageLoader.fullImage(for: self.url) else { return }
            let data = ImageProcessing.histogramData(for: image)
            DispatchQueue.main.async { self.histogram.data = data }
        }
    }

    required init?(coder: NSCoder) { fatalError() }
}

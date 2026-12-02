import AppKit

@objc protocol BrowserToolbarDelegate: AnyObject {
    func toolbarGoBack()
    func toolbarGoForward()
    func toolbarGoUp()
    func toolbarRefresh()
    func toolbarOpenFolder()
    func toolbarOpenViewer()
    func toolbarFullScreen()
    func toolbarSlideshow()
    func toolbarCompare()
    func toolbarBatch()
    func toolbarThumbnailSizeChanged(_ slider: NSSlider)
    func toolbarSearchChanged(_ field: NSSearchField)
}

final class BrowserToolbar: NSView {
    weak var delegate: (any BrowserToolbarDelegate)?

    private func button(_ symbol: String, tooltip: String, action: Selector) -> NSButton {
        let b = NSButton(image: symbolImage(symbol),
                         target: self, action: action)
        b.bezelStyle = .texturedRounded
        b.imageScaling = .scaleProportionallyUpOrDown
        b.toolTip = tooltip
        b.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            b.widthAnchor.constraint(equalToConstant: 30),
            b.heightAnchor.constraint(equalToConstant: 26)
        ])
        return b
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)

        let back = button("chevron.left", tooltip: "后退", action: #selector(goBack))
        let forward = button("chevron.right", tooltip: "前进", action: #selector(goForward))
        let up = button("arrow.up", tooltip: "上一级", action: #selector(goUp))
        let refresh = button("arrow.clockwise", tooltip: "刷新", action: #selector(refresh))
        let openFolder = button("folder", tooltip: "打开文件夹", action: #selector(openFolder))
        let viewer = button("photo", tooltip: "看图窗口", action: #selector(openViewer))
        let full = button("arrow.up.left.and.arrow.down.right", tooltip: "全屏", action: #selector(fullScreen))
        let slideshow = button("play.circle", tooltip: "幻灯片", action: #selector(slideshow))
        let compare = button("square.on.square", tooltip: "比较图像", action: #selector(compare))
        let batch = button("gearshape.2", tooltip: "批量转换", action: #selector(batch))

        let slider = NSSlider(value: Double(AppSettings.shared.thumbnailSize),
                              minValue: 48, maxValue: 320, target: self,
                              action: #selector(sizeChanged(_:)))
        slider.translatesAutoresizingMaskIntoConstraints = false
        slider.widthAnchor.constraint(equalToConstant: 90).isActive = true

        let search = NSSearchField()
        search.placeholderString = "搜索文件"
        search.translatesAutoresizingMaskIntoConstraints = false
        search.widthAnchor.constraint(equalToConstant: 180).isActive = true
        search.target = self
        search.action = #selector(searchChanged(_:))
        search.delegate = self

        let stack = NSStackView(views: [back, forward, up, refresh, openFolder,
                                        viewer, full, slideshow, compare, batch, slider, search])
        stack.orientation = .horizontal
        stack.spacing = 6
        stack.edgeInsets = NSEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        wantsLayer = true
        layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
    }

    required init?(coder: NSCoder) { fatalError() }

    @objc private func goBack() { delegate?.toolbarGoBack() }
    @objc private func goForward() { delegate?.toolbarGoForward() }
    @objc private func goUp() { delegate?.toolbarGoUp() }
    @objc private func refresh() { delegate?.toolbarRefresh() }
    @objc private func openFolder() { delegate?.toolbarOpenFolder() }
    @objc private func openViewer() { delegate?.toolbarOpenViewer() }
    @objc private func fullScreen() { delegate?.toolbarFullScreen() }
    @objc private func slideshow() { delegate?.toolbarSlideshow() }
    @objc private func compare() { delegate?.toolbarCompare() }
    @objc private func batch() { delegate?.toolbarBatch() }
    @objc private func sizeChanged(_ s: NSSlider) { delegate?.toolbarThumbnailSizeChanged(s) }
    @objc private func searchChanged(_ field: NSSearchField) { delegate?.toolbarSearchChanged(field) }
}

extension BrowserToolbar: NSSearchFieldDelegate {
    func controlTextDidChange(_ notification: Notification) {
        guard let field = notification.object as? NSSearchField else { return }
        delegate?.toolbarSearchChanged(field)
    }
}

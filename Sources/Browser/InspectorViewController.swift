import AppKit

/// 右侧属性面板：预览 + EXIF 元数据 + 直方图入口
final class InspectorViewController: NSViewController, NSTableViewDataSource, NSTableViewDelegate {
    private let imageView = NSImageView()
    private let tableView = NSTableView()
    private let titleLabel = NSTextField(labelWithString: "图像属性")
    private let histogramButton = NSButton(title: "直方图", target: nil, action: #selector(showHistogram))
    private var rows: [(String, String)] = []
    private var currentURL: URL?
    var onHistogram: ((URL) -> Void)?

    override func loadView() {
        let container = NSView()
        container.addSubview(imageView)
        container.addSubview(titleLabel)
        container.addSubview(histogramButton)

        let scroll = NSScrollView()
        scroll.documentView = tableView
        scroll.hasVerticalScroller = true
        container.addSubview(scroll)

        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = .boldSystemFont(ofSize: 13)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        histogramButton.bezelStyle = .rounded
        histogramButton.translatesAutoresizingMaskIntoConstraints = false
        scroll.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: container.topAnchor, constant: 12),
            imageView.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 12),
            imageView.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -12),
            imageView.heightAnchor.constraint(equalToConstant: 170),

            titleLabel.topAnchor.constraint(equalTo: imageView.bottomAnchor, constant: 14),
            titleLabel.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 12),

            histogramButton.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            histogramButton.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -12),

            scroll.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 8),
            scroll.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 8),
            scroll.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -8),
            scroll.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -8)
        ])
        view = container
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("Meta"))
        column.width = 240
        tableView.addTableColumn(column)
        tableView.headerView = nil
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 22
        histogramButton.target = self
    }

    func show(item: ImageItem?) {
        guard let item else {
            imageView.image = nil
            rows = []
            tableView.reloadData()
            currentURL = nil
            return
        }
        currentURL = item.url
        let size = AppSettings.shared.thumbnailSize * 1.4
        ThumbnailCache.shared.thumbnail(for: item.url, size: size) { [weak self] image in
            if self?.currentURL == item.url { self?.imageView.image = image }
        }
        let metadata = ImageMetadata.read(from: item.url)
        rows = metadata.rows
        tableView.reloadData()
    }

    @objc private func showHistogram() {
        guard let url = currentURL else { return }
        onHistogram?(url)
    }

    func numberOfRows(in tableView: NSTableView) -> Int { rows.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let id = NSUserInterfaceItemIdentifier("MetaCell")
        let cell = tableView.makeView(withIdentifier: id, owner: self) as? NSTableCellView ?? {
            let c = NSTableCellView()
            c.identifier = id
            let tf = NSTextField(labelWithString: "")
            tf.font = .systemFont(ofSize: 11)
            tf.lineBreakMode = .byTruncatingMiddle
            c.addSubview(tf)
            c.textField = tf
            tf.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                tf.leadingAnchor.constraint(equalTo: c.leadingAnchor, constant: 6),
                tf.trailingAnchor.constraint(equalTo: c.trailingAnchor, constant: -6),
                tf.centerYAnchor.constraint(equalTo: c.centerYAnchor)
            ])
            return c
        }()
        let pair = rows[row]
        cell.textField?.stringValue = "\(pair.0): \(pair.1)"
        return cell
    }
}

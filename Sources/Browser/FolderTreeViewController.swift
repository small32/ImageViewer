import AppKit

final class FolderTreeViewController: NSViewController, NSOutlineViewDataSource, NSOutlineViewDelegate {
    var onSelectFolder: ((URL) -> Void)?
    private let outline = NSOutlineView()
    private let dataSource = FolderTreeDataSource()
    private var suppressSelectionCallback = false

    override func loadView() {
        let scroll = NSScrollView()
        scroll.documentView = outline
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        view = scroll
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        outline.style = .sourceList
        outline.indentationPerLevel = 14
        outline.rowHeight = 24
        outline.headerView = nil
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("Name"))
        column.width = 220
        outline.addTableColumn(column)
        outline.outlineTableColumn = column
        outline.dataSource = self
        outline.delegate = self
        outline.target = self
        outline.doubleAction = #selector(doubleClick(_:))
        outline.reloadData()
        if let home = dataSource.node(for: URL(fileURLWithPath: NSHomeDirectory())) {
            outline.expandItem(home)
        }
    }

    func reload() {
        dataSource.reload()
        outline.reloadData()
    }

    func select(folder: URL) {
        guard let node = dataSource.node(for: folder) else { return }
        outline.expandItem(node)
        let row = outline.row(forItem: node)
        if row >= 0 {
            suppressSelectionCallback = true
            outline.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
            suppressSelectionCallback = false
            outline.scrollRowToVisible(row)
        }
    }

    @objc private func doubleClick(_ sender: NSOutlineView) {
        guard let node = sender.item(atRow: sender.clickedRow) as? FolderNode else { return }
        onSelectFolder?(node.url)
    }

    // MARK: - NSOutlineViewDelegate

    func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
        guard let node = item as? FolderNode else { return nil }
        let id = NSUserInterfaceItemIdentifier("FolderCell")
        let cell = outlineView.makeView(withIdentifier: id, owner: self) as? NSTableCellView ?? {
            let c = NSTableCellView()
            c.identifier = id
            let imageView = NSImageView()
            imageView.imageScaling = .scaleProportionallyDown
            let textField = NSTextField(labelWithString: "")
            textField.font = .systemFont(ofSize: 13)
            textField.lineBreakMode = .byTruncatingMiddle
            c.addSubview(imageView)
            c.addSubview(textField)
            c.imageView = imageView
            c.textField = textField
            imageView.translatesAutoresizingMaskIntoConstraints = false
            textField.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                imageView.leadingAnchor.constraint(equalTo: c.leadingAnchor, constant: 4),
                imageView.centerYAnchor.constraint(equalTo: c.centerYAnchor),
                imageView.widthAnchor.constraint(equalToConstant: 18),
                imageView.heightAnchor.constraint(equalToConstant: 18),
                textField.leadingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 6),
                textField.trailingAnchor.constraint(equalTo: c.trailingAnchor, constant: -4),
                textField.centerYAnchor.constraint(equalTo: c.centerYAnchor)
            ])
            return c
        }()
        cell.textField?.stringValue = node.title
        cell.imageView?.image = icon(for: node)
        return cell
    }

    private func icon(for node: FolderNode) -> NSImage? {
        switch node.kind {
        case .favorites: return NSImage(systemSymbolName: "star.fill", accessibilityDescription: nil)
        case .recent: return NSImage(systemSymbolName: "clock.arrow.circlepath", accessibilityDescription: nil)
        case .home: return NSImage(systemSymbolName: "house.fill", accessibilityDescription: nil)
        case .volumes: return NSImage(systemSymbolName: "internaldrive", accessibilityDescription: nil)
        default: return NSWorkspace.shared.icon(forFile: node.url.path)
        }
    }

    func outlineViewSelectionDidChange(_ notification: Notification) {
        guard !suppressSelectionCallback,
              let node = outline.item(atRow: outline.selectedRow) as? FolderNode else { return }
        onSelectFolder?(node.url)
    }

    func outlineView(_ outlineView: NSOutlineView, isGroupItem item: Any) -> Bool { false }

    // MARK: - NSOutlineViewDataSource

    func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
        dataSource.outlineView(outlineView, numberOfChildrenOfItem: item)
    }

    func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
        dataSource.outlineView(outlineView, child: index, ofItem: item)
    }

    func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
        dataSource.outlineView(outlineView, isItemExpandable: item)
    }

    func outlineView(_ outlineView: NSOutlineView, objectValueFor column: NSTableColumn?, byItem item: Any?) -> Any? {
        dataSource.outlineView(outlineView, objectValueFor: column, byItem: item)
    }
}

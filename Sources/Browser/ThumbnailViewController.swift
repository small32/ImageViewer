import AppKit

final class ThumbnailItem: NSCollectionViewItem {
    override func loadView() {
        let container = NSView()
        let imageView = NSImageView()
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.animates = false
        let label = NSTextField(labelWithString: "")
        label.alignment = .center
        label.font = .systemFont(ofSize: 11)
        label.textColor = .secondaryLabelColor
        label.lineBreakMode = .byTruncatingMiddle

        container.wantsLayer = true
        container.addSubview(imageView)
        container.addSubview(label)
        self.view = container
        self.imageView = imageView
        self.textField = label

        imageView.translatesAutoresizingMaskIntoConstraints = false
        label.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: container.topAnchor, constant: 4),
            imageView.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 4),
            imageView.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -4),
            imageView.bottomAnchor.constraint(equalTo: label.topAnchor, constant: -4),
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 2),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -2),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -2)
        ])
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        imageView?.layer?.cornerRadius = 2
        imageView?.layer?.masksToBounds = true
    }
}

final class ThumbnailViewController: NSViewController, NSCollectionViewDataSource, NSCollectionViewDelegateFlowLayout {
    var onSelectionChanged: (([ImageItem]) -> Void)?
    var onOpenItem: ((ImageItem, _ fullScreen: Bool) -> Void)?
    var onFolderChange: ((URL) -> Void)?

    private let collectionView = NSCollectionView()
    private let scrollView = NSScrollView()
    private let flowLayout = NSCollectionViewFlowLayout()
    private var allItems: [ImageItem] = []
    private var items: [ImageItem] = []
    private var currentFolder: URL?
    private var loadToken: UUID = UUID()
    private var filterText = ""

    override func loadView() {
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = true
        scrollView.backgroundColor = .controlBackgroundColor
        scrollView.documentView = collectionView
        view = scrollView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.collectionViewLayout = flowLayout
        collectionView.allowsMultipleSelection = true
        collectionView.allowsEmptySelection = true
        collectionView.isSelectable = true
        collectionView.register(ThumbnailItem.self, forItemWithIdentifier: NSUserInterfaceItemIdentifier("ThumbnailItem"))
        collectionView.backgroundColors = [.controlBackgroundColor]
        updateLayout()
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        updateLayout()
    }

    private var lastLayoutSide: CGFloat = 0

    private func updateLayout() {
        let side = AppSettings.shared.thumbnailSize
        // 尺寸没变就不动 layout，避免 viewDidLayout ↔ invalidateLayout 互相触发
        guard side != lastLayoutSide else { return }
        lastLayoutSide = side
        flowLayout.itemSize = NSSize(width: side + 16, height: side + 40)
        flowLayout.minimumInteritemSpacing = 8
        flowLayout.minimumLineSpacing = 10
        flowLayout.sectionInset = NSEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        flowLayout.scrollDirection = .vertical
    }

    func reload(folder: URL) {
        currentFolder = folder
        loadToken = UUID()
        let token = loadToken
        updateLayout()

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let urls = FileManager.default.sortedContents(of: folder)
                .filter { ImageFormatInfo.isSupported($0) }
                .map { ImageItem(url: $0) }
            DispatchQueue.main.async {
                guard let self, token == self.loadToken else { return }
                self.allItems = urls
                self.applyFilter()
            }
        }
    }

    func setFilter(_ text: String) {
        filterText = text
        applyFilter()
    }

    private func applyFilter() {
        let keyword = filterText.trimmingCharacters(in: .whitespacesAndNewlines)
        items = keyword.isEmpty
            ? allItems
            : allItems.filter { $0.name.localizedCaseInsensitiveContains(keyword) }
        collectionView.reloadData()
        onSelectionChanged?(selectedItems())
    }

    func refresh() {
        guard let folder = currentFolder else { return }
        reload(folder: folder)
    }

    func select(item: ImageItem) {
        guard let index = items.firstIndex(where: { $0.url == item.url }) else { return }
        collectionView.selectItems(at: Set([IndexPath(item: index, section: 0)]), scrollPosition: .centeredVertically)
        onSelectionChanged?(selectedItems())
    }

    func index(of item: ImageItem) -> Int? {
        items.firstIndex(where: { $0.url == item.url })
    }

    var itemCount: Int { items.count }

    func selectAllItems() {
        guard !items.isEmpty else { return }
        collectionView.selectItems(at: Set(items.indices.map { IndexPath(item: $0, section: 0) }),
                                   scrollPosition: [])
        onSelectionChanged?(selectedItems())
    }

    func selectedItems() -> [ImageItem] {
        collectionView.selectionIndexes().compactMap { items[safe: $0.item] }
    }

    func navigate(_ delta: Int) {
        guard !items.isEmpty else { return }
        let target: Int
        if let current = collectionView.selectionIndexes().first?.item {
            target = (current + delta).clamped(to: 0...(items.count - 1))
        } else {
            target = delta > 0 ? 0 : items.count - 1
        }
        select(item: items[target])
    }

    func openSelected(fullScreen: Bool = false) {
        guard !items.isEmpty else { return }
        if let item = selectedItems().first {
            onOpenItem?(item, fullScreen)
        } else {
            select(item: items[0])
            onOpenItem?(items[0], fullScreen)
        }
    }

    func setThumbnailSize(_ size: CGFloat) {
        AppSettings.shared.thumbnailSize = size
        updateLayout()
        collectionView.reloadData()
    }

    // MARK: - DataSource

    func collectionView(_ collectionView: NSCollectionView, numberOfItemsInSection section: Int) -> Int {
        items.count
    }

    func collectionView(_ collectionView: NSCollectionView, itemForRepresentedObjectAt indexPath: IndexPath) -> NSCollectionViewItem {
        let item = collectionView.makeItem(withIdentifier: NSUserInterfaceItemIdentifier("ThumbnailItem"), for: indexPath)
        guard let cell = item as? ThumbnailItem, let model = items[safe: indexPath.item] else { return item }
        cell.representedObject = model
        cell.textField?.stringValue = model.name
        cell.imageView?.image = nil
        let size = AppSettings.shared.thumbnailSize
        ThumbnailCache.shared.thumbnail(for: model.url, size: size) { [weak cell] image in
            guard let cell, cell.representedObject as? ImageItem == model else { return }
            cell.imageView?.image = image ?? NSImage(named: .applicationIcon)
        }
        return cell
    }

    // MARK: - Delegate

    func collectionView(_ collectionView: NSCollectionView, didSelectItemsAt indexPaths: Set<IndexPath>) {
        onSelectionChanged?(selectedItems())
        if NSApp.currentEvent?.clickCount == 2, let path = indexPaths.first,
           let item = items[safe: path.item] {
            onOpenItem?(item, false)
        }
    }

    func collectionView(_ collectionView: NSCollectionView, didDeselectItemsAt indexPaths: Set<IndexPath>) {
        onSelectionChanged?(selectedItems())
    }

    func collectionView(_ collectionView: NSCollectionView, canDragItemsAt indexPaths: Set<IndexPath>, with event: NSEvent) -> Bool {
        true
    }

    func collectionView(_ collectionView: NSCollectionView, pasteboardWriterForItemAt indexPath: IndexPath) -> (any NSPasteboardWriting)? {
        guard let item = items[safe: indexPath.item] else { return nil }
        return item.url as NSURL
    }
}

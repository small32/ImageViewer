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
        let size = view.bounds.size
        layer?.cornerRadius = 4
        imageView?.layer?.cornerRadius = 2
        imageView?.layer?.masksToBounds = true
        _ = size
    }
}

final class ThumbnailViewController: NSViewController, NSCollectionViewDataSource, NSCollectionViewDelegateFlowLayout {
    var onSelectionChanged: (([ImageItem]) -> Void)?
    var onOpenItem: ((ImageItem, _ fullScreen: Bool) -> Void)?
    var onFolderChange: ((URL) -> Void)?

    private let collectionView = NSCollectionView()
    private let flowLayout = NSCollectionViewFlowLayout()
    private var items: [ImageItem] = []
    private var currentFolder: URL?
    private var loadToken: UUID = UUID()

    override func loadView() { view = collectionView }

    override func viewDidLoad() {
        super.viewDidLoad()
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.collectionViewLayout = flowLayout
        collectionView.allowsMultipleSelection = true
        collectionView.allowsEmptySelection = true
        collectionView.register(ThumbnailItem.self, forItemWithIdentifier: NSUserInterfaceItemIdentifier("ThumbnailItem"))
        collectionView.backgroundColors = [.controlBackgroundColor]
        updateLayout()
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        let width = collectionView.bounds.width
        columns = max(1, Int(floor((width - 24) / (AppSettings.shared.thumbnailSize + 16))))
    }

    private var columns: Int = 4

    private func updateLayout() {
        let side = AppSettings.shared.thumbnailSize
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
                self.items = urls
                self.collectionView.reloadData()
                self.onSelectionChanged?(self.selectedItems())
            }
        }
    }

    func refresh() {
        guard let folder = currentFolder else { return }
        reload(folder: folder)
    }

    func select(item: ImageItem) {
        guard let index = items.firstIndex(where: { $0.url == item.url }) else { return }
        collectionView.selectItems(at: Set([IndexPath(item: index, section: 0)]), scrollPosition: .centeredHorizontally)
        onSelectionChanged?(selectedItems())
    }

    func selectedItems() -> [ImageItem] {
        collectionView.selectionIndexes().compactMap { items[$0] }
    }

    func navigate(_ delta: Int) {
        let current = collectionView.selectionIndexes().first?.item ?? 0
        let target = min(max(0, current + delta), items.count - 1)
        guard items.count > 0 else { return }
        select(item: items[target])
    }

    func openSelected(fullScreen: Bool = false) {
        if let item = selectedItems().first { onOpenItem?(item, fullScreen) }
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
        guard let cell = item as? ThumbnailItem else { return item }
        let model = items[indexPath.item]
        cell.textField?.stringValue = model.name
        cell.imageView?.image = nil
        let size = AppSettings.shared.thumbnailSize
        ThumbnailCache.shared.thumbnail(for: model.url, size: size) { [weak cell, weak self] image in
            guard let cell, let self else { return }
            if cell.representedObject as? ImageItem == model {
                cell.imageView?.image = image ?? NSImage(named: .applicationIcon)
            }
        }
        cell.representedObject = model
        return cell
    }

    // MARK: - Delegate

    func collectionView(_ collectionView: NSCollectionView, didSelectItemsAt indexPaths: Set<IndexPath>) {
        onSelectionChanged?(selectedItems())
        if NSApp.currentEvent?.clickCount == 2, let path = indexPaths.first {
            onOpenItem?(items[path.item], false)
        }
    }

    func collectionView(_ collectionView: NSCollectionView, didDeselectItemsAt indexPaths: Set<IndexPath>) {
        onSelectionChanged?(selectedItems())
    }

    func collectionView(_ collectionView: NSCollectionView, canDragItemsAt indexPaths: Set<IndexPath>, with event: NSEvent) -> Bool {
        true
    }

    func collectionView(_ collectionView: NSCollectionView, pasteboardWriterForItemAt indexPath: IndexPath) -> (any NSPasteboardWriting)? {
        items[indexPath.item].url as NSURL
    }
}

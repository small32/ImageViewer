import AppKit

/// 文件夹树节点，目录按需展开，避免一次性遍历磁盘
final class FolderNode: NSObject {
    enum Kind { case home, favorites, volumes, recent, folder }

    let url: URL
    let title: String
    let kind: Kind
    var children: [FolderNode]?
    weak var parent: FolderNode?

    init(url: URL, title: String? = nil, kind: Kind = .folder) {
        self.url = url
        self.title = title ?? url.lastPathComponent
        self.kind = kind
    }

    var isExpandable: Bool {
        switch kind {
        case .favorites, .recent:
            return !(children?.isEmpty ?? true)
        default:
            return hasSubfolders
        }
    }

    private var hasSubfoldersCache: Bool?

    /// 只对可见行做一次判断，避免每个目录都挂一个空展开三角
    var hasSubfolders: Bool {
        if let hasSubfoldersCache { return hasSubfoldersCache }
        let result: Bool
        if let children { result = !children.isEmpty }
        else { result = !FileManager.default.subfolders(of: url).isEmpty }
        hasSubfoldersCache = result
        return result
    }

    func loadChildren() -> [FolderNode] {
        switch kind {
        case .favorites:
            return AppSettings.shared.favorites.map { FolderNode(url: $0, title: $0.lastPathComponent, kind: .folder) }
        case .recent:
            return AppSettings.shared.recentFolders.map { FolderNode(url: $0, title: $0.lastPathComponent, kind: .folder) }
        default:
            let folders = FileManager.default.subfolders(of: url)
            return folders.map { FolderNode(url: $0) }
        }
    }
}

final class FolderTreeDataSource: NSObject, NSOutlineViewDataSource {
    private(set) var roots: [FolderNode] = []

    override init() {
        super.init()
        reload()
    }

    func reload() {
        let home = FolderNode(url: URL(fileURLWithPath: NSHomeDirectory()), title: "主页", kind: .home)
        let favorites = FolderNode(url: URL(fileURLWithPath: "/favorites"), title: "收藏夹", kind: .favorites)
        favorites.children = favorites.loadChildren()
        let recent = FolderNode(url: URL(fileURLWithPath: "/recent"), title: "最近访问", kind: .recent)
        recent.children = recent.loadChildren()
        let volumes = FolderNode(url: URL(fileURLWithPath: "/Volumes"), title: "磁盘", kind: .volumes)
        roots = [favorites, recent, home, volumes]
    }

    func refreshDynamicNodes() {
        for node in roots where node.kind == .favorites || node.kind == .recent {
            node.children = node.loadChildren()
        }
    }

    func node(for url: URL) -> FolderNode? {
        func find(in nodes: [FolderNode]) -> FolderNode? {
            for node in nodes {
                if node.url.standardizedFileURL == url.standardizedFileURL { return node }
                if let children = node.children, let found = find(in: children) { return found }
            }
            return nil
        }
        return find(in: roots)
    }

    // MARK: NSOutlineViewDataSource

    func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
        guard let node = item as? FolderNode else { return roots.count }
        if node.children == nil { node.children = node.loadChildren() }
        return node.children?.count ?? 0
    }

    func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
        guard let node = item as? FolderNode else { return roots[index] }
        if node.children == nil { node.children = node.loadChildren() }
        return node.children?[index] ?? FolderNode(url: node.url)
    }

    func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
        (item as? FolderNode)?.isExpandable ?? false
    }

    func outlineView(_ outlineView: NSOutlineView, objectValueFor column: NSTableColumn?, byItem item: Any?) -> Any? {
        (item as? FolderNode)?.title
    }
}

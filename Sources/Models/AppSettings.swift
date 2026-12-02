import Foundation
import AppKit

/// 应用配置，全部落在 UserDefaults，等同于 FastStone 的 Settings 面板
final class AppSettings {
    static let shared = AppSettings()
    private let defaults = UserDefaults.standard

    enum Key: String {
        case thumbnailSize, showFolderTree, showInspector, showStatusBar
        case slideInterval, slideTransition, slideMusicPath, slideShuffle
        case favorites, recentFolders, sortMode, jpegQuality
        case magnifierRatio, magnifierSize, loopSlideshow, showFilenameInFullScreen
        case lastFolder
    }

    private func number(_ key: Key, fallback: Double) -> Double {
        let value = defaults.double(forKey: key.rawValue)
        return value == 0 ? fallback : value
    }

    private func flag(_ key: Key, fallback: Bool) -> Bool {
        guard defaults.object(forKey: key.rawValue) != nil else { return fallback }
        return defaults.bool(forKey: key.rawValue)
    }

    var thumbnailSize: CGFloat {
        get { CGFloat(number(.thumbnailSize, fallback: 120)).clamped(to: 48...320) }
        set { defaults.set(Double(newValue), forKey: Key.thumbnailSize.rawValue) }
    }

    var showFolderTree: Bool {
        get { flag(.showFolderTree, fallback: true) }
        set { defaults.set(newValue, forKey: Key.showFolderTree.rawValue) }
    }

    var showInspector: Bool {
        get { flag(.showInspector, fallback: true) }
        set { defaults.set(newValue, forKey: Key.showInspector.rawValue) }
    }

    var showStatusBar: Bool {
        get { flag(.showStatusBar, fallback: true) }
        set { defaults.set(newValue, forKey: Key.showStatusBar.rawValue) }
    }

    var slideInterval: Double {
        get { number(.slideInterval, fallback: 3) }
        set { defaults.set(newValue, forKey: Key.slideInterval.rawValue) }
    }

    var slideTransition: String {
        get { defaults.string(forKey: Key.slideTransition.rawValue) ?? "fade" }
        set { defaults.set(newValue, forKey: Key.slideTransition.rawValue) }
    }

    var slideMusicPath: String? {
        get { defaults.string(forKey: Key.slideMusicPath.rawValue) }
        set { defaults.set(newValue, forKey: Key.slideMusicPath.rawValue) }
    }

    var slideShuffle: Bool {
        get { flag(.slideShuffle, fallback: false) }
        set { defaults.set(newValue, forKey: Key.slideShuffle.rawValue) }
    }

    var loopSlideshow: Bool {
        get { flag(.loopSlideshow, fallback: true) }
        set { defaults.set(newValue, forKey: Key.loopSlideshow.rawValue) }
    }

    var jpegQuality: Double {
        get { number(.jpegQuality, fallback: 0.92) }
        set { defaults.set(newValue, forKey: Key.jpegQuality.rawValue) }
    }

    var magnifierRatio: CGFloat {
        get { CGFloat(number(.magnifierRatio, fallback: 3)) }
        set { defaults.set(Double(newValue), forKey: Key.magnifierRatio.rawValue) }
    }

    var magnifierSize: CGFloat {
        get { CGFloat(number(.magnifierSize, fallback: 180)) }
        set { defaults.set(Double(newValue), forKey: Key.magnifierSize.rawValue) }
    }

    var showFilenameInFullScreen: Bool {
        get { flag(.showFilenameInFullScreen, fallback: true) }
        set { defaults.set(newValue, forKey: Key.showFilenameInFullScreen.rawValue) }
    }

    var lastFolder: URL? {
        get { defaults.string(forKey: Key.lastFolder.rawValue).map(URL.init(fileURLWithPath:)) }
        set { defaults.set(newValue?.path, forKey: Key.lastFolder.rawValue) }
    }

    var favorites: [URL] {
        get { (defaults.stringArray(forKey: Key.favorites.rawValue) ?? []).map(URL.init(fileURLWithPath:)) }
        set { defaults.set(newValue.map(\.path), forKey: Key.favorites.rawValue) }
    }

    var recentFolders: [URL] {
        get { (defaults.stringArray(forKey: Key.recentFolders.rawValue) ?? []).map(URL.init(fileURLWithPath:)) }
        set { defaults.set(newValue.map(\.path), forKey: Key.recentFolders.rawValue) }
    }

    func addRecentFolder(_ url: URL) {
        var list = recentFolders.filter { $0 != url }
        list.insert(url, at: 0)
        recentFolders = Array(list.prefix(20))
    }

    func addFavorite(_ url: URL) {
        guard !favorites.contains(url) else { return }
        var list = favorites
        list.append(url)
        favorites = list
    }

    func removeFavorite(_ url: URL) {
        favorites = favorites.filter { $0 != url }
    }
}

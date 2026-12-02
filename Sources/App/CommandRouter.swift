import AppKit

/// 菜单与快捷键的统一转发器，模拟 FastStone 的全局按键行为
@objc final class CommandRouter: NSObject {
    static let shared = CommandRouter()
    weak var browser: BrowserViewController?
    private var keyMonitor: Any?

    func installKeyMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let window = NSApp.keyWindow else { return event }
            if window.windowController is ImageViewerWindowController { return event }
            if window is FullScreenWindow { return event }

            let chars = event.charactersIgnoringModifiers ?? ""
            let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if modifiers.contains(.command) || modifiers.contains(.option) { return event }

            switch chars {
            case " ": self.browser?.showViewer()
            case "\u{7F}": self.browser?.browserBack()
            case ARROW_RIGHT: self.browser?.browserNext()
            case ARROW_LEFT: self.browser?.browserPrevious()
            case "c": self.browser?.copyOrMoveToFolder(move: false)
            case "m": self.browser?.copyOrMoveToFolder(move: true)
            case "p": self.browser?.showCompare()
            case "B": self.browser?.showBatch()
            case "t": self.browser?.toggleFolderTree()
            case "i": self.browser?.toggleInspector()
            case "\r": self.browser?.showFullScreen()
            default: return event
            }
            return nil
        }
    }

    @objc func openFile() { browser?.openFiles() }
    @objc func openFolder() { browser?.openFolderPanel() }
    @objc func copyToFolder() { browser?.copyOrMoveToFolder(move: false) }
    @objc func moveToFolder() { browser?.copyOrMoveToFolder(move: true) }
    @objc func renameSelected() { browser?.renameSelected() }
    @objc func deleteSelected() { browser?.deleteSelected() }
    @objc func saveAs() { browser?.showViewer() }
    @objc func showViewer() { browser?.showViewer() }
    @objc func showFullScreen() { browser?.showFullScreen() }
    @objc func showSlideshow() { browser?.showSlideshow() }
    @objc func showCompare() { browser?.showCompare() }
    @objc func showBatch() { browser?.showBatch() }
    @objc func toggleFolderTree() { browser?.toggleFolderTree() }
    @objc func toggleInspector() { browser?.toggleInspector() }
    @objc func addFavorite() { browser?.addCurrentFolderToFavorites() }
    @objc func rotateLeft() { browser?.rotateSelected(degrees: -90) }
    @objc func rotateRight() { browser?.rotateSelected(degrees: 90) }
    @objc func flipHorizontal() { browser?.flipSelected(horizontal: true) }
    @objc func flipVertical() { browser?.flipSelected(horizontal: false) }
    @objc func cropSelected() { browser?.cropSelected() }
    @objc func resizeSelected() { browser?.resizeSelected() }
    @objc func showHistogram() { browser?.showHistogramForSelection() }
    @objc func setWallpaper() { browser?.setWallpaperForSelection() }
    private let undoManager = UndoManager()
    @objc func undo() { undoManager.undo() }
    @objc func redo() { undoManager.redo() }
}

private let ARROW_RIGHT = "\u{1F}"
private let ARROW_LEFT = "\u{1E}"

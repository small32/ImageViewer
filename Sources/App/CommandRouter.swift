import AppKit

/// 菜单与快捷键的统一转发器，模拟 FastStone 的全局按键行为
@objc final class CommandRouter: NSObject {
    static let shared = CommandRouter()
    weak var browser: BrowserViewController?
    private var keyMonitor: Any?

    func installKeyMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            // 只在主浏览窗口为前台时接管单键快捷键，避免抢走其它面板/输入框的按键
            guard let self, let browser = self.browser,
                  let window = browser.view.window, window == NSApp.keyWindow
            else { return event }
            if self.isEditingText(in: window) { return event }

            let chars = event.charactersIgnoringModifiers ?? ""
            let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if modifiers.contains(.command) || modifiers.contains(.option) { return event }

            switch chars {
            case " ": self.browser?.showViewer()
            case "\u{7F}": self.browser?.deleteSelected()
            case ARROW_RIGHT, "\u{F72D}": self.browser?.browserNext()
            case ARROW_LEFT, "\u{F72C}": self.browser?.browserPrevious()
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

    private func isEditingText(in window: NSWindow) -> Bool {
        guard let responder = window.firstResponder else { return false }
        if responder is NSTextView { return true }
        if let field = responder as? NSTextField { return field.isEditable }
        return false
    }

    /// 正在编辑文本时优先走文本动作，否则走图像动作
    private var activeTextView: NSTextView? {
        NSApp.keyWindow?.firstResponder as? NSTextView
    }

    @objc func copyAction() {
        if let text = activeTextView, text.selectedRange().length > 0 {
            text.copy(nil)
            return
        }
        browser?.copyOrMoveToFolder(move: false)
    }

    @objc func pasteAction() {
        activeTextView?.paste(nil)
    }

    @objc func selectAllAction() {
        if let text = activeTextView {
            text.selectAll(nil)
            return
        }
        browser?.selectAllItems()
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
    @objc func showSettings() { SettingsWindowController.show() }
    @objc func showHelp() { MainMenu.showHelp() }
    @objc func undo() { NSApp.sendAction(Selector(("undo:")), to: nil, from: nil) }
    @objc func redo() { NSApp.sendAction(Selector(("redo:")), to: nil, from: nil) }
}

private let ARROW_RIGHT = "\u{F703}"
private let ARROW_LEFT = "\u{F702}"

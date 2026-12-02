import AppKit

final class MainWindowController: NSWindowController {
    convenience init() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1240, height: 780),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.title = "ImageViewer"
        window.minSize = NSSize(width: 900, height: 600)
        window.setFrameAutosaveName("ImageViewerMainWindow")
        window.center()
        self.init(window: window)
        contentViewController = BrowserViewController()
    }
}

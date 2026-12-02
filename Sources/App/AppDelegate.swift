import AppKit

@main
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var mainWindowController: MainWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        MainMenu.install()
        let controller = MainWindowController()
        controller.showWindow(nil)
        mainWindowController = controller
        CommandRouter.shared.browser = controller.contentViewController as? BrowserViewController
        CommandRouter.shared.installKeyMonitor()
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func application(_ application: NSApplication, open urls: [URL]) {
        let items = urls.filter { ImageFormatInfo.isSupported($0) }.map(ImageItem.init)
        guard !items.isEmpty else { return }
        ImageViewerWindowController.show(items: items, index: 0)
    }
}

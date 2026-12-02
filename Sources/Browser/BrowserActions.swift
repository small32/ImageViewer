import AppKit

extension BrowserViewController {
    func browserBack() { thumbVC.navigate(-1) }
    func browserNext() { thumbVC.navigate(1) }
    func browserPrevious() { thumbVC.navigate(-1) }

    func addCurrentFolderToFavorites() {
        guard let folder = currentFolder else { return }
        AppSettings.shared.addFavorite(folder)
        folderVC.reload()
    }

    func renameSelected() {
        guard let item = thumbVC.selectedItems().first else { return }
        let alert = NSAlert()
        alert.messageText = "重命名"
        alert.addButton(withTitle: "确定")
        alert.addButton(withTitle: "取消")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
        field.stringValue = item.name
        alert.accessoryView = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let newName = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !newName.isEmpty, newName != item.name else { return }
        let target = item.url.deletingLastPathComponent().appendingPathComponent(newName)
        do {
            try FileManager.default.moveItem(at: item.url, to: target)
            ThumbnailCache.shared.invalidate(url: item.url)
            thumbVC.refresh()
        } catch { NSAlert(error: error).runModal() }
    }

    func rotateSelected(degrees: Int) {
        transformSelected { ImageProcessing.rotated($0, degrees: degrees) }
    }

    func flipSelected(horizontal: Bool) {
        transformSelected { ImageProcessing.flipped($0, horizontal: horizontal) }
    }

    private func transformSelected(_ transform: (NSImage) -> NSImage) {
        let items = thumbVC.selectedItems()
        guard !items.isEmpty else { return }
        for item in items {
            guard let image = ImageLoader.fullImage(for: item.url) else { continue }
            let output = transform(image)
            let ext = item.url.pathExtension.lowercased()
            let format: ExportFormat = ext == "png" ? .png : (ext == "tiff" || ext == "tif") ? .tiff : .jpeg
            let temp = item.url.deletingLastPathComponent()
                .appendingPathComponent(".\(UUID().uuidString).\(format.pathExtension)")
            do {
                try ImageProcessing.write(output, to: temp, format: format)
                _ = try FileManager.default.replaceItemAt(item.url, withItemAt: temp, backupItemName: nil,
                                                          resultingItemURL: nil)
                ThumbnailCache.shared.invalidate(url: item.url)
            } catch { NSAlert(error: error).runModal() }
        }
        thumbVC.refresh()
    }

    func cropSelected() {
        guard let item = thumbVC.selectedItems().first else { return }
        CropWindowController.show(item: item)
    }

    func resizeSelected() {
        let items = thumbVC.selectedItems()
        guard !items.isEmpty else { return }
        ResizeWindowController.show(items: items)
    }

    func showHistogramForSelection() {
        guard let item = thumbVC.selectedItems().first else { return }
        HistogramWindowController.show(url: item.url)
    }

    func setWallpaperForSelection() {
        guard let item = thumbVC.selectedItems().first else { return }
        guard let screen = NSScreen.main else { return }
        do {
            try NSWorkspace.shared.setDesktopImageURL(item.url, for: screen, options: [:])
        } catch { NSAlert(error: error).runModal() }
    }
}

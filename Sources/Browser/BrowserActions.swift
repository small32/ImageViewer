import AppKit

extension BrowserViewController {
    func browserBack() { thumbVC.navigate(-1) }
    func browserNext() { thumbVC.navigate(1) }
    func browserPrevious() { thumbVC.navigate(-1) }
    func selectAllItems() { thumbVC.selectAllItems() }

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
        var newName = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !newName.isEmpty, newName != item.name else { return }
        // 用户没写扩展名时补回原扩展名，避免改名后无法被识别为图片
        if (newName as NSString).pathExtension.isEmpty {
            newName += "." + item.url.pathExtension
        }
        let target = item.url.deletingLastPathComponent().appendingPathComponent(newName)
        if FileManager.default.fileExists(atPath: target.path) {
            let alert = NSAlert()
            alert.messageText = "已存在同名文件"
            alert.informativeText = target.lastPathComponent
            alert.runModal()
            return
        }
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
        var skipped: [String] = []
        for item in items {
            guard let image = ImageLoader.fullImage(for: item.url) else { continue }
            guard let type = ImageProcessing.writableTypeIdentifier(for: item.url) else {
                skipped.append(item.name)
                continue
            }
            let output = transform(image)
            let temp = item.url.deletingLastPathComponent()
                .appendingPathComponent(".\(UUID().uuidString).\(item.url.pathExtension)")
            do {
                // 保持原文件格式，避免把 JPEG 数据写进 .gif/.webp 等文件
                try ImageProcessing.write(output, to: temp, typeIdentifier: type)
                _ = try FileManager.default.replaceItemAt(item.url, withItemAt: temp, backupItemName: nil,
                                                          resultingItemURL: nil)
                ThumbnailCache.shared.invalidate(url: item.url)
            } catch {
                try? FileManager.default.removeItem(at: temp)
                NSAlert(error: error).runModal()
            }
        }
        if !skipped.isEmpty {
            let alert = NSAlert()
            alert.messageText = "以下格式不支持原地保存，已跳过："
            alert.informativeText = skipped.joined(separator: "\n")
            alert.runModal()
        }
        // 由 SIVFileChanged 统一触发缩略图刷新，避免重复加载
        NotificationCenter.default.post(name: .init("SIVFileChanged"), object: nil)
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

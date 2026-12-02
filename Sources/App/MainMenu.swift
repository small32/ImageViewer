import AppKit

/// 用代码构建菜单栏，结构与 FastStone 主菜单基本一致
enum MainMenu {
    private static let router = CommandRouter.shared

    static func install() {
        let main = NSMenu()

        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "关于 ImageViewer",
                        action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        let settingsItem = NSMenuItem(title: "设置…", action: #selector(CommandRouter.showSettings), keyEquivalent: ",")
        settingsItem.target = router
        appMenu.addItem(settingsItem)
        appMenu.addItem(.separator())
        let hide = NSMenuItem(title: "隐藏 ImageViewer", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        hide.target = NSApp
        appMenu.addItem(hide)
        let quit = NSMenuItem(title: "退出 ImageViewer", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        appMenu.addItem(quit)
        appMenuItem.submenu = appMenu
        main.addItem(appMenuItem)

        main.addItem(menu("文件", [
            item("打开文件…", "o", #selector(CommandRouter.openFile)),
            item("打开文件夹…", "O", #selector(CommandRouter.openFolder)),
            .separator(),
            item("复制文件到文件夹…", "c", #selector(CommandRouter.copyAction)),
            item("移动文件到文件夹…", "m", #selector(CommandRouter.moveToFolder)),
            item("重命名…", "r", #selector(CommandRouter.renameSelected)),
            item("移到废纸篓", "\u{8}", #selector(CommandRouter.deleteSelected)),
            .separator(),
            responderItem("关闭窗口", "w", #selector(NSWindow.performClose(_:))),
            .separator(),
            item("看图窗口", "\r", #selector(CommandRouter.showViewer))
        ]))

        main.addItem(menu("编辑", [
            item("撤销", "z", #selector(CommandRouter.undo)),
            item("重做", "y", #selector(CommandRouter.redo)),
            .separator(),
            item("复制", "c", #selector(CommandRouter.copyAction)),
            item("粘贴", "v", #selector(CommandRouter.pasteAction)),
            item("全选", "a", #selector(CommandRouter.selectAllAction)),
            .separator(),
            item("向左旋转", "L", #selector(CommandRouter.rotateLeft)),
            item("向右旋转", "R", #selector(CommandRouter.rotateRight)),
            item("水平翻转", "H", #selector(CommandRouter.flipHorizontal)),
            item("垂直翻转", "V", #selector(CommandRouter.flipVertical)),
            .separator(),
            item("裁剪", "x", #selector(CommandRouter.cropSelected)),
            item("调整大小…", "\u{13}", #selector(CommandRouter.resizeSelected))
        ]))

        main.addItem(menu("视图", [
            item("看图窗口", "2", #selector(CommandRouter.showViewer)),
            item("全屏浏览", "f", #selector(CommandRouter.showFullScreen)),
            item("幻灯片", "s", #selector(CommandRouter.showSlideshow)),
            .separator(),
            item("比较图像", "p", #selector(CommandRouter.showCompare)),
            .separator(),
            item("显示/隐藏文件夹树", "t", #selector(CommandRouter.toggleFolderTree)),
            item("显示/隐藏属性面板", "i", #selector(CommandRouter.toggleInspector))
        ]))

        main.addItem(menu("图像", [
            item("向左旋转", "L", #selector(CommandRouter.rotateLeft)),
            item("向右旋转", "R", #selector(CommandRouter.rotateRight)),
            item("水平翻转", "H", #selector(CommandRouter.flipHorizontal)),
            item("垂直翻转", "V", #selector(CommandRouter.flipVertical)),
            .separator(),
            item("裁剪", "x", #selector(CommandRouter.cropSelected)),
            item("调整大小/重采样…", "\u{13}", #selector(CommandRouter.resizeSelected)),
            .separator(),
            item("图像属性 / EXIF", "i", #selector(CommandRouter.toggleInspector)),
            item("直方图", "h", #selector(CommandRouter.showHistogram))
        ]))

        main.addItem(menu("工具", [
            item("批量转换 / 重命名…", "B", #selector(CommandRouter.showBatch)),
            .separator(),
            item("设为桌面壁纸", "w", #selector(CommandRouter.setWallpaper)),
            .separator(),
            item("设置…", ",", #selector(CommandRouter.showSettings))
        ]))

        main.addItem(menu("收藏夹", [
            item("添加到收藏夹", "d", #selector(CommandRouter.addFavorite))
        ]))

        let windowMenu = NSMenu(title: "窗口")
        let windowItem = NSMenuItem()
        windowItem.submenu = windowMenu
        main.addItem(windowItem)
        NSApp.windowsMenu = windowMenu
        windowMenu.addItem(withTitle: "最小化", action: #selector(NSWindow.miniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "缩放", action: #selector(NSWindow.zoom(_:)), keyEquivalent: "")
        windowMenu.addItem(.separator())
        windowMenu.addItem(withTitle: "全部置于顶层", action: #selector(NSApplication.arrangeInFront(_:)), keyEquivalent: "")

        let helpMenu = NSMenu(title: "帮助")
        let helpItem = NSMenuItem()
        helpItem.submenu = helpMenu
        main.addItem(helpItem)
        NSApp.helpMenu = helpMenu
        let helpItemEntry = NSMenuItem(title: "ImageViewer 帮助", action: #selector(CommandRouter.showHelp), keyEquivalent: "?")
        helpItemEntry.target = router
        helpMenu.addItem(helpItemEntry)

        NSApp.mainMenu = main
    }

    private static func menu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let menu = NSMenu(title: title)
        items.forEach { menu.addItem($0) }
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = menu
        return item
    }

    private static func item(_ title: String, _ key: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = router
        return item
    }

    /// 走响应链的菜单项（找到真正能处理该 selector 的对象，例如当前窗口）
    private static func responderItem(_ title: String, _ key: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = nil
        return item
    }

    static func showHelp() {
        let alert = NSAlert()
        alert.messageText = "ImageViewer"
        alert.informativeText = """
        原生 Swift / AppKit 图像浏览器。
        快捷键：空格/方向键翻页，1-9 指定缩放，A 实际大小，B 适合窗口，
        F/Enter 全屏，S 幻灯片，I 属性，L/R 旋转，X 裁剪，Ctrl+Z/Y 撤销重做。
        """
        alert.runModal()
    }
}

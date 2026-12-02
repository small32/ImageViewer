import AppKit

/// 设置窗口：幻灯片、缩略图、放大镜、输出质量
final class SettingsWindowController: NSWindowController {
    private let intervalField = NSTextField()
    private let transitionPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let shuffleCheck = NSButton(checkboxWithTitle: "随机播放", target: nil, action: nil)
    private let loopCheck = NSButton(checkboxWithTitle: "循环播放", target: nil, action: nil)
    private let musicLabel = NSTextField(labelWithString: "")
    private let thumbnailSlider = NSSlider(value: Double(AppSettings.shared.thumbnailSize),
                                           minValue: 48, maxValue: 320, target: nil, action: nil)
    private let qualitySlider = NSSlider(value: AppSettings.shared.jpegQuality,
                                         minValue: 0.1, maxValue: 1, target: nil, action: nil)
    private let magnifierSlider = NSSlider(value: Double(AppSettings.shared.magnifierRatio),
                                           minValue: 1.5, maxValue: 8, target: nil, action: nil)

    static func show() {
        let controller = SettingsWindowController()
        WindowRegistry.shared.retain(controller)
        controller.showWindow(nil)
    }

    private init() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 440),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "设置"
        window.center()
        super.init(window: window)
        buildUI()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func buildUI() {
        guard let root = window?.contentView else { return }
        let s = AppSettings.shared

        func label(_ text: String, _ y: CGFloat) {
            let l = NSTextField(labelWithString: text)
            l.frame = NSRect(x: 26, y: y, width: 110, height: 22)
            root.addSubview(l)
        }

        label("幻灯片间隔(秒)：", 380)
        intervalField.frame = NSRect(x: 150, y: 378, width: 80, height: 24)
        intervalField.stringValue = String(format: "%.1f", s.slideInterval)
        root.addSubview(intervalField)

        label("切换效果：", 340)
        transitionPopup.frame = NSRect(x: 150, y: 338, width: 180, height: 24)
        transitionPopup.addItems(withTitles: ["fade", "push", "reveal", "moveIn"])
        transitionPopup.selectItem(withTitle: s.slideTransition)
        root.addSubview(transitionPopup)

        shuffleCheck.frame = NSRect(x: 150, y: 306, width: 100, height: 22)
        shuffleCheck.state = s.slideShuffle ? .on : .off
        loopCheck.frame = NSRect(x: 260, y: 306, width: 100, height: 22)
        loopCheck.state = s.loopSlideshow ? .on : .off
        root.addSubview(shuffleCheck); root.addSubview(loopCheck)

        let music = NSButton(title: "选择背景音乐…", target: self, action: #selector(chooseMusic))
        music.frame = NSRect(x: 150, y: 272, width: 150, height: 26)
        root.addSubview(music)
        musicLabel.frame = NSRect(x: 306, y: 276, width: 190, height: 22)
        musicLabel.font = .systemFont(ofSize: 10)
        musicLabel.stringValue = s.slideMusicPath ?? ""
        root.addSubview(musicLabel)

        label("缩略图大小：", 222)
        thumbnailSlider.frame = NSRect(x: 150, y: 220, width: 250, height: 22)
        root.addSubview(thumbnailSlider)

        label("JPEG 质量：", 180)
        qualitySlider.frame = NSRect(x: 150, y: 178, width: 250, height: 22)
        root.addSubview(qualitySlider)

        label("放大镜倍率：", 138)
        magnifierSlider.frame = NSRect(x: 150, y: 136, width: 250, height: 22)
        root.addSubview(magnifierSlider)

        let save = NSButton(title: "保存", target: self, action: #selector(save))
        save.frame = NSRect(x: 370, y: 30, width: 110, height: 32)
        let cancel = NSButton(title: "取消", target: self, action: #selector(closeWindow))
        cancel.frame = NSRect(x: 250, y: 30, width: 100, height: 32)
        root.addSubview(save); root.addSubview(cancel)
    }

    @objc private func chooseMusic() {
        guard let window else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.audio]
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            self?.musicLabel.stringValue = url.path
        }
    }

    @objc private func save() {
        let s = AppSettings.shared
        // 间隔必须大于 0，否则 Timer 会变成忙循环
        s.slideInterval = max(0.5, Double(intervalField.stringValue) ?? 3)
        s.slideTransition = transitionPopup.titleOfSelectedItem ?? "fade"
        s.slideShuffle = shuffleCheck.state == .on
        s.loopSlideshow = loopCheck.state == .on
        s.slideMusicPath = musicLabel.stringValue.isEmpty ? nil : musicLabel.stringValue
        s.thumbnailSize = CGFloat(thumbnailSlider.intValue)
        s.jpegQuality = qualitySlider.doubleValue
        s.magnifierRatio = CGFloat(magnifierSlider.floatValue)
        NotificationCenter.default.post(name: .init("SIVSettingsChanged"), object: nil)
        close()
    }

    @objc private func closeWindow() { close() }
}

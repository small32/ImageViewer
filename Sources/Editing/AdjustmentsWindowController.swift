import AppKit

/// 亮度 / 对比度 / 饱和度 / 特效，实时预览
final class AdjustmentsWindowController: NSWindowController {
    private let original: NSImage?
    private let completion: (NSImage) -> Void
    private let preview = NSImageView()
    private let brightness = NSSlider(value: 0, minValue: -1, maxValue: 1, target: nil, action: #selector(changed))
    private let contrast = NSSlider(value: 1, minValue: 0, maxValue: 3, target: nil, action: #selector(changed))
    private let saturation = NSSlider(value: 1, minValue: 0, maxValue: 3, target: nil, action: #selector(changed))
    private let effect = NSPopUpButton(frame: .zero, pullsDown: false)

    static func show(image: NSImage?, completion: @escaping (NSImage) -> Void) {
        let controller = AdjustmentsWindowController(image: image, completion: completion)
        WindowRegistry.shared.retain(controller)
        controller.showWindow(nil)
    }

    private init(image: NSImage?, completion: @escaping (NSImage) -> Void) {
        self.original = image
        self.completion = completion
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 780, height: 620),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "颜色调整"
        window.center()
        super.init(window: window)
        buildUI()
        updatePreview()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func buildUI() {
        guard let root = window?.contentView else { return }
        preview.frame = NSRect(x: 20, y: 170, width: 740, height: 420)
        preview.imageScaling = .scaleProportionallyUpOrDown
        preview.wantsLayer = true
        preview.layer?.backgroundColor = NSColor.black.cgColor
        root.addSubview(preview)

        let labels = ["亮度", "对比度", "饱和度"]
        let sliders = [brightness, contrast, saturation]
        for (i, slider) in sliders.enumerated() {
            let label = NSTextField(labelWithString: labels[i])
            label.frame = NSRect(x: 20, y: 138 - i * 28, width: 60, height: 20)
            slider.frame = NSRect(x: 90, y: 134 - i * 28, width: 400, height: 22)
            slider.target = self
            root.addSubview(label)
            root.addSubview(slider)
        }

        effect.frame = NSRect(x: 510, y: 54, width: 150, height: 24)
        effect.addItems(withTitles: ColorEffect.allCases.map(\.rawValue))
        effect.target = self
        effect.action = #selector(changed)
        root.addSubview(effect)

        let reset = NSButton(title: "重置", target: self, action: #selector(reset))
        reset.frame = NSRect(x: 20, y: 20, width: 90, height: 30)
        let apply = NSButton(title: "应用", target: self, action: #selector(apply))
        apply.frame = NSRect(x: 660, y: 20, width: 100, height: 30)
        root.addSubview(reset)
        root.addSubview(apply)
    }

    private func currentEffect() -> ColorEffect {
        ColorEffect.allCases[effect.indexOfSelectedItem.clamped(to: 0...3)]
    }

    private func updatePreview() {
        guard let original else { return }
        preview.image = ImageProcessing.adjusted(original,
                                                 brightness: brightness.doubleValue,
                                                 contrast: contrast.doubleValue,
                                                 saturation: saturation.doubleValue,
                                                 effect: currentEffect())
    }

    @objc private func changed() { updatePreview() }

    @objc private func reset() {
        brightness.doubleValue = 0
        contrast.doubleValue = 1
        saturation.doubleValue = 1
        effect.selectItem(at: 0)
        updatePreview()
    }

    @objc private func apply() {
        guard let image = preview.image else { return }
        completion(image)
        close()
    }
}

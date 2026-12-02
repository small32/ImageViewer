import AppKit
import ImageIO
import UniformTypeIdentifiers

// MARK: - 通用扩展

/// SF Symbols 安全取图：旧版 macOS 缺少某个符号时回退到应用图标，避免崩溃
func symbolImage(_ name: String) -> NSImage {
    NSImage(systemSymbolName: name, accessibilityDescription: nil) ?? NSImage(named: .applicationIcon)!
}

/// 持有临时窗口的控制器。NSWindowController 不会被窗口强引用，
/// 局部变量释放后窗口会立即消失，因此统一登记、关闭时移除。
final class WindowRegistry {
    static let shared = WindowRegistry()
    private var controllers: [NSWindowController] = []
    private var tokens: [ObjectIdentifier: NSObjectProtocol] = [:]

    func retain(_ controller: NSWindowController) {
        controllers.append(controller)
        guard let window = controller.window else { return }
        let token = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification, object: window, queue: .main
        ) { [weak self, weak controller] _ in
            guard let self, let controller else { return }
            self.controllers.removeAll { $0 === controller }
            if let token = self.tokens.removeValue(forKey: ObjectIdentifier(controller)) {
                NotificationCenter.default.removeObserver(token)
            }
        }
        tokens[ObjectIdentifier(controller)] = token
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}

extension Collection {
    /// 越界安全取值，避免 indexPath 与数据源短暂不同步时崩溃
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

extension NSImage {
    /// 按最大边长等比缩放，返回新的位图副本
    func scaled(toMax maxSide: CGFloat) -> NSImage {
        let w = size.width, h = size.height
        let scale = min(1, maxSide / max(w, h))
        let target = NSSize(width: floor(w * scale), height: floor(h * scale))
        let result = NSImage(size: target)
        result.lockFocus()
        draw(in: NSRect(origin: .zero, size: target),
             from: NSRect(origin: .zero, size: size),
             operation: .sourceOver, fraction: 1)
        result.unlockFocus()
        return result
    }

    /// 从 CGImage 创建 NSImage
    convenience init(cgImage: CGImage) {
        self.init(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
    }

    var cgImageValue: CGImage? {
        var rect = NSRect(origin: .zero, size: size)
        return cgImage(forProposedRect: &rect, context: nil, hints: nil)
    }
}

extension URL {
    var displayName: String { deletingPathExtension().lastPathComponent }

    var fileSize: Int64 {
        (try? resourceValues(forKeys: [.fileSizeKey]).fileSize).flatMap { Int64($0) } ?? 0
    }

    func isDirectory() -> Bool {
        var value: ObjCBool = false
        FileManager.default.fileExists(atPath: path, isDirectory: &value)
        return value.boolValue
    }
}

extension FileManager {
    func sortedContents(of folder: URL, includeHidden: Bool = false) -> [URL] {
        guard let urls = try? contentsOfDirectory(at: folder,
                                                  includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey],
                                                  options: includeHidden ? [] : [.skipsHiddenFiles])
        else { return [] }
        return urls.sorted { $0.lastPathComponent.localizedCompare($1.lastPathComponent) == .orderedAscending }
    }

    func subfolders(of folder: URL) -> [URL] {
        sortedContents(of: folder).filter { $0.isDirectory() }
    }
}

// MARK: - 缩略图 / 原图加载

enum ImageLoader {
    /// 使用 ImageIO 生成缩略图，避免解码整张大图
    static func thumbnail(for url: URL, maxPixel: CGFloat, completion: @escaping (NSImage?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let image = thumbnailSync(for: url, maxPixel: maxPixel)
            DispatchQueue.main.async { completion(image) }
        }
    }

    static func thumbnailSync(for url: URL, maxPixel: CGFloat) -> NSImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(maxPixel),
            kCGImageSourceCreateThumbnailWithTransform: true
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return NSImage(cgImage: cg)
    }

    static func fullImage(for url: URL) -> NSImage? {
        NSImage(contentsOf: url)
    }

    static func cgImage(for url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}

// MARK: - 元数据

struct ImageMetadata {
    var pixelWidth: Int = 0
    var pixelHeight: Int = 0
    var fileSize: Int64 = 0
    var camera: String = ""
    var lens: String = ""
    var dateTaken: String = ""
    var iso: String = ""
    var aperture: String = ""
    var shutter: String = ""
    var focalLength: String = ""
    var orientation: Int = 0
    var comment: String = ""
    var rows: [(String, String)] = []

    static func read(from url: URL) -> ImageMetadata {
        var meta = ImageMetadata()
        meta.fileSize = url.fileSize

        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        else { return meta }

        meta.pixelWidth = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
        meta.pixelHeight = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
        meta.orientation = (props[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 0

        let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
        let tiff = props[kCGImagePropertyTIFFDictionary] as? [CFString: Any] ?? [:]
        let gps = props[kCGImagePropertyGPSDictionary] as? [CFString: Any] ?? [:]

        meta.camera = [tiff[kCGImagePropertyTIFFMake], tiff[kCGImagePropertyTIFFModel]]
            .compactMap { $0 as? String }.joined(separator: " ")
        meta.lens = exif[kCGImagePropertyExifLensModel] as? String ?? ""
        meta.dateTaken = exif[kCGImagePropertyExifDateTimeOriginal] as? String ?? ""
        let isoValues = (exif[kCGImagePropertyExifISOSpeedRatings] as? [NSNumber]) ?? []
        meta.iso = isoValues.first?.stringValue ?? ""
        meta.aperture = (exif[kCGImagePropertyExifFNumber] as? NSNumber).map { String(format: "f/%.1f", $0.doubleValue) } ?? ""
        meta.shutter = (exif[kCGImagePropertyExifExposureTime] as? NSNumber).map {
            $0.doubleValue < 1 ? String(format: "1/%.0f", 1 / $0.doubleValue) : String(format: "%.1fs", $0.doubleValue)
        } ?? ""
        meta.focalLength = (exif[kCGImagePropertyExifFocalLength] as? NSNumber).map { String(format: "%.0fmm", $0.doubleValue) } ?? ""

        if let jfif = props[kCGImagePropertyJFIFDictionary] as? [CFString: Any] {
            meta.comment = jfif[kCGImagePropertyJFIFComment] as? String ?? ""
        }
        if meta.comment.isEmpty {
            meta.comment = exif[kCGImagePropertyExifUserComment] as? String ?? ""
        }

        let pairs: [(String, Any?)] = [
            ("文件名", url.lastPathComponent), ("路径", url.path),
            ("尺寸", "\(meta.pixelWidth) × \(meta.pixelHeight)"),
            ("文件大小", ByteCountFormatter.string(fromByteCount: meta.fileSize, countStyle: .file)),
            ("相机", meta.camera), ("镜头", meta.lens),
            ("拍摄时间", meta.dateTaken), ("ISO", meta.iso),
            ("光圈", meta.aperture), ("快门", meta.shutter), ("焦距", meta.focalLength),
            ("方向", "\(meta.orientation)"),
            ("GPS 纬度", gps[kCGImagePropertyGPSLatitude] as? NSNumber),
            ("GPS 经度", gps[kCGImagePropertyGPSLongitude] as? NSNumber),
            ("注释", meta.comment)
        ]
        meta.rows = pairs.compactMap { key, value in
            guard let value else { return nil }
            let text: String
            if let number = value as? NSNumber { text = number.stringValue }
            else if let str = value as? String { text = str }
            else { text = "\(value)" }
            return text.isEmpty ? nil : (key, text)
        }
        return meta
    }
}

// MARK: - 图像格式

enum ImageFormatInfo {
    static let extensions: Set<String> = [
        "jpg", "jpeg", "png", "gif", "bmp", "tif", "tiff", "heic", "heif",
        "webp", "tga", "ico", "psd", "jp2", "cr2", "cr3", "nef", "arw", "dng", "rw2"
    ]

    static func isSupported(_ url: URL) -> Bool {
        extensions.contains(url.pathExtension.lowercased())
    }
}

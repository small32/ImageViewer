import AppKit
import CoreImage
import ImageIO
import UniformTypeIdentifiers

enum ResizeMode: String, CaseIterable {
    case fit = "等比适配"
    case fill = "等比填充"
    case exact = "精确尺寸"
}

enum ColorEffect: String, CaseIterable {
    case none = "原图"
    case grayscale = "灰度"
    case sepia = "怀旧"
    case negative = "负片"
}

enum ExportFormat: String, CaseIterable {
    case jpeg = "JPEG"
    case png = "PNG"
    case tiff = "TIFF"
    case heic = "HEIC"

    var utType: UTType {
        switch self {
        case .jpeg: return .jpeg
        case .png: return .png
        case .tiff: return .tiff
        case .heic: return .heic
        }
    }

    var pathExtension: String {
        switch self {
        case .jpeg: return "jpg"
        case .png: return "png"
        case .tiff: return "tiff"
        case .heic: return "heic"
        }
    }
}

enum ImageProcessing {
    static let ciContext = CIContext(options: nil)

    static func rotated(_ image: NSImage, degrees: Int) -> NSImage {
        let angle = ((degrees % 360) + 360) % 360
        let original = image.size
        let swap = angle == 90 || angle == 270
        let size = NSSize(width: swap ? original.height : original.width,
                          height: swap ? original.width : original.height)
        let output = NSImage(size: size)
        output.lockFocus()
        if let ctx = NSGraphicsContext.current?.cgContext {
            ctx.translateBy(x: size.width / 2, y: size.height / 2)
            ctx.rotate(by: CGFloat(angle) * .pi / 180)
            ctx.translateBy(x: -original.width / 2, y: -original.height / 2)
        }
        image.draw(in: NSRect(origin: .zero, size: original),
                   from: .zero, operation: .sourceOver, fraction: 1)
        output.unlockFocus()
        return output
    }

    static func flipped(_ image: NSImage, horizontal: Bool) -> NSImage {
        let size = image.size
        let output = NSImage(size: size)
        output.lockFocus()
        if let ctx = NSGraphicsContext.current?.cgContext {
            ctx.translateBy(x: horizontal ? size.width : 0, y: horizontal ? 0 : size.height)
            ctx.scaleBy(x: horizontal ? -1 : 1, y: horizontal ? 1 : -1)
        }
        image.draw(in: NSRect(origin: .zero, size: size),
                   from: .zero, operation: .sourceOver, fraction: 1)
        output.unlockFocus()
        return output
    }

    static func resized(_ image: NSImage, to target: NSSize, mode: ResizeMode) -> NSImage {
        let src = image.size
        var drawSize = target
        switch mode {
        case .fit:
            let s = min(target.width / src.width, target.height / src.height)
            drawSize = NSSize(width: src.width * s, height: src.height * s)
        case .fill:
            let s = max(target.width / src.width, target.height / src.height)
            drawSize = NSSize(width: src.width * s, height: src.height * s)
        case .exact:
            drawSize = target
        }
        let output = NSImage(size: target)
        output.lockFocus()
        let origin = NSPoint(x: (target.width - drawSize.width) / 2,
                             y: (target.height - drawSize.height) / 2)
        image.draw(in: NSRect(origin: origin, size: drawSize),
                   from: .zero, operation: .sourceOver, fraction: 1)
        output.unlockFocus()
        return output
    }

    static func cropped(_ image: NSImage, to rect: NSRect) -> NSImage {
        let output = NSImage(size: rect.size)
        output.lockFocus()
        image.draw(in: NSRect(x: -rect.origin.x, y: -rect.origin.y,
                              width: image.size.width, height: image.size.height),
                   from: .zero, operation: .sourceOver, fraction: 1)
        output.unlockFocus()
        return output
    }

    static func adjusted(_ image: NSImage,
                         brightness: Double = 0,
                         contrast: Double = 1,
                         saturation: Double = 1,
                         effect: ColorEffect = .none) -> NSImage {
        guard let cg = image.cgImageValue else { return image }
        var ci = CIImage(cgImage: cg)

        let controls = CIFilter(name: "CIColorControls")!
        controls.setValue(ci, forKey: kCIInputImageKey)
        controls.setValue(brightness, forKey: kCIInputBrightnessKey)
        controls.setValue(contrast, forKey: kCIInputContrastKey)
        controls.setValue(saturation, forKey: kCIInputSaturationKey)
        ci = controls.outputImage ?? ci

        switch effect {
        case .none: break
        case .grayscale:
            let f = CIFilter(name: "CIColorControls")!
            f.setValue(ci, forKey: kCIInputImageKey)
            f.setValue(0, forKey: kCIInputSaturationKey)
            ci = f.outputImage ?? ci
        case .sepia:
            let f = CIFilter(name: "CISepiaTone")!
            f.setValue(ci, forKey: kCIInputImageKey)
            f.setValue(0.8, forKey: kCIInputIntensityKey)
            ci = f.outputImage ?? ci
        case .negative:
            let f = CIFilter(name: "CIColorInvert")!
            f.setValue(ci, forKey: kCIInputImageKey)
            ci = f.outputImage ?? ci
        }

        guard let out = ciContext.createCGImage(ci, from: ci.extent) else { return image }
        return NSImage(cgImage: out)
    }

    static func write(_ image: NSImage, to url: URL, format: ExportFormat,
                      quality: Double = AppSettings.shared.jpegQuality) throws {
        guard let cg = image.cgImageValue else { throw NSError(domain: "ImageProcessing", code: 1) }
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL,
                                                                 format.utType.identifier as CFString, 1, nil)
        else { throw NSError(domain: "ImageProcessing", code: 2) }
        var properties: [CFString: Any] = [:]
        if format == .jpeg { properties[kCGImageDestinationLossyCompressionQuality] = quality }
        CGImageDestinationAddImage(destination, cg, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw NSError(domain: "ImageProcessing", code: 3) }
    }

    static func histogramData(for image: NSImage) -> (r: [Int], g: [Int], b: [Int]) {
        let buckets = 64
        var result = (Array(repeating: 0, count: buckets), Array(repeating: 0, count: buckets), Array(repeating: 0, count: buckets))
        guard let cg = image.cgImageValue else { return result }
        let ci = CIImage(cgImage: cg)
        let filter = CIFilter(name: "CIAreaHistogram")!
        filter.setValue(ci, forKey: kCIInputImageKey)
        filter.setValue(CIVector(cgRect: ci.extent), forKey: "inputExtent")
        filter.setValue(buckets, forKey: "inputCount")
        filter.setValue(1.0, forKey: "inputScale")
        guard let output = filter.outputImage,
              let pixel = ciContext.createCGImage(output, from: output.extent),
              let data = pixel.dataProvider?.data,
              let ptr = CFDataGetBytePtr(data) else { return result }
        for i in 0..<buckets {
            let offset = i * 16
            result.0[i] = Int(ptr[offset + 4])
            result.1[i] = Int(ptr[offset + 5])
            result.2[i] = Int(ptr[offset + 6])
        }
        return result
    }
}

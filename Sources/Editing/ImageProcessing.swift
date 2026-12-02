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

    /// 建立一块 RGBA8 位图上下文，尺寸一律按“像素”计算，避免 NSImage 的 point/dpi 换算造成降采样
    private static func bitmapContext(width: Int, height: Int) -> CGContext? {
        guard width > 0, height > 0 else { return nil }
        let ctx = CGContext(data: nil, width: width, height: height,
                            bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        ctx?.interpolationQuality = .high
        return ctx
    }

    static func rotated(_ image: NSImage, degrees: Int) -> NSImage {
        guard let cg = image.cgImageValue else { return image }
        let angle = ((degrees % 360) + 360) % 360
        guard angle != 0 else { return image }
        let swap = angle % 180 != 0
        let outW = swap ? cg.height : cg.width
        let outH = swap ? cg.width : cg.height
        guard let ctx = bitmapContext(width: outW, height: outH) else { return image }
        // CG 坐标 y 轴向上、正角度为逆时针；这里统一成“正数 = 顺时针”
        ctx.translateBy(x: CGFloat(outW) / 2, y: CGFloat(outH) / 2)
        ctx.rotate(by: -CGFloat(angle) * .pi / 180)
        ctx.draw(cg, in: CGRect(x: -CGFloat(cg.width) / 2, y: -CGFloat(cg.height) / 2,
                                width: CGFloat(cg.width), height: CGFloat(cg.height)))
        guard let out = ctx.makeImage() else { return image }
        return NSImage(cgImage: out)
    }

    static func flipped(_ image: NSImage, horizontal: Bool) -> NSImage {
        guard let cg = image.cgImageValue,
              let ctx = bitmapContext(width: cg.width, height: cg.height) else { return image }
        ctx.translateBy(x: horizontal ? CGFloat(cg.width) : 0, y: horizontal ? 0 : CGFloat(cg.height))
        ctx.scaleBy(x: horizontal ? -1 : 1, y: horizontal ? 1 : -1)
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        guard let out = ctx.makeImage() else { return image }
        return NSImage(cgImage: out)
    }

    static func resized(_ image: NSImage, to target: NSSize, mode: ResizeMode) -> NSImage {
        guard let cg = image.cgImageValue else { return image }
        let outW = Int(target.width.rounded()), outH = Int(target.height.rounded())
        guard outW > 0, outH > 0, let ctx = bitmapContext(width: outW, height: outH) else { return image }
        // 无 alpha 的源图铺白底，避免 JPEG 输出出现黑边；带透明通道的保持透明
        let hasAlpha = cg.alphaInfo == .premultipliedLast || cg.alphaInfo == .premultipliedFirst
            || cg.alphaInfo == .last || cg.alphaInfo == .first
        if !hasAlpha {
            ctx.setFillColor(CGColor(gray: 1, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: outW, height: outH))
        }

        let srcW = CGFloat(cg.width), srcH = CGFloat(cg.height)
        var drawW = CGFloat(outW), drawH = CGFloat(outH)
        switch mode {
        case .fit:
            let s = min(CGFloat(outW) / srcW, CGFloat(outH) / srcH)
            drawW = srcW * s; drawH = srcH * s
        case .fill:
            let s = max(CGFloat(outW) / srcW, CGFloat(outH) / srcH)
            drawW = srcW * s; drawH = srcH * s
        case .exact:
            break
        }
        ctx.draw(cg, in: CGRect(x: (CGFloat(outW) - drawW) / 2, y: (CGFloat(outH) - drawH) / 2,
                                width: drawW, height: drawH))
        guard let out = ctx.makeImage() else { return image }
        return NSImage(cgImage: out)
    }

    /// rect 使用“图片坐标”（原点左下，与视图一致），内部换算成像素后裁切
    static func cropped(_ image: NSImage, to rect: NSRect) -> NSImage {
        guard let cg = image.cgImageValue else { return image }
        let scaleX = CGFloat(cg.width) / max(1, image.size.width)
        let scaleY = CGFloat(cg.height) / max(1, image.size.height)
        let pixelRect = CGRect(x: rect.minX * scaleX, y: rect.minY * scaleY,
                               width: rect.width * scaleX, height: rect.height * scaleY)
            .intersection(CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        guard pixelRect.width >= 1, pixelRect.height >= 1 else { return image }
        // CGImage 裁切原点在左上，需要翻转 y；integral 之后要再夹紧，否则可能越界导致裁切失败
        var cropRect = CGRect(x: pixelRect.minX,
                              y: CGFloat(cg.height) - pixelRect.maxY,
                              width: pixelRect.width,
                              height: pixelRect.height).integral
        cropRect = cropRect.intersection(CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        guard cropRect.width >= 1, cropRect.height >= 1,
              let out = cg.cropping(to: cropRect) else { return image }
        return NSImage(cgImage: out)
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
        try write(image, to: url, typeIdentifier: format.utType.identifier as CFString, quality: quality)
    }

    static func write(_ image: NSImage, to url: URL, typeIdentifier: CFString,
                      quality: Double = AppSettings.shared.jpegQuality) throws {
        guard let cg = image.cgImageValue else { throw NSError(domain: "ImageProcessing", code: 1) }
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, typeIdentifier, 1, nil)
        else { throw NSError(domain: "ImageProcessing", code: 2) }
        var properties: [CFString: Any] = [:]
        if (typeIdentifier as String) == UTType.jpeg.identifier {
            properties[kCGImageDestinationLossyCompressionQuality] = quality
        }
        CGImageDestinationAddImage(destination, cg, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw NSError(domain: "ImageProcessing", code: 3) }
    }

    /// 原文件扩展名对应的、系统确实可写的类型；不可写时返回 nil，避免把 JPEG 字节写进 .gif/.webp
    static func writableTypeIdentifier(for url: URL) -> CFString? {
        guard let type = UTType(filenameExtension: url.pathExtension.lowercased()) else { return nil }
        let supported = CGImageDestinationCopyTypeIdentifiers() as? [String] ?? []
        guard supported.contains(type.identifier) else { return nil }
        return type.identifier as CFString
    }

    static func histogramData(for image: NSImage) -> (r: [Int], g: [Int], b: [Int]) {
        let buckets = 64
        var r = [Int](repeating: 0, count: buckets)
        var g = [Int](repeating: 0, count: buckets)
        var b = [Int](repeating: 0, count: buckets)
        guard let cg = image.cgImageValue else { return (r, g, b) }

        // 缩到 512 长边再统计，既够精确也不会因为千万像素卡住主线程
        let scale = min(1, 512 / CGFloat(max(cg.width, cg.height)))
        let w = max(1, Int(CGFloat(cg.width) * scale))
        let h = max(1, Int(CGFloat(cg.height) * scale))
        var pixels = [UInt8](repeating: 0, count: w * h * 4)

        pixels.withUnsafeMutableBytes { buffer in
            guard let base = buffer.baseAddress,
                  let ctx = CGContext(data: base, width: w, height: h,
                                      bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return }
            ctx.interpolationQuality = .low
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        }

        let step = 256 / buckets
        for i in stride(from: 0, to: pixels.count, by: 4) {
            r[Int(pixels[i]) / step] += 1
            g[Int(pixels[i + 1]) / step] += 1
            b[Int(pixels[i + 2]) / step] += 1
        }
        return (r, g, b)
    }
}

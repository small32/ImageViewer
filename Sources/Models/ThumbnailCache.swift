import AppKit

/// 缩略图内存缓存。FastStone 使用数据库缓存，这里用 NSCache + 磁盘生成缓存
final class ThumbnailCache {
    static let shared = ThumbnailCache()

    private let memory = NSCache<NSString, NSImage>()
    private var inFlight: [String: [((NSImage?) -> Void)]] = [:]
    private let lock = NSLock()

    init() {
        memory.countLimit = 800
        memory.totalCostLimit = 80 * 1024 * 1024
    }

    func cachedImage(for url: URL, size: CGFloat) -> NSImage? {
        memory.object(forKey: key(url, size) as NSString)
    }

    func thumbnail(for url: URL, size: CGFloat, completion: @escaping (NSImage?) -> Void) {
        let k = key(url, size)
        if let image = memory.object(forKey: k as NSString) {
            completion(image)
            return
        }

        lock.lock()
        if var waiters = inFlight[k] {
            waiters.append(completion)
            inFlight[k] = waiters
            lock.unlock()
            return
        }
        inFlight[k] = [completion]
        lock.unlock()

        ImageLoader.thumbnail(for: url, maxPixel: size * 2) { [weak self] image in
            guard let self else { return }
            if let image { self.memory.setObject(image, forKey: k as NSString, cost: Int(size * size * 4)) }
            self.lock.lock()
            let waiters = self.inFlight.removeValue(forKey: k) ?? []
            self.lock.unlock()
            waiters.forEach { $0(image) }
        }
    }

    func invalidate(url: URL) {
        for size in [CGFloat(48), 80, 120, 160, 200, 320] {
            memory.removeObject(forKey: key(url, size) as NSString)
        }
    }

    private func key(_ url: URL, _ size: CGFloat) -> String {
        "\(url.path)#\(Int(size))"
    }
}

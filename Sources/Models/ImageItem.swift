import Foundation

struct ImageItem: Hashable, Identifiable {
    let url: URL
    var id: URL { url }
    var name: String { url.lastPathComponent }
    var isVideo: Bool { ["mp4", "mov", "m4v", "avi", "mkv"].contains(url.pathExtension.lowercased()) }
}

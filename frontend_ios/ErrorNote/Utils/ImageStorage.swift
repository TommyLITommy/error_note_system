import Foundation

/// 本地图片存储，对应 Android ImageStorage（HTML 中引用 img_xxx.jpg）
enum ImageStorage {
    static func imagesDirectory() -> URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("local-images", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func webViewBaseURL() -> URL {
        imagesDirectory()
    }

    static func resolveFile(_ fileName: String) -> URL? {
        guard !fileName.contains(".."), !fileName.contains("/") else { return nil }
        let url = imagesDirectory().appendingPathComponent(fileName)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }
}

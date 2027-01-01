import AppKit
import QuickLookThumbnailing

enum FilePreview {
    @MainActor static func thumbnail(for url: URL, side: CGFloat) async -> NSImage? {
        let request = QLThumbnailGenerator.Request(
            fileAt: url, size: CGSize(width: side, height: side),
            scale: NSScreen.main?.backingScaleFactor ?? 1, representationTypes: .thumbnail
        )
        let image: CGImage? = await withCheckedContinuation { continuation in
            QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { @Sendable representation, _ in
                continuation.resume(returning: representation?.cgImage)
            }
        }
        return image.map { NSImage(cgImage: $0, size: .zero) }
    }

    static func size(of url: URL) async -> String {
        await Task.detached { byteCount(of: url).formatted(.byteCount(style: .file)) }.value
    }

    private static func byteCount(of url: URL) -> Int64 {
        let inside = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey])
        let files = [url] + (inside?.compactMap { $0 as? URL } ?? [])
        return files.reduce(0) { total, file in
            let values = try? file.resourceValues(forKeys: [.fileSizeKey])
            return total + Int64(values?.fileSize ?? 0)
        }
    }
}

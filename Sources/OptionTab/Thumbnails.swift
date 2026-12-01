import AppKit
import ScreenCaptureKit

/// Keeps the last captured preview per window so the switcher can show something instantly
/// (and for minimized windows, which cannot be captured) while fresh captures arrive.
final class ThumbnailCache {
    private var images: [CGWindowID: NSImage] = [:]

    func cached(for ids: [CGWindowID]) -> [CGWindowID: NSImage] {
        let live = Set(ids)
        images = images.filter { live.contains($0.key) }
        return images
    }

    func refresh(_ ids: Set<CGWindowID>, maxPixelSize: CGSize, onImage: @escaping (CGWindowID, NSImage) -> Void) {
        guard !ids.isEmpty else { return }
        Task {
            let content: SCShareableContent
            do {
                content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            } catch {
                log.error("shareable content failed: \(error.localizedDescription, privacy: .public)")
                return
            }
            let matched = content.windows.filter { ids.contains($0.windowID) }
            log.notice("capturing \(matched.count) of \(ids.count) windows")
            for window in matched {
                Task {
                    let image: NSImage
                    do {
                        image = try await Self.capture(window, maxPixelSize: maxPixelSize)
                    } catch {
                        log.error("capture \(window.windowID) failed: \(error.localizedDescription, privacy: .public)")
                        return
                    }
                    await MainActor.run {
                        self.images[window.windowID] = image
                        onImage(window.windowID, image)
                    }
                }
            }
        }
    }

    private static func capture(_ window: SCWindow, maxPixelSize: CGSize) async throws -> NSImage {
        let filter = SCContentFilter(desktopIndependentWindow: window)
        let pixelWidth = window.frame.width * CGFloat(filter.pointPixelScale)
        let pixelHeight = window.frame.height * CGFloat(filter.pointPixelScale)
        let scale = min(1, maxPixelSize.width / pixelWidth, maxPixelSize.height / pixelHeight)

        let config = SCStreamConfiguration()
        config.width = max(1, Int(pixelWidth * scale))
        config.height = max(1, Int(pixelHeight * scale))
        config.showsCursor = false

        let cgImage = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        return NSImage(cgImage: cgImage, size: window.frame.size)
    }
}

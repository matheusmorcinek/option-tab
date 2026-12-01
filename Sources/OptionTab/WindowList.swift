import AppKit
import ApplicationServices

struct WindowItem: Identifiable {
    let id: CGWindowID
    let element: AXUIElement
    let app: NSRunningApplication
    let title: String
    let isMinimized: Bool
    let isOnScreen: Bool

    var displayTitle: String { title.isEmpty ? (app.localizedName ?? "") : title }
    var appIcon: NSImage { app.icon ?? NSWorkspace.shared.icon(for: .applicationBundle) }
}

// Private but long-stable HIServices call; the only way to map an AX window to its CGWindowID.
@_silgen_name("_AXUIElementGetWindow")
private func _AXUIElementGetWindow(_ element: AXUIElement, _ id: UnsafeMutablePointer<CGWindowID>) -> AXError

extension AXUIElement {
    func attribute<T>(_ name: String) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(self, name as CFString, &value) == .success else { return nil }
        return value as? T
    }
}

enum WindowList {
    /// Standard windows of regular apps on the current Space (including minimized windows and
    /// windows of hidden apps), ordered front to back like the Windows switcher.
    static func current() -> [WindowItem] {
        let zOrder = onScreenZOrder()
        let ownPID = ProcessInfo.processInfo.processIdentifier
        var items: [WindowItem] = []

        for app in NSWorkspace.shared.runningApplications
        where app.activationPolicy == .regular && app.processIdentifier != ownPID {
            let axApp = AXUIElementCreateApplication(app.processIdentifier)
            // A hung app must not freeze the switcher.
            AXUIElementSetMessagingTimeout(axApp, 0.25)
            guard let windows: [AXUIElement] = axApp.attribute(kAXWindowsAttribute) else { continue }

            for window in windows {
                var id: CGWindowID = 0
                guard _AXUIElementGetWindow(window, &id) == .success, id != 0 else { continue }
                guard (window.attribute(kAXSubroleAttribute) as String?) == kAXStandardWindowSubrole else { continue }
                items.append(WindowItem(
                    id: id,
                    element: window,
                    app: app,
                    title: window.attribute(kAXTitleAttribute) ?? "",
                    isMinimized: window.attribute(kAXMinimizedAttribute) ?? false,
                    isOnScreen: zOrder[id] != nil
                ))
            }
        }

        return items.enumerated()
            .sorted { lhs, rhs in
                let l = zOrder[lhs.element.id] ?? Int.max
                let r = zOrder[rhs.element.id] ?? Int.max
                return l != r ? l < r : lhs.offset < rhs.offset
            }
            .map(\.element)
    }

    private static func onScreenZOrder() -> [CGWindowID: Int] {
        let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] ?? []
        var order: [CGWindowID: Int] = [:]
        for (index, window) in info.enumerated() {
            if let id = window[kCGWindowNumber as String] as? CGWindowID { order[id] = index }
        }
        return order
    }
}

import AppKit

enum WindowFocus {
    static func focus(_ item: WindowItem) {
        let window = item.element
        if item.app.isHidden { item.app.unhide() }
        if item.isMinimized {
            AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        }
        let main = AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
        let raise = AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        let activated = item.app.activate()
        log.notice("focus '\(item.displayTitle)' main=\(main.rawValue) raise=\(raise.rawValue) activate=\(activated)")
    }
}

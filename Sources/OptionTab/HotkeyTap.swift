import AppKit

enum HotkeyEvent {
    case start(backward: Bool)
    case next
    case previous
    case up
    case down
    case commit
    case cancel
}

private enum KeyCode {
    static let tab: Int64 = 48
    static let escape: Int64 = 53
    static let returnKey: Int64 = 36
    static let left: Int64 = 123
    static let right: Int64 = 124
    static let down: Int64 = 125
    static let up: Int64 = 126
}

/// Intercepts Option+Tab system-wide. While a switch session is active, every key event is
/// swallowed so nothing leaks into the frontmost app; releasing Option commits the selection.
final class HotkeyTap {
    private let onEvent: (HotkeyEvent) -> Void
    private var tap: CFMachPort?
    private var switching = false

    init?(onEvent: @escaping (HotkeyEvent) -> Void) {
        self.onEvent = onEvent
        let mask = (1 << CGEventType.keyDown.rawValue)
            | (1 << CGEventType.keyUp.rawValue)
            | (1 << CGEventType.flagsChanged.rawValue)
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: { _, type, event, refcon in
                let me = Unmanaged<HotkeyTap>.fromOpaque(refcon!).takeUnretainedValue()
                return me.handle(type: type, event: event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return nil }
        self.tap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    func endSession() {
        switching = false
    }

    private func emit(_ event: HotkeyEvent) {
        // Keep the tap callback fast; the system disables taps that block.
        DispatchQueue.main.async { self.onEvent(event) }
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return pass

        case .flagsChanged:
            if switching && !event.flags.contains(.maskAlternate) {
                switching = false
                emit(.commit)
            }
            return pass

        case .keyDown, .keyUp:
            let key = event.getIntegerValueField(.keyboardEventKeycode)
            let flags = event.flags
            let shift = flags.contains(.maskShift)

            if !switching {
                let optionOnly = flags.contains(.maskAlternate)
                    && !flags.contains(.maskCommand)
                    && !flags.contains(.maskControl)
                guard type == .keyDown, key == KeyCode.tab, optionOnly else { return pass }
                switching = true
                emit(.start(backward: shift))
                return nil
            }

            if type == .keyDown {
                switch key {
                case KeyCode.tab: emit(shift ? .previous : .next)
                case KeyCode.right: emit(.next)
                case KeyCode.left: emit(.previous)
                case KeyCode.up: emit(.up)
                case KeyCode.down: emit(.down)
                case KeyCode.escape:
                    switching = false
                    emit(.cancel)
                case KeyCode.returnKey:
                    switching = false
                    emit(.commit)
                default: break
                }
            }
            return nil

        default:
            return pass
        }
    }
}

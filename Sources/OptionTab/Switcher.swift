import AppKit

final class SwitcherModel: ObservableObject {
    @Published var items: [WindowItem] = []
    @Published var selected = 0
    @Published var thumbnails: [CGWindowID: NSImage] = [:]
    var layout = SwitcherLayout(columns: 1, thumbSize: .zero)

    func move(_ delta: Int) {
        guard !items.isEmpty else { return }
        selected = (selected + delta + items.count) % items.count
    }

    /// Moves to the same column in the adjacent row, wrapping around; lands on the last item
    /// when the target row is shorter.
    func moveRow(_ delta: Int) {
        guard !items.isEmpty else { return }
        let columns = layout.columns
        let rows = (items.count + columns - 1) / columns
        guard rows > 1 else { return }
        let row = (selected / columns + delta + rows) % rows
        selected = min(row * columns + selected % columns, items.count - 1)
    }
}

final class Switcher {
    var endSession: (() -> Void)?

    private let model = SwitcherModel()
    private let thumbnails = ThumbnailCache()
    private lazy var panel = SwitcherPanel(model: model) { [weak self] index in self?.pick(index) }
    private var pendingShow: DispatchWorkItem?

    func handle(_ event: HotkeyEvent) {
        switch event {
        case .start(let backward): start(backward: backward)
        case .next: model.move(1)
        case .previous: model.move(-1)
        case .up: model.moveRow(-1)
        case .down: model.moveRow(1)
        case .commit: commit()
        case .cancel: hide()
        }
    }

    private func start(backward: Bool) {
        let started = Date()
        let items = WindowList.current()
        log.notice("start: \(items.count) windows in \(Int(Date().timeIntervalSince(started) * 1000))ms, screen recording: \(CGPreflightScreenCaptureAccess())")
        guard !items.isEmpty else {
            endSession?()
            return
        }
        model.items = items
        model.layout = panel.layout(for: items.count)
        model.thumbnails = thumbnails.cached(for: items.map(\.id))

        // If the frontmost app has no window in the list, the first item is not "current",
        // so a single Option+Tab should land on it instead of skipping it.
        let frontPID = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let firstIsCurrent = items[0].app.processIdentifier == frontPID && !items[0].isMinimized
        if backward {
            model.selected = items.count - 1
        } else {
            model.selected = firstIsCurrent && items.count > 1 ? 1 : 0
        }

        // A quick Option+Tab tap switches without flashing the panel, like on Windows.
        let show = DispatchWorkItem { [weak self] in self?.panel.present() }
        pendingShow = show
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: show)

        let onScreen = Set(items.filter(\.isOnScreen).map(\.id))
        thumbnails.refresh(onScreen, maxPixelSize: CGSize(width: 640, height: 400)) { [weak self] id, image in
            self?.model.thumbnails[id] = image
        }
    }

    private func pick(_ index: Int) {
        guard model.items.indices.contains(index) else { return }
        model.selected = index
        endSession?()
        commit()
    }

    private func commit() {
        let target = model.items.indices.contains(model.selected) ? model.items[model.selected] : nil
        hide()
        if let target { WindowFocus.focus(target) }
    }

    private func hide() {
        pendingShow?.cancel()
        pendingShow = nil
        panel.orderOut(nil)
    }
}

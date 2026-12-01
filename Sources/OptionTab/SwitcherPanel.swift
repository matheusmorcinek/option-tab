import AppKit
import SwiftUI

struct SwitcherLayout {
    static let spacing: CGFloat = 8
    static let cellPadding: CGFloat = 8
    static let outerPadding: CGFloat = 16
    static let titleHeight: CGFloat = 16
    static let titleGap: CGFloat = 6

    var columns: Int
    var thumbSize: CGSize

    /// Largest thumbnail size whose grid still fits comfortably on the screen.
    static func fit(count: Int, in area: CGSize) -> SwitcherLayout {
        let maxWidth = area.width * 0.9 - 2 * outerPadding
        let maxHeight = area.height * 0.85 - 2 * outerPadding
        var thumbWidth: CGFloat = 240
        while true {
            let thumbHeight = (thumbWidth * 0.625).rounded()
            let cellWidth = thumbWidth + 2 * cellPadding
            let cellHeight = thumbHeight + titleGap + titleHeight + 2 * cellPadding
            let columns = max(1, min(count, Int((maxWidth + spacing) / (cellWidth + spacing))))
            let rows = (count + columns - 1) / columns
            let height = CGFloat(rows) * cellHeight + CGFloat(rows - 1) * spacing
            if height <= maxHeight || thumbWidth <= 80 {
                return SwitcherLayout(columns: columns, thumbSize: CGSize(width: thumbWidth, height: thumbHeight))
            }
            thumbWidth -= 20
        }
    }
}

final class SwitcherPanel: NSPanel {
    private let model: SwitcherModel
    private let onPick: (Int) -> Void
    private let hosting = ClickThroughHostingView(rootView: AnyView(EmptyView()))

    init(model: SwitcherModel, onPick: @escaping (Int) -> Void) {
        self.model = model
        self.onPick = onPick
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isFloatingPanel = true
        level = .popUpMenu
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]

        let background = NSVisualEffectView()
        background.material = .hudWindow
        background.blendingMode = .behindWindow
        background.state = .active
        background.maskImage = Self.roundedMask(radius: 16)
        hosting.translatesAutoresizingMaskIntoConstraints = false
        background.addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.leadingAnchor.constraint(equalTo: background.leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: background.trailingAnchor),
            hosting.topAnchor.constraint(equalTo: background.topAnchor),
            hosting.bottomAnchor.constraint(equalTo: background.bottomAnchor),
        ])
        contentView = background
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func layout(for count: Int) -> SwitcherLayout {
        SwitcherLayout.fit(count: count, in: Self.targetScreen()?.visibleFrame.size ?? CGSize(width: 1440, height: 900))
    }

    func present() {
        guard let screen = Self.targetScreen() else { return }
        let area = screen.visibleFrame
        hosting.rootView = AnyView(SwitcherView(model: model, layout: model.layout, onPick: onPick))

        let size = hosting.fittingSize
        setFrame(NSRect(x: (area.midX - size.width / 2).rounded(),
                        y: (area.midY - size.height / 2).rounded(),
                        width: size.width,
                        height: size.height),
                 display: true)
        orderFrontRegardless()
        invalidateShadow()
    }

    private static func targetScreen() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
    }

    private static func roundedMask(radius: CGFloat) -> NSImage {
        let edge = radius * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }
}

/// The panel never becomes key, so clicks must be accepted on the first mouse down.
private final class ClickThroughHostingView: NSHostingView<AnyView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

private struct SwitcherView: View {
    @ObservedObject var model: SwitcherModel
    let layout: SwitcherLayout
    let onPick: (Int) -> Void

    var body: some View {
        let count = model.items.count
        let rows = stride(from: 0, to: count, by: layout.columns).map { Array($0..<min($0 + layout.columns, count)) }
        VStack(spacing: SwitcherLayout.spacing) {
            ForEach(rows, id: \.first) { row in
                HStack(spacing: SwitcherLayout.spacing) {
                    ForEach(row, id: \.self) { index in
                        let item = model.items[index]
                        WindowCell(item: item,
                                   thumbnail: model.thumbnails[item.id],
                                   selected: index == model.selected,
                                   thumbSize: layout.thumbSize)
                            .onTapGesture { onPick(index) }
                    }
                }
            }
        }
        .padding(SwitcherLayout.outerPadding)
    }
}

private struct WindowCell: View {
    let item: WindowItem
    let thumbnail: NSImage?
    let selected: Bool
    let thumbSize: CGSize

    var body: some View {
        VStack(spacing: SwitcherLayout.titleGap) {
            Group {
                if let thumbnail {
                    Image(nsImage: thumbnail)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
                } else {
                    let side = min(64, thumbSize.height * 0.5)
                    Image(nsImage: item.appIcon)
                        .resizable()
                        .frame(width: side, height: side)
                }
            }
            .frame(width: thumbSize.width, height: thumbSize.height)

            HStack(spacing: 6) {
                Image(nsImage: item.appIcon)
                    .resizable()
                    .frame(width: 16, height: 16)
                Text(item.displayTitle)
                    .font(.system(size: 12, weight: selected ? .semibold : .regular))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(width: thumbSize.width, height: SwitcherLayout.titleHeight, alignment: .leading)
        }
        .padding(SwitcherLayout.cellPadding)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(selected ? Color.primary.opacity(0.14) : .clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(selected ? Color.accentColor : .clear, lineWidth: 2)
        )
        .contentShape(Rectangle())
    }
}

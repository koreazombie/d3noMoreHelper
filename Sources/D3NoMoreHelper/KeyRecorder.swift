import AppKit
import HelperCore
import SwiftUI

/// A keycap. Click it, then press a key or extra mouse button to record it; Esc
/// clears, and a second click cancels. Left and right click come from the menu.
struct KeyRecorder: NSViewRepresentable {
    @Binding var key: InputKey?
    var label: String
    /// Left and right buttons make sense as repeated keys, not as triggers.
    var allowsPrimaryButtons = false
    var isConflicting = false
    var isDimmed = false
    var size = CGSize(width: 76, height: 34)

    func makeNSView(context: Context) -> RecorderView { RecorderView() }

    func updateNSView(_ view: RecorderView, context: Context) {
        view.key = key
        view.allowsPrimaryButtons = allowsPrimaryButtons
        view.isConflicting = isConflicting
        view.isDimmed = isDimmed
        view.onChange = { key = $0 }
        view.setAccessibilityLabel(label)
        view.toolTip = isConflicting ? L("다른 기능과 겹치는 키입니다.", "This key is also used elsewhere.") : nil
        view.needsDisplay = true
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: RecorderView, context: Context) -> CGSize? {
        size
    }
}

final class RecorderView: NSView {
    var key: InputKey?
    var allowsPrimaryButtons = false
    var isConflicting = false
    var isDimmed = false
    var onChange: (InputKey?) -> Void = { _ in }

    private var isRecording: Bool { window?.firstResponder === self }

    override var acceptsFirstResponder: Bool { true }
    // Recording starts only on a click, never by tabbing in or when the window opens.
    override var canBecomeKeyView: Bool { false }
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .button }
    override func accessibilityValue() -> Any? { key?.displayName ?? "" }
    override func accessibilityPerformPress() -> Bool { toggleRecording() }

    override func becomeFirstResponder() -> Bool {
        needsDisplay = true
        return true
    }
    override func resignFirstResponder() -> Bool {
        needsDisplay = true
        return true
    }

    override func keyDown(with event: NSEvent) {
        if event.isARepeat { return }
        record(event.keyCode == 0x35 ? nil : .key(event.keyCode))
    }

    override func flagsChanged(with event: NSEvent) {
        if let change = InputMonitor.changes(in: event).first, change.isDown { record(change.key) }
    }

    override func mouseDown(with event: NSEvent) { toggleRecording() }

    @discardableResult
    private func toggleRecording() -> Bool {
        window?.makeFirstResponder(isRecording ? nil : self) ?? false
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard allowsPrimaryButtons else { return nil }
        let menu = NSMenu()
        func add(_ title: String, _ action: Selector) {
            menu.addItem(withTitle: title, action: action, keyEquivalent: "").target = self
        }
        add(L("좌클릭으로 지정", "Use Left Click"), #selector(useLeftClick))
        add(L("우클릭으로 지정", "Use Right Click"), #selector(useRightClick))
        menu.addItem(.separator())
        add(L("지우기", "Clear"), #selector(clearKey))
        return menu
    }

    @objc private func useLeftClick() { record(.mouseLeft) }
    @objc private func useRightClick() { record(.mouseRight) }
    @objc private func clearKey() { record(nil) }

    override func otherMouseDown(with event: NSEvent) {
        if isRecording { record(.mouse(event.buttonNumber)) }
    }

    private func record(_ newKey: InputKey?) {
        key = newKey
        onChange(newKey)
        window?.makeFirstResponder(nil)
    }

    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }

    override func draw(_ dirtyRect: NSRect) {
        let isDark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let radius = min(bounds.height * 0.22, 14)
        let depth: CGFloat = bounds.height > 50 ? 5 : 3
        let body = bounds.insetBy(dx: 1.5, dy: 1.5)
        let top = NSRect(x: body.minX, y: body.minY + depth, width: body.width, height: body.height - depth)

        if key == nil, !isRecording {
            let outline = NSBezierPath(roundedRect: top, xRadius: radius, yRadius: radius)
            outline.setLineDash([4, 3], count: 2, phase: 0)
            NSColor.tertiaryLabelColor.setStroke()
            outline.stroke()
        } else {
            NSColor(white: isDark ? 0.10 : 0.70, alpha: 1).setFill()
            NSBezierPath(roundedRect: body, xRadius: radius, yRadius: radius).fill()
            NSColor(white: isDark ? 0.27 : 0.99, alpha: 1).setFill()
            NSBezierPath(roundedRect: top, xRadius: radius, yRadius: radius).fill()
        }
        if isRecording || isConflicting {
            (isRecording ? NSColor.controlAccentColor : .systemOrange).setStroke()
            let ring = NSBezierPath(roundedRect: body, xRadius: radius, yRadius: radius)
            ring.lineWidth = 2.5
            ring.stroke()
        }
        drawLabel(in: top.insetBy(dx: 5, dy: 0))
    }

    private func drawLabel(in area: NSRect) {
        let text = isRecording ? L("키 입력", "Press") : key?.shortName ?? "+"
        let color: NSColor =
            isRecording ? .controlAccentColor : key == nil || isDimmed ? .tertiaryLabelColor : .labelColor
        var fontSize = min(area.height * 0.48, 30)
        var string: NSAttributedString
        repeat {
            let base = NSFont.systemFont(ofSize: fontSize, weight: .semibold)
            let font = base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: fontSize) }
            string = NSAttributedString(string: text, attributes: [.font: font ?? base, .foregroundColor: color])
            fontSize -= 1
        } while string.size().width > area.width && fontSize > 8
        let size = string.size()
        string.draw(at: NSPoint(x: area.midX - size.width / 2, y: area.midY - size.height / 2))
    }
}

extension InputKey {
    /// The label printed on a keycap.
    fileprivate var shortName: String {
        switch self {
        case .mouseLeft: L("좌클릭", "L-Click")
        case .mouseRight: L("우클릭", "R-Click")
        default: displayName
        }
    }
}

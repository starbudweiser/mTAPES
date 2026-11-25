import AppKit

// mTAPES — choix d'une zone à filmer : un voile sur chaque écran, on trace un rectangle à la souris. Échap annule.

struct ZoneSelection: Equatable {
    var displayID: CGDirectDisplayID
    var rect: CGRect                      // points, repère de l'écran, origine en haut à gauche
}

@MainActor
final class ZonePicker {
    static let shared = ZonePicker()
    private var windows: [NSWindow] = []
    private var completion: ((ZoneSelection?) -> Void)?

    var isPicking: Bool { !windows.isEmpty }

    /// `hint` : consigne affichée tant qu'aucune zone n'est tracée. `completion` reçoit nil si l'utilisateur annule.
    func pick(hint: String, completion: @escaping (ZoneSelection?) -> Void) {
        guard windows.isEmpty else { return }
        self.completion = completion
        for screen in NSScreen.screens {
            let w = ZoneWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false, screen: screen)
            w.level = .screenSaver
            w.isOpaque = false
            w.backgroundColor = .clear
            w.hasShadow = false
            w.isReleasedWhenClosed = false
            w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? CGMainDisplayID()
            let v = ZoneView(frame: NSRect(origin: .zero, size: screen.frame.size), hint: hint)
            v.onFinish = { [weak self] rect in self?.finish(rect.map { ZoneSelection(displayID: id, rect: $0) }) }
            w.contentView = v
            windows.append(w)
        }
        NSApp.activate()
        for w in windows { w.makeKeyAndOrderFront(nil) }
        NSCursor.crosshair.push()
    }

    private func finish(_ selection: ZoneSelection?) {
        guard !windows.isEmpty else { return }
        NSCursor.pop()
        for w in windows { w.orderOut(nil); w.close() }
        windows = []
        let done = completion
        completion = nil
        done?(selection)
    }
}

private final class ZoneWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private final class ZoneView: NSView {
    var onFinish: ((CGRect?) -> Void)?
    private let hint: String
    private var start: CGPoint?
    private var current: CGPoint?

    init(frame: NSRect, hint: String) {
        self.hint = hint
        super.init(frame: frame)
    }
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func viewDidMoveToWindow() { window?.makeFirstResponder(self) }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }

    private var selection: CGRect? {
        guard let s = start, let c = current else { return nil }
        return CGRect(x: min(s.x, c.x).rounded(), y: min(s.y, c.y).rounded(),
                      width: abs(c.x - s.x).rounded(), height: abs(c.y - s.y).rounded())
    }

    override func mouseDown(with event: NSEvent) {
        start = convert(event.locationInWindow, from: nil)
        current = start
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        current = convert(event.locationInWindow, from: nil)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        current = convert(event.locationInWindow, from: nil)
        if let r = selection, r.width >= 32, r.height >= 32 {
            onFinish?(r)
        } else {                                  // trop petit : on recommence
            start = nil; current = nil
            needsDisplay = true
        }
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { onFinish?(nil) } else { super.keyDown(with: event) }       // Échap
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.45).setFill()
        bounds.fill()
        if let r = selection, r.width > 0, r.height > 0 {
            NSColor.clear.setFill()
            r.fill(using: .copy)
            NSColor.white.setStroke()
            let border = NSBezierPath(rect: r)
            border.lineWidth = 1.5
            border.stroke()
            drawLabel("\(Int(r.width)) × \(Int(r.height))", near: r)
        } else {
            drawHint()
        }
    }

    private func drawHint() {
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 15, weight: .medium), .foregroundColor: NSColor.white]
        let size = (hint as NSString).size(withAttributes: attrs)
        let box = NSRect(x: bounds.midX - size.width / 2 - 16, y: bounds.midY - size.height / 2 - 10, width: size.width + 32, height: size.height + 20)
        NSColor.black.withAlphaComponent(0.7).setFill()
        NSBezierPath(roundedRect: box, xRadius: 10, yRadius: 10).fill()
        (hint as NSString).draw(at: NSPoint(x: box.minX + 16, y: box.minY + 10), withAttributes: attrs)
    }

    private func drawLabel(_ text: String, near r: CGRect) {
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium), .foregroundColor: NSColor.white]
        let size = (text as NSString).size(withAttributes: attrs)
        let w = size.width + 14, h = size.height + 6
        let y = r.minY - h - 6 >= 0 ? r.minY - h - 6 : r.minY + 6
        let box = NSRect(x: min(max(r.minX, 4), bounds.width - w - 4), y: y, width: w, height: h)
        NSColor.black.withAlphaComponent(0.75).setFill()
        NSBezierPath(roundedRect: box, xRadius: 5, yRadius: 5).fill()
        (text as NSString).draw(at: NSPoint(x: box.minX + 7, y: box.minY + 3), withAttributes: attrs)
    }
}

import AppKit
import SwiftUI

/// An NSPanel that is allowed to become the key window so its text field can take focus.
/// A plain borderless/utility panel refuses key status by default.
final class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// Live text shared between the SwiftUI CaptureView and the AppKit controller,
/// so the controller can decide whether to dismiss on focus loss.
@MainActor
@Observable
final class CaptureState {
    var text = ""
    var isEmpty: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}

/// Manages a floating panel for capture. Lives in AppKit because we need an
/// always-on-top panel that grabs focus instantly from anywhere.
@MainActor
final class CapturePanelController {
    static let shared = CapturePanelController()

    private var panel: NSPanel?
    private var state: CaptureState?
    private var resignObserver: NSObjectProtocol?

    private init() {}

    func toggle(appState: AppState) {
        if panel != nil { hide() } else { show(appState: appState) }
    }

    func show(appState: AppState) {
        if panel != nil { hide() }

        let state = CaptureState()
        self.state = state

        let view = CaptureView(
            state: state,
            onSubmit: { [weak self] text in
                appState.capture(text)
                self?.hide()
            },
            onCancel: { [weak self] in self?.hide() }
        )

        let hosting = NSHostingController(rootView: view)
        // Decouple SwiftUI sizing from the panel to avoid a layout-recursion loop.
        hosting.sizingOptions = []

        // Panel is larger than the card so the card's shadow has room to render.
        let panelSize = NSSize(width: 620, height: 200)
        let panel = KeyablePanel(
            contentRect: NSRect(origin: .zero, size: panelSize),
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false                 // SwiftUI draws the card shadow
        panel.isMovableByWindowBackground = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentViewController = hosting

        position(panel, size: panelSize)
        self.panel = panel

        // Dismiss on click-outside ONLY if the box is empty; keep it floating if the
        // user has typed something (don't lose their thought).
        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: panel,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let state = self.state else { return }
                if state.isEmpty { self.hide() }
            }
        }

        // Accessory (LSUIElement) app: activate so the panel can take keyboard focus.
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        panel.orderFrontRegardless()
        panel.makeKey()
    }

    /// Place the panel left of center and in the upper third, away from the
    /// top-right menu-bar dropdown.
    private func position(_ panel: NSPanel, size: NSSize) {
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let x = screen.minX + (screen.width - size.width) / 2 - 140   // shift left
        let y = screen.minY + screen.height * 0.62 - size.height / 2  // upper third
        panel.setFrameOrigin(NSPoint(x: x.rounded(), y: y.rounded()))
    }

    func hide() {
        if let resignObserver {
            NotificationCenter.default.removeObserver(resignObserver)
            self.resignObserver = nil
        }
        panel?.orderOut(nil)
        panel = nil
        state = nil
    }
}

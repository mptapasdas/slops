import AppKit
import SwiftUI
import SwiftData

/// Opens Review and Settings as persistent NSWindows that survive menu dismissal.
@MainActor
final class WindowManager {
    static let shared = WindowManager()
    private init() {}

    private var reviewWindow: NSWindow?
    private var settingsWindow: NSWindow?

    func openReview(appState: AppState) {
        // Reuse the existing window (visible or just hidden) — never touch a freed one.
        if let w = reviewWindow {
            present(w)
            return
        }
        let view = ReviewView()
            .environment(appState)
            .modelContainer(appState.container)

        reviewWindow = makeWindow(title: "Review", view: view, size: NSSize(width: 880, height: 660))
        present(reviewWindow)
    }

    func openSettings(appState: AppState) {
        if let w = settingsWindow {
            present(w)
            return
        }
        let view = SettingsView()
            .environment(appState)

        settingsWindow = makeWindow(title: "Settings", view: view, size: NSSize(width: 460, height: 560))
        present(settingsWindow)
    }

    private func present(_ window: NSWindow?) {
        guard let window else { return }
        // Accessory (LSUIElement) apps don't fully activate, so makeKeyAndOrderFront
        // alone won't raise the window above the frontmost app. orderFrontRegardless
        // forces it to the front even when our app isn't active.
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }

    private func makeWindow<V: View>(title: String, view: V, size: NSSize) -> NSWindow {
        let hosting = NSHostingController(rootView: view)
        // Prevent SwiftUI from continuously invalidating window constraints.
        hosting.sizingOptions = []

        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        // Closing the window must NOT deallocate it — we keep a strong reference and
        // reuse it. Default `true` would free it on close and leave us with a dangling
        // pointer → EXC_BAD_ACCESS on the next open.
        window.isReleasedWhenClosed = false
        window.title = title
        window.contentMinSize = size
        window.contentViewController = hosting
        window.setContentSize(size)
        window.center()
        return window
    }
}

import SwiftUI
import SwiftData
import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    static let toggleCapture = Self("toggleCapture", default: .init(.e, modifiers: [.option]))
    static let openReview = Self("openReview", default: .init(.s, modifiers: [.option]))
}

@main
struct SlopsApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        MenuBarExtra("Slops", systemImage: "brain.head.profile") {
            MenuContentView()
                .environment(appState)
                .modelContainer(appState.container)
        }
        .menuBarExtraStyle(.window)
    }
}

/// The dropdown shown when clicking the menu-bar icon.
struct MenuContentView: View {
    @Environment(AppState.self) private var appState

    /// Reflects the user's actual configured shortcut (falls back to the default).
    private var captureHint: String {
        KeyboardShortcuts.getShortcut(for: .toggleCapture)?.description ?? "⌥E"
    }
    private var reviewHint: String {
        KeyboardShortcuts.getShortcut(for: .openReview)?.description ?? "⌥S"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            // Wordmark
            HStack {
                Text("slops")
                    .font(.system(size: 13, weight: .semibold))
                    .tracking(1)
                    .foregroundStyle(SlopTheme.accent)
                Spacer()
                if !appState.hasAPIKey {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(SlopTheme.bucketAlert)
                        .help("No API key — open Settings")
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)
            .padding(.bottom, 8)

            menuRow(icon: "square.and.pencil", label: "Capture", hint: captureHint) {
                CapturePanelController.shared.show(appState: appState)
            }
            menuRow(icon: "tray.full", label: "Review", hint: reviewHint) {
                WindowManager.shared.openReview(appState: appState)
            }

            Divider()
                .overlay(SlopTheme.border)
                .padding(.vertical, 4)

            menuRow(icon: "gearshape", label: "Settings", hint: nil) {
                WindowManager.shared.openSettings(appState: appState)
            }
            menuRow(icon: "power", label: "Quit", hint: "⌘Q") {
                NSApplication.shared.terminate(nil)
            }
        }
        .padding(.bottom, 10)
        .frame(width: 220)
        .background(SlopTheme.bg)
        .preferredColorScheme(.dark)
    }

    private func menuRow(icon: String, label: String, hint: String?, action: @escaping () -> Void) -> some View {
        MenuRowButton(icon: icon, label: label, hint: hint, action: action)
    }
}

private struct MenuRowButton: View {
    let icon: String
    let label: String
    let hint: String?
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.system(size: 12))
                    .foregroundStyle(isHovered ? SlopTheme.textPrimary : SlopTheme.textSecondary)
                    .frame(width: 16)
                Text(label)
                    .font(.system(size: 13))
                    .foregroundStyle(isHovered ? SlopTheme.textPrimary : SlopTheme.textSecondary)
                Spacer()
                if let hint {
                    Text(hint)
                        .font(.system(size: 11))
                        .foregroundStyle(SlopTheme.textDisabled)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(isHovered ? SlopTheme.surface : Color.clear)
            )
            .padding(.horizontal, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(.easeInOut(duration: 0.1), value: isHovered)
    }
}

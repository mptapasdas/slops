import SwiftUI
import AppKit

struct CaptureView: View {
    @Bindable var state: CaptureState
    let onSubmit: (String) -> Void
    let onCancel: () -> Void

    @State private var appeared = false
    @FocusState private var focused: Bool

    private var charCount: Int { state.text.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Input row: accent glyph + field
            HStack(alignment: .center, spacing: 14) {
                ZStack {
                    Circle()
                        .fill(SlopTheme.accent.opacity(0.14))
                        .frame(width: 32, height: 32)
                    Image(systemName: "sparkles")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(SlopTheme.accent)
                }

                TextField("", text: $state.text, prompt: promptText, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(.system(size: 18, weight: .regular, design: .rounded))
                    .foregroundStyle(SlopTheme.textPrimary)
                    .lineLimit(1...4)
                    .focused($focused)
                    .onSubmit(submit)
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 14)

            // Hairline
            Rectangle()
                .fill(SlopTheme.border)
                .frame(height: 1)
                .padding(.horizontal, 18)

            // Footer
            HStack(spacing: 12) {
                Text("slops")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1)
                    .foregroundStyle(SlopTheme.accent.opacity(0.55))

                Spacer()

                hintPill("return", label: "save")
                hintPill("esc", label: "cancel")

                if charCount > 0 {
                    Text("\(charCount)")
                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                        .foregroundStyle(SlopTheme.textDisabled)
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
        }
        .frame(width: 540)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 18)
                    .fill(.ultraThinMaterial)
                // Warm top-down sheen
                RoundedRectangle(cornerRadius: 18)
                    .fill(
                        LinearGradient(
                            colors: [SlopTheme.accent.opacity(0.06), .clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(
                    focused ? SlopTheme.accent.opacity(0.5) : Color.white.opacity(0.10),
                    lineWidth: 1
                )
        }
        .overlay(alignment: .top) {
            // Glow accent line at the very top
            LinearGradient(
                colors: [.clear, SlopTheme.accent.opacity(focused ? 0.7 : 0.25), .clear],
                startPoint: .leading, endPoint: .trailing
            )
            .frame(height: 1.5)
            .padding(.horizontal, 24)
        }
        .shadow(color: .black.opacity(0.5), radius: 36, x: 0, y: 16)
        .shadow(color: SlopTheme.accent.opacity(focused ? 0.12 : 0), radius: 24, x: 0, y: 6)
        .scaleEffect(appeared ? 1 : 0.96)
        .opacity(appeared ? 1 : 0)
        // Center the card inside the (larger, transparent) panel so the shadow has room.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .preferredColorScheme(.dark)
        .onAppear {
            DispatchQueue.main.async { focused = true }
            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) { appeared = true }
        }
        // When opened via the global hotkey, the app activates asynchronously and the
        // panel becomes key AFTER onAppear — so grab focus the moment it becomes key.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            focused = true
        }
        .onExitCommand(perform: onCancel)
        .animation(.easeInOut(duration: 0.22), value: focused)
        .animation(.easeInOut(duration: 0.15), value: charCount)
    }

    private var promptText: Text {
        Text("What's on your mind?")
            .foregroundColor(SlopTheme.textDisabled)
    }

    private func hintPill(_ key: String, label: String) -> some View {
        HStack(spacing: 5) {
            Text(key)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(SlopTheme.textSecondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .fill(Color.white.opacity(0.08))
                        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(SlopTheme.border, lineWidth: 1))
                )
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(SlopTheme.textDisabled)
        }
    }

    private func submit() {
        let trimmed = state.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { onCancel(); return }
        onSubmit(trimmed)
    }
}

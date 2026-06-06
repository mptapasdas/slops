import SwiftUI
import KeyboardShortcuts

struct SettingsView: View {
    @Environment(AppState.self) private var appState

    @State private var apiKey = KeyStore.geminiAPIKey ?? ""
    @State private var digestPrompt = KeyStore.digestPrompt
    @State private var saved = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack {
                Text("Settings")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(SlopTheme.textPrimary)
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 18)

            Divider().overlay(SlopTheme.border)

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // API key
                    VStack(alignment: .leading, spacing: 8) {
                        label("Gemini API Key")
                        SecureField("AIza…", text: $apiKey)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 13))
                        Text("Stored locally on this Mac. Get one at aistudio.google.com/apikey.")
                            .font(.system(size: 11))
                            .foregroundStyle(SlopTheme.textTertiary)
                    }

                    // Hotkey
                    VStack(alignment: .leading, spacing: 8) {
                        label("Capture Hotkey")
                        KeyboardShortcuts.Recorder(for: .toggleCapture)
                    }

                    // Digest prompt
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            label("AI Digest Prompt")
                            Spacer()
                            Button("Reset to default") {
                                digestPrompt = KeyStore.defaultDigestPrompt
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(SlopTheme.accent)
                        }

                        TextEditor(text: $digestPrompt)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(SlopTheme.textPrimary)
                            .scrollContentBackground(.hidden)
                            .padding(8)
                            .frame(minHeight: 150)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(SlopTheme.surface)
                                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(SlopTheme.border, lineWidth: 1))
                            )

                        Text("Instructions for the Home digest. The app appends today's date and your open thoughts.")
                            .font(.system(size: 11))
                            .foregroundStyle(SlopTheme.textTertiary)
                    }
                }
                .padding(24)
            }

            Divider().overlay(SlopTheme.border)

            // Footer
            HStack {
                if saved {
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                        Text("Saved").foregroundStyle(SlopTheme.textSecondary)
                    }
                    .font(.system(size: 12))
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
                Spacer()
                Button("Save") { save() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .tint(SlopTheme.accent)
                    .foregroundStyle(.black)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .animation(.easeInOut(duration: 0.2), value: saved)
        }
        .background(SlopTheme.bg)
        .preferredColorScheme(.dark)
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .tracking(0.3)
            .foregroundStyle(SlopTheme.textSecondary)
    }

    private func save() {
        KeyStore.geminiAPIKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        KeyStore.digestPrompt = digestPrompt
        saved = true
    }
}

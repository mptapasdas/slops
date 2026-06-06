import Foundation
import SwiftData
import Observation
import KeyboardShortcuts

/// Central wiring: owns the SwiftData container, the LLM provider, and the categorizer.
/// Swap `makeProvider()` to change AI backends.
@MainActor
@Observable
final class AppState {
    let container: ModelContainer
    private(set) var categorizer: Categorizer

    /// Mirrors whether an API key is present, for UI gating.
    var hasAPIKey: Bool { KeyStore.geminiAPIKey?.isEmpty == false }

    init() {
        do {
            container = try ModelContainer(for: Thought.self, Category.self)
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
        let provider = AppState.makeProvider()
        categorizer = Categorizer(provider: provider, context: container.mainContext)

        registerHotkey()
    }

    /// Register the global capture hotkey at launch (NOT inside the menu, which only
    /// builds when opened — that would delay registration until first menu click).
    private func registerHotkey() {
        KeyboardShortcuts.onKeyUp(for: .toggleCapture) { [weak self] in
            guard let self else { return }
            CapturePanelController.shared.toggle(appState: self)
        }
        KeyboardShortcuts.onKeyUp(for: .openReview) { [weak self] in
            guard let self else { return }
            WindowManager.shared.openReview(appState: self)
        }
    }

    /// The single place that decides which AI backend is live.
    /// To switch to Anthropic later: return `AnthropicProvider()` here.
    static func makeProvider() -> LLMProvider {
        GeminiProvider()
    }

    // Digest state observed by HomeView.
    private(set) var digestText: String? = nil
    private(set) var digestLoading = false
    private(set) var digestError: String? = nil

    func refreshDigest(snapshots: [ThoughtSnapshot]) async {
        guard !digestLoading else { return }
        digestLoading = true
        digestError = nil
        do {
            let provider = AppState.makeProvider()
            digestText = try await provider.digest(thoughts: snapshots, now: .now)
        } catch {
            digestError = error.localizedDescription
        }
        digestLoading = false
    }

    /// Save a freshly dumped thought, then categorize it in the background.
    func capture(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let thought = Thought(rawText: trimmed)
        let context = container.mainContext
        context.insert(thought)
        try? context.save()

        // Fire-and-forget: capture must never block on the network.
        let id = thought.id
        Task { await categorizer.process(thoughtID: id) }
    }
}

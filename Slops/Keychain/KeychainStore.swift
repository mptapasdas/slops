import Foundation

/// Stores the API key in UserDefaults (sandboxed app prefs).
///
/// NOTE: This is plaintext-on-disk, readable by any process running as the user.
/// Chosen over Keychain to avoid repeated Keychain-access prompts during development
/// (Xcode re-signs the app each build, invalidating the Keychain ACL). For a personal,
/// local, single-user app this trade-off is acceptable. Swap back to a Keychain-backed
/// implementation here if the app is ever distributed.
enum KeyStore {
    private static let geminiKeyDefault = "gemini-api-key"
    private static let digestPromptDefault = "digest-system-prompt"

    // UserDefaults is thread-safe; reads are cheap, so no caching needed.
    static var geminiAPIKey: String? {
        get { UserDefaults.standard.string(forKey: geminiKeyDefault) }
        set {
            let trimmed = newValue?.trimmingCharacters(in: .whitespacesAndNewlines)
            if let trimmed, !trimmed.isEmpty {
                UserDefaults.standard.set(trimmed, forKey: geminiKeyDefault)
            } else {
                UserDefaults.standard.removeObject(forKey: geminiKeyDefault)
            }
        }
    }

    /// The default digest instructions. The app appends today's date + the thought list.
    static let defaultDigestPrompt = """
    You are a personal triage assistant. The user has dumped their open thoughts into a \
    productivity app. Analyze them and write a SHORT actionable digest (2-4 sentences max):
    - What to focus on first and why
    - Any quick wins or patterns you notice
    - What can safely wait
    Be direct, specific, and a little encouraging. Reference actual items by name.
    """

    /// User-editable system prompt for the AI digest. Falls back to the default.
    static var digestPrompt: String {
        get {
            let stored = UserDefaults.standard.string(forKey: digestPromptDefault)
            let trimmed = stored?.trimmingCharacters(in: .whitespacesAndNewlines)
            return (trimmed?.isEmpty == false) ? trimmed! : defaultDigestPrompt
        }
        set {
            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                UserDefaults.standard.removeObject(forKey: digestPromptDefault)
            } else {
                UserDefaults.standard.set(trimmed, forKey: digestPromptDefault)
            }
        }
    }
}

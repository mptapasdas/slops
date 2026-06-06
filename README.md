# Slops

A macOS 14+ menu-bar app to dump any thought — idea, task, bill, purchase, side project — and have it auto-categorized, prioritized, and resurfaced at the right time.

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-blue) ![Swift 6](https://img.shields.io/badge/Swift-6.0-orange) ![SwiftData](https://img.shields.io/badge/storage-SwiftData-purple)

---

## What it does

- **Capture anything instantly** — global hotkey (⌥E) opens a floating panel. Type, press Enter. Window closes in under 2 seconds. Never blocked on network.
- **AI categorization** — Gemini classifies each thought in the background: category, priority (high/medium/low), due date, recurrence. You don't have to think about it.
- **Review panel** — ⌥S opens a dashboard with buckets (Overdue, Today, Upcoming, High Priority, Stale Ideas). Correct any AI mistakes inline.
- **AI Digest** — on-demand summary of your open thoughts with priorities and suggested next steps.

---

## Requirements

- macOS 14+
- Xcode 16+ (Swift 6)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`
- Gemini API key — free tier works: [aistudio.google.com/apikey](https://aistudio.google.com/apikey)

---

## Build & Install

```bash
# Generate Xcode project from project.yml
xcodegen generate

# Open in Xcode and build (⌘R)
open Slops.xcodeproj
```

**Install to /Applications (Release build):**

```bash
xcodebuild -project Slops.xcodeproj \
  -scheme Slops \
  -configuration Release \
  -derivedDataPath build \
  DSTROOT=/tmp/slops_install \
  install

cp -r /tmp/slops_install/Applications/Slops.app /Applications/
open /Applications/Slops.app
```

---

## First run

1. App appears in the menu bar (brain icon). No Dock icon — it's LSUIElement.
2. Click the icon → **Settings** → paste your Gemini API key.
3. Press **⌥E** anywhere → type a thought → **Enter**. Saved instantly, categorized in ~2s.
4. Press **⌥S** (or menu → **Review**) to see all items, correct categories, and get an AI digest.

---

## Shortcuts

| Shortcut | Action |
|----------|--------|
| ⌥E | Open capture panel |
| ⌥S | Open review panel |

Both are reconfigurable in Settings.

---

## Architecture

```
Slops/
├── SlopsApp.swift              @main, MenuBarExtra, global hotkey names
├── AppState.swift              ModelContainer + LLM provider + categorizer wiring
├── Theme.swift                 Color constants (SlopTheme)
├── WindowManager.swift         Persistent NSWindow management (no re-create on reopen)
│
├── Models/
│   └── Models.swift            Thought, Category, enums (Priority, Recurrence, ThoughtStatus)
│
├── Capture/
│   ├── CapturePanelController  KeyablePanel (NSPanel), dismiss-on-empty logic
│   └── CaptureView.swift       SwiftUI floating input
│
├── AI/
│   ├── LLMProvider.swift       Protocol — swap backends by changing one line in AppState
│   ├── GeminiProvider.swift    Gemini REST impl (structured JSON output, digest)
│   └── Categorizer.swift       Async backfill queue, retry logic
│
├── Review/
│   ├── ReviewView.swift        Bucket sidebar + thought list + thought card
│   └── HomeView.swift          Dashboard: stats, top items, AI digest
│
├── Settings/
│   └── SettingsView.swift      API key, hotkey recorders, digest prompt editor
│
└── Keychain/
    └── KeychainStore.swift     KeyStore — UserDefaults-backed key + prompt storage
```

### Key design decisions

| Decision | Choice | Reason |
|----------|--------|--------|
| Storage | SwiftData (local) | Privacy-first, no backend to run |
| AI backend | Gemini via `LLMProvider` protocol | Easy swap to Anthropic: one file + one line |
| Capture blocking | Never | Save raw → close → categorize async |
| Category drift | Anchored — AI receives existing list | Prevents 40-near-duplicate buckets |
| API key storage | UserDefaults (sandboxed plist) | Keychain triggers repeated ACL prompts on re-sign |
| Window management | Persistent `NSWindow` (`isReleasedWhenClosed = false`) | Prevents EXC_BAD_ACCESS on reopen |

### Swapping AI provider

Implement `LLMProvider` protocol (two methods: `categorize` + `digest`), then in `AppState.makeProvider()`:

```swift
static func makeProvider() -> LLMProvider {
    AnthropicProvider()  // was GeminiProvider()
}
```

---

## Data model

```
Thought
  id, rawText, createdAt, updatedAt
  status:      uncategorized | open | done | archived
  category:    Category?          (nil until AI fills)
  priority:    high | medium | low (nil until AI fills)
  dueDate:     Date?
  recurrence:  none | daily | weekly | monthly
  aiReasoning: String?            (shown in review for trust)
  corrected:   Bool               (user overrode AI)

Category
  id, name (unique), createdAt, thoughts[]
```

---

## Security note

API key stored in `~/Library/Containers/com.slops.Slops/Data/Library/Preferences/com.slops.Slops.plist` (UserDefaults, sandboxed). Plaintext within the sandbox. Acceptable for local personal use. If you plan to distribute, swap to Keychain in `KeychainStore.swift`.

---

## License

MIT

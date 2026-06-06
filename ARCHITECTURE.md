# Architecture

Technical design decisions for Slops v1.0.

---

## Core invariant

**Capture never blocks on the network.**

Save raw text → close window → categorize async → backfill result. Every dump that waited on an API call would make the app fail in weeks.

---

## Capture flow

```
Hotkey (⌥E)
  → KeyablePanel (NSPanel, canBecomeKey = true)
  → CaptureView auto-focuses text field
  → User types → Enter
  → AppState.capture(text)
      → Thought(status: .uncategorized) inserted + saved
      → Panel closes instantly
      → Task { Categorizer.process(thoughtID) }  ← fire-and-forget
```

If network fails → thought stays `.uncategorized` → appears in "Needs Attention" bucket → user taps Retry.

---

## AI categorization (anchored categories)

Each categorize call sends the existing category list alongside the raw text:

```json
// Request
{
  "text": "pay electricity bill",
  "existingCategories": ["finance", "side projects", "health"]
}

// Response (structured JSON via responseSchema)
{
  "category": "finance",
  "isNewCategory": false,
  "priority": "high",
  "dueDate": "2024-02-15",
  "recurrence": "monthly",
  "reasoning": "recurring bill with implicit monthly deadline"
}
```

Anchoring prevents category drift (40 near-duplicate buckets). AI reuses existing; invents only when genuinely novel.

---

## LLMProvider protocol

```swift
protocol LLMProvider {
    func categorize(text: String, existingCategories: [String]) async throws -> CategorizationResult
    func digest(thoughts: [ThoughtSnapshot], now: Date) async throws -> String
}
```

`GeminiProvider` is the live impl. To swap backends: implement the protocol, change one line in `AppState.makeProvider()`.

---

## Window management

Standard `NSWindow` + `NSHostingController` with two critical settings:

```swift
hosting.sizingOptions = []          // prevents SwiftUI layout recursion crash
window.isReleasedWhenClosed = false // prevents EXC_BAD_ACCESS on reopen
```

`NSApp.activate(ignoringOtherApps: true)` + `orderFrontRegardless()` required for LSUIElement apps to raise windows above the frontmost app.

---

## Capture panel focus

`MenuBarExtra` apps don't activate on hotkey. Standard `onAppear` focus fires before the app becomes active → field focus lost.

Fix: observe `NSWindow.didBecomeKeyNotification` inside `CaptureView` and focus the field there (fires after activation).

---

## Review buckets

Rule-based, evaluated at open time:

| Bucket | Rule |
|--------|------|
| Needs Attention | `status == .uncategorized` |
| Overdue | `dueDate < now`, open |
| Today | `dueDate == today`, open |
| Upcoming | due within 7 days, open |
| High Priority | `priority == .high`, open (overlaps date buckets intentionally) |
| Stale Ideas | no due date, age ≥ 30d, not high priority |
| Everything Else | open, not in any above bucket |

---

## Data storage

| Data | Location |
|------|----------|
| Thoughts + categories | SwiftData SQLite — `~/Library/Containers/com.slops.Slops/Data/Library/Application Support/default.store` |
| API key + digest prompt | UserDefaults plist — `~/Library/Containers/com.slops.Slops/Data/Library/Preferences/com.slops.Slops.plist` |

Both sandboxed. No iCloud sync, no network storage.

**Why UserDefaults instead of Keychain for API key:** Each Xcode rebuild re-signs the app, invalidating the Keychain ACL → repeated system prompts. UserDefaults avoids this for local personal use. Swap back to Keychain before any App Store distribution.

---

## Swift 6 concurrency

- `AppState` is `@MainActor @Observable`
- `Categorizer` runs async tasks, calls back on `MainActor` for SwiftData writes
- `LLMProvider` methods are `async throws`, no `@MainActor` requirement
- `ThoughtSnapshot` is `Sendable` (value type, passed to background tasks)
- Static `[String: Any]` dicts in `GeminiProvider` are computed `var` (not stored `let`) to satisfy `Sendable`

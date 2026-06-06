import SwiftUI
import SwiftData

struct HomeView: View {
    @Environment(AppState.self) private var appState
    @Query(sort: \Thought.createdAt, order: .reverse) private var thoughts: [Thought]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                greetingHeader
                summaryBox
                statsRow
                if !topItems.isEmpty { focusSection }
                digestSection
            }
            .padding(24)
        }
        .background(SlopTheme.bg)
        .onAppear { triggerDigestIfNeeded() }
    }

    // MARK: - Greeting

    private var greetingHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(greeting)
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(SlopTheme.textPrimary)
            Text(Date.now.formatted(date: .complete, time: .omitted))
                .font(.system(size: 13))
                .foregroundStyle(SlopTheme.textTertiary)
        }
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        switch hour {
        case 5..<12:  return "Good morning."
        case 12..<17: return "Good afternoon."
        case 17..<21: return "Good evening."
        default:      return "Still up?"
        }
    }

    // MARK: - Summary box (instant, computed locally)

    private var summaryBox: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: summaryIcon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(SlopTheme.accent)
                .frame(width: 22)

            Text(summaryLine)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(SlopTheme.textPrimary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(SlopTheme.accent.opacity(0.08))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(SlopTheme.accent.opacity(0.22), lineWidth: 1))
        )
    }

    private var summaryIcon: String {
        if overdueCount > 0 { return "exclamationmark.circle.fill" }
        if openCount == 0   { return "checkmark.seal.fill" }
        return "sparkles"
    }

    /// Render Gemini's markdown (bold/italic) while preserving line breaks.
    private func markdown(_ raw: String) -> AttributedString {
        let opts = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace
        )
        return (try? AttributedString(markdown: raw, options: opts)) ?? AttributedString(raw)
    }

    /// A concise but SPECIFIC headline — names the single most urgent item + a short tail.
    /// Instant, no API call.
    private var summaryLine: String {
        if openCount == 0 {
            return "Inbox zero. Nothing open — press ⌥E to dump a thought."
        }
        guard let top = topItems.first else {
            return "\(openCount) open. You're on top of things."
        }
        let name = shortName(top.rawText)

        let lead: String
        if isOverdue(top) {
            lead = "“\(name)” is overdue — clear it first."
        } else if isDueToday(top) {
            lead = "“\(name)” is due today — start there."
        } else if top.priority == .high {
            lead = "Tackle “\(name)” first."
        } else if let d = top.dueDate {
            lead = "“\(name)” is due \(d.formatted(date: .abbreviated, time: .omitted)) — line it up."
        } else {
            lead = "Start with “\(name)”."
        }

        var bits: [String] = []
        if overdueCount > 0 { bits.append("\(overdueCount) overdue") }
        if highCount > 0    { bits.append("\(highCount) high-priority") }
        let tail = bits.isEmpty
            ? "\(openCount) open in total."
            : "\(bits.joined(separator: ", ")) of \(openCount) open."

        return "\(lead) \(tail)"
    }

    private func shortName(_ text: String, max: Int = 48) -> String {
        let oneLine = text.replacingOccurrences(of: "\n", with: " ")
        return oneLine.count <= max ? oneLine : String(oneLine.prefix(max - 1)) + "…"
    }

    private func isOverdue(_ t: Thought) -> Bool {
        guard let d = t.dueDate else { return false }
        let cal = Calendar.current
        return d < .now && !cal.isDateInToday(d)
    }
    private func isDueToday(_ t: Thought) -> Bool {
        guard let d = t.dueDate else { return false }
        return Calendar.current.isDateInToday(d)
    }

    // MARK: - Stats

    private var statsRow: some View {
        HStack(spacing: 10) {
            statCard(value: openCount,        label: "Open",        color: SlopTheme.textSecondary)
            statCard(value: highCount,        label: "High",        color: SlopTheme.priorityHigh)
            statCard(value: overdueCount,     label: "Overdue",     color: SlopTheme.bucketOverdue)
            statCard(value: doneThisWeek,     label: "Done / week", color: SlopTheme.accent.opacity(0.8))
        }
    }

    private func statCard(value: Int, label: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(value)")
                .font(.system(size: 28, weight: .bold).monospacedDigit())
                .foregroundStyle(value == 0 ? SlopTheme.textDisabled : color)
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .tracking(0.4)
                .foregroundStyle(SlopTheme.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(SlopTheme.surface)
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(SlopTheme.border, lineWidth: 1))
        )
    }

    // MARK: - Focus section

    private var focusSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("TOP ITEMS")
            ForEach(topItems) { thought in
                FocusCard(thought: thought)
            }
        }
    }

    // MARK: - Digest

    private var digestSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionLabel("AI DIGEST")
                Spacer()
                Button {
                    Task { await appState.refreshDigest(snapshots: openSnapshots) }
                } label: {
                    Image(systemName: "arrow.trianglehead.clockwise")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(appState.digestLoading ? SlopTheme.textDisabled : SlopTheme.accent)
                }
                .buttonStyle(.plain)
                .disabled(appState.digestLoading)
            }

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 10)
                    .fill(SlopTheme.surface)
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(SlopTheme.border, lineWidth: 1))

                Group {
                    if appState.digestLoading {
                        HStack(spacing: 8) {
                            ProgressView()
                                .controlSize(.small)
                                .tint(SlopTheme.accent)
                            Text("Analyzing…")
                                .font(.system(size: 13))
                                .foregroundStyle(SlopTheme.textTertiary)
                        }
                        .padding(16)
                    } else if let err = appState.digestError {
                        Text(err)
                            .font(.system(size: 12))
                            .foregroundStyle(SlopTheme.priorityHigh)
                            .padding(16)
                    } else if let text = appState.digestText {
                        Text(markdown(text))
                            .font(.system(size: 13))
                            .foregroundStyle(SlopTheme.textSecondary)
                            .lineSpacing(4)
                            .textSelection(.enabled)
                            .padding(16)
                    } else {
                        Text(appState.hasAPIKey ? "Tap ↻ to generate a digest." : "Add API key in Settings to enable digest.")
                            .font(.system(size: 12))
                            .foregroundStyle(SlopTheme.textDisabled)
                            .padding(16)
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .topLeading)
        }
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .tracking(1.5)
            .foregroundStyle(SlopTheme.textTertiary)
    }

    // MARK: - Computed data

    private var open: [Thought] { thoughts.filter { $0.status == .open } }

    private var openCount: Int { open.count }

    private var highCount: Int {
        open.filter { $0.priority == .high }.count
    }

    private var overdueCount: Int {
        let cal = Calendar.current; let now = Date.now
        return open.filter { ($0.dueDate.map { $0 < now && !cal.isDateInToday($0) }) ?? false }.count
    }

    private var doneThisWeek: Int {
        let cal = Calendar.current; let now = Date.now
        return thoughts.filter {
            $0.status == .done &&
            (cal.dateComponents([.day], from: $0.updatedAt, to: now).day ?? 99) <= 7
        }.count
    }

    private var topItems: [Thought] {
        Array(
            open.sorted { urgency($0) > urgency($1) }.prefix(4)
        )
    }

    private func urgency(_ t: Thought) -> Int {
        let cal = Calendar.current; let now = Date.now
        var score = 0
        if let d = t.dueDate {
            if d < now && !cal.isDateInToday(d)   { score += 80 } // overdue
            else if cal.isDateInToday(d)            { score += 60 } // today
            else if (cal.dateComponents([.day], from: now, to: d).day ?? 99) <= 3 { score += 40 }
        }
        switch t.priority {
        case .high:   score += 30
        case .medium: score += 10
        case .low, .none: break
        }
        return score
    }

    private var openSnapshots: [ThoughtSnapshot] {
        let cal = Calendar.current; let now = Date.now
        return open.map { t in
            ThoughtSnapshot(
                rawText: t.rawText,
                priority: t.priority,
                category: t.category?.name,
                dueDate: t.dueDate,
                recurrence: t.recurrence,
                isOverdue: (t.dueDate.map { $0 < now && !cal.isDateInToday($0) }) ?? false,
                isDueToday: t.dueDate.map { cal.isDateInToday($0) } ?? false
            )
        }
    }

    private func triggerDigestIfNeeded() {
        guard appState.digestText == nil, !appState.digestLoading, appState.hasAPIKey else { return }
        Task { await appState.refreshDigest(snapshots: openSnapshots) }
    }
}

// MARK: - Focus card (compact thought row for home)

private struct FocusCard: View {
    @Environment(\.modelContext) private var context
    @Bindable var thought: Thought
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 12) {
            // Priority stripe
            RoundedRectangle(cornerRadius: 2)
                .fill(thought.priority?.color ?? SlopTheme.textDisabled)
                .frame(width: 3)

            VStack(alignment: .leading, spacing: 4) {
                Text(thought.rawText)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(SlopTheme.textPrimary)
                    .lineLimit(2)

                HStack(spacing: 8) {
                    if let cat = thought.category {
                        Text(cat.name)
                            .font(.system(size: 11))
                            .foregroundStyle(SlopTheme.textTertiary)
                    }
                    if let due = thought.dueDate {
                        dueDateLabel(due)
                    }
                    if thought.recurrence != .none {
                        Image(systemName: "arrow.trianglehead.2.clockwise")
                            .font(.system(size: 9))
                            .foregroundStyle(SlopTheme.textTertiary)
                    }
                }
            }

            Spacer()

            Button { setDone() } label: {
                Image(systemName: "checkmark.circle")
                    .font(.system(size: 16))
                    .foregroundStyle(isHovered ? SlopTheme.accent : SlopTheme.textDisabled)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(isHovered ? SlopTheme.surfaceHigh : SlopTheme.surface)
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(SlopTheme.border, lineWidth: 1))
        )
        .onHover { isHovered = $0 }
        .animation(.easeInOut(duration: 0.12), value: isHovered)
    }

    private func dueDateLabel(_ date: Date) -> some View {
        let cal = Calendar.current; let now = Date.now
        let overdue = date < now && !cal.isDateInToday(date)
        let today   = cal.isDateInToday(date)
        return HStack(spacing: 3) {
            Image(systemName: "calendar")
                .font(.system(size: 9))
            Text(today ? "Today" : overdue ? "Overdue" : date.formatted(date: .abbreviated, time: .omitted))
        }
        .font(.system(size: 11))
        .foregroundStyle(overdue ? SlopTheme.bucketOverdue : today ? SlopTheme.bucketToday : SlopTheme.textTertiary)
    }

    private func setDone() {
        thought.status = .done; thought.updatedAt = .now
        try? context.save()
    }
}

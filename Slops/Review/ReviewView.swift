import SwiftUI
import SwiftData

// MARK: - Bucket model

struct ReviewBucket: Identifiable {
    let id: String
    let title: String
    let icon: String
    let color: Color
    let items: [Thought]
}

// MARK: - Root view

struct ReviewView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context

    @Query(sort: \Thought.createdAt, order: .reverse) private var thoughts: [Thought]
    @Query(sort: \Category.name) private var categories: [Category]

    @State private var selectedBucketID: String = "home"

    var body: some View {
        HStack(spacing: 0) {
            BucketSidebar(buckets: allBuckets, selectedID: $selectedBucketID)
                .frame(width: 200)

            Divider()
                .overlay(SlopTheme.border)

            detailView
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(SlopTheme.bg)
        .preferredColorScheme(.dark)
        .frame(minWidth: 760, minHeight: 560)
    }

    @ViewBuilder
    private var detailView: some View {
        if selectedBucketID == "home" {
            HomeView().environment(appState)
        } else if let bucket = reviewBuckets.first(where: { $0.id == selectedBucketID }) {
            ThoughtList(bucket: bucket, categories: categories)
        } else {
            EmptySelectionView()
        }
    }

    private var allBuckets: [ReviewBucket] {
        let home = ReviewBucket(id: "home", title: "Home", icon: "house.fill", color: SlopTheme.accent, items: [])
        return [home] + reviewBuckets
    }

    // MARK: - Bucketing
    // High Priority shows ALL open high-priority thoughts (regardless of due date).
    // Date-based buckets run first; High Priority may overlap — that's intentional.

    var reviewBuckets: [ReviewBucket] {
        let cal = Calendar.current
        let now = Date.now
        let open = thoughts.filter { $0.status == .open }

        let needsAttention = thoughts.filter { $0.status == .uncategorized }
        let overdue    = open.filter { ($0.dueDate.map { $0 < now && !cal.isDateInToday($0) }) ?? false }
        let today      = open.filter { $0.dueDate.map { cal.isDateInToday($0) } ?? false }
        let upcoming   = open.filter {
            guard let d = $0.dueDate else { return false }
            return d > now && !cal.isDateInToday(d)
                && (cal.dateComponents([.day], from: now, to: d).day ?? 99) <= 7
        }
        // All high priority open items — no date restriction.
        let highPriority = open.filter { $0.priority == .high }

        let stale = open.filter {
            guard $0.dueDate == nil, $0.priority != .high else { return false }
            let age = cal.dateComponents([.day], from: $0.createdAt, to: now).day ?? 0
            return age >= 30
        }
        let shown = Set((overdue + today + upcoming + stale).map(\.id))
        let other = open.filter { !shown.contains($0.id) && $0.priority != .high }

        return [
            ReviewBucket(id: "attention", title: "Needs Attention",  icon: "exclamationmark.triangle.fill", color: SlopTheme.bucketAlert,   items: needsAttention),
            ReviewBucket(id: "overdue",   title: "Overdue",          icon: "clock.badge.exclamationmark",  color: SlopTheme.bucketOverdue,  items: overdue),
            ReviewBucket(id: "today",     title: "Today",            icon: "sun.max.fill",                 color: SlopTheme.bucketToday,    items: today),
            ReviewBucket(id: "upcoming",  title: "Upcoming",         icon: "calendar",                     color: SlopTheme.bucketUpcoming, items: upcoming),
            ReviewBucket(id: "high",      title: "High Priority",    icon: "arrow.up.circle.fill",         color: SlopTheme.priorityHigh,   items: highPriority),
            ReviewBucket(id: "stale",     title: "Stale Ideas",      icon: "moon.zzz.fill",                color: SlopTheme.bucketStale,    items: stale),
            ReviewBucket(id: "other",     title: "Everything Else",  icon: "tray.full",                    color: SlopTheme.bucketOther,    items: other),
        ]
    }
}

// MARK: - Sidebar

private struct BucketSidebar: View {
    let buckets: [ReviewBucket]
    @Binding var selectedID: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("SLOPS")
                .font(.system(size: 10, weight: .semibold))
                .tracking(1.5)
                .foregroundStyle(SlopTheme.accent.opacity(0.7))
                .padding(.horizontal, 14)
                .padding(.top, 18)
                .padding(.bottom, 6)

            ForEach(buckets) { bucket in
                BucketRow(bucket: bucket, isSelected: selectedID == bucket.id) {
                    selectedID = bucket.id
                }
            }

            Spacer()
        }
        .background(SlopTheme.sidebar)
    }
}

private struct BucketRow: View {
    let bucket: ReviewBucket
    let isSelected: Bool
    let onTap: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: bucket.icon)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(isSelected ? bucket.color : SlopTheme.textSecondary)
                .frame(width: 18)

            Text(bucket.title)
                .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? SlopTheme.textPrimary : SlopTheme.textSecondary)
                .lineLimit(1)

            Spacer()

            if bucket.id != "home" && !bucket.items.isEmpty {
                Text("\(bucket.items.count)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(isSelected ? bucket.color : SlopTheme.textTertiary)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 7)
                .fill(isSelected
                    ? bucket.color.opacity(0.13)
                    : (isHovered ? SlopTheme.surface : Color.clear))
        )
        .padding(.horizontal, 6)
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .onHover { isHovered = $0 }
        .animation(.easeInOut(duration: 0.12), value: isHovered)
        .animation(.easeInOut(duration: 0.12), value: isSelected)
    }
}

// MARK: - Thought list

private struct ThoughtList: View {
    let bucket: ReviewBucket
    let categories: [Category]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: bucket.icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(bucket.color)
                Text(bucket.title)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(SlopTheme.textPrimary)
                Text("\(bucket.items.count)")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(SlopTheme.textTertiary)
                    .monospacedDigit()
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 14)

            Divider().overlay(SlopTheme.border)

            if bucket.items.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 32))
                        .foregroundStyle(SlopTheme.textDisabled)
                    Text("Nothing here")
                        .font(.system(size: 14))
                        .foregroundStyle(SlopTheme.textTertiary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(bucket.items) { thought in
                            ThoughtCard(thought: thought, categories: categories)
                        }
                    }
                    .padding(14)
                }
            }
        }
        .background(SlopTheme.bg)
    }
}

// MARK: - Thought card

private struct ThoughtCard: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @Bindable var thought: Thought
    let categories: [Category]

    @State private var isHovered = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(thought.rawText)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(SlopTheme.textPrimary)
                .lineLimit(4)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) {
                if thought.status == .uncategorized {
                    pendingChip
                } else {
                    if let cat = thought.category { categoryChip(cat.name) }
                    if let p = thought.priority   { priorityChip(p) }
                    if let due = thought.dueDate  { dateChip(due) }
                    if thought.recurrence != .none { recurrenceChip(thought.recurrence) }
                }
                Spacer()
                actionMenu
            }

            if let why = thought.aiReasoning, thought.status != .uncategorized {
                Text(why)
                    .font(.system(size: 11))
                    .foregroundStyle(SlopTheme.textTertiary)
                    .lineLimit(2)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(isHovered ? SlopTheme.surfaceHigh : SlopTheme.surface)
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(SlopTheme.border, lineWidth: 1))
        )
        .onHover { isHovered = $0 }
        .animation(.easeInOut(duration: 0.12), value: isHovered)
    }

    private var pendingChip: some View {
        HStack(spacing: 5) {
            Image(systemName: "hourglass").font(.system(size: 10))
            Text("processing…").font(.system(size: 11))
            Button("Retry") {
                Task { await appState.categorizer.retry(thoughtID: thought.id) }
            }
            .buttonStyle(.borderless)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(SlopTheme.accent)
        }
        .foregroundStyle(SlopTheme.bucketAlert)
    }

    private func categoryChip(_ name: String) -> some View {
        Menu {
            ForEach(categories) { cat in Button(cat.name) { assign(category: cat) } }
        } label: {
            Text(name)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(SlopTheme.textSecondary)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 5).fill(SlopTheme.surfaceHigh)
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(SlopTheme.border, lineWidth: 1)))
        }
        .menuStyle(.borderlessButton).fixedSize()
    }

    private func priorityChip(_ p: Priority) -> some View {
        Menu {
            ForEach(Priority.allCases.reversed(), id: \.self) { priority in
                Button(priority.label) { setPriority(priority) }
            }
        } label: {
            HStack(spacing: 4) {
                Circle().fill(p.color).frame(width: 6, height: 6)
                Text(p.label).font(.system(size: 11, weight: .medium)).foregroundStyle(p.color)
            }
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 5).fill(p.color.opacity(0.12)))
        }
        .menuStyle(.borderlessButton).fixedSize()
    }

    private func dateChip(_ date: Date) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "calendar").font(.system(size: 9))
            Text(date.formatted(date: .abbreviated, time: .omitted)).font(.system(size: 11))
        }
        .foregroundStyle(SlopTheme.textSecondary)
    }

    private func recurrenceChip(_ r: Recurrence) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "arrow.trianglehead.2.clockwise").font(.system(size: 9))
            Text(r.label).font(.system(size: 11))
        }
        .foregroundStyle(SlopTheme.textTertiary)
    }

    private var actionMenu: some View {
        Menu {
            Button("Mark done") { setStatus(.done) }
            Button("Archive") { setStatus(.archived) }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(isHovered ? SlopTheme.textSecondary : SlopTheme.textDisabled)
                .frame(width: 24, height: 24)
                .background(RoundedRectangle(cornerRadius: 5).fill(isHovered ? SlopTheme.surfaceHigh : Color.clear))
        }
        .menuStyle(.borderlessButton).fixedSize()
    }

    private func assign(category: Category) {
        thought.category = category; thought.corrected = true; thought.updatedAt = .now
        try? context.save()
    }
    private func setPriority(_ p: Priority) {
        thought.priority = p; thought.corrected = true; thought.updatedAt = .now
        try? context.save()
    }
    private func setStatus(_ s: ThoughtStatus) {
        thought.status = s; thought.updatedAt = .now
        try? context.save()
    }
}

// MARK: - Empty selection

private struct EmptySelectionView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "sidebar.left")
                .font(.system(size: 36))
                .foregroundStyle(SlopTheme.textDisabled)
            Text("Select a bucket")
                .font(.system(size: 15))
                .foregroundStyle(SlopTheme.textTertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SlopTheme.bg)
    }
}

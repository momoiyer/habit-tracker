import SwiftUI

struct GoalsSection: View {
    let store: GoalStore
    let habits: [Habit]
    let now: Date

    @State private var editor: Editor?
    @State private var storeRefreshID = UUID()

    var body: some View {
        GoalProgressSummary(goals: store.goals.filter { !tracksChecklist($0) }, habits: habits, date: now,
                            entries: store.entries, refreshID: storeRefreshID) { amounts in
            VStack(alignment: .leading, spacing: 12) {
                Text("Your goals")
                    .font(.title2.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                if store.loadFailed {
                    Text("Couldn’t load your goals.")
                    Button("Try again", action: store.reload)
                } else {
                    Button {
                        editor = Editor(goal: nil)
                    } label: {
                        Label("Add goal", systemImage: "target")
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    ForEach(store.goals) { goal in
                        goalRow(goal, count: amounts[goal.id])
                    }
                }
            }
        }
        .sheet(item: $editor) { editor in
            GoalEditor(store: store, habits: habits, goal: editor.goal)
        }
    }

    private func goalRow(_ goal: Goal, count: Int?) -> some View {
        Button {
            editor = Editor(goal: goal)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label {
                        Text(goal.title(in: habits))
                    } icon: {
                        ActivityIcon(symbol: goal.icon(in: habits))
                    }
                    .font(.headline)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .accessibilityHidden(true)
                }
                if tracksChecklist(goal) {
                    Text("Checklist in Daily")
                        .foregroundStyle(.secondary)
                } else if let count {
                    Text("\(count.formatted()) of \(goal.target.formatted()) \(goal.measureLabel(for: goal.target)) · \(goal.period.title)")
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("goal-progress")
                    ProgressView(value: Double(min(count, goal.target)), total: Double(goal.target))
                        .accessibilityHidden(true)
                } else {
                    Text("\(goal.target.formatted()) \(goal.measureLabel(for: goal.target)) · \(goal.period.title)")
                        .foregroundStyle(.secondary)
                    Text("No progress recorded")
                        .foregroundStyle(.secondary)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.background, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private func tracksChecklist(_ goal: Goal) -> Bool {
        guard case .habit(let id) = goal.source else { return false }
        return habits.first(where: { $0.id == id }).map { $0.isChecklist || $0.isNightBrushing } == true
    }

    private struct Editor: Identifiable {
        let id = UUID()
        let goal: Goal?
    }
}

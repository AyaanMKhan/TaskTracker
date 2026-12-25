import SwiftUI
import TaskCore

/// The list for today, or for a past day picked on the graph.
struct DayColumn: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let day = model.shownDay
        let entries = model.board.entries(on: day)
        let isToday = day == model.today

        VStack(alignment: .leading, spacing: 0) {
            header(day, entries)
                .padding(.horizontal, 28)
                .padding(.top, 22)
                .padding(.bottom, 14)
            if isToday {
                Composer().padding(.horizontal, 28).padding(.bottom, 10)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if isToday { MissedTasks() }
                    if entries.isEmpty {
                        Text(isToday ? "Nothing due today. Type a task above and press Return." : "Nothing was due this day.")
                            .font(.system(size: 14))
                            .foregroundStyle(Color.secondaryText)
                            .padding(.horizontal, 28)
                            .padding(.top, 12)
                    }
                    // Finished tasks sink below the open ones but stay in view.
                    ForEach(entries.filter { !$0.isDone } + entries.filter(\.isDone)) { TaskRow(entry: $0) }
                }
                .padding(.bottom, 24)
                .animation(reduceMotion ? nil : .snappy(duration: 0.3).delay(0.12), value: entries)
            }
        }
    }

    private func header(_ day: Day, _ entries: [Entry]) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(Words.relative(day, today: model.today)).font(.system(size: 24, weight: .bold))
            Text(day >= model.today - 6 ? Words.long(day) : "")
                .font(.system(size: 14))
                .foregroundStyle(Color.secondaryText)
            Spacer()
            if !entries.isEmpty {
                Text("\(entries.filter(\.isDone).count) of \(entries.count) done")
                    .font(.system(size: 14, weight: .medium))
                    .monospacedDigit()
            }
            HStack(spacing: 2) {
                Button("Previous day", systemImage: "chevron.left") { model.step(-1) }
                Button("Next day", systemImage: "chevron.right") { model.step(1) }
                    .disabled(day == model.today)
                if day != model.today { Button("Show today") { model.select(nil) }.padding(.leading, 6) }
            }
            .labelStyle(.automaticIcon)
        }
    }
}

/// Icon-only for buttons that have an icon, with the title kept for VoiceOver.
private struct AutomaticIcon: LabelStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.icon }
}
private extension LabelStyle where Self == AutomaticIcon {
    static var automaticIcon: AutomaticIcon { AutomaticIcon() }
}

private struct MissedTasks: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let missed = model.board.missedNeedingDecision(today: model.today)
        if !missed.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Missed. Still want to do \(missed.count == 1 ? "it" : "them")?").font(.system(size: 14, weight: .semibold))
                    Spacer()
                    if missed.count > 1 {
                        Button("Move all to today") { missed.forEach { model.moveToToday($0.id) } }
                    }
                }
                ForEach(missed) { entry in
                    HStack(spacing: 8) {
                        Text(entry.title).lineLimit(1)
                        Text(Words.relative(entry.day, today: model.today)).foregroundStyle(Color.secondaryText)
                        Spacer()
                        Button("Leave as missed") { model.leaveAsMissed(entry.id) }
                        Button("Move to today") { model.moveToToday(entry.id) }
                    }
                }
            }
            .font(.system(size: 13))
            .padding(14)
            .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(Color.line) }
            .padding(.horizontal, 28)
            .padding(.top, 4)
            .padding(.bottom, 12)
        }
    }
}

struct TaskRow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let entry: Entry
    @State private var isHovered = false
    @State private var isEditing = false

    var body: some View {
        let canToggle = Board.canToggle(entry.day, today: model.today)
        let canEdit = entry.day >= model.today
        HStack(alignment: .top, spacing: 12) {
            Button { model.setDone(entry.id, !entry.isDone) } label: {
                TickBox(isDone: entry.isDone, isMissed: entry.day < model.today && !entry.isDone)
                    .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.5), value: entry.isDone)
            }
            .buttonStyle(.plain)
            .disabled(!canToggle)
            .help(canToggle ? "" : "Only today and yesterday can be changed.")
            .accessibilityLabel(entry.title)
            .accessibilityValue(entry.isDone ? "Done" : "Not done")

            VStack(alignment: .leading, spacing: 3) {
                Text(entry.title)
                    .font(.system(size: 15, weight: .medium))
                    .strikethrough(entry.isDone, color: Color.secondaryText)
                    .foregroundStyle(entry.isDone ? Color.secondaryText : Color.primaryText)
                if !entry.note.isEmpty {
                    Text(entry.note).font(.system(size: 13)).foregroundStyle(Color.secondaryText).lineLimit(2)
                }
            }
            .padding(.top, 1)
            Spacer(minLength: 12)
            HStack(spacing: 10) {
                if let from = entry.carriedFrom {
                    let late = entry.day - from
                    Text("\(late) \(late == 1 ? "day" : "days") late")
                }
                if entry.ruleID != nil {
                    Image(systemName: "repeat").accessibilityLabel("Repeats")
                }
                if let minutes = entry.minutes { Text(Words.time(minutes)).monospacedDigit() }
                if canEdit {
                    Button("Edit \(entry.title)", systemImage: "ellipsis") { isEditing = true }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .opacity(isHovered || isEditing ? 1 : 0.35)
                        .popover(isPresented: $isEditing, arrowEdge: .trailing) {
                            TaskEditor(target: .entry(entry.id), isPresented: $isEditing)
                        }
                }
            }
            .font(.system(size: 13))
            .foregroundStyle(Color.secondaryText)
            .frame(height: 22)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 9)
        .background(isHovered ? Color.field : .clear)
        .contentShape(.rect)
        .onHover { isHovered = $0 }
        .onTapGesture { if canEdit { isEditing = true } }
        .contextMenu {
            if canEdit {
                Button("Edit") { isEditing = true }
                if let ruleID = entry.ruleID, model.board.rule(ruleID) != nil {
                    Button("Skip Today") { model.delete(entry.id) }
                    Button("Stop Repeating") { model.stopRepeating(ruleID) }
                } else {
                    Button("Delete") { model.delete(entry.id) }
                }
            }
        }
    }
}

import SwiftUI
import TaskCore

/// The list for the day being looked at: today, a past day, or a future day being planned.
struct DayColumn: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPickingDay = false

    var body: some View {
        let day = model.shownDay
        let entries = model.board.preview(on: day)
        let isToday = day == model.today

        VStack(alignment: .leading, spacing: 0) {
            header(day, entries)
                .padding(.horizontal, 28)
                .padding(.top, 22)
                .padding(.bottom, 14)
            if day >= model.today {
                Composer().padding(.horizontal, 28).padding(.bottom, 10)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if isToday { MissedTasks() }
                    if entries.isEmpty {
                        Text(emptyMessage(day))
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
            // A new day is a new list, so rows don't slide between days.
            .id(day)
        }
    }

    private func emptyMessage(_ day: Day) -> String {
        if day < model.today { return "Nothing was due this day." }
        return "Nothing \(day == model.today ? "due today" : "planned yet"). Type a task above and press Return."
    }

    private func header(_ day: Day, _ entries: [Entry]) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(Words.relative(day, today: model.today)).font(.system(size: 24, weight: .bold)).fixedSize()
            // Other days already have the date as their title.
            if (-1...6).contains(day - model.today) {
                ViewThatFits(in: .horizontal) {
                    Text(Words.long(day))
                    Text(Words.short(day))
                }
                .lineLimit(1)
                .font(.system(size: 14))
                .foregroundStyle(Color.secondaryText)
            }
            Spacer(minLength: 0)
            if !entries.isEmpty {
                Text(day > model.today ? "\(entries.count) planned" : "\(entries.filter(\.isDone).count) of \(entries.count) done")
                    .font(.system(size: 14, weight: .medium))
                    .monospacedDigit()
                    .fixedSize()
            }
            HStack(spacing: 2) {
                // Comes first so the arrows stay put while stepping through days.
                if day != model.today { Button("Show today") { model.select(nil) }.padding(.trailing, 6) }
                Button("Previous day", systemImage: "chevron.left") { model.step(-1) }
                Button("Go to date", systemImage: "calendar") { isPickingDay = true }
                    .help("Go to a date")
                    .popover(isPresented: $isPickingDay, arrowEdge: .bottom) {
                        DatePicker("Day", selection: pickedDay, displayedComponents: .date)
                            .datePickerStyle(.graphical)
                            .tint(Color.control)
                            .labelsHidden()
                            .padding()
                    }
                Button("Next day", systemImage: "chevron.right") { model.step(1) }
            }
            .labelStyle(.automaticIcon)
            .fixedSize()
        }
    }

    private var pickedDay: Binding<Date> {
        Binding { model.shownDay.date(minutes: 720) } set: {
            model.select(Day($0))
            isPickingDay = false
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
        // A repeating task on a day not laid out yet has no entry of its own, only its rule.
        let isPreview = model.board.entry(entry.id) == nil
        HStack(alignment: .top, spacing: 12) {
            Button { model.setDone(entry.id, !entry.isDone) } label: {
                TickBox(isDone: entry.isDone, isMissed: entry.day < model.today && !entry.isDone)
                    .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.5), value: entry.isDone)
            }
            .buttonStyle(.plain)
            .disabled(!canToggle)
            .help(canToggle ? "" : entry.day > model.today ? "You can tick this off on its day." : "Only today and yesterday can be changed.")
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
                            TaskEditor(target: isPreview ? .rule(entry.id) : .entry(entry.id), day: entry.day, isPresented: $isEditing)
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
                    Button(entry.day == model.today ? "Skip Today" : "Skip This Day") { model.skip(rule: ruleID, on: entry.day) }
                    Button("Stop Repeating") { model.stopRepeating(ruleID) }
                } else {
                    Button("Delete") { model.delete(entry.id) }
                }
            }
        }
    }
}

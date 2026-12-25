import SwiftUI
import TaskCore

struct UpcomingColumn: View {
    @Environment(AppModel.self) private var model

    /// One-off tasks after today, grouped by day.
    private var planned: [(day: Day, entries: [Entry])] {
        Dictionary(grouping: model.board.entries.filter { $0.day > model.today }, by: \.day)
            .keys.sorted().map { ($0, model.board.entries(on: $0)) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if !model.board.settings.setupDismissed && !(model.board.settings.macAlerts && model.board.settings.phoneAlerts) {
                    AlertSetup().padding(.bottom, 24)
                }
                Text("Upcoming").font(.system(size: 17, weight: .bold)).padding(.bottom, 8)
                if planned.isEmpty {
                    Text("Nothing planned. Pick a later day when you add a task and it waits here.")
                        .foregroundStyle(Color.secondaryText)
                }
                ForEach(planned, id: \.day) { group in
                    Text(Words.relative(group.day, today: model.today))
                        .fontWeight(.semibold)
                        .foregroundStyle(Color.secondaryText)
                        .padding(.top, 8)
                    ForEach(group.entries) { entry in
                        SideRow(title: entry.title, detail: entry.minutes.map(Words.time), target: .entry(entry.id))
                            .contextMenu {
                                Button("Move to Today") { model.moveToToday(entry.id) }
                                Button("Delete") { model.delete(entry.id) }
                            }
                    }
                }
                Text("Repeating").font(.system(size: 17, weight: .bold)).padding(.top, 28).padding(.bottom, 8)
                if model.board.rules.isEmpty {
                    Text("No repeating tasks. Choose Repeat when you add one.")
                        .foregroundStyle(Color.secondaryText)
                }
                ForEach(model.board.rules) { rule in
                    SideRow(title: rule.title, detail: Words.repeats(rule.weekdays), target: .rule(rule.id))
                        .contextMenu { Button("Stop Repeating") { model.stopRepeating(rule.id) } }
                }
            }
            .font(.system(size: 13))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 22)
            .padding(.top, 26)
            .padding(.bottom, 24)
        }
    }
}

private struct SideRow: View {
    let title: String
    let detail: String?
    let target: EditTarget
    @State private var isEditing = false
    @State private var isHovered = false

    var body: some View {
        Button { isEditing = true } label: {
            HStack(alignment: .firstTextBaseline) {
                Text(title).lineLimit(2).multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                if let detail { Text(detail).foregroundStyle(Color.secondaryText) }
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 8)
            .background(isHovered ? Color.line.opacity(0.5) : .clear, in: .rect(cornerRadius: 6))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, -8)
        .onHover { isHovered = $0 }
        .popover(isPresented: $isEditing, arrowEdge: .leading) { TaskEditor(target: target, isPresented: $isEditing) }
    }
}

private struct AlertSetup: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let settings = model.board.settings
        VStack(alignment: .leading, spacing: 10) {
            Text("Get reminded").font(.system(size: 17, weight: .bold))
            Text("Alerts arrive through the day until everything is done.").foregroundStyle(Color.secondaryText)
            if !settings.macAlerts {
                Button("Turn on Mac alerts") { Task { await model.setMacAlerts(true) } }.buttonStyle(BoardButtonStyle())
            }
            if !settings.phoneAlerts {
                Button("Turn on iPhone alerts") { Task { await model.setPhoneAlerts(true) } }.buttonStyle(BoardButtonStyle())
                Text("Uses a “Task Tracker” list in Apple Reminders. You can tick tasks off there too.").foregroundStyle(Color.secondaryText)
            }
            Button("Hide this") { model.updateSettings { $0.setupDismissed = true } }.buttonStyle(.link)
                .foregroundStyle(Color.primaryText)
        }
    }
}

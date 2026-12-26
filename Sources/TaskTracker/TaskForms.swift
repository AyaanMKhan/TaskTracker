import SwiftUI
import TaskCore

/// Always ready at the top of the list for today or a future day, and adds to that day. Options appear once there's something to add.
struct Composer: View {
    @Environment(AppModel.self) private var model
    @State private var draft = TaskDraft(day: Day(Date()))
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "plus").font(.system(size: 14, weight: .bold)).foregroundStyle(Color.secondaryText)
                TextField("Task name", text: $draft.title, prompt: Text("Add a task").foregroundStyle(Color.secondaryText))
                    .textFieldStyle(.plain)
                    .font(.system(size: 15))
                    .focused($isFocused)
                    .onSubmit(add)
                if !draft.cleanTitle.isEmpty {
                    Button("Add task", action: add).buttonStyle(BoardButtonStyle())
                }
            }
            .frame(height: 28)
            if !draft.title.isEmpty {
                TextField("Note", text: $draft.note, prompt: Text("Note (optional)").foregroundStyle(Color.secondaryText))
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .onSubmit(add)
                    .padding(.leading, 24)
                TaskOptions(draft: $draft).padding(.leading, 24)
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .background(Color.field, in: .rect(cornerRadius: 10))
        .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(isFocused ? Color.primaryText : .clear, lineWidth: 1.5) }
        .onAppear {
            draft.day = model.shownDay
            isFocused = true
        }
        .onChange(of: model.composerFocusRequests) { isFocused = true }
        // Follows the day being looked at, unless another day was chosen.
        .onChange(of: model.shownDay) { old, new in if draft.day == old { draft.day = max(new, model.today) } }
        .onChange(of: model.today) { _, new in draft.day = max(draft.day, new) }
    }

    private func add() {
        guard !draft.cleanTitle.isEmpty else { return }
        model.add(draft)
        draft = TaskDraft(day: model.shownDay)
        isFocused = true
    }
}

/// Day, time and repeat, shared by adding and editing.
struct TaskOptions: View {
    @Environment(AppModel.self) private var model
    @Binding var draft: TaskDraft
    var showsDay = true
    @State private var isPickingDay = false
    @State private var isPickingRepeat = false

    var body: some View {
        HStack(spacing: 8) {
            if showsDay {
                Menu {
                    ForEach(0..<7) { offset in
                        Button(Words.relative(model.today + offset, today: model.today)) { draft.day = model.today + offset }
                    }
                    Divider()
                    Button("Pick a Date…") { isPickingDay = true }
                } label: {
                    Label(Words.relative(draft.day, today: model.today), systemImage: "calendar")
                }
                .popover(isPresented: $isPickingDay) {
                    DatePicker("Day", selection: dayBinding, in: model.today.date()..., displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .tint(Color.control)
                        .labelsHidden()
                        .padding()
                }
            }
            if draft.minutes == nil {
                Button("Add time", systemImage: "clock") {
                    let hour = Calendar.current.component(.hour, from: Date())
                    draft.minutes = min(hour + 1, 23) * 60
                }
            } else {
                HStack(spacing: 2) {
                    DatePicker("Time", selection: .minutes($draft.minutes), displayedComponents: .hourAndMinute).labelsHidden()
                    Button("Remove time", systemImage: "xmark.circle.fill") { draft.minutes = nil }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                }
            }
            Button(draft.weekdays.isEmpty ? "Repeat" : Words.repeats(draft.weekdays), systemImage: "repeat") { isPickingRepeat = true }
                .popover(isPresented: $isPickingRepeat, arrowEdge: .bottom) { RepeatPicker(weekdays: $draft.weekdays) }
        }
        .fixedSize()
    }

    private var dayBinding: Binding<Date> {
        Binding { draft.day.date(minutes: 720) } set: {
            draft.day = Day($0)
            isPickingDay = false
        }
    }
}

extension Binding where Value == Date {
    static func minutes(_ minutes: Binding<Int?>) -> Binding<Date> {
        Binding { Day(2026, 1, 1).date(minutes: minutes.wrappedValue ?? 0) } set: {
            let p = Calendar.current.dateComponents([.hour, .minute], from: $0)
            minutes.wrappedValue = p.hour! * 60 + p.minute!
        }
    }
}

private struct RepeatPicker: View {
    @Binding var weekdays: Set<Int>

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button("Every day") { weekdays = Set(1...7) }
                Button("Weekdays") { weekdays = [2, 3, 4, 5, 6] }
                Button("Never") { weekdays = [] }
            }
            HStack(spacing: 4) {
                ForEach(Words.orderedWeekdays, id: \.self) { n in
                    let isOn = weekdays.contains(n)
                    Button(Words.shortWeekday(n)) { weekdays.formSymmetricDifference([n]) }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(isOn ? Color.onFill : Color.primaryText)
                        .frame(width: 38, height: 28)
                        .background(isOn ? Color.fill : Color.field, in: .rect(cornerRadius: 6))
                        .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
        }
        .padding(16)
    }
}

struct TaskEditor: View {
    @Environment(AppModel.self) private var model
    let target: EditTarget
    /// The day it was opened from, which a repeating task can skip.
    var day: Day?
    @Binding var isPresented: Bool
    @State private var draft: TaskDraft?

    private var ruleID: UUID? {
        switch target {
        case .rule(let id): id
        case .entry(let id): model.board.entry(id)?.ruleID.flatMap { model.board.rule($0)?.id }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let binding = Binding($draft) {
                TextField("Task name", text: binding.title)
                    .font(.system(size: 15, weight: .medium))
                    .onSubmit(save)
                TextField("Note", text: binding.note, axis: .vertical).lineLimit(2...5)
                // A repeating task follows its weekdays, so a single day doesn't apply.
                TaskOptions(draft: binding, showsDay: binding.wrappedValue.weekdays.isEmpty)
                if ruleID != nil {
                    Text("Changes apply from today on. Past days stay as they were.")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.secondaryText)
                }
                HStack {
                    if let ruleID {
                        if let day {
                            Button(day == model.today ? "Skip today" : "Skip this day") { close { model.skip(rule: ruleID, on: day) } }
                        }
                        Button("Stop repeating") { close { model.stopRepeating(ruleID) } }
                    } else if case .entry(let id) = target {
                        Button("Delete") { close { model.delete(id) } }
                    }
                    Spacer()
                    Button("Save", action: save)
                        .buttonStyle(BoardButtonStyle())
                        .keyboardShortcut(.defaultAction)
                        .disabled(binding.wrappedValue.cleanTitle.isEmpty)
                }
            }
        }
        .textFieldStyle(.roundedBorder)
        .padding(18)
        .frame(width: 400)
        .onAppear(perform: load)
    }

    private func load() {
        if let ruleID, let rule = model.board.rule(ruleID) {
            draft = TaskDraft(title: rule.title, note: rule.note, day: max(rule.startDay, model.today),
                              minutes: rule.minutes, weekdays: rule.weekdays)
        } else if case .entry(let id) = target, let entry = model.board.entry(id) {
            draft = TaskDraft(title: entry.title, note: entry.note, day: entry.day, minutes: entry.minutes)
        }
    }

    private func save() {
        guard let draft, !draft.cleanTitle.isEmpty else { return }
        close { model.save(draft, to: target) }
    }

    /// Closes first, so the popover isn't left attached to a row that's gone.
    private func close(_ action: () -> Void) {
        isPresented = false
        action()
    }
}

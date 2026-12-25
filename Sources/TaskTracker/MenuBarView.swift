import SwiftUI
import TaskCore

struct MenuBarLabel: View {
    let model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let left = model.openToday.count
        Image(systemName: left == 0 && model.todayTally.total > 0 ? "checkmark.square.fill" : "checkmark.square")
            // This label lives as long as the app, so it can reopen a closed window for alerts.
            .onAppear { model.openMainWindow = { [openWindow] in openWindow(id: "main"); NSApp.activate() } }
        if left > 0 { Text("\(left)") }
    }
}

struct MenuBarView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow
    @State private var title = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        let open = model.openToday
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("\(model.streak.current)-day streak").font(.system(size: 15, weight: .bold))
                Spacer()
                Text(model.todayTally.total == 0 ? "Nothing due" : "\(model.todayTally.done) of \(model.todayTally.total) done")
                    .font(.system(size: 13, weight: .medium)).monospacedDigit()
            }
            .foregroundStyle(Color.chalk)
            .padding(14)
            .background(Color.board)

            TextField("Task name", text: $title, prompt: Text("Add a task for today").foregroundStyle(Color.secondaryText))
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .focused($isFocused)
                .onSubmit {
                    model.add(TaskDraft(title: title, day: model.today))
                    title = ""
                }
                .padding(14)
            Divider()
            if open.isEmpty {
                Text(model.todayTally.total == 0 ? "Nothing due today." : "Everything is done today.")
                    .foregroundStyle(Color.secondaryText)
                    .padding(14)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(open) { entry in
                        Button { model.setDone(entry.id, true) } label: {
                            HStack(spacing: 10) {
                                TickBox(isDone: false, size: 18)
                                Text(entry.title).lineLimit(1)
                                Spacer()
                                if let m = entry.minutes { Text(Words.time(m)).foregroundStyle(Color.secondaryText) }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Complete \(entry.title)")
                    }
                }
                .padding(.vertical, 6)
            }
            .frame(height: open.isEmpty ? 0 : min(CGFloat(open.count) * 30 + 12, 260))
            Divider()
            HStack {
                Button("Open Task Tracker") {
                    openWindow(id: "main")
                    NSApp.activate()
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
            .padding(12)
        }
        .font(.system(size: 13))
        .foregroundStyle(Color.primaryText)
        .background(Color.canvas)
        .frame(width: 300)
        .onAppear {
            isFocused = true
            model.checkPhone()
        }
    }
}

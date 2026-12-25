import SwiftUI
import TaskCore

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var opensAtLogin = false

    var body: some View {
        let settings = model.board.settings
        Form {
            Section("Alerts") {
                Toggle("Alert on this Mac", isOn: Binding { settings.macAlerts } set: { on in Task { await model.setMacAlerts(on) } })
                Toggle("Alert on iPhone", isOn: Binding { settings.phoneAlerts } set: { on in Task { await model.setPhoneAlerts(on) } })
                Text("iPhone alerts go through a “Task Tracker” list in Apple Reminders. Tick a task there and it’s ticked here once this Mac is awake and online. If this Mac then alerts you twice, turn off one of the two here or silence Reminders on this Mac.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section("Check-ins") {
                ForEach(Array(settings.checkIns.enumerated()), id: \.offset) { index, minutes in
                    HStack {
                        DatePicker("Remind me at", selection: time(index), displayedComponents: .hourAndMinute)
                        Button("Remove \(Words.time(minutes))", systemImage: "minus.circle") {
                            model.updateSettings { _ = $0.checkIns.remove(at: index) }
                        }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                    }
                }
                Button("Add check-in") {
                    model.updateSettings { s in
                        let free = stride(from: 12 * 60, to: 24 * 60, by: 30).first { !s.checkIns.contains($0) }
                        if let free { s.checkIns.append(free) }
                    }
                }
            }
            Section("General") {
                Toggle("Play a sound when a task is done", isOn: Binding { settings.sound } set: { on in model.updateSettings { $0.sound = on } })
                Toggle("Open at login", isOn: Binding { opensAtLogin } set: {
                    model.setOpensAtLogin($0)
                    opensAtLogin = model.opensAtLogin
                })
                Button("Show data folder") { NSWorkspace.shared.open(model.dataFolder) }
            }
            if let problem = model.problem { Text(problem).fontWeight(.semibold) }
        }
        .formStyle(.grouped)
        .tint(Color.control)
        .frame(width: 460, height: 560)
        .onAppear { opensAtLogin = model.opensAtLogin }
    }

    /// Rows keep their place while being edited. Order doesn't matter to the alerts.
    private func time(_ index: Int) -> Binding<Date> {
        .minutes(Binding {
            let all = model.board.settings.checkIns
            return all.indices.contains(index) ? all[index] : nil
        } set: { new in
            guard let new else { return }
            model.updateSettings { if $0.checkIns.indices.contains(index) { $0.checkIns[index] = new } }
        })
    }
}

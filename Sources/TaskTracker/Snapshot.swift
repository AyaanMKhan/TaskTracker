#if DEBUG
import AppKit
import SwiftUI
import TaskCore

/// Development aid: renders the window with sample data to a PNG, then quits.
enum Snapshot {
    @MainActor
    static func runIfRequested(model: AppModel) {
        let env = ProcessInfo.processInfo.environment
        guard let path = env["TASKTRACKER_SNAPSHOT"] else { return }
        NSApp.appearance = NSAppearance(named: env["TASKTRACKER_DARK"] == nil ? .aqua : .darkAqua)
        if env["TASKTRACKER_FINISH"] != nil { model.openToday.forEach { model.setDone($0.id, true) } }
        if let back = env["TASKTRACKER_BACK"].flatMap(Int.init) { model.step(-back) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            let root: NSView?
            if env["TASKTRACKER_VIEW"] == "reopen" {
                checkReopening(model)
                return
            }
            if let name = env["TASKTRACKER_VIEW"] {
                let host = NSHostingView(rootView: panel(name, model).environment(model).background(Color.canvas))
                let window = NSWindow(contentRect: CGRect(origin: .zero, size: host.fittingSize), styleMask: .borderless, backing: .buffered, defer: false)
                window.contentView = host
                window.orderFront(nil)
                root = host
            } else {
                let window = NSApp.windows.first(where: \.canBecomeMain)
                if let w = env["TASKTRACKER_WIDTH"].flatMap(Double.init) { window?.setContentSize(NSSize(width: w, height: 640)) }
                root = window?.contentView?.superview
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                if let root, let rep = root.bitmapImageRepForCachingDisplay(in: root.bounds) {
                    root.cacheDisplay(in: root.bounds, to: rep)
                    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
                }
                NSApp.terminate(nil)
            }
        }
    }
}

extension Snapshot {
    @MainActor
    private static func panel(_ name: String, _ model: AppModel) -> AnyView {
        switch name {
        case "settings": AnyView(SettingsView())
        case "editor":
            AnyView(TaskEditor(target: .entry(model.board.entries(on: model.today).first { $0.minutes != nil }!.id), isPresented: .constant(true)))
        case "editor-once":
            AnyView(TaskEditor(target: .entry(model.openToday.first { $0.ruleID == nil }!.id), isPresented: .constant(true)))
        default: AnyView(MenuBarView())
        }
    }

    /// Closes the window, then reopens it the way clicking an alert does.
    @MainActor
    private static func checkReopening(_ model: AppModel) {
        func isOpen() -> Bool { NSApp.windows.contains { $0.canBecomeMain && $0.isVisible } }
        let before = isOpen()
        NSApp.windows.filter(\.canBecomeMain).forEach { $0.close() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            let closed = !isOpen()
            model.openMainWindow()
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                let path = ProcessInfo.processInfo.environment["TASKTRACKER_SNAPSHOT"]!
                try? "open \(before), closed \(closed), reopened \(isOpen())\n".write(toFile: path, atomically: true, encoding: .utf8)
                NSApp.terminate(nil)
            }
        }
    }
}

extension Board {
    static func sample(today: Day) -> Board {
        var b = Board()
        if ProcessInfo.processInfo.environment["TASKTRACKER_EMPTY"] != nil { return b }
        b.advance(to: today)
        var random = SystemRandomNumberGenerator()
        for back in (1...330).reversed() {
            let day = today - back
            let total = Int.random(in: back > 250 ? 0...3 : 1...8, using: &random)
            let perfect = back <= 12 || Int.random(in: 0..<3, using: &random) > 0
            for n in 0..<total {
                b.seed(Entry(day: day, title: "Task \(n + 1)", note: "",
                             completedAt: perfect || n % 2 == 0 ? day.date(minutes: 900) : nil,
                             resolution: .leftAsMissed))
            }
        }
        b.seed(Entry(day: today - 13, title: "Break", note: "", resolution: .leftAsMissed))
        if ProcessInfo.processInfo.environment["TASKTRACKER_MISSED"] != nil {
            b.seed(Entry(day: today - 1, title: "Renew passport"))
            b.seed(Entry(day: today - 3, title: "Call the bank"))
        }
        b.add(TaskDraft(title: "Gym", day: today, minutes: 18 * 60, weekdays: Set(1...7)), today: today)
        b.add(TaskDraft(title: "Email Sam about the lease", note: "Ask whether the deposit can be split", day: today), today: today)
        b.add(TaskDraft(title: "Read 20 pages", day: today, weekdays: Set(1...7)), today: today)
        b.add(TaskDraft(title: "Laundry", day: today), today: today)
        b.add(TaskDraft(title: "Book dentist", day: today + 1, minutes: 9 * 60), today: today)
        b.add(TaskDraft(title: "Return library books", day: today + 4), today: today)
        b.add(TaskDraft(title: "Water plants", day: today + 1, weekdays: [2, 5]), today: today)
        if let done = b.entries(on: today).first(where: { $0.title == "Laundry" }) {
            b.setDone(done.id, true, today: today, now: Date())
        }
        return b
    }
}
#endif

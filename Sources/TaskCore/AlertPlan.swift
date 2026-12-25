import Foundation

public struct PlannedAlert: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case checkIn
        /// `id` is an entry's id, or a rule's id when that day isn't laid out yet.
        case task(id: UUID)
    }
    public var kind: Kind
    public var day: Day
    public var fireDate: Date
    public var title: String
    public var body: String
    /// A single line that makes sense in the Reminders app.
    public var phoneTitle: String

    public var key: String {
        switch kind {
        case .checkIn: "checkin|\(day)|\(Int(fireDate.timeIntervalSince1970))"
        case .task(let id): "task|\(day)|\(id.uuidString)"
        }
    }
}

extension Board {
    /// Everything that should still fire over the next `days` days. Planning ahead
    /// means alerts arrive even if the app or the Mac is off.
    public func plannedAlerts(now: Date, days: Int = 7, timeZone: TimeZone = .current) -> [PlannedAlert] {
        let today = Day(now, timeZone: timeZone)
        let streak = Streak(tallies: tallies(), today: today)
        var alerts: [PlannedAlert] = []

        for offset in 0..<days {
            let day = today + offset
            let open = preview(on: day).filter { !$0.isDone }
            guard !open.isEmpty else { continue }
            let names = Board.nameList(open.map(\.title))

            for minutes in Set(settings.checkIns).sorted() {
                let count = "\(open.count) \(open.count == 1 ? "task" : "tasks") left"
                var body = names
                if offset == 0 && minutes == settings.checkIns.max() && streak.current > 0 {
                    body += streak.freezes > 0
                        ? "\nFinish by midnight or a freeze gets used."
                        : "\nYour \(streak.current)-day streak ends at midnight."
                }
                alerts.append(PlannedAlert(kind: .checkIn, day: day,
                                           fireDate: day.date(minutes: minutes, timeZone: timeZone),
                                           title: count, body: body,
                                           phoneTitle: "\(open.count) left: \(names)"))
            }
            for entry in open {
                guard let minutes = entry.minutes else { continue }
                alerts.append(PlannedAlert(kind: .task(id: entry.id), day: day,
                                           fireDate: day.date(minutes: minutes, timeZone: timeZone),
                                           title: entry.title, body: entry.note, phoneTitle: entry.title))
            }
        }
        return alerts.filter { $0.fireDate > now }.sorted { $0.fireDate < $1.fireDate }
    }

    static func nameList(_ titles: [String], limit: Int = 3) -> String {
        let shown = titles.prefix(limit).joined(separator: ", ")
        let rest = titles.count - limit
        return rest > 0 ? "\(shown) and \(rest) more" : shown
    }
}

import Foundation

/// What the user types: the shape shared by adding and editing.
public struct TaskDraft: Equatable, Sendable {
    public var title: String
    public var note: String
    public var day: Day
    /// Minutes after midnight.
    public var minutes: Int?
    /// Days it repeats on (1 is Sunday). Empty means one-off.
    public var weekdays: Set<Int>

    public init(title: String = "", note: String = "", day: Day, minutes: Int? = nil, weekdays: Set<Int> = []) {
        self.title = title
        self.note = note
        self.day = day
        self.minutes = minutes
        self.weekdays = weekdays
    }

    public var cleanTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
}

/// One task on one day. Repeating tasks leave a separate entry each day,
/// so later edits never rewrite history.
public struct Entry: Identifiable, Codable, Equatable, Sendable {
    public enum Resolution: String, Codable, Sendable { case moved, leftAsMissed }

    public var id = UUID()
    public var ruleID: UUID?
    public var day: Day
    public var title: String
    public var note: String
    public var minutes: Int?
    public var completedAt: Date?
    /// The day this was first due, when it was moved forward after being missed.
    public var carriedFrom: Day?
    /// The entry this was moved from.
    public var movedFromID: UUID?
    /// What the user chose to do with it after missing it.
    public var resolution: Resolution?

    public var isDone: Bool { completedAt != nil }

    public init(id: UUID = UUID(), ruleID: UUID? = nil, day: Day, title: String, note: String = "", minutes: Int? = nil,
                completedAt: Date? = nil, carriedFrom: Day? = nil, movedFromID: UUID? = nil, resolution: Resolution? = nil) {
        self.id = id
        self.ruleID = ruleID
        self.day = day
        self.title = title
        self.note = note
        self.minutes = minutes
        self.completedAt = completedAt
        self.carriedFrom = carriedFrom
        self.movedFromID = movedFromID
        self.resolution = resolution
    }
}

/// A repeating task.
public struct Rule: Identifiable, Codable, Equatable, Sendable {
    public var id = UUID()
    public var title: String
    public var note: String
    public var minutes: Int?
    public var weekdays: Set<Int>
    public var startDay: Day
    public var skippedDays: Set<Day> = []

    public func isDue(on day: Day) -> Bool {
        day >= startDay && weekdays.contains(day.weekday) && !skippedDays.contains(day)
    }
}

public struct Settings: Codable, Equatable, Sendable {
    /// Minutes after midnight.
    public var checkIns: [Int] = [10 * 60, 14 * 60, 18 * 60, 21 * 60]
    public var macAlerts = false
    public var phoneAlerts = false
    public var sound = true
    public var setupDismissed = false
    public init() {}
}

public struct DayTally: Equatable, Sendable {
    public var total = 0
    public var done = 0
    public var isPerfect: Bool { total > 0 && done == total }
    /// Graph shade, 0 to 4.
    public var level: Int { min((done + 1) / 2, 4) }
    public init(total: Int = 0, done: Int = 0) { self.total = total; self.done = done }
}

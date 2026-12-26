import Foundation

/// All task data and the rules that change it. Contains no clock:
/// callers pass in today, which keeps midnight behaviour testable.
public struct Board: Codable, Equatable, Sendable {
    public private(set) var version = 1
    public private(set) var entries: [Entry] = []
    public private(set) var rules: [Rule] = []
    /// The last day repeating tasks were laid out for.
    public private(set) var generatedThrough: Day?
    public var settings = Settings()

    public init() {}

    // MARK: Time passing

    /// Lays out repeating tasks for every day up to today, including days the app was closed.
    @discardableResult
    public mutating func advance(to today: Day) -> Bool {
        guard let last = generatedThrough else {
            generatedThrough = today
            return true
        }
        guard last < today else { return false }
        for ordinal in (last.ordinal + 1)...today.ordinal {
            let day = Day(ordinal: ordinal)
            for rule in rules { layOut(rule, on: day) }
        }
        generatedThrough = today
        return true
    }

    private mutating func layOut(_ rule: Rule, on day: Day) {
        guard rule.isDue(on: day), !entries.contains(where: { $0.ruleID == rule.id && $0.day == day }) else { return }
        entries.append(Entry(ruleID: rule.id, day: day, title: rule.title, note: rule.note, minutes: rule.minutes))
    }

    // MARK: Reading

    /// Timed tasks first in time order, then the rest in the order they were added.
    public func entries(on day: Day) -> [Entry] {
        entries.enumerated()
            .filter { $0.element.day == day }
            .sorted { a, b in
                let (x, y) = (a.element.minutes ?? .max, b.element.minutes ?? .max)
                return x == y ? a.offset < b.offset : x < y
            }
            .map(\.element)
    }

    /// Tasks for a day, including repeating ones not laid out yet.
    public func preview(on day: Day) -> [Entry] {
        var list = entries(on: day)
        if day > (generatedThrough ?? day) {
            list += rules.filter { $0.isDue(on: day) }.map {
                // The rule's id keeps identity stable between redraws.
                Entry(id: $0.id, ruleID: $0.id, day: day, title: $0.title, note: $0.note, minutes: $0.minutes)
            }
            list.sort { ($0.minutes ?? .max) < ($1.minutes ?? .max) }
        }
        return list
    }

    public func entry(_ id: UUID) -> Entry? { entries.first { $0.id == id } }
    public func rule(_ id: UUID) -> Rule? { rules.first { $0.id == id } }

    public func tallies() -> [Day: DayTally] {
        entries.reduce(into: [:]) { result, entry in
            result[entry.day, default: DayTally()].total += 1
            if entry.isDone { result[entry.day]!.done += 1 }
        }
    }

    /// One-off tasks that were missed and still need a decision.
    public func missedNeedingDecision(today: Day) -> [Entry] {
        entries
            .filter { $0.day < today && !$0.isDone && $0.ruleID == nil && $0.resolution == nil }
            .sorted { $0.day < $1.day }
    }

    /// Today and yesterday can be ticked. Older days are locked.
    public static func canToggle(_ day: Day, today: Day) -> Bool { day == today || day == today - 1 }

    // MARK: Changing

    public mutating func add(_ draft: TaskDraft, today: Day) {
        guard !draft.cleanTitle.isEmpty else { return }
        let day = max(draft.day, today)
        if draft.weekdays.isEmpty {
            entries.append(Entry(day: day, title: draft.cleanTitle, note: draft.note, minutes: draft.minutes))
        } else {
            let rule = Rule(title: draft.cleanTitle, note: draft.note, minutes: draft.minutes,
                            weekdays: draft.weekdays, startDay: day)
            rules.append(rule)
            layOut(rule, on: today)
        }
    }

    public mutating func setDone(_ id: UUID, _ done: Bool, today: Day, now: Date) {
        guard let i = entries.firstIndex(where: { $0.id == id }),
              Board.canToggle(entries[i].day, today: today), entries[i].isDone != done else { return }
        entries[i].completedAt = done ? now : nil
        if done && entries[i].day < today {
            // It was finished after all, so an unfinished moved copy is redundant.
            entries[i].resolution = nil
            removeOpenCopies(of: id)
        }
    }

    // Steps used by ticks from the phone, which skip the lock on older days.

    mutating func finish(at index: Int, on date: Date) {
        entries[index].completedAt = date
        entries[index].resolution = nil
    }

    mutating func removeOpenCopies(of id: UUID) {
        entries.removeAll { $0.movedFromID == id && !$0.isDone }
    }

    /// Finishes a missed one-off on a later day. The original day stays missed.
    mutating func finishLate(_ entry: Entry, on day: Day, at date: Date) {
        if let copy = entries.firstIndex(where: { $0.movedFromID == entry.id }) {
            if !entries[copy].isDone { entries[copy].completedAt = date }
            return
        }
        guard let i = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        entries[i].resolution = .moved
        entries.append(Entry(day: day, title: entry.title, note: entry.note, minutes: entry.minutes, completedAt: date,
                             carriedFrom: entry.carriedFrom ?? entry.day, movedFromID: entry.id))
    }

    /// Moves a missed task to today. The original day stays missed.
    public mutating func moveToToday(_ id: UUID, today: Day) {
        guard let i = entries.firstIndex(where: { $0.id == id }) else { return }
        let old = entries[i]
        guard !old.isDone, old.day != today else { return }
        if old.day > today {
            entries[i].day = today
            return
        }
        guard old.resolution == nil else { return }
        entries[i].resolution = .moved
        entries.append(Entry(day: today, title: old.title, note: old.note, minutes: old.minutes,
                             carriedFrom: old.carriedFrom ?? old.day, movedFromID: old.id))
    }

    public mutating func leaveAsMissed(_ id: UUID, today: Day) {
        guard let i = entries.firstIndex(where: { $0.id == id }), entries[i].day < today else { return }
        entries[i].resolution = .leftAsMissed
    }

    /// Saves edits to a task that is due today or later.
    public mutating func update(entry id: UUID, with draft: TaskDraft, today: Day) {
        guard !draft.cleanTitle.isEmpty, let i = entries.firstIndex(where: { $0.id == id }),
              entries[i].day >= today else { return }
        if let ruleID = entries[i].ruleID, rule(ruleID) != nil {
            update(rule: ruleID, with: draft, today: today)
            return
        }
        entries[i].title = draft.cleanTitle
        entries[i].note = draft.note
        entries[i].minutes = draft.minutes
        entries[i].day = max(draft.day, today)
        guard !draft.weekdays.isEmpty else { return }

        // A one-off became repeating.
        let rule = Rule(title: draft.cleanTitle, note: draft.note, minutes: draft.minutes,
                        weekdays: draft.weekdays, startDay: entries[i].day)
        rules.append(rule)
        if entries[i].day == today && rule.isDue(on: today) {
            entries[i].ruleID = rule.id
        } else if !entries[i].isDone {
            entries.remove(at: i)
            layOut(rule, on: today)
        }
    }

    public mutating func update(rule id: UUID, with draft: TaskDraft, today: Day) {
        guard !draft.cleanTitle.isEmpty, let r = rules.firstIndex(where: { $0.id == id }) else { return }
        let todays = entries.firstIndex { $0.ruleID == id && $0.day == today }
        if let t = todays {
            entries[t].title = draft.cleanTitle
            entries[t].note = draft.note
            entries[t].minutes = draft.minutes
        }
        if draft.weekdays.isEmpty {
            // It stopped repeating, so keep it once.
            rules.remove(at: r)
            if let t = todays {
                entries[t].ruleID = nil
                if !entries[t].isDone { entries[t].day = max(draft.day, today) }
            } else {
                add(draft, today: today)
            }
            return
        }
        rules[r].title = draft.cleanTitle
        rules[r].note = draft.note
        rules[r].minutes = draft.minutes
        rules[r].weekdays = draft.weekdays
        if let t = todays {
            if !rules[r].isDue(on: today) && !entries[t].isDone { entries.remove(at: t) }
        } else {
            layOut(rules[r], on: today)
        }
    }

    /// Removes a task due today or later. A repeating task is only skipped for that day.
    public mutating func delete(entry id: UUID, today: Day) {
        guard let i = entries.firstIndex(where: { $0.id == id }), entries[i].day >= today else { return }
        if let r = rules.firstIndex(where: { $0.id == entries[i].ruleID }) {
            rules[r].skippedDays.insert(entries[i].day)
        }
        entries.remove(at: i)
    }

    /// Skips a repeating task on one day, today or later, whether or not that day is laid out yet.
    public mutating func skip(rule id: UUID, on day: Day, today: Day) {
        guard day >= today, let r = rules.firstIndex(where: { $0.id == id }) else { return }
        rules[r].skippedDays.insert(day)
        entries.removeAll { $0.ruleID == id && $0.day == day }
    }

    /// Stops a repeating task. Past days are kept, and today's goes too unless it's done.
    public mutating func stopRepeating(_ id: UUID, today: Day) {
        rules.removeAll { $0.id == id }
        entries.removeAll { $0.ruleID == id && $0.day >= today && !$0.isDone }
    }

    /// Adds a finished or missed day directly. Used for sample data and tests.
    public mutating func seed(_ entry: Entry) { entries.append(entry) }
}

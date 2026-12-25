import Foundation

/// Identifies one task on one day in a form short enough to sit in a reminder's note.
public struct PhoneRef: Hashable, Sendable {
    public let day: Day
    public let code: String

    init(id: UUID, day: Day) {
        self.day = day
        code = String(id.uuidString.prefix(8))
    }

    public var text: String { "Ref \(day) \(code)" }

    /// Finds a ref anywhere in a note, since the note can be edited on the phone.
    public init?(in note: String) {
        guard let match = note.firstMatch(of: #/Ref (\d{4})-(\d{2})-(\d{2}) ([0-9A-F]{8})/#),
              let y = Int(match.1), let m = Int(match.2), let d = Int(match.3),
              (1...12).contains(m), (1...31).contains(d) else { return nil }
        day = Day(y, m, d)
        code = String(match.4)
    }

    func matches(_ id: UUID) -> Bool { id.uuidString.hasPrefix(code) }
}

/// A task that can be ticked off on the phone.
public struct PhoneItem: Equatable, Sendable {
    public var ref: PhoneRef
    public var title: String
    /// Nil for a silent item: a task with no time, or one whose time has passed.
    public var alertDate: Date?
}

extension Board {
    /// Everything still open today, plus timed tasks over the coming days so their alerts arrive with the Mac off.
    public func phoneItems(now: Date, days: Int = 7, timeZone: TimeZone = .current) -> [PhoneItem] {
        let today = Day(now, timeZone: timeZone)
        return (0..<days).flatMap { offset -> [PhoneItem] in
            let day = today + offset
            return preview(on: day).filter { !$0.isDone && (offset == 0 || $0.minutes != nil) }.map { entry in
                let date = entry.minutes.map { day.date(minutes: $0, timeZone: timeZone) }
                // A repeating task's own id exists before its day is laid out, so its ref never changes.
                return PhoneItem(ref: PhoneRef(id: entry.ruleID ?? entry.id, day: day), title: entry.title,
                                 alertDate: date.flatMap { $0 > now ? $0 : nil })
            }
        }
    }

    /// Records a tick made on the phone, using the time it was made rather than when the Mac heard about it.
    /// Unlike a tick on the Mac, it can reach any past day.
    public mutating func completeFromPhone(_ ref: PhoneRef, at date: Date, today: Day, timeZone: TimeZone = .current) {
        guard let i = entries.firstIndex(where: {
            if let ruleID = $0.ruleID { return ref.matches(ruleID) && $0.day == ref.day }
            return ref.matches($0.id)
        }), !entries[i].isDone else { return }
        let entry = entries[i]
        let tickedOn = min(Day(date, timeZone: timeZone), today)

        // A timed item shows its date, so ticking it the day after corrects yesterday, as on the Mac.
        if tickedOn <= entry.day + (entry.minutes == nil ? 0 : 1) {
            finish(at: i, on: date)
            removeOpenCopies(of: entry.id)
        } else if let ruleID = entry.ruleID {
            // An undated item left over from an earlier day means the one due when it was ticked.
            guard entry.minutes == nil,
                  let current = entries.firstIndex(where: { $0.ruleID == ruleID && $0.day == tickedOn && !$0.isDone })
            else { return }
            finish(at: current, on: date)
        } else {
            finishLate(entry, on: tickedOn, at: date)
        }
    }
}

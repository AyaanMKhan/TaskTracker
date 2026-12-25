public struct Streak: Equatable, Sendable {
    public static let daysPerFreeze = 7
    public static let maxFreezes = 2

    public private(set) var current = 0
    public private(set) var longest = 0
    public private(set) var freezes = 0
    /// Missed days that a freeze covered.
    public private(set) var frozenDays: Set<Day> = []

    /// Replays history from the start. Correcting yesterday therefore refunds
    /// a freeze or restores a streak with no special handling.
    public init(tallies: [Day: DayTally], today: Day) {
        var towardFreeze = 0
        for day in tallies.keys.sorted() where day <= today {
            let tally = tallies[day]!
            if tally.total == 0 { continue }
            if tally.isPerfect {
                current += 1
                longest = max(longest, current)
                towardFreeze += 1
                if towardFreeze == Streak.daysPerFreeze {
                    towardFreeze = 0
                    freezes = min(freezes + 1, Streak.maxFreezes)
                }
            } else if day < today {
                // Today still has time left, so only past days can break a streak.
                if freezes > 0 && current > 0 {
                    freezes -= 1
                    frozenDays.insert(day)
                } else {
                    current = 0
                    towardFreeze = 0
                }
            }
        }
    }
}

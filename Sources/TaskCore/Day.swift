import Foundation

/// A calendar day with no time or time zone, stored as days since 1970-01-01.
public struct Day: Hashable, Comparable, Codable, Sendable {
    public let ordinal: Int

    public init(ordinal: Int) { self.ordinal = ordinal }

    private static let utc: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    public init(_ year: Int, _ month: Int, _ day: Int) {
        let date = Day.utc.date(from: DateComponents(year: year, month: month, day: day))!
        ordinal = Int((date.timeIntervalSince1970 / 86_400).rounded(.down))
    }

    public init(_ date: Date, timeZone: TimeZone = .current) {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = timeZone
        let p = c.dateComponents([.year, .month, .day], from: date)
        self.init(p.year!, p.month!, p.day!)
    }

    private var utcDate: Date { Date(timeIntervalSince1970: Double(ordinal) * 86_400) }

    public var components: DateComponents {
        Day.utc.dateComponents([.year, .month, .day], from: utcDate)
    }
    public var year: Int { components.year! }
    public var month: Int { components.month! }

    /// 1 is Sunday, 7 is Saturday, matching `Calendar`.
    public var weekday: Int { ((ordinal + 4) % 7 + 7) % 7 + 1 }

    /// The moment this day reaches the given minute, in the given time zone.
    public func date(minutes: Int = 0, timeZone: TimeZone = .current) -> Date {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = timeZone
        var p = components
        p.hour = minutes / 60
        p.minute = minutes % 60
        return c.date(from: p)!
    }

    public static func < (a: Day, b: Day) -> Bool { a.ordinal < b.ordinal }
    public static func + (a: Day, n: Int) -> Day { Day(ordinal: a.ordinal + n) }
    public static func - (a: Day, n: Int) -> Day { Day(ordinal: a.ordinal - n) }
    public static func - (a: Day, b: Day) -> Int { a.ordinal - b.ordinal }

    // Stored as "2026-12-26" so the data file stays readable.
    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        let parts = try c.decode(String.self).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Expected yyyy-MM-dd")
        }
        self.init(parts[0], parts[1], parts[2])
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(description)
    }
}

extension Day: CustomStringConvertible {
    public var description: String {
        let p = components
        return String(format: "%04d-%02d-%02d", p.year!, p.month!, p.day!)
    }
}

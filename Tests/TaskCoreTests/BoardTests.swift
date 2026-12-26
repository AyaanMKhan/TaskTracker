import Foundation
import Testing
@testable import TaskCore

let mon = Day(2026, 12, 21)
let every: Set<Int> = Set(1...7)
let now = Date(timeIntervalSince1970: 1_800_000_000)

func board(on day: Day, _ drafts: TaskDraft...) -> Board {
    var b = Board()
    b.advance(to: day)
    for d in drafts { b.add(d, today: day) }
    return b
}

/// "P" perfect, "x" missed, "-" nothing due.
func streak(_ pattern: String, todayIncluded: Bool = false) -> Streak {
    var t: [Day: DayTally] = [:]
    for (i, c) in pattern.enumerated() where c != "-" { t[mon + i] = DayTally(total: 2, done: c == "P" ? 2 : 1) }
    return Streak(tallies: t, today: mon + pattern.count - (todayIncluded ? 1 : 0))
}

@Suite struct DayTests {
    @Test func weekdayAndArithmetic() {
        #expect(mon.weekday == 2)
        #expect(Day(2026, 12, 31) + 1 == Day(2027, 1, 1))
        #expect(Day(2028, 2, 28) + 1 == Day(2028, 2, 29))
        #expect(Day(2026, 1, 5).description == "2026-01-05")
    }

    @Test func midnightUsesLocalTimeZone() {
        let la = TimeZone(identifier: "America/Los_Angeles")!
        let late = Day(2026, 3, 8).date(minutes: 23 * 60 + 59, timeZone: la) // clocks change this day
        #expect(Day(late, timeZone: la) == Day(2026, 3, 8))
        #expect(Day(late.addingTimeInterval(60), timeZone: la) == Day(2026, 3, 9))
    }
}

@Suite struct BoardTests {
    @Test func repeatingTasksFillDaysTheAppWasClosed() {
        var b = board(on: mon, TaskDraft(title: "Gym", day: mon, weekdays: [2, 4])) // Mon, Wed
        #expect(b.entries.count == 1)
        b.advance(to: mon + 7)
        #expect(b.entries.map(\.day) == [mon, mon + 2, mon + 7])
        let again = b.advance(to: mon + 7)
        let clockMovedBack = b.advance(to: mon + 5)
        #expect(!again && !clockMovedBack)
        #expect(b.entries.count == 3)
    }

    @Test func futureTaskIsHiddenUntilItsDay() {
        var b = board(on: mon, TaskDraft(title: "Dentist", day: mon + 3))
        #expect(b.entries(on: mon).isEmpty)
        b.advance(to: mon + 3)
        #expect(b.entries(on: mon + 3).count == 1)
    }

    @Test func movingAMissedTaskKeepsTheMiss() {
        var b = board(on: mon, TaskDraft(title: "Call", day: mon))
        let id = b.entries[0].id
        b.advance(to: mon + 1)
        #expect(b.missedNeedingDecision(today: mon + 1).map(\.id) == [id])
        b.moveToToday(id, today: mon + 1)
        b.moveToToday(id, today: mon + 1) // a second click does nothing
        #expect(b.entries.count == 2)
        #expect(b.entries(on: mon + 1)[0].carriedFrom == mon)
        #expect(b.tallies()[mon] == DayTally(total: 1, done: 0))
        #expect(b.missedNeedingDecision(today: mon + 1).isEmpty)
    }

    @Test func correctingYesterdayDropsTheMovedCopy() {
        var b = board(on: mon, TaskDraft(title: "Call", day: mon))
        let id = b.entries[0].id
        b.advance(to: mon + 1)
        b.moveToToday(id, today: mon + 1)
        b.setDone(id, true, today: mon + 1, now: now)
        #expect(b.entries.count == 1)
        #expect(b.tallies()[mon]!.isPerfect)
    }

    @Test func repeatingMissesNeedNoDecision() {
        var b = board(on: mon, TaskDraft(title: "Gym", day: mon, weekdays: every))
        b.advance(to: mon + 1)
        #expect(b.missedNeedingDecision(today: mon + 1).isEmpty)
        #expect(b.entries(on: mon + 1).count == 1)
    }

    @Test func olderDaysAreLocked() {
        var b = board(on: mon, TaskDraft(title: "Call", day: mon))
        let id = b.entries[0].id
        b.setDone(id, true, today: mon + 2, now: now)
        #expect(!b.entries[0].isDone)
        b.delete(entry: id, today: mon + 1)
        #expect(b.entries.count == 1)
        b.setDone(id, true, today: mon + 1, now: now)
        #expect(b.entries[0].isDone)
    }

    @Test func editingARepeatingTaskLeavesHistoryAlone() {
        var b = board(on: mon, TaskDraft(title: "Run", day: mon, weekdays: every))
        b.advance(to: mon + 1)
        b.update(entry: b.entries(on: mon + 1)[0].id,
                 with: TaskDraft(title: "Swim", day: mon + 1, weekdays: every), today: mon + 1)
        #expect(b.entries.map(\.title) == ["Run", "Swim"])
        b.stopRepeating(b.rules[0].id, today: mon + 1)
        #expect(b.entries.map(\.title) == ["Run"])
    }

    @Test func skippedDayStaysSkipped() {
        var b = board(on: mon, TaskDraft(title: "Run", day: mon, weekdays: every))
        b.delete(entry: b.entries[0].id, today: mon)
        b.update(rule: b.rules[0].id, with: TaskDraft(title: "Jog", day: mon, weekdays: every), today: mon)
        #expect(b.entries.isEmpty)
        b.advance(to: mon + 1)
        #expect(b.entries.count == 1)
    }

    @Test func futureDayCanBePlannedAndSkipped() {
        var b = board(on: mon, TaskDraft(title: "Run", day: mon, weekdays: every), TaskDraft(title: "Dentist", day: mon + 2, minutes: 540))
        #expect(b.preview(on: mon + 2).map(\.title) == ["Dentist", "Run"])
        b.skip(rule: b.rules[0].id, on: mon + 2, today: mon)
        #expect(b.preview(on: mon + 2).map(\.title) == ["Dentist"])
        b.advance(to: mon + 3)
        #expect(b.entries(on: mon + 2).map(\.title) == ["Dentist"])
        #expect(b.entries.filter { $0.title == "Run" }.map(\.day) == [mon, mon + 1, mon + 3])
        b.skip(rule: b.rules[0].id, on: mon + 1, today: mon + 3) // the past stays as it was
        #expect(b.entries(on: mon + 1).count == 1)
    }

    @Test func switchingBetweenOneOffAndRepeating() {
        var b = board(on: mon, TaskDraft(title: "Read", day: mon))
        let id = b.entries[0].id
        b.update(entry: id, with: TaskDraft(title: "Read", day: mon, weekdays: every), today: mon)
        #expect(b.entries.count == 1 && b.rules.count == 1)
        b.update(entry: id, with: TaskDraft(title: "Read", day: mon + 2), today: mon)
        #expect(b.rules.isEmpty)
        #expect(b.entries.map(\.day) == [mon + 2])
    }

    @Test func timedTasksSortFirst() {
        let b = board(on: mon, TaskDraft(title: "A", day: mon), TaskDraft(title: "B", day: mon, minutes: 900),
                      TaskDraft(title: "C", day: mon, minutes: 540))
        #expect(b.entries(on: mon).map(\.title) == ["C", "B", "A"])
    }

    @Test func graphLevels() {
        #expect([0, 1, 2, 3, 4, 5, 6, 7, 20].map { DayTally(total: 20, done: $0).level } == [0, 1, 1, 2, 2, 3, 3, 4, 4])
    }
}

@Suite struct StreakTests {
    @Test func perfectDaysCountAndNeutralDaysDoNot() {
        #expect(streak("PP--P").current == 3)
        #expect(streak("PPx").current == 0)
        #expect(streak("PPPxP").longest == 3)
    }

    @Test func todayCannotBreakIt() {
        #expect(streak("PPx", todayIncluded: true).current == 2)
        #expect(streak("PPP", todayIncluded: true).current == 3)
    }

    @Test func freezesAreEarnedCappedAndSpent() {
        #expect(streak("PPPPPPP").freezes == 1)
        #expect(streak(String(repeating: "P", count: 30)).freezes == 2)
        let s = streak("PPPPPPPxP")
        #expect(s.current == 8 && s.freezes == 0)
        #expect(s.frozenDays == [mon + 7])
        #expect(streak("PPPPPPPxxP").current == 1)
    }
}

@Suite struct AlertTests {
    let utc = TimeZone(identifier: "UTC")!

    @Test func checkInsStopWhenEverythingIsDone() {
        var b = board(on: mon, TaskDraft(title: "Gym", day: mon))
        let noon = mon.date(minutes: 720, timeZone: utc)
        let planned = b.plannedAlerts(now: noon, timeZone: utc)
        #expect(planned.map(\.fireDate) == [840, 1080, 1260].map { mon.date(minutes: $0, timeZone: utc) })
        #expect(planned[0].phoneTitle == "1 left: Gym")
        b.setDone(b.entries[0].id, true, today: mon, now: noon)
        #expect(b.plannedAlerts(now: noon, timeZone: utc).isEmpty)
    }

    @Test func timedAndFutureRepeatingTasksArePlannedAhead() {
        let b = board(on: mon, TaskDraft(title: "Meds", day: mon, minutes: 480, weekdays: every))
        let alerts = b.plannedAlerts(now: mon.date(minutes: 1, timeZone: utc), days: 3, timeZone: utc)
        #expect(alerts.count == 15)
        #expect(Set(alerts.map(\.key)).count == 15)
        #expect(alerts[0].title == "Meds")
    }

    @Test func lastCheckInWarnsAboutTheStreak() {
        var b = board(on: mon, TaskDraft(title: "Gym", day: mon, weekdays: every))
        b.setDone(b.entries[0].id, true, today: mon, now: now)
        b.advance(to: mon + 1)
        let alerts = b.plannedAlerts(now: (mon + 1).date(timeZone: utc), days: 1, timeZone: utc)
        #expect(alerts.last!.body.contains("1-day streak ends"))
        #expect(!alerts[0].body.contains("streak"))
    }

    @Test func longListsAreShortened() {
        #expect(Board.nameList(["a", "b", "c", "d", "e"]) == "a, b, c and 2 more")
    }
}

@Suite struct PhoneTests {
    let utc = TimeZone(identifier: "UTC")!
    func at(_ day: Day, _ hour: Int) -> Date { day.date(minutes: hour * 60, timeZone: utc) }

    @Test func refSurvivesAnEditedNote() {
        let ref = PhoneRef(id: UUID(), day: mon)
        #expect(PhoneRef(in: "my words\n\(ref.text) more") == ref)
        #expect(PhoneRef(in: "Ref 2026-99-99 ABCDEF12") == nil)
        #expect(PhoneRef(in: "milk") == nil)
    }

    @Test func listHasOnlyTodaysOpenTasks() {
        var b = board(on: mon, TaskDraft(title: "Laundry", day: mon), TaskDraft(title: "Later", day: mon + 1, minutes: 600),
                      TaskDraft(title: "Meds", day: mon, minutes: 480, weekdays: every))
        let items = b.phoneItems(now: at(mon, 7), timeZone: utc)
        #expect(items.map(\.title) == ["Meds", "Laundry"])
        #expect(items.map(\.alertDate) == [at(mon, 8), nil])
        // Once its time has passed it stays tickable but silent.
        #expect(b.phoneItems(now: at(mon, 9), timeZone: utc).map(\.alertDate) == [nil, nil])
        b.setDone(b.entries(on: mon)[0].id, true, today: mon, now: at(mon, 9))
        #expect(b.phoneItems(now: at(mon, 9), timeZone: utc).map(\.title) == ["Laundry"])
    }

    @Test func refIsTheSameBeforeAndAfterADayIsLaidOut() {
        var b = board(on: mon, TaskDraft(title: "Meds", day: mon, weekdays: every))
        let early = b.phoneItems(now: at(mon + 1, 0), timeZone: utc).map(\.ref)
        b.advance(to: mon + 1)
        #expect(early.count == 1 && b.phoneItems(now: at(mon + 1, 0), timeZone: utc).map(\.ref) == early)
    }

    @Test func lateSyncStillCountsForTheDayItWasTicked() {
        var b = board(on: mon, TaskDraft(title: "Gym", day: mon, weekdays: every), TaskDraft(title: "Call", day: mon))
        let refs = b.phoneItems(now: at(mon, 9), timeZone: utc).map(\.ref)
        b.advance(to: mon + 5)
        for ref in refs { b.completeFromPhone(ref, at: at(mon, 23), today: mon + 5, timeZone: utc) }
        #expect(b.tallies()[mon]!.isPerfect)
        #expect(b.missedNeedingDecision(today: mon + 5).isEmpty)
        #expect(b.tallies()[mon + 1] == DayTally(total: 1, done: 0))
    }

    @Test func leftoverRepeatingItemCountsForTheDayItWasTicked() {
        var b = board(on: mon, TaskDraft(title: "Gym", day: mon, weekdays: every))
        let ref = b.phoneItems(now: at(mon, 9), timeZone: utc)[0].ref
        b.advance(to: mon + 1)
        b.completeFromPhone(ref, at: at(mon + 1, 8), today: mon + 1, timeZone: utc)
        #expect(b.tallies()[mon]!.done == 0)
        #expect(b.tallies()[mon + 1]!.isPerfect)
    }

    @Test func leftoverOneOffIsFinishedLate() {
        var b = board(on: mon, TaskDraft(title: "Call", day: mon))
        let ref = b.phoneItems(now: at(mon, 9), timeZone: utc)[0].ref
        b.advance(to: mon + 1)
        for _ in 0..<2 { b.completeFromPhone(ref, at: at(mon + 1, 8), today: mon + 1, timeZone: utc) }
        #expect(b.entries.count == 2)
        #expect(b.tallies()[mon]!.done == 0)
        #expect(b.entries(on: mon + 1)[0].carriedFrom == mon && b.entries(on: mon + 1)[0].isDone)
    }

    @Test func movedCopyIsTickedInsteadOfDuplicated() {
        var b = board(on: mon, TaskDraft(title: "Call", day: mon))
        let ref = b.phoneItems(now: at(mon, 9), timeZone: utc)[0].ref
        b.advance(to: mon + 1)
        b.moveToToday(b.entries[0].id, today: mon + 1)
        b.completeFromPhone(ref, at: at(mon + 1, 8), today: mon + 1, timeZone: utc)
        #expect(b.entries.count == 2 && b.entries[1].isDone)
    }

    @Test func timedItemTickedTheNextDayCorrectsYesterday() {
        var b = board(on: mon, TaskDraft(title: "Meds", day: mon, minutes: 480, weekdays: every))
        let ref = b.phoneItems(now: at(mon, 7), timeZone: utc)[0].ref
        b.advance(to: mon + 1)
        b.completeFromPhone(ref, at: at(mon + 1, 7), today: mon + 1, timeZone: utc)
        #expect(b.tallies()[mon]!.isPerfect)
        #expect(b.tallies()[mon + 1]!.done == 0)
    }

    @Test func deletedTaskIsIgnored() {
        var b = board(on: mon, TaskDraft(title: "Call", day: mon))
        let ref = b.phoneItems(now: at(mon, 9), timeZone: utc)[0].ref
        b.delete(entry: b.entries[0].id, today: mon)
        b.completeFromPhone(ref, at: at(mon, 10), today: mon, timeZone: utc)
        #expect(b.entries.isEmpty)
    }
}

@Suite struct FileTests {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    @Test func roundTripAndRecovery() throws {
        let file = BoardFile(folder: folder)
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(try file.load() == .fresh)
        let first = board(on: mon, TaskDraft(title: "Gym", note: "legs", day: mon, minutes: 60, weekdays: [2]))
        try file.save(first, today: mon)
        #expect(try file.load() == .ok(first))
        try file.save(Board(), today: mon + 1) // backs up the first version
        try Data("{oops".utf8).write(to: file.file)
        guard case .recovered(let restored, let damaged) = try file.load() else { Issue.record("not recovered"); return }
        #expect(restored == first)
        #expect(FileManager.default.fileExists(atPath: damaged.path))
    }
}

import AppKit
import Observation
import ServiceManagement
import SwiftUI
import TaskCore

@MainActor @Observable
final class AppModel {
    private(set) var board: Board { didSet { recount() } }
    private(set) var today: Day
    private(set) var tallies: [Day: DayTally] = [:]
    private(set) var streak: Streak
    /// The day being looked at. Nil follows today, including past midnight.
    private(set) var selectedDay: Day?
    private(set) var problem: String?
    private(set) var deleted: (title: String, before: Board)?
    private(set) var composerFocusRequests = 0
    /// Goes up each time the last task of the day is ticked.
    private(set) var perfectMoments = 0

    @ObservationIgnored let macAlerts = MacAlerts()
    @ObservationIgnored private let phoneAlerts = PhoneAlerts()
    @ObservationIgnored private let file: BoardFile
    @ObservationIgnored private var canSave = true
    @ObservationIgnored private var alertSync: Task<Void, Never>?
    @ObservationIgnored private var clock: Timer?
    @ObservationIgnored var openMainWindow: () -> Void = {}
    /// Sample data never touches real alerts.
    @ObservationIgnored let isSample: Bool

    var shownDay: Day { selectedDay ?? today }
    var todayTally: DayTally { tallies[today] ?? DayTally() }
    var openToday: [Entry] { board.entries(on: today).filter { !$0.isDone } }
    var dataFolder: URL { file.folder }

    static func launch() -> AppModel {
        #if DEBUG
        if let path = ProcessInfo.processInfo.environment["TASKTRACKER_SAMPLE"] {
            return AppModel(file: BoardFile(folder: URL(fileURLWithPath: path)), sample: .sample(today: Day(Date())))
        }
        if let path = ProcessInfo.processInfo.environment["TASKTRACKER_DATA"] {
            return AppModel(file: BoardFile(folder: URL(fileURLWithPath: path)))
        }
        #endif
        let folder = URL.applicationSupportDirectory.appendingPathComponent("TaskTracker")
        return AppModel(file: BoardFile(folder: folder))
    }

    init(file: BoardFile, sample: Board? = nil) {
        self.file = file
        isSample = sample != nil
        today = Day(Date())
        streak = Streak(tallies: [:], today: Day(Date()))
        board = sample ?? Board()
        if sample == nil {
            do {
                switch try file.load() {
                case .fresh: break
                case .ok(let saved): board = saved
                case .recovered(let backup?, _):
                    board = backup
                    problem = "Your task file was damaged, so the latest backup was restored. The damaged file is still in the data folder."
                case .recovered(nil, _):
                    problem = "Your task file was damaged and there was no backup to restore. The damaged file is still in the data folder."
                }
            } catch {
                canSave = false
                problem = "Your tasks couldn't be read, so changes won't be saved. Quit and reopen the app. (\(error.localizedDescription))"
            }
        }
        macAlerts.model = self
        phoneAlerts.onChange = { [weak self] in self?.syncAlerts() }
        change { $0.advance(to: today) }
        recount()
        syncAlerts()
        watchClock()
    }

    // MARK: Time

    private func watchClock() {
        let timer = Timer(timeInterval: 20, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkDay() }
        }
        RunLoop.main.add(timer, forMode: .common)
        clock = timer
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.phoneAlerts.waitForPhone()
                self?.checkDay()
                self?.syncAlerts()
            }
        }
    }

    private func checkDay() {
        let day = Day(Date())
        guard day != today else { return }
        today = day
        if selectedDay == day { selectedDay = nil } // a day planned ahead has arrived
        change { $0.advance(to: day) }
        recount()
        syncAlerts()
    }

    private func recount() {
        tallies = board.tallies()
        streak = Streak(tallies: tallies, today: today)
    }

    // MARK: Changes

    private func change(_ edit: (inout Board) -> Void) {
        var next = board
        edit(&next)
        guard next != board else { return }
        board = next
        deleted = nil
        save()
        syncAlerts()
    }

    private func save() {
        guard canSave, !isSample else { return }
        do {
            try file.save(board, today: today)
        } catch {
            problem = "Your last change couldn't be saved. Check that your disk has free space. (\(error.localizedDescription))"
        }
    }

    func add(_ draft: TaskDraft) { change { $0.add(draft, today: today) } }
    func moveToToday(_ id: UUID) { change { $0.moveToToday(id, today: today) } }
    func leaveAsMissed(_ id: UUID) { change { $0.leaveAsMissed(id, today: today) } }

    func setDone(_ id: UUID, _ done: Bool) {
        guard let entry = board.entry(id), entry.isDone != done else { return }
        let wasPerfect = todayTally.isPerfect
        change { $0.setDone(id, done, today: today, now: Date()) }
        guard done, board.entry(id)?.isDone == true else { return }
        let finishedDay = entry.day == today && !wasPerfect && todayTally.isPerfect
        if finishedDay { perfectMoments += 1 }
        if board.settings.sound { NSSound(named: finishedDay ? "Glass" : "Pop")?.play() }
    }

    /// Ticks a task from an alert, where a repeating task may only be known by its rule.
    func complete(alertID id: UUID, day: Day) {
        checkDay()
        if let entry = board.entry(id) ?? board.entries(on: day).first(where: { $0.ruleID == id }) {
            setDone(entry.id, true)
        }
    }

    func isDone(alertID id: UUID, day: Day) -> Bool {
        let entry = board.entry(id) ?? board.entries(on: day).first { $0.ruleID == id }
        if let entry { return entry.isDone }
        return board.rule(id) == nil // deleted, so nothing left to remind about
    }

    func save(_ draft: TaskDraft, to target: EditTarget) {
        change {
            switch target {
            case .entry(let id): $0.update(entry: id, with: draft, today: today)
            case .rule(let id): $0.update(rule: id, with: draft, today: today)
            }
        }
    }

    func delete(_ id: UUID) {
        guard let entry = board.entry(id) else { return }
        removing(entry.title) { $0.delete(entry: id, today: today) }
    }

    func skip(rule id: UUID, on day: Day) {
        guard let rule = board.rule(id) else { return }
        removing(rule.title) { $0.skip(rule: id, on: day, today: today) }
    }

    func stopRepeating(_ id: UUID) {
        guard let rule = board.rule(id) else { return }
        removing(rule.title) { $0.stopRepeating(id, today: today) }
    }

    private func removing(_ title: String, _ edit: (inout Board) -> Void) {
        let before = board
        change(edit)
        if board != before { deleted = (title, before) }
    }

    func undoDelete() {
        guard let before = deleted?.before else { return }
        change {
            $0 = before
            $0.advance(to: today)
        }
    }

    func dismissDeleted() { deleted = nil }
    func dismissProblem() { problem = nil }

    // MARK: Looking around

    func select(_ day: Day?) { selectedDay = day == today ? nil : day }

    func step(_ days: Int) { select(shownDay + days) }

    func focusComposer() {
        // Tasks can't be added to the past, but a future day can be planned in place.
        if shownDay < today { select(nil) }
        composerFocusRequests += 1
    }

    // MARK: Settings and alerts

    func updateSettings(_ edit: (inout TaskCore.Settings) -> Void) { change { edit(&$0.settings) } }

    func setMacAlerts(_ on: Bool) async {
        if on {
            guard await macAlerts.requestPermission() else {
                problem = "Mac alerts are blocked. Allow Task Tracker in System Settings, under Notifications."
                return
            }
        }
        updateSettings { $0.macAlerts = on }
    }

    func setPhoneAlerts(_ on: Bool) async {
        if on {
            do {
                try await phoneAlerts.prepare()
            } catch {
                problem = error.localizedDescription
                return
            }
        }
        updateSettings { $0.phoneAlerts = on }
    }

    var opensAtLogin: Bool { SMAppService.mainApp.status == .enabled }

    /// Alerts are refreshed while the app runs, so it opens at login unless that's turned off in Settings.
    func openAtLoginOnFirstRun() {
        let key = "didSetUpLogin"
        guard !isSample, Bundle.main.bundlePath.hasPrefix("/Applications/"), !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)
        setOpensAtLogin(true)
    }

    func setOpensAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            problem = "Opening at login couldn't be changed. Try System Settings, under General, Login Items."
        }
    }

    func completeFromPhone(_ ticks: [(ref: PhoneRef, date: Date)]) {
        checkDay()
        change { board in
            for tick in ticks { board.completeFromPhone(tick.ref, at: tick.date, today: today) }
        }
    }

    /// Called when the user turns to the app, so ticks from the phone show up sooner.
    func checkPhone() {
        guard !isSample, board.settings.phoneAlerts else { return }
        phoneAlerts.askForUpdates()
        syncAlerts()
    }

    /// Waits briefly so a burst of ticks becomes one update.
    func syncAlerts() {
        // Unsaved changes would be lost while the phone's record of them was cleared.
        guard !isSample, canSave else { return }
        alertSync?.cancel()
        alertSync = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, let self else { return }
            await macAlerts.sync(board.settings.macAlerts ? board.plannedAlerts(now: Date()) : [])
            do {
                try await phoneAlerts.sync(with: self)
            } catch {
                problem = error.localizedDescription
            }
        }
    }
}

enum EditTarget: Equatable {
    case entry(UUID)
    case rule(UUID)
}

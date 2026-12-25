import EventKit
import Network
import TaskCore

/// Keeps an iCloud Reminders list in step with today's tasks. The iPhone alerts from it,
/// and tasks ticked there are completed here.
@MainActor
final class PhoneAlerts {
    enum Failure: LocalizedError {
        case denied, noICloud
        var errorDescription: String? {
            switch self {
            case .denied:
                "iPhone alerts need access to Reminders. Allow Task Tracker in System Settings, under Privacy & Security, Reminders."
            case .noICloud:
                "iPhone alerts need iCloud Reminders. Turn on Reminders for iCloud in System Settings, then try again."
            }
        }
    }

    /// Called when Reminders changes, or when it's time to look again.
    var onChange: () -> Void = {}

    private let listName = "Task Tracker"
    /// Only reminders whose note starts with this are ever changed or removed.
    private let marker = "Added by Task Tracker."
    // Created on first use so Reminders is never touched unless this feature is on.
    private lazy var store: EKEventStore = {
        let store = EKEventStore()
        NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.onChange() }
        }
        return store
    }()

    // MARK: Waiting for the phone

    /// After waking or reconnecting, ticks made on the phone take a while to arrive.
    /// Clearing a past day's items before then would throw those ticks away.
    private let settleTime: TimeInterval = 10 * 60
    private var waitingSince = Date()
    private var isOnline = false
    private var settle: Task<Void, Never>?
    private let network = NWPathMonitor()

    init() {
        network.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            Task { @MainActor in
                guard let self, self.isOnline != online else { return }
                self.isOnline = online
                if online { self.waitForPhone() }
            }
        }
        network.start(queue: .global(qos: .utility))
        waitForPhone()
    }

    func waitForPhone() {
        waitingSince = Date()
        settle?.cancel()
        settle = Task { [weak self, settleTime] in
            try? await Task.sleep(for: .seconds(settleTime + 5))
            if !Task.isCancelled { self?.onChange() }
        }
    }

    private var hasSettled: Bool { isOnline && Date().timeIntervalSince(waitingSince) > settleTime }

    // MARK: The list

    func prepare() async throws {
        guard (try? await store.requestFullAccessToReminders()) == true else { throw Failure.denied }
        store.refreshSourcesIfNecessary()
        _ = try list(create: true)
    }

    private func list(create: Bool) throws -> EKCalendar? {
        guard let iCloud = store.sources.first(where: { $0.sourceType == .calDAV && $0.title == "iCloud" }) else {
            throw Failure.noICloud
        }
        if let existing = iCloud.calendars(for: .reminder).first(where: { $0.title == listName }) { return existing }
        guard create else { return nil }
        let list = EKCalendar(for: .reminder, eventStore: store)
        list.title = listName
        list.source = iCloud
        list.cgColor = CGColor(red: 0.35, green: 0.35, blue: 0.35, alpha: 1)
        try store.saveCalendar(list, commit: true)
        return list
    }

    // MARK: Syncing

    /// Asks iCloud for anything new. Whatever arrives comes back through `onChange`.
    func askForUpdates() {
        guard EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else { return }
        store.refreshSourcesIfNecessary()
    }

    private struct Wanted {
        var title: String
        var note: String
        var date: Date?
    }

    func sync(with model: AppModel) async throws {
        let enabled = model.board.settings.phoneAlerts
        guard EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else {
            if enabled { throw Failure.denied }
            return
        }
        guard let list = try? list(create: enabled) else {
            if enabled { throw Failure.noICloud }
            return
        }
        let ours = await reminders(in: list).filter { ($0.notes ?? "").hasPrefix(marker) }
        guard !Task.isCancelled else { return }

        // Take in ticks first. They're saved here before their reminders are removed below,
        // so each one counts once, and unticking on the Mac puts a fresh item back.
        // A task ticked ahead of its day stays put until that day comes.
        let ticks = ours.compactMap { reminder -> (ref: PhoneRef, date: Date)? in
            guard reminder.isCompleted, let ref = PhoneRef(in: reminder.notes ?? ""), ref.day <= model.today else { return nil }
            return (ref, reminder.completionDate ?? Date())
        }
        if !ticks.isEmpty { model.completeFromPhone(ticks) }

        let now = Date()
        let today = model.today
        var tasks: [PhoneRef: Wanted] = [:]
        var checkIns: [String: Wanted] = [:]
        if enabled {
            for item in model.board.phoneItems(now: now) {
                tasks[item.ref] = Wanted(title: item.title, note: "\(marker) Tick it when it’s done.\n\(item.ref.text)", date: item.alertDate)
            }
            for alert in model.board.plannedAlerts(now: now, days: 1) where alert.kind == .checkIn {
                checkIns[slot(alert.phoneTitle, alert.fireDate)] =
                    Wanted(title: alert.phoneTitle, note: "\(marker) Open this list to tick off each task.", date: alert.fireDate)
            }
        }
        // Keep the check-in that fired most recently today while work remains.
        // Removing it straight away would pull it off the phone's lock screen.
        let lastCheckIn = ours
            .filter { PhoneRef(in: $0.notes ?? "") == nil && ($0.alarmDate ?? .distantFuture) <= now && Day($0.alarmDate!) == today }
            .max { $0.alarmDate! < $1.alarmDate! }

        var changed = false
        for reminder in ours {
            if let ref = PhoneRef(in: reminder.notes ?? "") {
                if let task = tasks[ref], !(reminder.isCompleted && ref.day <= today), task.title == reminder.title,
                   isSameAlert(reminder.alarmDate, task.date, now: now) {
                    tasks[ref] = nil
                    continue
                }
                if enabled && ref.day < today && !reminder.isCompleted && !hasSettled { continue }
            } else {
                if let date = reminder.alarmDate, checkIns.removeValue(forKey: slot(reminder.title ?? "", date)) != nil { continue }
                if enabled && !model.openToday.isEmpty && reminder === lastCheckIn { continue }
            }
            try store.remove(reminder, commit: false)
            changed = true
        }
        for wanted in Array(tasks.values) + Array(checkIns.values) {
            let reminder = EKReminder(eventStore: store)
            reminder.calendar = list
            reminder.title = wanted.title
            reminder.notes = wanted.note
            // Without a due date the item is silent. Even a date alone would alert in the morning.
            if let date = wanted.date {
                reminder.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
                reminder.addAlarm(EKAlarm(absoluteDate: date))
            }
            try store.save(reminder, commit: false)
            changed = true
        }
        // Saving announces a change, so saving nothing is what ends the cycle.
        if changed { try store.commit() }
    }

    private func slot(_ title: String, _ date: Date) -> String { "\(Int(date.timeIntervalSince1970 / 60))|\(title)" }

    /// An alert that has already fired is left alone, since recreating it would clear it from the phone.
    private func isSameAlert(_ existing: Date?, _ wanted: Date?, now: Date) -> Bool {
        guard let wanted else { return (existing ?? .distantPast) <= now }
        guard let existing else { return false }
        return abs(existing.timeIntervalSince(wanted)) < 60
    }

    private func reminders(in list: EKCalendar) async -> [EKReminder] {
        struct Box: @unchecked Sendable { let value: [EKReminder] }
        let predicate = store.predicateForReminders(in: [list])
        let box: Box = await withCheckedContinuation { done in
            store.fetchReminders(matching: predicate) { done.resume(returning: Box(value: $0 ?? [])) }
        }
        return box.value
    }
}

private extension EKReminder {
    var alarmDate: Date? { alarms?.first?.absoluteDate }
}

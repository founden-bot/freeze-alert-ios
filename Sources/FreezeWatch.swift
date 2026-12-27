import Foundation
import UserNotifications

/// The ZIP code being watched, its forecast, and the reminders set from it. Everything is kept on this iPhone.
@MainActor
final class FreezeWatch: ObservableObject {
    @Published private(set) var place: Place?
    @Published private(set) var forecast: Forecast?
    @Published private(set) var loading = false
    @Published private(set) var failed = false
    /// Notifications are switched off for this app in Settings, so the reminder cannot reach anyone.
    @Published private(set) var refused = false
    @Published var threshold: Int { didSet { store.set(threshold, forKey: "threshold"); Task { await schedule() } } }
    @Published private(set) var remind: Bool
    @Published private(set) var done: Set<Int> = []

    static let thresholds = [15, 20, 25, 28, 32]
    private let store = UserDefaults.standard
    private static let prefix = "freeze-"

    init() {
        threshold = store.object(forKey: "threshold") as? Int ?? 20
        remind = store.bool(forKey: "remind")
        if Launch.demo {
            place = Places.find("55401")
            forecast = WeatherService.demo()
            remind = true
            return
        }
        if let zip = store.string(forKey: "zip") { place = Places.find(zip) }
        // An update can move a ZIP's forecast to a different grid. Never keep
        // notifications based on the previous point while the new one is offline.
        if let place, store.string(forKey: "forecastPoint") != pointKey(place) {
            store.removeObject(forKey: "forecast")
            store.removeObject(forKey: "reminders")
            UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        } else if let data = store.data(forKey: "forecast"), let kept = try? JSONDecoder().decode(Forecast.self, from: data), kept.zip == place?.zip {
            forecast = kept
        }
        loadDone()
    }

    private func pointKey(_ place: Place) -> String {
        "\(place.zip)/\(place.lat)/\(place.lon)"
    }

    var nights: [Night] { Array((forecast?.ahead() ?? []).prefix(7)) }
    var freezing: [Night] { nights.filter { freezes($0) } }
    var next: Night? { freezing.first }
    func freezes(_ night: Night) -> Bool { night.low <= threshold }

    func isTonight(_ night: Night) -> Bool {
        let now = Date()
        return night == nights.first && (night.start <= now || calendar.isDate(night.start, inSameDayAs: now))
    }

    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = forecast?.timeZone ?? .current
        return c
    }

    func set(zip: String) -> Bool {
        guard let found = Places.find(zip) else { return false }
        if found.zip != place?.zip {
            place = found
            forecast = nil
            store.set(zip, forKey: "zip")
            store.removeObject(forKey: "forecast")
            Task { await clearReminders(); await refresh() }
        }
        return true
    }

    func refreshIfOld() async {
        guard place != nil else { return }
        await checkPermission()
        if let forecast, Date().timeIntervalSince(forecast.readAt) < 1800, !forecast.nights.isEmpty { return objectWillChange.send() }
        await refresh()
    }

    func refresh(inBackground: Bool = false) async {
        guard !loading, !Launch.demo else { return }
        loading = true
        defer { loading = false }
        // Read again when another ZIP code was typed while this one was on its way.
        while let asked = place {
            do {
                let read = try await WeatherService.forecast(for: asked)
                guard asked.zip == place?.zip else { continue }
                forecast = read
                failed = false
                if let data = try? JSONEncoder().encode(read) {
                    store.set(data, forKey: "forecast")
                    store.set(pointKey(asked), forKey: "forecastPoint")
                }
                loadDone()
                await schedule(inBackground: inBackground)
            } catch {
                guard asked.zip == place?.zip else { continue }
                failed = true
            }
            return
        }
    }

    // MARK: Reminders

    func setRemind(_ on: Bool) async {
        if on {
            let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
            refused = !granted
            guard granted else { return }
        }
        remind = on
        store.set(on, forKey: "remind")
        await schedule()
    }

    private func checkPermission() async {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        refused = remind && status == .denied
    }

    private func clearReminders() async {
        let center = UNUserNotificationCenter.current()
        let ours = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(Self.prefix) }
        center.removePendingNotificationRequests(withIdentifiers: ours)
    }

    /// One reminder at 5 PM, on the clock of the ZIP code, before each night forecast at the chosen low or colder.
    private func schedule(inBackground: Bool = false) async {
        guard !Launch.demo else { return }
        await clearReminders()
        let now = Date()
        // The reminders that already went out (their time has passed), so a night is never announced twice.
        var set = (store.dictionary(forKey: "reminders") as? [String: Double] ?? [:]).filter { $0.value <= now.timeIntervalSince1970 && $0.value > now.timeIntervalSince1970 - 3 * 86_400 }
        defer { store.set(set, forKey: "reminders") }
        guard remind, let place, let forecast else { return }
        let center = UNUserNotificationCenter.current()
        for night in freezing {
            let key = Self.prefix + String(Int(night.start.timeIntervalSince1970))
            var at = calendar.dateComponents([.year, .month, .day], from: night.start)
            at.hour = 17
            guard let five = calendar.date(from: at), five < night.end else { continue }
            let trigger: UNNotificationTrigger
            if five > now {
                at.timeZone = forecast.timeZone
                trigger = UNCalendarNotificationTrigger(dateMatching: at, repeats: false)
            } else if inBackground, isTonight(night), set[key] == nil {
                // Tonight turned cold after 5 PM and the app is closed: say it once, now.
                trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
            } else { continue }
            set[key] = max(five, now).timeIntervalSince1970
            let content = UNMutableNotificationContent()
            content.title = String(localized: "Pipes can freeze tonight")
            content.body = String(localized: "A low of \(night.low)°F is forecast in \(place.name). Let faucets drip, open the cabinets under sinks on outside walls and keep the heat at 55°F or more.")
            content.sound = .default
            try? await center.add(UNNotificationRequest(identifier: key, content: content, trigger: trigger))
        }
    }

    // MARK: The checklist, ticked again for each cold spell

    private var doneKey: String? {
        guard let next else { return nil }
        let day = calendar.dateComponents([.year, .month, .day], from: next.start)
        return "\(day.year ?? 0)-\(day.month ?? 0)-\(day.day ?? 0)"
    }
    private func loadDone() {
        done = store.string(forKey: "doneFor") == doneKey ? Set(store.array(forKey: "done") as? [Int] ?? []) : []
    }
    func toggle(_ step: Int) {
        if done.contains(step) { done.remove(step) } else { done.insert(step) }
        store.set(doneKey, forKey: "doneFor")
        store.set(Array(done), forKey: "done")
    }
}

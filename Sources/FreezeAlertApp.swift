import BackgroundTasks
import SwiftUI

@main
struct FreezeAlertApp: App {
    @StateObject private var watch = FreezeWatch()
    @StateObject private var home = HomeStore()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(watch)
                .environmentObject(home)
                .tint(Brand.blue)
        }
        .onChange(of: phase) { now in
            switch now {
            case .active: Task { await watch.refreshIfOld() }
            case .background: Background.schedule()
            default: break
            }
        }
        .backgroundTask(.appRefresh(Background.id)) {
            Background.schedule()
            await watch.refresh(inBackground: true)
        }
    }
}

/// iOS decides when, and whether, an app may refresh in the background; this only asks for it.
enum Background {
    static let id = "now.waterdamagerepair.app.refresh"
    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: id)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 4 * 3600)
        try? BGTaskScheduler.shared.submit(request)
    }
}

enum AppTab: Hashable { case freeze, burst, home, costs }

struct RootView: View {
    @State private var tab: AppTab = Launch.tab

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack { FreezeView(open: { tab = $0 }) }
                .tabItem { Label("Freeze", systemImage: "thermometer.snowflake") }.tag(AppTab.freeze)
            NavigationStack { BurstView(open: { tab = $0 }) }
                .tabItem { Label("Pipe burst", systemImage: "drop.triangle") }.tag(AppTab.burst)
            NavigationStack { HomeView() }
                .tabItem { Label("My home", systemImage: "house") }.tag(AppTab.home)
            NavigationStack { CostsView() }
                .tabItem { Label("Costs", systemImage: "dollarsign.circle") }.tag(AppTab.costs)
        }
    }
}

enum Brand {
    /// The brand blue (#0A78C2): buttons, the selected tab and the freeze card. Every word on white stays in the system's own ink.
    static let blue = Color(red: 0x0A / 255, green: 0x78 / 255, blue: 0xC2 / 255)

    static var spanish: Bool { Bundle.main.preferredLocalizations.first?.hasPrefix("es") ?? false }

    /// A page of waterdamagerepair.now, with the ZIP code it is asked about, marked as opened from this app.
    static func page(_ path: String, zip: String?, from place: String) -> URL {
        var parts = URLComponents(string: "https://waterdamagerepair.now" + path)!
        var query = [URLQueryItem]()
        if let zip { query.append(URLQueryItem(name: "zip", value: zip)) }
        query += [
            URLQueryItem(name: "utm_source", value: "ios_app"),
            URLQueryItem(name: "utm_medium", value: "app"),
            URLQueryItem(name: "utm_campaign", value: place),
        ]
        parts.queryItems = query
        return parts.url!
    }

    static func burstHelp(zip: String?, from place: String) -> URL { page(spanish ? "/es/tuberia-rota" : "/cost/burst-pipe", zip: zip, from: place) }
}

/// Launch arguments for the App Store pictures and the robot: -demo -tab burst|home|costs -frozen
enum Launch {
    static let args = ProcessInfo.processInfo.arguments
    static func value(_ flag: String) -> String? {
        guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
    static var demo: Bool { args.contains("-demo") }
    static var frozen: Bool { args.contains("-frozen") }
    static var tab: AppTab {
        switch value("-tab") {
        case "burst": return .burst
        case "home": return .home
        case "costs": return .costs
        default: return .freeze
        }
    }
}

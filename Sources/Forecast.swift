import Foundation

struct Night: Codable, Identifiable, Hashable {
    let start: Date
    let end: Date
    let low: Int
    let words: String
    var id: Date { start }
}

struct Warning: Codable, Identifiable, Hashable {
    let id: String
    let event: String
    let ends: Date?
    let office: String
}

/// The next nights at one ZIP code and the freeze and flood warnings in effect there, as the National Weather Service last gave them.
struct Forecast: Codable {
    let zip: String
    let zone: String
    let readAt: Date
    let nights: [Night]
    /// nil when the warnings could not be read, which is not the same as none.
    let warnings: [Warning]?

    var timeZone: TimeZone { TimeZone(identifier: zone) ?? .current }
    /// Nights not over yet.
    func ahead(at now: Date = Date()) -> [Night] { nights.filter { $0.end > now } }
}

/// The National Weather Service's public API (api.weather.gov), read straight from the phone. Only the ZIP code's point is sent.
enum WeatherService {
    enum Failure: Error { case noForecast }

    /// The events that freeze a home's pipes or put water in it.
    private static let events: Set<String> = [
        "Extreme Cold Warning", "Extreme Cold Watch", "Hard Freeze Warning", "Hard Freeze Watch", "Freeze Warning", "Freeze Watch",
        "Cold Weather Advisory", "Ice Storm Warning", "Blizzard Warning", "Winter Storm Warning", "Winter Storm Watch", "Winter Weather Advisory",
        "Flash Flood Emergency", "Flash Flood Warning", "Flash Flood Watch", "Flood Warning", "Flood Watch", "Coastal Flood Warning",
        "Lakeshore Flood Warning", "Storm Surge Warning", "Hurricane Warning", "Tropical Storm Warning",
    ]

    private struct Point: Decodable {
        struct Properties: Decodable { let forecast: URL?; let timeZone: String?; let type: String? }
        let properties: Properties
    }
    private struct Periods: Decodable {
        struct Period: Decodable { let startTime: Date; let endTime: Date; let isDaytime: Bool; let temperature: Double; let temperatureUnit: String; let shortForecast: String }
        struct Properties: Decodable { let periods: [Period] }
        let properties: Properties
    }
    private struct Alerts: Decodable {
        struct Properties: Decodable { let id: String; let event: String; let ends: Date?; let expires: Date?; let senderName: String?; let status: String?; let messageType: String? }
        struct Feature: Decodable { let properties: Properties }
        let features: [Feature]
    }

    private static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 15
        c.httpAdditionalHeaders = ["User-Agent": "FreezeAlert-iOS/1.0", "Accept": "application/geo+json"]
        return URLSession(configuration: c)
    }()

    /// The service now and then answers an error for a forecast it gives a second later, so each read is tried three times.
    private static func read<T: Decodable>(_ url: URL, tries: Int = 3) async throws -> T {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        var last: Error = Failure.noForecast
        for attempt in 0..<tries {
            if attempt > 0 { try await Task.sleep(nanoseconds: UInt64(attempt) * 1_500_000_000) }
            do {
                let (data, response) = try await session.data(from: url)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { last = Failure.noForecast; continue }
                return try decoder.decode(T.self, from: data)
            } catch { last = error }
        }
        throw last
    }

    private static func number(_ n: Double) -> String { n.formatted(.number.precision(.fractionLength(0...4)).grouping(.never).locale(Locale(identifier: "en_US"))) }

    /// The middle of a ZIP code area on the coast can lie in the water (Miami Beach), where the service forecasts only for boats. Then
    /// the nearest point on land is used: about 5 km away on each side, then 10.
    private static let steps: [(Double, Double)] = [
        (0, 0),
        (0, -0.05), (0, 0.05), (0.05, 0), (-0.05, 0), (0.05, -0.05), (0.05, 0.05), (-0.05, -0.05), (-0.05, 0.05),
        (0, -0.1), (0, 0.1), (0.1, 0), (-0.1, 0), (0.1, -0.1), (0.1, 0.1), (-0.1, -0.1), (-0.1, 0.1),
    ]

    private static func landPoint(near place: Place) async throws -> (at: String, forecast: URL, zone: String) {
        for (lat, lon) in steps {
            let at = "\(number(place.lat + lat)),\(number(place.lon + lon))"
            let point: Point = try await read(URL(string: "https://api.weather.gov/points/\(at)")!)
            if point.properties.type != "marine", let forecast = point.properties.forecast, let zone = point.properties.timeZone { return (at, forecast, zone) }
        }
        throw Failure.noForecast
    }

    static func forecast(for place: Place) async throws -> Forecast {
        let (at, address, zone) = try await landPoint(near: place)
        async let warnings: Alerts? = try? read(URL(string: "https://api.weather.gov/alerts/active?point=\(at)")!)
        let periods: Periods = try await read(address)
        let nights = periods.properties.periods.filter { !$0.isDaytime }.map { p in
            Night(start: p.startTime, end: p.endTime, low: Int((p.temperatureUnit == "C" ? p.temperature * 9 / 5 + 32 : p.temperature).rounded()), words: p.shortForecast)
        }
        guard !nights.isEmpty else { throw Failure.noForecast }
        let now = Date()
        let active = await warnings?.features.map(\.properties)
            .filter { events.contains($0.event) && $0.status == "Actual" && $0.messageType != "Cancel" && ($0.ends ?? $0.expires ?? .distantFuture) > now }
            .map { Warning(id: $0.id, event: $0.event, ends: $0.ends ?? $0.expires, office: $0.senderName ?? "National Weather Service") }
        var seen = Set<String>()
        return Forecast(zip: place.zip, zone: zone, readAt: now, nights: nights, warnings: active?.filter { seen.insert($0.event).inserted })
    }

    /// A Minneapolis cold week, for the App Store pictures.
    static func demo() -> Forecast {
        let zone = TimeZone(identifier: "America/Chicago")!
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let evening = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: Date())!
        let week: [(Int, String)] = [(12, "Light snow"), (4, "Mostly clear"), (-3, "Clear"), (9, "Partly cloudy"), (22, "Mostly cloudy"), (27, "Chance of snow"), (18, "Partly cloudy")]
        let nights = week.enumerated().map { i, n in
            let start = calendar.date(byAdding: .day, value: i, to: evening)!
            return Night(start: start, end: start.addingTimeInterval(12 * 3600), low: n.0, words: n.1)
        }
        return Forecast(zip: "55401", zone: zone.identifier, readAt: Date(), nights: nights, warnings: [
            Warning(id: "demo", event: "Cold Weather Advisory", ends: calendar.date(byAdding: .hour, value: 39, to: evening), office: "NWS Twin Cities"),
        ])
    }
}

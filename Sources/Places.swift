import Foundation

struct Place: Codable, Equatable {
    let zip: String
    let lat: Double
    let lon: Double
    let state: String
    let name: String
}

/// US ZIP codes with the point, state and town of each, read from the file the app carries (US Census ZIP code areas).
enum Places {
    private static let file: Data = Bundle.main.url(forResource: "zips", withExtension: "txt").flatMap { try? Data(contentsOf: $0, options: .mappedIfSafe) } ?? Data()

    /// Looks the one row up where it stands in the file, so opening the app never reads all 33,642 of them.
    static func find(_ zip: String) -> Place? {
        guard zip.count == 5 else { return nil }
        let key = Data("\(zip)|".utf8)
        let start: Data.Index
        if file.starts(with: key) { start = file.startIndex }
        else if let found = file.range(of: Data([10]) + key) { start = found.lowerBound + 1 }
        else { return nil }
        let end = file[start...].firstIndex(of: 10) ?? file.endIndex
        let parts = String(decoding: file[start..<end], as: UTF8.self).split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 5, let lat = Double(parts[1]), let lon = Double(parts[2]) else { return nil }
        return Place(zip: zip, lat: lat, lon: lon, state: parts[3], name: parts[4])
    }

    static let states: [(code: String, name: String)] = [
        ("AL", "Alabama"), ("AK", "Alaska"), ("AZ", "Arizona"), ("AR", "Arkansas"), ("CA", "California"), ("CO", "Colorado"), ("CT", "Connecticut"),
        ("DE", "Delaware"), ("DC", "District of Columbia"), ("FL", "Florida"), ("GA", "Georgia"), ("HI", "Hawaii"), ("ID", "Idaho"), ("IL", "Illinois"),
        ("IN", "Indiana"), ("IA", "Iowa"), ("KS", "Kansas"), ("KY", "Kentucky"), ("LA", "Louisiana"), ("ME", "Maine"), ("MD", "Maryland"),
        ("MA", "Massachusetts"), ("MI", "Michigan"), ("MN", "Minnesota"), ("MS", "Mississippi"), ("MO", "Missouri"), ("MT", "Montana"), ("NE", "Nebraska"),
        ("NV", "Nevada"), ("NH", "New Hampshire"), ("NJ", "New Jersey"), ("NM", "New Mexico"), ("NY", "New York"), ("NC", "North Carolina"),
        ("ND", "North Dakota"), ("OH", "Ohio"), ("OK", "Oklahoma"), ("OR", "Oregon"), ("PA", "Pennsylvania"), ("RI", "Rhode Island"),
        ("SC", "South Carolina"), ("SD", "South Dakota"), ("TN", "Tennessee"), ("TX", "Texas"), ("UT", "Utah"), ("VT", "Vermont"), ("VA", "Virginia"),
        ("WA", "Washington"), ("WV", "West Virginia"), ("WI", "Wisconsin"), ("WY", "Wyoming"),
    ]
    static func stateName(_ code: String) -> String { states.first { $0.code == code }?.name ?? code }
}

/// What the app carries from waterdamagerepair.now: the steps, the usual costs with their publisher, and each state's claim rules.
struct Guide: Decodable {
    struct Cost: Decodable, Identifiable {
        let label: String
        let low: Double
        let high: Double?
        let avg: Double?
        let unit: String?
        let source: String
        var id: String { label }

        private static func money(_ n: Double) -> String {
            n.formatted(.currency(code: "USD").precision(.fractionLength(n == n.rounded() ? 0 : 2)).locale(Locale(identifier: "en_US")))
        }
        var range: String {
            var out = Self.money(low)
            if let high, high != low { out += " – " + Self.money(high) }
            return out
        }
        var average: String? { avg.map(Self.money) }
        var publisher: String {
            switch source {
            case "homeadvisor": return "HomeAdvisor"
            case "homeguide": return "HomeGuide"
            case "state-farm": return "State Farm"
            default: return source
            }
        }
    }
    struct Situation: Decodable {
        let steps: [String]
        let costs: [Cost]
        let insurance: String
    }
    struct Rule: Decodable {
        let n: Int
        let unit: String
        let from: String
        let cite: String
    }
    struct StateRules: Decodable {
        struct Department: Decodable { let name: String; let phone: String }
        let state: String
        let reply: Rule?
        let decide: Rule?
        let pay: Rule?
        let department: Department
        let note: String?
    }
    let prevention: [String]
    let burst: Situation
    let frozen: Situation
    let rules: [StateRules]

    static let shared: Guide = {
        let url = Bundle.main.url(forResource: "guide", withExtension: "json")!
        return try! JSONDecoder().decode(Guide.self, from: Data(contentsOf: url))
    }()
    static func rules(_ state: String) -> StateRules? { shared.rules.first { $0.state == state } }
}

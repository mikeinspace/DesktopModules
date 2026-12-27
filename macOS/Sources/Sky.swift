import SwiftUI

/// Bright stars, star patterns and a place for each time zone, from `Resources/Sky.json`. `macOS/SkyData.py` writes it
/// and the web app's copy.
struct SkyData: Decodable {
    struct Pattern: Decodable, Equatable {
        let name: String
        /// Pairs of stars.
        let lines: [[Int]]
        var corners: Set<Int> { Set(lines.flatMap { $0 }) }
    }

    /// Right ascension and declination in degrees, then magnitude.
    let stars: [[Double]]
    /// The best known come first.
    let patterns: [Pattern]
    /// Latitude and longitude.
    let zones: [String: [Double]]

    static let shared: SkyData = {
        guard let url = Bundle.main.url(forResource: "Sky", withExtension: "json"), let data = try? Data(contentsOf: url),
              let sky = try? JSONDecoder().decode(SkyData.self, from: data) else {
            return SkyData(stars: [], patterns: [], zones: [:])
        }
        return sky
    }()
}

struct SkyPlace: Equatable {
    let name: String
    let zone: TimeZone
    let latitude: Double
    let longitude: Double

    init(name: String, zone: TimeZone, latitude: Double, longitude: Double) {
        self.name = name
        self.zone = zone
        self.latitude = latitude
        self.longitude = longitude
    }

    /// The city a time zone is named after.
    init?(zone identifier: String) {
        guard let zone = TimeZone(identifier: identifier), let spot = SkyData.shared.zones[identifier], spot.count == 2 else { return nil }
        self.init(name: Self.city(identifier), zone: zone, latitude: spot[0], longitude: spot[1])
    }

    static func city(_ identifier: String) -> String {
        (identifier.split(separator: "/").last.map(String.init) ?? identifier).replacingOccurrences(of: "_", with: " ")
    }

    func time(_ date: Date) -> String {
        var style = Date.FormatStyle(date: .omitted, time: .shortened)
        style.timeZone = zone
        return date.formatted(style)
    }

    /// Noon on the place's calendar day.
    func noon(_ date: Date) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date
    }
}

/// Where the sun and stars are, worked out on the Mac. The web app's `sky.js` has the same rules, and a test on each side
/// checks the same answers, so change both together.
enum Sky {
    struct Spot: Equatable {
        /// Above the horizon, in degrees.
        let height: Double
        /// From north through east, in degrees.
        let toward: Double
    }

    private static let turn = Double.pi / 180
    /// The edge of the sun shows a little before its middle, and air bends its light.
    static let horizon = -0.833

    private static func wrap(_ degrees: Double) -> Double {
        let rest = degrees.truncatingRemainder(dividingBy: 360)
        return rest < 0 ? rest + 360 : rest
    }

    /// Days since noon UTC on January 1, 2000.
    private static func days(_ date: Date) -> Double { date.timeIntervalSince1970 / 86_400 - 10_957.5 }

    /// The sun's right ascension and declination in degrees, good to about a hundredth of a degree.
    static func sun(_ date: Date) -> (ra: Double, dec: Double) {
        let day = days(date)
        let mean = (357.528 + 0.9856003 * day) * turn
        let along = (280.46 + 0.9856474 * day + 1.915 * sin(mean) + 0.02 * sin(2 * mean)) * turn
        let tilt = 23.436 * turn
        return (wrap(atan2(cos(tilt) * sin(along), cos(along)) / turn), asin(sin(tilt) * sin(along)) / turn)
    }

    static func look(ra: Double, dec: Double, at date: Date, from place: SkyPlace) -> Spot {
        let across = (280.46062 + 360.98564737 * days(date) + place.longitude - ra) * turn
        let up = dec * turn
        let here = place.latitude * turn
        let rise: Double = sin(here) * sin(up) + cos(here) * cos(up) * cos(across)
        let north: Double = sin(up) * cos(here) - cos(up) * cos(across) * sin(here)
        return Spot(height: asin(min(1, max(-1, rise))) / turn, toward: wrap(atan2(-cos(up) * sin(across), north) / turn))
    }

    static func sunHeight(_ date: Date, _ place: SkyPlace) -> Double {
        let sun = sun(date)
        return look(ra: sun.ra, dec: sun.dec, at: date, from: place).height
    }

    /// When the sun passes a height on that day, going up or down. Nothing on days when it doesn't.
    static func passes(_ height: Double, rising: Bool, on date: Date, _ place: SkyPlace) -> Date? {
        let start = place.noon(date).addingTimeInterval(-43_200)
        func above(_ seconds: Double) -> Bool { sunHeight(start.addingTimeInterval(seconds), place) > height }
        for step in 0..<144 {
            var low = Double(step) * 600
            var high = low + 600
            guard above(low) != rising, above(high) == rising else { continue }
            while high - low > 1 {
                let middle = (low + high) / 2
                if above(middle) == rising { high = middle } else { low = middle }
            }
            return start.addingTimeInterval(high)
        }
        return nil
    }

    private static let shades: [(at: Double, top: [Double], bottom: [Double])] = [
        (-18, [13, 22, 54], [22, 34, 78]), (-8, [36, 30, 84], [110, 44, 96]), (-1, [58, 44, 120], [176, 62, 50]),
        (8, [40, 84, 156], [178, 80, 30]), (15, [34, 92, 166], [118, 84, 120]), (27, [22, 100, 176], [30, 110, 180])
    ]

    /// The sky's top and bottom colors for a height of the sun, as red, green and blue up to 255.
    static func shade(_ height: Double) -> (top: [Double], bottom: [Double]) {
        let next = min(shades.count - 1, max(1, shades.firstIndex { $0.at >= height } ?? shades.count - 1))
        let from = shades[next - 1], to = shades[next]
        let part = min(1, max(0, (height - from.at) / (to.at - from.at)))
        func mix(_ first: [Double], _ last: [Double]) -> [Double] {
            zip(first, last).map { ($0 + ($1 - $0) * part).rounded() }
        }
        return (mix(from.top, to.top), mix(from.bottom, to.bottom))
    }

    // MARK: The night

    /// Six in the evening of the night to show. Before six in the morning that is the evening before.
    static func evening(_ date: Date, _ place: SkyPlace) -> Date {
        let noon = place.noon(date)
        return noon.addingTimeInterval(21_600 - (date < noon.addingTimeInterval(-21_600) ? 86_400 : 0))
    }

    /// Hours after six to start from: now during the night, and nine o'clock during the day.
    static func startingHour(_ date: Date, _ place: SkyPlace) -> Double {
        let hours = date.timeIntervalSince(evening(date, place)) / 3_600
        return (0...12).contains(hours) ? hours : 3
    }

    /// A place on a round map seen from below, so east is on the left. The edge is the horizon, one unit from the middle.
    static func flat(_ spot: Spot) -> CGPoint {
        let out = (90 - spot.height) / 90
        return CGPoint(x: -out * sin(spot.toward * turn), y: -out * cos(spot.toward * turn))
    }

    static func whereabouts(_ point: CGPoint) -> String {
        let height = 90 - hypot(point.x, point.y) * 90
        if height > 70 { return "Almost overhead" }
        let sides = ["north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest"]
        let side = sides[Int((wrap(atan2(-point.x, -point.y) / turn) / 45).rounded()) % 8]
        return (height > 45 ? "High, " : height > 22 ? "Midway, " : "Low, ") + side
    }
}

/// Every star on the map at one moment, and the patterns that are wholly up.
struct StarChart {
    let spots: [Sky.Spot]
    let points: [CGPoint]
    let up: [SkyData.Pattern]

    init(_ date: Date, _ place: SkyPlace, data: SkyData = .shared) {
        let spots = data.stars.map { Sky.look(ra: $0[0], dec: $0[1], at: date, from: place) }
        self.spots = spots
        points = spots.map(Sky.flat)
        up = data.patterns.filter { $0.corners.allSatisfy { spots[$0].height > 3 } }
    }

    func middle(_ pattern: SkyData.Pattern) -> CGPoint {
        let corners = pattern.corners.map { points[$0] }
        let count = CGFloat(max(1, corners.count))
        return CGPoint(x: corners.map(\.x).reduce(0, +) / count, y: corners.map(\.y).reduce(0, +) / count)
    }

    func nearest(to point: CGPoint) -> SkyData.Pattern? {
        func far(_ pattern: SkyData.Pattern) -> CGFloat {
            pattern.corners.map { hypot(points[$0].x - point.x, points[$0].y - point.y) }.min() ?? .infinity
        }
        return up.min { far($0) < far($1) }
    }
}

/// The city whose sky Sun Clock and Star Map show. It comes from the time zone, so nothing is sent anywhere.
@MainActor
final class SkyCity: ObservableObject {
    static let shared = SkyCity()
    static let preference = "SkyCity"
    /// A time zone, or nothing to follow the Mac.
    @Published private(set) var zone: String?
    private let defaults: UserDefaults
    private var last: (date: Date, home: String, place: SkyPlace)?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        zone = defaults.string(forKey: Self.preference)
    }

    func choose(_ zone: String?) {
        last = nil
        self.zone = zone
        defaults.set(zone, forKey: Self.preference)
    }

    func place(at date: Date) -> SkyPlace {
        if let zone, let chosen = SkyPlace(zone: zone) { return chosen }
        let home = TimeZone.current.identifier
        // The saved forecast needn't be read again for every drawing.
        if let last, last.home == home, abs(date.timeIntervalSince(last.date)) < 60 { return last.place }
        let place = Self.automatic(home: home, weather: IslandWeather.savedCity(defaults), at: date)
        last = (date, home, place)
        return place
    }

    /// Weather's city is nearer than the zone's own, as long as its clocks agree with this Mac's.
    static func automatic(home: String, weather: (place: IslandWeather.Place, zone: String)?, at date: Date) -> SkyPlace {
        let own = SkyPlace(zone: home) ?? SkyPlace(zone: "Europe/London")
            ?? SkyPlace(name: "Greenwich", zone: .current, latitude: 51.5, longitude: 0)
        guard let weather, let theirs = TimeZone(identifier: weather.zone),
              theirs.secondsFromGMT(for: date) == own.zone.secondsFromGMT(for: date) else { return own }
        return SkyPlace(name: weather.place.name, zone: own.zone, latitude: weather.place.latitude, longitude: weather.place.longitude)
    }

    /// Time zones by region, then city.
    static let regions: [(name: String, zones: [String])] = {
        let known = TimeZone.knownTimeZoneIdentifiers.filter { $0.contains("/") && SkyData.shared.zones[$0] != nil }
        let groups = Dictionary(grouping: known) { String($0.prefix { $0 != "/" }) }
        return groups.keys.sorted().map { region in
            (name: region, zones: (groups[region] ?? []).sorted { SkyPlace.city($0) < SkyPlace.city($1) })
        }
    }()
}

/// The city's name, which opens a menu of others.
struct SkyCityMenu: View {
    let name: String
    @ObservedObject private var city = SkyCity.shared

    var body: some View {
        Menu {
            Toggle("Automatic", isOn: Binding(get: { city.zone == nil }, set: { _ in city.choose(nil) }))
            Divider()
            ForEach(SkyCity.regions, id: \.name) { region in
                Menu(region.name) { ForEach(region.zones, id: \.self) { choice($0) } }
            }
        } label: {
            Text(name).font(.system(size: 11, weight: .medium)).lineLimit(1).opacity(0.85).contentShape(Rectangle())
        }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
        .help("Change the city for Sun Clock and Star Map").accessibilityLabel(name + ", change city")
    }

    private func choice(_ zone: String) -> some View {
        Toggle(SkyPlace.city(zone), isOn: Binding(get: { city.zone == zone }, set: { _ in city.choose(zone) }))
    }
}

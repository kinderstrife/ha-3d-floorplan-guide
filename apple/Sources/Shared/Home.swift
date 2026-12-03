import Foundation
import Security
import SwiftUI
import WidgetKit
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Read-only: the widget only ever GETs states. Address and token live in this device's Keychain.
enum Store {
    static let service = Bundle.main.object(forInfoDictionaryKey: "KeychainService") as? String ?? "floorplan"
    static func query(_ key: String) -> [String: Any] {
        var q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                kSecAttrAccount as String: key, kSecUseDataProtectionKeychain as String: true]
        // set by the project; shared by the app and its widget only
        if let g = Bundle.main.object(forInfoDictionaryKey: "KeychainGroup") as? String, !g.isEmpty { q[kSecAttrAccessGroup as String] = g }
        return q
    }
    static func get(_ key: String) -> String? {
        var q = query(key); q[kSecReturnData as String] = true
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }
    @discardableResult static func set(_ key: String, _ value: String) -> Bool {
        SecItemDelete(query(key) as CFDictionary)
        if value.isEmpty { return true }
        var q = query(key); q[kSecValueData as String] = Data(value.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly   // not in iCloud or backups
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }
}

struct Upcoming: Hashable, Codable { var when, title: String }

/// What to show. Bundled as config.json by make.py; see ../example/apple.json.
struct Config: Decodable {
    struct Chip: Decodable { var name, entity: String }
    struct Event: Decodable { var when, title: String }
    var name, room, temperature, humidity, home, weather, dashboard: String
    struct Panel: Decodable { var size, position: String?; var margin, x, y: Double? }
    var chips: [Chip]
    var events: [Event]
    var panel: Panel?                     // where the Mac panel starts
    var pins: [String: String]            // pin -> entity
    var positions: [String: [Double]]     // pin -> left, top (0...1), written by make.py from pins.json
    var aspect: Double
    static let shared: Config = {
        guard let u = Bundle.main.url(forResource: "config", withExtension: "json"), let d = try? Data(contentsOf: u), let c = try? JSONDecoder().decode(Config.self, from: d)
        else { return Config(name: "Home", room: "", temperature: "", humidity: "", home: "", weather: "", dashboard: "/", chips: [], events: [], pins: [:], positions: [:], aspect: 1400.0 / 840.0) }
        return c
    }()
}

struct Chip: Hashable, Codable { var name, state: String }
struct Snapshot: Codable {
    var temp = "–", hum = "–", atHome = "–", outside = "–"
    var chips: [Chip] = []
    var on: [String: Bool] = [:]
    var events: [Upcoming] = []
    var at = Date()
    var error: String? = nil
    var stale = false
    static var sample: Snapshot {
        let c = Config.shared
        return Snapshot(temp: "19.5°", hum: "48%", atHome: "2", outside: "12°", chips: c.chips.map { Chip(name: $0.name, state: "idle") },
            on: Dictionary(uniqueKeysWithValues: c.pins.keys.sorted().enumerated().map { ($1, $0 % 2 == 0) }),
            events: [.init(when: "Today 14:00", title: "Example appointment"), .init(when: "Fri 10:30", title: "Coffee with a friend"), .init(when: "12 Jan", title: "All-day example")])
    }
}

struct HAState: Decodable {
    var state: String
    var attributes: Attr
    struct Attr: Decodable { var unit_of_measurement: String?; var temperature: Double? }
}

enum HA {
    static let cacheKey = "lastSnapshot"
    static func fetch(_ id: String, _ base: String, _ token: String) async throws -> HAState? {
        guard let url = URL(string: base + "/api/states/" + id) else { throw URLError(.badURL) }
        var r = URLRequest(url: url, timeoutInterval: 12)
        r.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        let (d, resp) = try await URLSession.shared.data(for: r)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if code == 401 || code == 403 { throw URLError(.userAuthenticationRequired) }
        return code == 200 ? try JSONDecoder().decode(HAState.self, from: d) : nil
    }
    static func number(_ s: HAState?) -> String {
        guard let s, let v = Double(s.state) else { return "–" }
        let u = s.attributes.unit_of_measurement ?? ""
        return String(format: u.hasPrefix("°") ? "%.1f°" : "%.0f", v) + (u.hasPrefix("°") ? "" : u)
    }
    static func load() async -> Snapshot {
        guard let base = Store.get("url"), let token = Store.get("token") else { return Snapshot(error: "Open \(Config.shared.name) to set up") }
        let c = Config.shared
        let ids = Set([c.temperature, c.humidity, c.home, c.weather] + c.chips.map(\.entity) + c.pins.values + c.events.flatMap { [$0.when, $0.title] }).filter { !$0.isEmpty }
        do {
            let got = try await withThrowingTaskGroup(of: (String, HAState?).self) { g in
                for id in ids { g.addTask { (id, try await fetch(id, base, token)) } }
                var o: [String: HAState] = [:]
                for try await (id, s) in g { if let s { o[id] = s } }
                return o
            }
            func v(_ id: String) -> String { got[id]?.state ?? "–" }
            func ok(_ x: String) -> Bool { !["", "–", "unknown", "unavailable"].contains(x) }
            var s = Snapshot()
            s.temp = number(got[c.temperature]); s.hum = number(got[c.humidity]); s.atHome = v(c.home)
            s.outside = got[c.weather]?.attributes.temperature.map { String(format: "%.0f°", $0) } ?? "–"
            s.chips = c.chips.map { Chip(name: $0.name, state: v($0.entity)) }
            s.on = c.pins.mapValues { ok(v($0)) && !["off", "docked", "standby", "closed", "locked", "not_home"].contains(v($0)) }
            s.events = c.events.compactMap { ok(v($0.title)) ? Upcoming(when: v($0.when), title: v($0.title)) : nil }
            if let d = try? JSONEncoder().encode(s) { UserDefaults.standard.set(d, forKey: cacheKey) }
            return s
        } catch {
            if (error as? URLError)?.code == .userAuthenticationRequired { return Snapshot(error: "Token not accepted") }
            if let d = UserDefaults.standard.data(forKey: cacheKey), var s = try? JSONDecoder().decode(Snapshot.self, from: d) { s.stale = true; return s }
            return Snapshot(error: "Can't reach Home Assistant")
        }
    }
}

let backdrop = AnyShapeStyle(Color.clear), plainInk = Color.primary
func houseImage() -> Image? { picture("house") }
func picture(_ name: String) -> Image? {
    guard let u = Bundle.main.url(forResource: name, withExtension: "png") else { return nil }
    #if os(macOS)
    return NSImage(contentsOf: u).map(Image.init(nsImage:))
    #else
    return UIImage(contentsOfFile: u.path).map(Image.init(uiImage:))
    #endif
}

/// Looks clear by showing the wallpaper from behind the widget. Only right in the spot it was cut from.
struct FakeGlass: View {
    var wall: Image?
    var body: some View {
        ZStack {
            wall?.resizable()
        }
    }
}

struct HouseView: View {
    var s: Snapshot
    var image: Image?
    @Environment(\.widgetRenderingMode) var mode
    var glass: Bool { mode != .fullColor }      // Clear / Tinted: the system tints everything, so colour can't carry meaning
    var body: some View {
        GeometryReader { g in
            let r = max(5, g.size.width * 0.024)
            ZStack {
                image?.resizable().widgetAccentedRenderingMode(.fullColor).scaledToFit().shadow(color: .black.opacity(glass ? 0 : 0.3), radius: 6, y: 5)
                ForEach(Config.shared.positions.keys.sorted(), id: \.self) { k in pin(s.on[k] ?? false, r, g, k) }
            }
        }.aspectRatio(Config.shared.aspect, contentMode: .fit)
    }
    func pin(_ on: Bool, _ r: CGFloat, _ g: GeometryProxy, _ k: String) -> some View {
        let p = Config.shared.positions[k] ?? [0, 0]
        return ZStack {
            if glass {          // on = ringed dot, off = open ring
                if on { Circle().fill(.white); Circle().strokeBorder(.white, lineWidth: max(1, r * 0.16)).padding(-r * 0.45) } else { Circle().strokeBorder(.white, lineWidth: max(1.2, r * 0.22)) }
            } else {
                Circle().fill(Color.black.opacity(0.7)).padding(-r * 0.35)
                Circle().fill(on ? Color.yellow : Color(white: 0.6))
            }
        }.frame(width: r, height: r).position(x: p[0] * g.size.width, y: p[1] * g.size.height)
    }
}

enum Size { case small, medium, large }

struct HomeWidgetView: View {
    var s: Snapshot
    var size: Size
    var image: Image? = houseImage()
    var ink: Color = plainInk
    var clear = false          // the see-through iPhone look: bold white text
    @Environment(\.widgetRenderingMode) var mode
    var dim: AnyShapeStyle { mode == .fullColor ? AnyShapeStyle(ink.opacity(0.8)) : AnyShapeStyle(Color.white) }   // stays readable on glass
    var thin: Font.Weight { mode == .fullColor ? .regular : .medium }
    var summary: String { "\(s.atHome) home · \(s.outside) out" + (s.stale ? " · " + s.at.formatted(date: .omitted, time: .shortened) : "") }
    var body: some View {
        Group {
            if let e = s.error {
                VStack(spacing: 4) { Text(Config.shared.name).font(.headline); Text(e).font(.caption).foregroundStyle(dim).multilineTextAlignment(.center) }
            } else {
                switch size {
                case .small:
                    VStack(alignment: .leading, spacing: 3) {
                        HouseView(s: s, image: image); Spacer(minLength: 0)
                        Text("\(s.temp)  \(s.hum)").font(.system(size: 15))
                        Text(summary).font(.system(size: 10)).foregroundStyle(dim)
                    }
                case .medium where clear:
                    HStack(spacing: 12) {
                        HouseView(s: s, image: image).frame(width: 168)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(Config.shared.name).font(.system(size: 15, weight: .semibold)).padding(.bottom, 2)
                            Text("\(s.temp)  \(s.hum)").font(.system(size: 16, weight: .semibold))
                            Text(summary).font(.system(size: 10.5, weight: .semibold)).opacity(0.85).padding(.bottom, 4)
                            ForEach(s.events.prefix(2), id: \.self) { e in
                                Text(e.when).font(.system(size: 10, weight: .semibold)).opacity(0.85)
                                Text(e.title).font(.system(size: 12.5, weight: .semibold)).privacySensitive()
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }.foregroundStyle(.white).shadow(color: .black.opacity(0.45), radius: 2.5, y: 0.5)
                case .medium:
                    HStack(spacing: 12) {
                        HouseView(s: s, image: image).frame(maxWidth: 178)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(s.temp)  \(s.hum)").font(.system(size: 17))
                            Text(summary).font(.system(size: 10)).foregroundStyle(dim).padding(.bottom, 5)
                            ForEach(s.events.prefix(2), id: \.self) { e in
                                Text(e.when).font(.system(size: 10, weight: thin)).foregroundStyle(dim)
                                Text(e.title).font(.system(size: 12, weight: thin)).privacySensitive().padding(.bottom, 2)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                case .large where clear:
                    VStack(alignment: .leading, spacing: 8) {
                        HStack { Text(Config.shared.name).font(.system(size: 17)); Spacer(); Text(summary).font(.system(size: 13)) }
                        HouseView(s: s, image: image)
                        HStack(spacing: 10) { Text("\(Config.shared.room) \(s.temp) \(s.hum)"); Spacer(); ForEach(s.chips.prefix(2), id: \.self) { Text("\($0.name) \($0.state)") } }.font(.system(size: 13))
                        Rectangle().fill(.white.opacity(0.35)).frame(height: 1)
                        ForEach(s.events.prefix(3), id: \.self) { e in
                            HStack(spacing: 10) { Text(e.when).frame(width: 92, alignment: .leading); Text(e.title).privacySensitive() }.font(.system(size: 13))
                        }
                        Spacer(minLength: 0)
                    }.fontWeight(.semibold).foregroundStyle(.white).shadow(color: .black.opacity(0.6), radius: 3, y: 0.5)
                case .large:
                    VStack(alignment: .leading, spacing: 8) {
                        HStack { Text(Config.shared.name).font(.system(size: 16, weight: .medium)); Spacer(); Text(summary).font(.system(size: 12)).foregroundStyle(dim) }
                        HouseView(s: s, image: image)
                        HStack(spacing: 10) {
                            Text("\(Config.shared.room) \(s.temp) \(s.hum)"); Spacer()
                            ForEach(s.chips.prefix(2), id: \.self) { Text("\($0.name) \($0.state)").foregroundStyle(dim) }
                        }.font(.system(size: 12))
                        Divider()
                        ForEach(s.events.prefix(3), id: \.self) { e in
                            HStack(spacing: 10) {
                                Text(e.when).foregroundStyle(dim).frame(width: 82, alignment: .leading)
                                Text(e.title).privacySensitive()
                            }.font(.system(size: 12, weight: thin))
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
        }.lineLimit(1).fontWeight(mode == .fullColor ? nil : .medium).foregroundStyle(mode == .fullColor ? ink : Color.white)
    }
}

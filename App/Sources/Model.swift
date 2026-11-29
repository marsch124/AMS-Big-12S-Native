import Foundation

/// The lists of rows the app keeps. The raw values are the web app's store names (and its backup keys).
enum Kind: String, CaseIterable, Codable {
    case notes, bookmarks, inventory, cravings, meetings, checkins, breaks, messages, tradlog
    // New in 3.2 (native only; the web app ignores them): gratitude lines, regular groups, service commitments.
    case gratitude, groups, service, highlights
}

/// Everything that is yours, in one file in iCloud Drive (`big12s.json`).
/// Rows are kept as JSON (the web app's own fields, plus `_mt` = changed, in ms) and merged row by row,
/// so two devices — or a device and a backup — never overwrite each other's work.
struct BigData: Codable, Equatable {
    static let currentFormat = 1

    var format = BigData.currentFormat
    var savedAt: Double = 0
    var lists: [String: [Rec]] = [:]
    /// Removed rows: "kind/id" → when (ms). A removal wins over any change made before it; purged after 60 days.
    var removed: [String: Double] = [:]
    var settings = Rec()
    var position = Rec()
    var stepPrefs = Rec()
    /// The days the app was opened (yyyy-MM-dd), ascending.
    var visits: [String] = []
    /// When each device last wrote the file: device name → ms (Settings shows it).
    var devices: [String: Double] = [:]
    /// Anything a later version wrote at the top level, kept as it was.
    var extra: [String: JV] = [:]

    enum CodingKeys: String, CodingKey, CaseIterable { case format, savedAt, lists, removed, settings, position, stepPrefs, visits, devices }

    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        format = (try? c.decode(Int.self, forKey: .format)) ?? 1
        savedAt = (try? c.decode(Double.self, forKey: .savedAt)) ?? 0
        lists = (try? c.decode([String: [Rec]].self, forKey: .lists)) ?? [:]
        removed = (try? c.decode([String: Double].self, forKey: .removed)) ?? [:]
        settings = (try? c.decode(Rec.self, forKey: .settings)) ?? Rec()
        position = (try? c.decode(Rec.self, forKey: .position)) ?? Rec()
        stepPrefs = (try? c.decode(Rec.self, forKey: .stepPrefs)) ?? Rec()
        visits = (try? c.decode([String].self, forKey: .visits)) ?? []
        devices = (try? c.decode([String: Double].self, forKey: .devices)) ?? [:]
        let all = (try? decoder.singleValueContainer().decode([String: JV].self)) ?? [:]
        let known = Set(CodingKeys.allCases.map(\.rawValue))
        extra = all.filter { !known.contains($0.key) }
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(format, forKey: .format)
        try c.encode(savedAt, forKey: .savedAt)
        try c.encode(lists, forKey: .lists)
        try c.encode(removed, forKey: .removed)
        try c.encode(settings, forKey: .settings)
        try c.encode(position, forKey: .position)
        try c.encode(stepPrefs, forKey: .stepPrefs)
        try c.encode(visits, forKey: .visits)
        try c.encode(devices, forKey: .devices)
        if !extra.isEmpty {
            var x = encoder.container(keyedBy: AnyKey.self)
            for (k, v) in extra { try x.encode(v, forKey: AnyKey(k)) }
        }
    }

    /// The live rows of one list (removed ones left out), in stored order.
    func rows(_ kind: Kind) -> [Rec] {
        (lists[kind.rawValue] ?? []).filter { r in
            guard let gone = removed["\(kind.rawValue)/\(r.id)"] else { return true }
            return r.changedMs > gone   // changed again after it was removed: back
        }
    }

    var rowCount: Int { Kind.allCases.reduce(0) { $0 + rows($1).count } }

    /// Two copies into one: every row from both, the newer change of any row both have; a removal
    /// beats changes made before it; settings, place and question choices go to the newer side; visits are joined.
    static func merged(_ a: BigData, _ b: BigData) -> BigData {
        var out = a
        out.removed = a.removed.merging(b.removed) { max($0, $1) }
        var listNames = Set(a.lists.keys).union(b.lists.keys)
        listNames.formUnion(Kind.allCases.map(\.rawValue))
        for name in listNames {
            let left = a.lists[name] ?? [], right = b.lists[name] ?? []
            var byId: [String: Rec] = [:]
            var order: [String] = []
            for r in left + right {
                if let have = byId[r.id] {
                    if r.changedMs > have.changedMs { byId[r.id] = r }
                } else { byId[r.id] = r; order.append(r.id) }
            }
            out.lists[name] = order.compactMap { byId[$0] }
            if (out.lists[name] ?? []).isEmpty && a.lists[name] == nil && b.lists[name] == nil { out.lists[name] = nil }
        }
        out.settings = newer(a.settings, b.settings)
        out.position = newer(a.position, b.position)
        out.stepPrefs = newer(a.stepPrefs, b.stepPrefs)
        out.visits = Array(Set(a.visits).union(b.visits)).sorted()
        out.devices = a.devices.merging(b.devices) { max($0, $1) }
        out.extra = b.extra.merging(a.extra) { x, _ in x }
        out.format = max(a.format, b.format)
        out.savedAt = max(a.savedAt, b.savedAt)
        return out
    }

    private static func newer(_ x: Rec, _ y: Rec) -> Rec {
        if x.f.isEmpty { return y }
        if y.f.isEmpty { return x }
        return y.changedMs > x.changedMs ? y : x
    }
}

struct AnyKey: CodingKey {
    var stringValue: String; var intValue: Int? { nil }
    init(_ s: String) { stringValue = s }
    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { nil }
}

// MARK: - The web app's settings, with its defaults

enum Defaults {
    static let settings: [String: JV] = [
        "theme": .str("auto"),
        "fontSize": .num(19),
        "lineHeight": .num(1.65),
        "typeface": .str("serif"),
        "keepAwake": .bool(false),
        "breathSound": .bool(true),
        "sponsorName": .str(""), "sponsorPhone": .str(""),
        "sponseeName": .str(""), "sponseePhone": .str(""),
        "spouseName": .str(""), "spousePhone": .str(""),
        "soberSince": .str(""),
        "sponsorRules": .arr(["No white flour", "No alcohol", "No white sugar", "No substances that trigger"].map { .str($0) }),
        "sponseeRules": .arr([]),
        "helpsList": .arr(["Tapping", "A workout", "Meditation"].map { .str($0) }),
    ]
}

// MARK: - Days

enum Day {
    static func iso(_ d: Date = Date()) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
    static func date(_ iso: String) -> Date? {
        let p = iso.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
    }
    /// Whole days since 1970 on the reader's own calendar — a clock change cannot move it.
    static func number(_ d: Date = Date()) -> Int {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
        var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(identifier: "UTC")!
        let u = utc.date(from: c) ?? d
        return Int(u.timeIntervalSince1970 / 86_400)
    }
    static func shift(_ iso: String, by days: Int) -> String {
        guard let d = date(iso), let s = Calendar.current.date(byAdding: .day, value: days, to: d) else { return iso }
        return Day.iso(s)
    }
    /// "Sunday 29 November"
    static func long(_ iso: String) -> String {
        guard let d = date(iso) else { return iso }
        return d.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }
    static func short(_ iso: String) -> String {
        guard let d = date(iso) else { return iso }
        return d.formatted(.dateTime.day().month(.abbreviated).year())
    }
}

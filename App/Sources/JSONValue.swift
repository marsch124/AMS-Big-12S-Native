import Foundation

/// Any JSON value. Every record is kept as JSON so nothing the web app (or a later version) wrote is ever lost.
enum JV: Codable, Equatable, Hashable {
    case null, bool(Bool), num(Double), str(String), arr([JV]), obj([String: JV])

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let n = try? c.decode(Double.self) { self = .num(n) }
        else if let s = try? c.decode(String.self) { self = .str(s) }
        else if let a = try? c.decode([JV].self) { self = .arr(a) }
        else { self = .obj(try c.decode([String: JV].self)) }
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let b): try c.encode(b)
        case .num(let n):
            if n.rounded() == n, abs(n) < 9e15 { try c.encode(Int64(n)) } else { try c.encode(n) }
        case .str(let s): try c.encode(s)
        case .arr(let a): try c.encode(a)
        case .obj(let o): try c.encode(o)
        }
    }

    var string: String? { if case .str(let s) = self { return s }; return nil }
    var number: Double? { if case .num(let n) = self { return n }; return nil }
    var bool: Bool? { if case .bool(let b) = self { return b }; return nil }
    var array: [JV]? { if case .arr(let a) = self { return a }; return nil }
    var object: [String: JV]? { if case .obj(let o) = self { return o }; return nil }
    var isNull: Bool { if case .null = self { return true }; return false }
    subscript(key: String) -> JV? { object?[key] }

    /// Plain Swift values in, JSON out (strings, numbers, bools, arrays, dictionaries, nil).
    static func from(_ any: Any?) -> JV {
        switch any {
        case nil: return .null
        case let v as JV: return v
        case let v as Bool: return .bool(v)
        case let v as Int: return .num(Double(v))
        case let v as Double: return .num(v)
        case let v as String: return .str(v)
        case let v as [Any?]: return .arr(v.map { from($0) })
        case let v as [String: Any?]: return .obj(v.mapValues { from($0) })
        default: return .null
        }
    }
}

/// One stored row (a note, a craving, a meeting …): its JSON fields, read and written by name.
struct Rec: Codable, Equatable, Hashable, Identifiable {
    var f: [String: JV]

    init(_ f: [String: JV] = [:]) { self.f = f }
    init(from decoder: Decoder) throws { f = try decoder.singleValueContainer().decode([String: JV].self) }
    func encode(to encoder: Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(f) }

    var id: String { get { s("id") } set { f["id"] = .str(newValue) } }
    subscript(key: String) -> JV? { get { f[key] } set { f[key] = newValue } }

    func s(_ k: String) -> String { f[k]?.string ?? "" }
    func sOpt(_ k: String) -> String? { let v = f[k]?.string; return (v?.isEmpty ?? true) ? nil : v }
    func n(_ k: String) -> Double? { f[k]?.number }
    func i(_ k: String) -> Int? { f[k]?.number.map { Int($0) } }
    func b(_ k: String) -> Bool { f[k]?.bool ?? false }
    func strings(_ k: String) -> [String] { f[k]?.array?.compactMap(\.string) ?? [] }
    func obj(_ k: String) -> [String: JV] { f[k]?.object ?? [:] }

    mutating func set(_ k: String, _ v: Any?) { f[k] = JV.from(v) }

    /// When this row last changed, in milliseconds: the native `_mt`, else the web app's `updatedAt` / `createdAt`.
    var changedMs: Double {
        if let m = n("_mt") { return m }
        for k in ["updatedAt", "createdAt", "sentAt", "startedAt"] {
            if let d = ISO.parse(s(k)) { return d.timeIntervalSince1970 * 1000 }
        }
        return 0
    }
}

enum ISO {
    private static let withFraction: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return f
    }()
    private static let plain = ISO8601DateFormatter()
    static func parse(_ s: String) -> Date? {
        guard !s.isEmpty else { return nil }
        return withFraction.date(from: s) ?? plain.date(from: s)
    }
    /// The web app's own form: 2026-11-29T15:04:05.123Z
    static func string(_ d: Date = Date()) -> String { withFraction.string(from: d) }
}

func nowMs() -> Double { (Date().timeIntervalSince1970 * 1000).rounded() }

/// A new id in the web app's shape: `note-lq3x9k-ab12` style (prefix, time, random).
func uid(_ prefix: String) -> String {
    let t = String(Int(Date().timeIntervalSince1970 * 1000), radix: 36)
    let r = String(Int.random(in: 0..<1_679_616), radix: 36)
    return "\(prefix)-\(t)-\(r)"
}

extension JSONEncoder {
    static var pretty: JSONEncoder {
        let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]; return e
    }
}

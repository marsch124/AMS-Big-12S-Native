import Foundation

/// The 1939 first edition as shipped in the app (Resources/Data/book.json, built by the web app's tools —
/// never typed from memory), plus the hand-written steps, Traditions and the verified daily passages.
struct Book: Decodable {
    let title: String
    let subtitle: String?
    let edition: String?
    let sections: [Section]

    struct Section: Decodable, Identifiable, Hashable {
        let id: String
        let kind: String          // front | chapter | story | appendix …
        let number: Int?
        let title: String
        let paragraphs: [String]
    }
}

/// A place in the book: a section and a paragraph, found by its opening words (`anchor`) first,
/// by its number second — the web app's `resolveStepRef`, so a reference still lands on the right words.
struct BookRef: Hashable, Codable {
    var sectionId: String
    var anchor: String = ""
    var paraIndex: Int? = nil
    var label: String? = nil
    var why: String? = nil

    init(sectionId: String, anchor: String = "", paraIndex: Int? = nil, label: String? = nil, why: String? = nil) {
        self.sectionId = sectionId; self.anchor = anchor; self.paraIndex = paraIndex; self.label = label; self.why = why
    }
    init?(_ v: JV?) {
        guard let o = v?.object, let s = o["sectionId"]?.string else { return nil }
        sectionId = s
        anchor = o["anchor"]?.string ?? ""
        paraIndex = o["paraIndex"]?.number.map { Int($0) }
        label = o["label"]?.string
        why = o["why"]?.string
    }
}

/// Everything read-only, loaded once from the bundle.
final class Library {
    static let shared = Library()

    let book: Book
    /// steps.json / traditions.json / daily.json kept as JSON: their shapes are rich and the lanes read them by name.
    let steps: JV
    let traditions: JV
    let daily: JV
    private let sectionIndex: [String: Int]

    init(bundle: Bundle = .main) {
        func load(_ name: String) -> Data { (try? Data(contentsOf: bundle.url(forResource: name, withExtension: "json")!)) ?? Data() }
        book = (try? JSONDecoder().decode(Book.self, from: load("book"))) ?? Book(title: "Alcoholics Anonymous", subtitle: nil, edition: nil, sections: [])
        steps = (try? JSONDecoder().decode(JV.self, from: load("steps"))) ?? .null
        traditions = (try? JSONDecoder().decode(JV.self, from: load("traditions"))) ?? .null
        daily = (try? JSONDecoder().decode(JV.self, from: load("daily"))) ?? .null
        sectionIndex = Dictionary(uniqueKeysWithValues: book.sections.enumerated().map { ($1.id, $0) })
    }

    var sections: [Book.Section] { book.sections }
    func section(_ id: String) -> Book.Section? { sectionIndex[id].map { book.sections[$0] } }
    func sectionNumber(_ id: String) -> Int? { sectionIndex[id] }

    var stepList: [JV] { steps["steps"]?.array ?? [] }
    var traditionList: [JV] { traditions["traditions"]?.array ?? [] }
    func step(_ id: String) -> JV? { stepList.first { $0["id"]?.string == id } }
    func tradition(_ id: String) -> JV? { traditionList.first { $0["id"]?.string == id } }

    // MARK: References

    static func flatten(_ s: String) -> String {
        var t = s.replacingOccurrences(of: "[‘’ʼ]", with: "'", options: .regularExpression)
        t = t.replacingOccurrences(of: "[“”]", with: "\"", options: .regularExpression)
        t = t.replacingOccurrences(of: "[–—]", with: "-", options: .regularExpression)
        t = t.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        return t.trimmingCharacters(in: .whitespaces).lowercased()
    }

    /// The paragraph a reference points to, or nil when it no longer matches (then say so; never open a guess).
    func resolve(_ ref: BookRef) -> Int? {
        guard let section = section(ref.sectionId) else { return nil }
        let needle = Library.flatten(ref.anchor)
        if needle.isEmpty { return ref.paraIndex.flatMap { $0 < section.paragraphs.count ? $0 : nil } }
        if let i = ref.paraIndex, i < section.paragraphs.count, Library.flatten(section.paragraphs[i]).hasPrefix(needle) { return i }
        return section.paragraphs.firstIndex { Library.flatten($0).hasPrefix(needle) }
    }

    /// The opening words that find a paragraph again (the web app's `anchorFor`).
    static func anchor(for text: String) -> String {
        String(text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces).prefix(80))
    }

    func paragraph(_ ref: BookRef) -> String? {
        guard let i = resolve(ref), let s = section(ref.sectionId) else { return nil }
        return s.paragraphs[i]
    }

    /// "Chapter 5 · How It Works" / "Foreword"
    func place(_ sectionId: String) -> String {
        guard let s = section(sectionId) else { return "" }
        if s.kind == "chapter", let n = s.number { return "Chapter \(n) · \(s.title)" }
        return s.title
    }

    // MARK: Passages

    /// Today's passage: picked by the local day, the same all day (one repeats about every three months).
    func passage(for date: Date = Date()) -> JV? {
        let list = daily["passages"]?.array ?? []
        guard !list.isEmpty else { return nil }
        return list[((Day.number(date) % list.count) + list.count) % list.count]
    }

    /// A craving passage at random, never the same one twice running.
    private var lastCraving: Int?
    func cravingPassage() -> JV? {
        let list = daily["craving"]?.array ?? []
        guard !list.isEmpty else { return nil }
        var i = Int.random(in: 0..<list.count)
        if list.count > 1, i == lastCraving { i = (i + 1) % list.count }
        lastCraving = i
        return list[i]
    }

    // MARK: Search

    struct Hit: Identifiable, Hashable {
        var id: String { "\(sectionId)#\(paraIndex)" }
        let sectionId: String
        let paraIndex: Int
        let text: String
    }

    /// Every paragraph holding the words (case- and quote-blind), in book order.
    func search(_ query: String, limit: Int = 300) -> [Hit] {
        let q = Library.flatten(query)
        guard q.count >= 2 else { return [] }
        var hits: [Hit] = []
        for s in book.sections {
            for (i, p) in s.paragraphs.enumerated() where Library.flatten(p).contains(q) {
                hits.append(Hit(sectionId: s.id, paraIndex: i, text: p))
                if hits.count >= limit { return hits }
            }
        }
        return hits
    }
}

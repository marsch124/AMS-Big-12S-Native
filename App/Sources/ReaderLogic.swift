import SwiftUI
import UIKit

/// The reader's rules, kept apart from the screens so they can be tested (3.2: highlights, stories read, search, page colour).
enum ReaderLogic {
    // MARK: Highlights

    /// The five colours, in the order the menu shows them.
    static let highlightColours = ["yellow", "green", "blue", "pink", "purple"]

    static func uiColour(_ name: String) -> UIColor {
        switch name {
        case "green": return .systemGreen
        case "blue": return .systemBlue
        case "pink": return .systemPink
        case "purple": return .systemPurple
        default: return .systemYellow
        }
    }
    static func colour(_ name: String) -> Color { Color(uiColour(name)) }
    static func colourWord(_ name: String) -> String { highlightColours.contains(name) ? name.capitalized : "Yellow" }

    /// A highlight row: { id, sectionId, paraIndex, anchor, start, length, color, createdAt }.
    /// start/length count UTF-16 characters inside the paragraph's own text.
    static func makeHighlight(sectionId: String, para: Int, start: Int, length: Int, color: String, paragraph: String) -> Rec {
        var r = Rec()
        r.set("sectionId", sectionId); r.set("paraIndex", para)
        r.set("anchor", Library.anchor(for: paragraph))
        r.set("start", start); r.set("length", length)
        r.set("color", highlightColours.contains(color) ? color : "yellow")
        r.set("createdAt", ISO.string())
        return r
    }

    struct Resolved: Hashable, Identifiable {
        let id: String
        let para: Int
        let start: Int
        let length: Int
        let color: String
    }

    /// The highlights of one chapter, each found again by its paragraph's opening words (like notes and bookmarks);
    /// one whose paragraph or character range no longer fits is left out rather than guessed.
    static func resolved(_ rows: [Rec], sectionId: String, lib: Library = .shared) -> [Resolved] {
        guard let section = lib.section(sectionId) else { return [] }
        return rows.compactMap { r in
            guard r.s("sectionId") == sectionId, let start = r.i("start"), let length = r.i("length"), length > 0, start >= 0,
                  let p = lib.resolve(BookRef(sectionId: sectionId, anchor: r.s("anchor"), paraIndex: r.i("paraIndex"))),
                  start + length <= section.paragraphs[p].utf16.count else { return nil }
            return Resolved(id: r.id, para: p, start: start, length: length, color: r.s("color"))
        }
    }

    /// The words a highlight covers.
    static func text(of h: Resolved, sectionId: String, lib: Library = .shared) -> String {
        guard let s = lib.section(sectionId), h.para < s.paragraphs.count else { return "" }
        return (s.paragraphs[h.para] as NSString).substring(with: NSRange(location: h.start, length: h.length))
    }

    /// The same, for a stored row anywhere in the book (the list on the Read tab).
    static func text(of row: Rec, lib: Library = .shared) -> String? {
        guard let h = resolved([row], sectionId: row.s("sectionId"), lib: lib).first else { return nil }
        return text(of: h, sectionId: row.s("sectionId"), lib: lib)
    }

    // MARK: Personal stories read

    static func isRead(_ id: String, in list: [String]) -> Bool { list.contains(id) }
    /// The list with the story added, or taken out when it was there.
    static func toggled(_ id: String, in list: [String]) -> [String] {
        list.contains(id) ? list.filter { $0 != id } : list + [id]
    }

    // MARK: Search the book and your notes together

    struct Combined {
        let notes: [Rec]
        let hits: [Library.Hit]
        var isEmpty: Bool { notes.isEmpty && hits.isEmpty }
    }
    /// Notes whose words match (case- and quote-blind), newest first, and the book's paragraphs that match.
    static func combinedSearch(_ query: String, notes: [Rec], lib: Library = .shared) -> Combined {
        let q = Library.flatten(query)
        guard q.count >= 2 else { return Combined(notes: [], hits: []) }
        let found = notes.filter { Library.flatten($0.s("body")).contains(q) }
            .sorted { $0.changedMs > $1.changedMs }
        return Combined(notes: found, hits: lib.search(query))
    }

    // MARK: Page colour

    enum PageColour: String { case follow, paper, night }
    static func pageColour(_ raw: String) -> PageColour { PageColour(rawValue: raw) ?? .follow }

    static func background(_ c: PageColour, scheme: ColorScheme) -> Color {
        switch c {
        case .paper: return Color(red: 0.96, green: 0.93, blue: 0.84)
        case .night: return Color(red: 0.08, green: 0.08, blue: 0.09)
        case .follow: return Color(.systemBackground)
        }
    }
    static func ink(_ c: PageColour) -> UIColor {
        switch c {
        case .paper: return UIColor(red: 0.24, green: 0.16, blue: 0.09, alpha: 1)
        case .night: return UIColor(white: 0.88, alpha: 1)
        case .follow: return .label
        }
    }
    static func faintInk(_ c: PageColour) -> UIColor {
        switch c {
        case .paper: return UIColor(red: 0.24, green: 0.16, blue: 0.09, alpha: 0.6)
        case .night: return UIColor(white: 0.88, alpha: 0.6)
        case .follow: return .secondaryLabel
        }
    }
    /// The bars should be light on a paper page and dark on a night page.
    static func barScheme(_ c: PageColour) -> ColorScheme? {
        switch c { case .paper: return .light; case .night: return .dark; case .follow: return nil }
    }

    // MARK: Spreads and the slider

    /// Two pages side by side only when the reading area is wide and sideways.
    static func pagesPerSpread(width: CGFloat, height: CGFloat) -> Int { width > 900 && width > height ? 2 : 1 }
    static func spreadCount(pages: Int, perSpread: Int) -> Int { perSpread <= 1 ? pages : (pages + 1) / 2 }
    static func progressText(spread: Int, pages: Int, perSpread: Int) -> String {
        let a = spread * perSpread + 1
        if perSpread > 1, a + 1 <= pages { return "Pages \(a)–\(a + 1) of \(pages)" }
        return "Page \(a) of \(pages)"
    }

    // MARK: Back to where you came from

    /// "Back to Step 4", "Back to Notes" …
    @MainActor static func backLabel(_ from: (tab: TabID, path: [Route])) -> String {
        if let last = from.path.last {
            switch last {
            case .step(let id): if let n = Library.shared.step(id)?["number"]?.number { return "Back to Step \(Int(n))" }
            case .tradition(let id): if let n = Library.shared.tradition(id)?["number"]?.number { return "Back to Tradition \(Int(n))" }
            case .note: return "Back to Notes"
            case .craving: return "Back to Craving"
            case .meeting: return "Back to Meeting"
            default: break
            }
        }
        switch from.tab {
        case .today: return "Back to Today"
        case .steps: return "Back to Steps"
        case .notes: return "Back to Notes"
        case .search: return "Back to Search"
        case .read: return "Back to Read"
        }
    }

    /// A passage cut to a card's size, at a word.
    static func cardText(_ s: String, limit: Int = 600) -> String {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.count > limit else { return t }
        let cut = t.prefix(limit)
        let upto = cut.lastIndex(of: " ").map { String(cut[..<$0]) } ?? String(cut)
        return upto + "…"
    }
}

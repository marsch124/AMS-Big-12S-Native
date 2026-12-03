import SwiftUI
import AMSKeys

/// 3.3: the shared All keys window (AMS-Keys) with the iPad keyboard's keys. ⇧⌘? (hold ⌘ to see it) opens it.
/// The keys are fixed, so the window has no Open Settings button. Help opens How it works.
enum AllKeysList {
    struct Line: Equatable { let id: String, symbol: String, title: String, key: String }
    struct Card: Equatable { let title: String, lines: [Line] }
    private static func l(_ id: String, _ symbol: String, _ title: String, _ key: String) -> Line {
        Line(id: id, symbol: symbol, title: title, key: key)
    }
    static let cards: [Card] = [
        Card(title: "Go to", lines: [
            l("today", "sun.max", "Today", "⌘1"),
            l("read", "book", "Read", "⌘2"),
            l("steps", "stairs", "Steps", "⌘3"),
            l("notes", "note.text", "Notes", "⌘4"),
            l("search", "magnifyingglass", "Search", "⌘5"),
        ]),
        Card(title: "Write and find", lines: [
            l("newNote", "square.and.pencil", "New note", "⌘N"),
            l("searchBook", "text.magnifyingglass", "Search the book", "⌘F"),
            l("settings", "gearshape", "Settings", "⌘,"),
        ]),
        Card(title: "Help", lines: [
            l("keys", "keyboard", "Show all keys", "⇧⌘?"),
        ]),
    ]
}

struct AllKeysSheet: View {
    @EnvironmentObject private var router: Router

    var body: some View {
        KeysWindow(groups: AllKeysList.cards.map { c in
                       KeysGroup(title: c.title, rows: c.lines.map { KeysRow(id: $0.id, symbol: $0.symbol, title: $0.title, key: $0.key) })
                   },
                   tint: Theme.today,
                   openHelp: {
                       router.showKeys = false
                       DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { router.open(.guide) }
                   },
                   done: { router.showKeys = false })
        .presentationSizing(.page)
    }
}

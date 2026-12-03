import SwiftUI

// LANE app (pick 47): the iPad keyboard. These show in the iPad's hold-⌘ overlay, with their names.
struct AppCommands: Commands {
    @MainActor private var router: Router { Router.shared }
    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New note") { Router.shared.composing = true }.keyboardShortcut("n", modifiers: .command)
        }
        CommandMenu("Go to") {
            Button("Today") { Router.shared.tab = .today }.keyboardShortcut("1", modifiers: .command)
            Button("Read") { Router.shared.tab = .read }.keyboardShortcut("2", modifiers: .command)
            Button("Steps") { Router.shared.tab = .steps }.keyboardShortcut("3", modifiers: .command)
            Button("Notes") { Router.shared.tab = .notes }.keyboardShortcut("4", modifiers: .command)
            Button("Search") { Router.shared.tab = .search }.keyboardShortcut("5", modifiers: .command)
            Divider()
            Button("Search the book") { Router.shared.tab = .search }.keyboardShortcut("f", modifiers: .command)
            Button("Settings") {
                let r = Router.shared
                if r.paths[r.tab]?.last != .settings { r.open(.settings) }
            }.keyboardShortcut(",", modifiers: .command)
            Divider()
            Button("Show All Keys") { Router.shared.showKeys = true }.keyboardShortcut("?", modifiers: [.command, .shift])
        }
    }
}

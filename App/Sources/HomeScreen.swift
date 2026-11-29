import SwiftUI

/// The front page (look option 2, colour tiles), in the order it is used:
/// the craving row on its own · Continue reading · Today's passage · What brings you here (six tiles).
struct HomeScreen: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var router: Router
    @State private var writing = false

    private let lib = Library.shared
    @Environment(\.horizontalSizeClass) private var width
    /// iPhone: two tiles a row. iPad: wider page, three tiles a row (sideways: up to six).
    private var columns: [GridItem] { [GridItem(.adaptive(minimum: width == .regular ? 180 : 150), spacing: 10)] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(Date().formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .font(.subheadline).foregroundStyle(.secondary)
                    .id(store.tick)

                Button { router.open(.craving) } label: {
                    ColourTile(title: "I have a craving",
                               subtitle: openCraving ? "Going on now" : nil,
                               symbol: "lifebuoy", color: Theme.craving, tall: false)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home-craving")

                if store.needsFolder {
                    Card(edge: Theme.settings) {
                        Text("Choose where your data lives").font(.subheadline.weight(.semibold))
                        Text("Pick your AMS S12 folder in iCloud Drive once on this device. Until then your notes are kept safe in the app's own iCloud space and are brought over when you pick it.")
                            .font(.footnote).foregroundStyle(.secondary)
                        FolderChooser(label: "Choose folder")
                    }
                    .accessibilityIdentifier("home-choose-folder")
                }
                continueCard
                passageCard
                gratitudeCard

                Text("What brings you here").font(.headline).padding(.top, 4)
                LazyVGrid(columns: columns, spacing: 10) {
                    tile("I want to read", sub: readSub, "book", Theme.read, id: "read") {
                        if let p = store.position { router.read(p.sectionId, para: p.paraIndex) } else { router.tab = .read }
                    }
                    tile("I'm going to a meeting", sub: nil, "person.3", Theme.meeting, id: "meeting") { router.open(.meeting) }
                    tile("I'm meeting my sponsor", sub: name("sponsorName"), "person", Theme.sponsor, id: "sponsor") { router.open(.checkin("sponsor")) }
                    tile("I'm meeting my sponsee", sub: name("sponseeName"), "person.badge.plus", Theme.sponsee, id: "sponsee") { router.open(.checkin("sponsee")) }
                    tile("I want to say something to someone", sub: nil, "text.bubble", Theme.message, id: "message") { router.open(.message(nil)) }
                    tile("I want to write something down", sub: nil, "square.and.pencil", Theme.notes, id: "write") { writing = true }
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 24)
            .frame(maxWidth: width == .regular ? 1100 : 700)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Today")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { router.open(.settings) } label: { Image(systemName: "gearshape") }
                    .accessibilityLabel("Settings").accessibilityIdentifier("open-settings")
            }
        }
        .sheet(isPresented: $writing) { NoteEditor(note: nil) }
    }

    private var openCraving: Bool { store.rows(.cravings).contains { $0.sOpt("endedAt") == nil } }
    private func name(_ key: String) -> String? { let n = store.text(key); return n.isEmpty ? nil : n }

    private var readSub: String? {
        guard let p = store.position, let s = lib.section(p.sectionId) else { return nil }
        return s.title
    }

    private func tile(_ title: String, sub: String?, _ symbol: String, _ color: Color, id: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { ColourTile(title: title, subtitle: sub, symbol: symbol, color: color) }
            .buttonStyle(.plain)
            .accessibilityIdentifier("tile-\(id)")
    }

    @ViewBuilder private var passageCard: some View {
        if let p = lib.passage() {
            let ref = BookRef(sectionId: p["sectionId"]?.string ?? "", anchor: p["anchor"]?.string ?? "", paraIndex: p["paraIndex"]?.number.map { Int($0) })
            Card(edge: Theme.today) {
                Text("Today's passage").font(.caption.weight(.semibold)).foregroundStyle(Theme.today)
                Text(p["text"]?.string ?? "").font(Theme.bookFont(size: 17, serif: true))
                    .fixedSize(horizontal: false, vertical: true)
                if let i = lib.resolve(ref) {
                    Button { router.read(ref.sectionId, para: i) } label: {
                        Label("Read it in \(p["sectionTitle"]?.string ?? lib.place(ref.sectionId))", systemImage: "book")
                            .font(.subheadline)
                    }
                    .accessibilityIdentifier("passage-open")
                } else {
                    Text("This passage could not be found in the book.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .id(Day.iso())
            .accessibilityIdentifier("home-passage")
        }
    }

    private var gratitudeCard: some View {
        let n = CravingRules.writtenCount(store.rows(.gratitude), on: Day.iso())
        return Button { router.open(.gratitude) } label: {
            Card(edge: CravingRules.gratitudeColor) {
                HStack {
                    Label("Three good things today", systemImage: "heart.text.square")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(CravingRules.gratitudeColor)
                    Spacer()
                    Text("\(n) of 3").font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        .buttonStyle(.plain).frame(minHeight: 44)
        .id(store.tick)
        .accessibilityIdentifier("home-gratitude")
    }

    @ViewBuilder private var continueCard: some View {
        if let p = store.position, let s = lib.section(p.sectionId) {
            Button { router.read(p.sectionId, para: p.paraIndex) } label: {
                Card(edge: Theme.read) {
                    Text("Continue reading").font(.caption.weight(.semibold)).foregroundStyle(Theme.read)
                    HStack {
                        Text(lib.place(s.id)).font(.body.weight(.medium)).foregroundStyle(.primary)
                        Spacer()
                        Text("\(percent(p.paraIndex, of: s.paragraphs.count))%").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home-continue")
        }
    }

    private func percent(_ i: Int, of n: Int) -> Int { n <= 1 ? 0 : Int((Double(i) / Double(n - 1) * 100).rounded()) }
}

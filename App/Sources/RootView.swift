import SwiftUI

/// Where a tap can take you. Every screen is reached through one of these, from any tab.
enum Route: Hashable {
    case reader(sectionId: String, para: Int?)
    case contents
    case step(String)
    case traditions
    case tradition(String)
    case craving
    case bounce
    case meeting
    case checkin(String)          // sponsor | sponsee | spouse
    case message(String?)         // who, or nil to choose
    case notes(filter: String?)
    case note(String)             // a note's id
    case settings
    case guide
    case whatsNew
    case gratitude                // 3.2: three short lines a day
    case groups                   // 3.2: your regular groups
    case service                  // 3.2: service commitments
}

enum TabID: String, Hashable { case today, read, steps, notes, search }

/// The selected tab and each tab's own stack of pages.
@MainActor
final class Router: ObservableObject {
    static let shared = Router()
    @Published var tab: TabID = .today
    /// ⌘N: the note editor, from anywhere.
    @Published var composing = false
    /// ⇧⌘?: the All keys window (AllKeysSheet.swift).
    @Published var showKeys = false
    @Published var paths: [TabID: [Route]] = [.today: [], .read: [], .steps: [], .notes: [], .search: []]

    func path(_ tab: TabID) -> Binding<[Route]> {
        Binding(get: { self.paths[tab] ?? [] }, set: { self.paths[tab] = $0 })
    }

    /// Opens a page on top of the current tab.
    func open(_ r: Route) { paths[tab, default: []].append(r) }

    /// Where you were when the app took you into the book (a step, a note …) — the reader's "Back" button returns there.
    @Published var cameFrom: (tab: TabID, path: [Route])?

    /// Opens the book at a place, on the Read tab.
    func read(_ sectionId: String, para: Int? = nil) {
        cameFrom = tab == .read ? nil : (tab, paths[tab] ?? [])
        tab = .read
        paths[.read] = [.reader(sectionId: sectionId, para: para)]
    }

    func popToRoot() { paths[tab] = [] }
}

struct RootView: View {
    @EnvironmentObject var store: Store
    @StateObject private var router = Router.shared
    @Environment(\.scenePhase) private var phase
    @AppStorage(Onboarding.seenKey) private var welcomeSeen = false
    @State private var welcome = false

    var body: some View {
        TabView(selection: $router.tab) {
            Tab("Today", systemImage: "sun.max", value: TabID.today) {
                stack(.today) { HomeScreen() }
            }
            .accessibilityIdentifier("tab-today")
            Tab("Read", systemImage: "book", value: TabID.read) {
                stack(.read) { ContentsScreen() }
            }
            .accessibilityIdentifier("tab-read")
            Tab("Steps", systemImage: "stairs", value: TabID.steps) {
                stack(.steps) { StepsScreen() }
            }
            .accessibilityIdentifier("tab-steps")
            Tab("Notes", systemImage: "note.text", value: TabID.notes) {
                stack(.notes) { NotesScreen() }
            }
            .accessibilityIdentifier("tab-notes")
            Tab("Search", systemImage: "magnifyingglass", value: TabID.search, role: .search) {
                stack(.search) { SearchScreen() }
            }
            .accessibilityIdentifier("tab-search")
        }
        .tabViewStyle(.sidebarAdaptable)
        .environmentObject(router)
        .overlay(alignment: .bottom) { ToastView() }
        .onChange(of: phase) { _, p in
            if p == .active { store.recordVisit(); WalkGlance.write(store); if !store.isTestRun { store.syncNow(); Monthly.runIfDue(store) } }
            if p == .background { store.saveNow() }
        }
        .sheet(isPresented: $router.composing) { NoteEditor(note: nil).environmentObject(store) }
        .sheet(isPresented: $router.showKeys) { AllKeysSheet().environmentObject(router) }
        .fullScreenCover(isPresented: $welcome) { WelcomeView().environmentObject(store) }
        .onChange(of: welcomeSeen) { _, seen in if !seen { welcome = Onboarding.shouldShow(seen: false, isTestRun: false) } }
        .onAppear {
            PictureArgs.apply(router)
            welcome = Onboarding.shouldShow(seen: welcomeSeen, isTestRun: store.isTestRun)
            Task { try? await Task.sleep(nanoseconds: 1_500_000_000); Monthly.runIfDue(store) }
        }
        .onOpenURL { Links.open($0) }
    }

    private func stack<C: View>(_ tab: TabID, @ViewBuilder _ root: () -> C) -> some View {
        NavigationStack(path: router.path(tab)) {
            root().navigationDestination(for: Route.self) { destination($0) }
        }
    }

    @ViewBuilder
    func destination(_ r: Route) -> some View {
        switch r {
        case .reader(let s, let p): ReaderScreen(sectionId: s, startPara: p)
        case .contents: ContentsScreen()
        case .step(let id): StepScreen(stepId: id)
        case .traditions: TraditionsScreen()
        case .tradition(let id): TraditionScreen(traditionId: id)
        case .craving: CravingScreen()
        case .bounce: BounceScreen()
        case .meeting: MeetingScreen()
        case .checkin(let who): CheckinScreen(who: who)
        case .message(let who): MessageScreen(who: who)
        case .notes(let f): NotesScreen(initialFilter: f)
        case .note(let id): NoteDetailScreen(noteId: id)
        case .settings: SettingsScreen()
        case .guide: GuideScreen()
        case .whatsNew: WhatsNewScreen()
        case .gratitude: GratitudeScreen()
        case .groups: GroupsScreen()
        case .service: ServiceScreen()
        }
    }
}

/// Screen-test and picture options: `-open craving`, `-tab steps` …
enum PictureArgs {
    @MainActor static func apply(_ router: Router) {
        let a = ProcessInfo.processInfo.arguments
        func value(_ k: String) -> String? { a.firstIndex(of: k).flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil } }
        if let t = value("-tab"), let id = TabID(rawValue: t) { router.tab = id }
        if let o = value("-open") {
            switch o {
            case "craving": router.open(.craving)
            case "bounce": router.open(.bounce)
            case "meeting": router.open(.meeting)
            case "settings": router.open(.settings)
            case "guide": router.open(.guide)
            case "keys": router.showKeys = true
            case "whatsNew": router.open(.whatsNew)
            case "traditions": router.open(.traditions)
            case "message": router.open(.message("sponsor"))
            case "reader": router.read("ch05", para: 6)
            default:
                if o.hasPrefix("step") { router.tab = .steps; router.open(.step(o)) }
                else if o.hasPrefix("trad") { router.tab = .steps; router.open(.tradition(o)) }
                else if o.hasPrefix("checkin-") { router.open(.checkin(String(o.dropFirst(8)))) }
            }
        }
    }
}

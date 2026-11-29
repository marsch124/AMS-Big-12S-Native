import SwiftUI
import UniformTypeIdentifiers

struct SettingsScreen: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var router: Router
    @State private var importing = false
    @State private var exportDoc: BackupDoc?
    @State private var importResult: String?
    @State private var editingList: ListKey?
    @State private var restoreCopy: URL?
    @State private var pdfLast = Monthly.lastText()
    @AppStorage(Onboarding.seenKey) private var welcomeSeen = false

    var body: some View {
        Form {
            Section {
                NavigationLink(value: Route.guide) { Label("How it works", systemImage: "questionmark.circle") }
                    .accessibilityIdentifier("open-guide")
                NavigationLink(value: Route.whatsNew) { Label("What's new", systemImage: "sparkles") }
                    .accessibilityIdentifier("open-whats-new")
            }

            RemindersSection()

            Section("Reading") {
                Picker("Typeface", selection: Binding(get: { store.text("typeface") == "sans" ? "sans" : "serif" }, set: { store.set("typeface", $0) })) {
                    Text("Book").tag("serif"); Text("Plain").tag("sans")
                }
                Stepper("Text size \(Int(store.number("fontSize")))", value: Binding(get: { store.number("fontSize") }, set: { store.set("fontSize", $0) }), in: 14...30)
                Picker("Line spacing", selection: Binding(get: { store.number("lineHeight") }, set: { store.set("lineHeight", $0) })) {
                    Text("Tight").tag(1.45); Text("Normal").tag(1.65); Text("Airy").tag(1.9)
                }
                Toggle("Keep screen awake while reading", isOn: Binding(get: { store.flag("keepAwake") }, set: { store.set("keepAwake", $0) }))
            }

            Section {
                DatePicker("First day", selection: firstDay, displayedComponents: .date)
                    .accessibilityIdentifier("first-day")
                if let n = dayCount {
                    LabeledContent("Today is", value: n == 1 ? "day 1" : "day \(n)").accessibilityIdentifier("day-count")
                    Button("Clear the first day", role: .destructive) { store.set("soberSince", "") }
                }
            } header: { Text("Counting the days") } footer: {
                Text("The first day, counted inclusively — set it to today and it reads day 1. Leave it empty and there is no count at all.")
            }

            Section {
                person("Sponsor", "sponsorName", "sponsorPhone")
                person("Sponsee", "sponseeName", "sponseePhone")
                person("Spouse", "spouseName", "spousePhone")
            } header: { Text("People you can ring") } footer: {
                Text("Used for the buttons on the craving screen and when you say something to someone. Whoever has a number here is one tap away when it is bad. Kept in your iCloud, like everything else.")
            }

            Section {
                listRow("With my sponsor", .sponsorRules)
                listRow("With my sponsee", .sponseeRules)
            } header: { Text("Rules") } footer: { Text("What you have agreed. One rule to a line.") }

            Section {
                listRow("What else helps", .helpsList)
            } footer: { Text("Yours, on the craving screen under Something else that works. One to a line.") }

            Section {
                Text(store.placeName).font(.subheadline).accessibilityIdentifier("data-place")
                FolderChooser(label: store.chosenFolder == nil ? "Choose where your data lives" : "Choose another folder")
            } header: { Text("Where your data lives") } footer: {
                Text("Your data file sits in this folder; backups and the daily safety copies go in its BU folder. Each device asks once, because Apple lets an app into a folder only after you picked it.")
            }

            Section {
                ForEach(store.data.devices.sorted { $0.key < $1.key }, id: \.key) { name, ms in
                    LabeledContent("\(name) last wrote", value: Date(timeIntervalSince1970: ms / 1000).formatted(.relative(presentation: .named)))
                        .accessibilityIdentifier("last-wrote-\(name)")
                }
                LabeledContent("Kept in", value: store.syncPlace)
                LabeledContent("iCloud", value: store.cloudState)
                Button(store.syncing ? "Syncing…" : "Sync now") { store.syncNow() }.disabled(store.syncing)
            } header: { Text("Your data") } footer: {
                Text("Everything you write is kept in your own iCloud Drive and shared between your iPhone and iPad. There is no account and nobody else can see it.")
            }

            Section {
                Button { importing = true } label: { Label("Bring in a backup from the web app", systemImage: "square.and.arrow.down") }
                    .accessibilityIdentifier("import-backup")
                Button {
                    if let name = store.saveBackupToFolder() { importResult = "Backup saved in BU: \(name)"; store.showToast("Backup saved in BU", action: "") }
                    else { exportDoc = BackupDoc(data: store.exportBackup()) }
                } label: { Label("Create backup", systemImage: "square.and.arrow.up") }
                    .accessibilityIdentifier("export-backup")
                Button { makePDF() } label: { Label("Make the readable PDF now", systemImage: "doc.richtext") }
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("make-monthly-pdf")
                Text("Last: \(pdfLast)").font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("monthly-pdf-last")
                if let importResult { Text(importResult).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("import-result") }
            } header: { Text("Backup and restore") } footer: {
                Text("A backup is one file with your notes, bookmarks, step work, cravings, meetings, check-ins, messages, where you are and your settings. Bringing one in keeps what is here; if a note exists in both places, the newest wins. Your step work can be personal — keep the file somewhere only you can open.")
            }

            Section {
                if store.safetyCopies.isEmpty { Text("None yet — one is made each day you change something.").foregroundStyle(.secondary) }
                ForEach(store.safetyCopies.prefix(10), id: \.self) { url in
                    Button { restoreCopy = url } label: {
                        HStack { Text(url.deletingPathExtension().lastPathComponent).foregroundStyle(.primary); Spacer()
                            if let d = store.peek(url) { Text("\(d.rowCount) entries").font(.caption).foregroundStyle(.secondary) } }
                    }
                }
            } header: { Text("Safety copies") } footer: { Text("The last 30 days, each one read back before it counts. Putting one back adds what it holds; nothing written since is lost.") }

            Section {
                Button { welcomeSeen = false } label: { Label("Show the welcome again", systemImage: "hand.wave") }
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("show-welcome")
            }

            Section("Disclaimer") {
                Text("This app was built by one person for their own use, and it is offered exactly as it is. No responsibility is taken for anything that follows from using it — not for anybody’s recovery, not for the suggestions in it, and not for what it does or fails to do.")
                Text("What is in it comes from two places, and neither of them is A.A. The quoted passages are from *Alcoholics Anonymous*, first edition, 1939, which is in the public domain in the United States. Everything else — the explanations, the questions, the things to do when a craving comes, the plan for the days after a break — is one member’s own experience of the programme, written down. It is not official A.A. material, it has been approved by nobody, and it is meant to be argued with rather than obeyed.")
                Text("Where the material would have to be copyrighted, it is left out rather than reproduced. That is why the Tradition pages name a topic and quote 1939 instead of printing the Traditions: their wording, the 1952 book and every edition after the first belong to A.A. World Services and are deliberately not here.")
                Text("**Nothing here is medical advice.** Coming off drink can be dangerous, and an app is not the thing that helps with that. If you are physically unwell, ring a doctor first.")
                Text("Not affiliated with, endorsed by or connected to Alcoholics Anonymous World Services, Inc.").foregroundStyle(.secondary)
            }
            .font(.footnote)

            Section("About") {
                LabeledContent("Version", value: "\(AppInfo.version) (\(AppInfo.build))").accessibilityIdentifier("version")
                LabeledContent("Book", value: "Alcoholics Anonymous, first edition (1939)")
                Text("The text is the 2011 Dover republication of the 1939 first edition. Dover leaves out the original two-page Appendix, so the footnote at the end of A Vision For You points to a page that is not here — that is faithful to the source, not a fault.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Settings")
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json, .plainText, .data]) { result in
            guard case .success(let url) = result else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            do {
                let s = try store.importBackup(try Data(contentsOf: url))
                importResult = "Brought in: " + Kind.allCases.compactMap { k in s.counts[k].map { "\($0) \(Settings.label(k, $0))" } }.joined(separator: ", ") + "."
                store.showToast("Backup brought in", action: "")
            } catch { importResult = error.localizedDescription }
        }
        .fileExporter(isPresented: Binding(get: { exportDoc != nil }, set: { if !$0 { exportDoc = nil } }), document: exportDoc,
                      contentType: .json, defaultFilename: "ams-big-12s-backup-\(Day.iso())") { _ in exportDoc = nil }
        .sheet(item: $editingList) { ListEditor(key: $0) }
        .confirmationDialog("Put this safety copy back?", isPresented: Binding(get: { restoreCopy != nil }, set: { if !$0 { restoreCopy = nil } }), titleVisibility: .visible) {
            Button("Put it back") { if let u = restoreCopy, store.restoreCopy(u) { store.showToast("Safety copy put back", action: "") } }
        } message: { Text("What it holds is added to what is here. Nothing you wrote since is removed.") }
    }

    private func makePDF() {
        if let name = Monthly.make(store) {
            pdfLast = Monthly.lastText()
            let where_ = store.chosenFolder == nil ? "Safety copies" : "BU"
            importResult = "Readable PDF saved in \(where_): \(name)"
            store.showToast("Readable PDF saved in \(where_)", action: "")
        } else { importResult = "The PDF could not be saved." }
    }

    private var firstDay: Binding<Date> {
        Binding(get: { Day.date(store.text("soberSince")) ?? Date() }, set: { store.set("soberSince", Day.iso($0)) })
    }
    private var dayCount: Int? {
        _ = store.tick
        guard let d = Day.date(store.text("soberSince")) else { return nil }
        return Day.number() - Day.number(d) + 1
    }

    private func person(_ role: String, _ nameKey: String, _ phoneKey: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(role).font(.caption.weight(.semibold)).foregroundStyle(Theme.person(role.lowercased()))
            TextField("What you call them", text: store.textBinding(nameKey)).textContentType(.name)
                .accessibilityIdentifier("set-\(nameKey)")
            TextField("Their number", text: store.textBinding(phoneKey)).keyboardType(.phonePad).textContentType(.telephoneNumber)
                .accessibilityIdentifier("set-\(phoneKey)")
            ContactFillButton(nameKey: nameKey, phoneKey: phoneKey)
        }
    }

    private func listRow(_ title: String, _ key: ListKey) -> some View {
        Button { editingList = key } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack { Text(title).foregroundStyle(.primary); Spacer(); Text("Change these").font(.subheadline) }
                let items = store.list(key.rawValue)
                Text(items.isEmpty ? "Nothing written down yet." : items.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary).lineLimit(3)
            }
        }
        .accessibilityIdentifier("edit-\(key.rawValue)")
    }
}

enum Settings {
    static func label(_ k: Kind, _ n: Int) -> String {
        let one: [Kind: (String, String)] = [.notes: ("note", "notes"), .bookmarks: ("bookmark", "bookmarks"), .inventory: ("step work row", "step work rows"),
                                              .cravings: ("craving", "cravings"), .meetings: ("meeting", "meetings"), .checkins: ("check-in", "check-ins"),
                                              .breaks: ("break", "breaks"), .messages: ("message", "messages"), .tradlog: ("Tradition entry", "Tradition entries"),
                                              .gratitude: ("gratitude line", "gratitude lines"), .groups: ("regular group", "regular groups"), .service: ("service commitment", "service commitments"), .highlights: ("highlight", "highlights")]
        return n == 1 ? one[k]!.0 : one[k]!.1
    }
}

enum ListKey: String, Identifiable { case sponsorRules, sponseeRules, helpsList; var id: String { rawValue } }

/// One item to a line; an empty list is a choice and is kept.
struct ListEditor: View {
    let key: ListKey
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    var body: some View {
        NavigationStack {
            Form {
                Section { TextField("One to a line", text: $text, axis: .vertical).lineLimit(5...20).accessibilityIdentifier("list-editor") }
                    footer: { Text("One to a line. **bold** and *italics* work if a word needs the weight.") }
            }
            .navigationTitle(key == .helpsList ? "What else helps" : key == .sponsorRules ? "Rules with my sponsor" : "Rules with my sponsee")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.set(key.rawValue, text.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty })
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("list-save")
                }
            }
            .onAppear { text = store.list(key.rawValue).joined(separator: "\n") }
        }
    }
}

struct BackupDoc: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    let data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

/// Picks the folder the data lives in (Files › iCloud Drive › … › AMS S12).
struct FolderChooser: View {
    let label: String
    @EnvironmentObject var store: Store
    @State private var picking = false
    @State private var problem: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button { picking = true } label: { Label(label, systemImage: "folder") }
                .accessibilityIdentifier("choose-folder")
            if let problem { Text(problem).font(.footnote).foregroundStyle(.red) }
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.folder]) { result in
            guard case .success(let url) = result else { return }
            problem = store.chooseFolder(url)
            if problem == nil { store.showToast("Your data now lives in \(url.lastPathComponent)", action: "") }
        }
    }
}

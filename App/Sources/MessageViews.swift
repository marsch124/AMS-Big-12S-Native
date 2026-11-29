import SwiftUI

/// "Say something": one box, big enough to talk into. The app sends nothing itself; it hands the words to the phone
/// (a text, the share sheet, the clipboard) and keeps which door they went out of. The draft stays on this device only.
struct MessageScreen: View {
    let who: String?
    @EnvironmentObject var store: Store
    @EnvironmentObject var router: Router
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scene
    @State private var role = "sponsor"
    @State private var text = ""
    @State private var sharing = false
    @State private var past: Rec?
    @FocusState private var focus: Bool

    private var people: [People.Person] { People.messagePeople(store) }
    private var tint: Color { Theme.person(role) }
    private var person: People.Person? { people.first { $0.role == role } }
    private var whoText: String { People.whoText(role, people: people) }
    private var sent: [Rec] { People.sortedMessages(store.rows(.messages)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(People.messageStateLine(sent, people: people)).font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("message-sub")
            if people.isEmpty {
                Button { router.open(.settings) } label: {
                    PeoplePanel { PeopleRow(symbol: "person", label: "Add someone to write to", note: "Sponsor, sponsee or spouse \u{2014} it stays on this device", color: tint) }
                }.buttonStyle(.plain).accessibilityIdentifier("message-nobody")
            } else { compose }
            PeopleHeading(text: "What you have sent", color: tint)
            Text(People.messageSummaryLine(sent)).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("message-summary")
            ForEach(sent.prefix(10)) { r in
                Button { past = r } label: {
                    Card(edge: Theme.person(r.s("who"))) {
                        HStack {
                            Text(People.whoText(r.s("who"), people: people)).font(.subheadline.weight(.semibold))
                            Text(People.shortDate(r.s("sentAt")) + " \u{00B7} " + People.clock(r.s("sentAt"))).font(.footnote).foregroundStyle(.secondary)
                            Spacer()
                            Text(People.howText(r.s("how"))).font(.footnote.weight(.semibold)).foregroundStyle(Theme.person(r.s("who")))
                        }
                        Text(r.s("text")).font(.body).foregroundStyle(.primary).lineLimit(6)
                    }
                }.buttonStyle(.plain).accessibilityIdentifier("message-row-\(r.id)")
            }
            if sent.count > 10 { Text("Showing the last 10 of \(sent.count).").font(.footnote).foregroundStyle(.secondary) }
        }
        .peoplePage("Say something")
        .tint(tint)
        .onAppear(perform: load)
        .onChange(of: text) { _, t in People.saveDraft(who: role, text: t) }       // written at once, on this device only
        .onChange(of: role) { _, r in People.saveDraft(who: r, text: text) }
        .onChange(of: scene) { _, _ in People.saveDraft(who: role, text: text) }
        .onDisappear { People.saveDraft(who: role, text: text) }
        .sheet(isPresented: $sharing) {
            PeopleActivityView(text: trimmed) { done in sharing = false; if done { record("shared") } }.presentationDetents([.medium, .large])
        }
        .sheet(item: $past) { r in MessagePastSheet(row: r, people: people) { old in
            text = People.appendSent(text, old); role = r.s("who"); People.saveDraft(who: role, text: text)
        } }
    }

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func load() {
        let draft = People.loadDraft()
        if let who { role = who } else if let d = draft { role = d.who }
        if text.isEmpty, let d = draft { text = d.text }
        if !people.contains(where: { $0.role == role }) { role = people.first?.role ?? "sponsor" }
    }

    @ViewBuilder private var compose: some View {
        PeopleHeading(text: "Who to", color: tint)
        PeopleFlow {
            ForEach(people, id: \.role) { p in
                PeopleChip(label: p.name.isEmpty ? p.label : p.name, active: p.role == role, color: Theme.person(p.role)) { role = p.role }
                    .accessibilityIdentifier("message-who-\(p.role)")
            }
        }
        PeopleHeading(text: "What to say", color: tint)
        TextField("Tap the microphone key on your keyboard and just talk.", text: $text, axis: .vertical)
            .lineLimit(7...30).focused($focus)
            .padding(10).background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
            .accessibilityIdentifier("message-text")
        Text(trimmed.isEmpty ? "Nothing is sent by the app itself. You choose which way it leaves, and it saves as you go."
                             : People.wordCount(trimmed) + " \u{00B7} it saves as you go")
            .font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("message-hint")
        Text("Somewhere to start").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
        PeopleFlow {
            ForEach(People.openers, id: \.self) { o in
                PeopleChip(label: o, active: false, color: tint) { text = People.appendOpener(text, o); focus = true }
            }
        }
        PeopleHeading(text: "How to send it", color: tint)
        PeoplePanel {
            if let p = person, !p.phone.isEmpty {
                Button { sendText(p) } label: { PeopleRow(symbol: "message", label: "Send it to \(whoText) as a text", note: p.phone, color: tint) }
                    .buttonStyle(.plain).accessibilityIdentifier("message-sms")
                Divider().padding(.leading, 50)
            }
            Button { if trimmed.isEmpty { empty() } else { sharing = true } } label: {
                PeopleRow(symbol: "square.and.arrow.up", label: "Send it another way", note: "WhatsApp, Signal, mail \u{2014} whatever you use", color: tint)
            }.buttonStyle(.plain).accessibilityIdentifier("message-share")
            Divider().padding(.leading, 50)
            Button { if trimmed.isEmpty { empty() } else { UIPasteboard.general.string = trimmed; record("copied") } } label: {
                PeopleRow(symbol: "doc.on.doc", label: "Copy it", note: "To paste wherever you like", color: tint)
            }.buttonStyle(.plain).accessibilityIdentifier("message-copy")
            if let p = person, p.phone.isEmpty {
                Divider().padding(.leading, 50)
                Button { router.open(.settings) } label: { PeopleRow(symbol: "phone", label: "No number for \(whoText)", note: "Add one and you can text them from here", color: tint) }
                    .buttonStyle(.plain).accessibilityIdentifier("message-nonumber")
            }
        }
    }

    private func empty() { store.showToast(People.sendingNothing, action: "") }

    private func sendText(_ p: People.Person) {
        guard !trimmed.isEmpty else { empty(); return }
        if let u = URL(string: People.smsHref(phone: p.phone, text: trimmed)) { openURL(u) }
        record("text")   // the tap is the last thing the app sees, so it is recorded then
    }

    /// Written only when the message really leaves; the draft goes with it.
    private func record(_ how: String) {
        guard let r = People.messageRecord(who: role, text: text, how: how) else { return }
        store.save(.messages, r)
        People.clearDraft()
        text = ""
        store.showToast(how == "text" ? "On its way to your texts, and kept here." : "Kept here as well.", action: "")
    }
}

struct MessagePastSheet: View {
    let row: Rec
    let people: [People.Person]
    let again: (String) -> Void
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("What you sent \(People.whoText(row.s("who"), people: people))").font(.title3.weight(.semibold))
            Text(People.shortDate(row.s("sentAt")) + " \u{00B7} " + People.clock(row.s("sentAt")) + " \u{00B7} " + People.howText(row.s("how")).lowercased())
                .font(.footnote).foregroundStyle(.secondary)
            ScrollView { Text(row.s("text")).frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled) }
                .padding(10).background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
            Button("Say it again") { again(row.s("text")); dismiss() }.buttonStyle(MainButtonStyle(color: Theme.person(row.s("who")))).accessibilityIdentifier("message-past-again")
            HStack {
                Button("Delete", role: .destructive) { confirmDelete = true }.buttonStyle(.bordered).accessibilityIdentifier("message-past-delete")
                Button("Close") { dismiss() }.buttonStyle(.bordered).accessibilityIdentifier("message-past-close")
            }
        }
        .padding(20).presentationDetents([.medium, .large])
        .alert("Delete this one? It comes off the record as well.", isPresented: $confirmDelete) {
            Button("Delete", role: .destructive) { store.remove(.messages, row.id); dismiss() }
            Button("Cancel", role: .cancel) {}
        }
    }
}

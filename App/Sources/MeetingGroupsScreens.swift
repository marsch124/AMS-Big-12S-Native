import SwiftUI

// LANE notes: regular groups (.groups rows) and service commitments (.service rows).

/// Your regular groups: day, time, place, a reminder before, directions, and "Add to Calendar".
struct GroupsScreen: View {
    @EnvironmentObject var store: Store
    @Environment(\.openURL) private var openURL
    @State private var editing: Rec?
    @State private var adding = false
    @State private var calendarFor: Rec?

    private let tint = Theme.meeting

    var body: some View {
        let groups = Groups.sorted(store.rows(.groups))
        List {
            if groups.isEmpty {
                Text("No group written down yet. Tap + and put in the day, the time and the place \u{2014} you can have a reminder before it starts.")
                    .font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("groups-empty")
            } else if let line = Groups.nextLine(groups) {
                Text(line).font(.subheadline.weight(.semibold)).foregroundStyle(tint).accessibilityIdentifier("groups-next")
            }
            ForEach(groups) { g in
                VStack(alignment: .leading, spacing: 6) {
                    Button { editing = g } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(g.s("name")).font(.headline)
                            Text("\(Groups.weekdayName(g.i("weekday") ?? 1)) \(g.s("time"))" + (g.s("place").isEmpty ? "" : " \u{00B7} \(g.s("place"))"))
                                .font(.subheadline).foregroundStyle(.secondary)
                            if !g.s("address").isEmpty { Text(g.s("address")).font(.footnote).foregroundStyle(.secondary) }
                            Text(Groups.remindText(g.i("remindBefore") ?? 0)).font(.footnote).foregroundStyle(tint)
                            if !g.s("notes").isEmpty { Text(g.s("notes")).font(.footnote).foregroundStyle(.secondary) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("group-row-\(g.id)")
                    HStack(spacing: 8) {
                        if let u = GroupsDirections.url(address: g.s("address")) {
                            Button("Directions", systemImage: "map") { openURL(u) }.accessibilityIdentifier("group-directions-\(g.id)")
                        }
                        Button("Add to Calendar", systemImage: "calendar.badge.plus") { calendarFor = g }.accessibilityIdentifier("group-calendar-\(g.id)")
                    }
                    .buttonStyle(.bordered).tint(tint).controlSize(.small).font(.caption).frame(minHeight: 44)
                }
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) { remove(g) } label: { Label("Delete", systemImage: "trash") }
                }
            }
        }
        .navigationTitle("Your groups").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { adding = true } label: { Image(systemName: "plus") }.accessibilityLabel("Add group").accessibilityIdentifier("groups-add")
            }
        }
        .sheet(isPresented: $adding) { GroupEditSheet(group: nil) }
        .sheet(item: $editing) { GroupEditSheet(group: $0) }
        .sheet(item: $calendarFor) { g in GroupsCalendarEditor(group: g) { calendarFor = nil }.ignoresSafeArea() }
        .task { for g in store.rows(.groups) { await Groups.syncReminder(g) } }   // this device arms what another device wrote
    }

    private func remove(_ g: Rec) {
        Reminders.cancel(Groups.reminderId(g))
        store.remove(.groups, g.id)
        store.showToast("Group removed") { store.save(.groups, g); Task { await Groups.syncReminder(g) } }
    }
}

struct GroupEditSheet: View {
    let group: Rec?
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var weekday = 2
    @State private var time = Date()
    @State private var place = ""
    @State private var address = ""
    @State private var remind = 30
    @State private var notes = ""
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name of the group", text: $name).accessibilityIdentifier("group-name")
                    Picker("Day", selection: $weekday) { ForEach(1...7, id: \.self) { Text(Groups.weekdayName($0)).tag($0) } }.accessibilityIdentifier("group-weekday")
                    DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute).accessibilityIdentifier("group-time")
                }
                Section("Where") {
                    TextField("Place", text: $place).accessibilityIdentifier("group-place")
                    TextField("Address (for directions)", text: $address, axis: .vertical).textContentType(.fullStreetAddress).accessibilityIdentifier("group-address")
                }
                Section {
                    Picker("Reminder", selection: $remind) {
                        ForEach(Groups.remindChoices, id: \.self) { Text($0 == 0 ? "None" : $0 == 60 ? "An hour before" : "\($0) minutes before").tag($0) }
                    }.accessibilityIdentifier("group-remind")
                } footer: { Text("On this device only. Tapping the reminder opens the meeting page.") }
                Section("Notes") { TextField("Anything worth remembering", text: $notes, axis: .vertical).lineLimit(2...6).accessibilityIdentifier("group-notes") }
                if group != nil { Section { Button("Delete", role: .destructive) { confirmDelete = true }.accessibilityIdentifier("group-delete") } }
            }
            .navigationTitle(group == nil ? "A group" : "This group").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("group-cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.buttonStyle(.borderedProminent).tint(Theme.meeting)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty).accessibilityIdentifier("group-save")
                }
            }
            .alert("Delete this group? Its reminder goes with it.", isPresented: $confirmDelete) {
                Button("Delete", role: .destructive) {
                    if let group { Reminders.cancel(Groups.reminderId(group)); store.remove(.groups, group.id, toast: "Group removed") }
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            }
            .onAppear {
                guard let g = group else { return }
                name = g.s("name"); weekday = g.i("weekday") ?? 2; place = g.s("place"); address = g.s("address")
                remind = g.i("remindBefore") ?? 0; notes = g.s("notes")
                if let t = Groups.parseTime(g.s("time")) { time = Calendar.current.date(bySettingHour: t.hour, minute: t.minute, second: 0, of: Date()) ?? Date() }
            }
        }
        .presentationDetents([.large])
    }

    private func save() {
        var r = group ?? Rec(["id": .str(uid("grp"))])
        let c = Calendar.current.dateComponents([.hour, .minute], from: time)
        r.set("name", name.trimmingCharacters(in: .whitespacesAndNewlines))
        r.set("weekday", weekday)
        r.set("time", Groups.timeString(hour: c.hour ?? 0, minute: c.minute ?? 0))
        r.set("place", place.trimmingCharacters(in: .whitespacesAndNewlines))
        r.set("address", address.trimmingCharacters(in: .whitespacesAndNewlines))
        r.set("remindBefore", remind)
        r.set("notes", notes.trimmingCharacters(in: .whitespacesAndNewlines))
        store.save(.groups, r)
        let saved = r
        Task { await Groups.syncReminder(saved) }
        dismiss()
    }
}

/// Service you have taken on (chair, coffee, key holder): the current ones first, then what is still to start, then earlier ones.
struct ServiceScreen: View {
    @EnvironmentObject var store: Store
    @State private var editing: Rec?
    @State private var adding = false

    var body: some View {
        let parts = Service.split(store.rows(.service), today: Day.iso())
        List {
            if store.rows(.service).isEmpty {
                Text("Nothing written down yet. Tap + for a commitment \u{2014} chair, coffee, key holder \u{2014} with the day it started.")
                    .font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("service-empty")
            }
            block("Now", parts.current)
            block("Still to start", parts.coming)
            block("Earlier", parts.earlier)
        }
        .navigationTitle("Service").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { adding = true } label: { Image(systemName: "plus") }.accessibilityLabel("Add service").accessibilityIdentifier("service-add")
            }
        }
        .sheet(isPresented: $adding) { ServiceEditSheet(row: nil) }
        .sheet(item: $editing) { ServiceEditSheet(row: $0) }
    }

    @ViewBuilder private func block(_ title: String, _ rows: [Rec]) -> some View {
        if !rows.isEmpty {
            Section { ForEach(rows) { r in
                Button { editing = r } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(r.s("what")).font(.headline).foregroundStyle(.primary)
                        if !r.s("group").isEmpty { Text(r.s("group")).font(.subheadline).foregroundStyle(.secondary) }
                        Text(Service.span(r)).font(.footnote).foregroundStyle(Theme.meeting)
                        if !r.s("notes").isEmpty { Text(r.s("notes")).font(.footnote).foregroundStyle(.secondary) }
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
                }
                .accessibilityIdentifier("service-row-\(r.id)")
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) { store.remove(.service, r.id, toast: "Service removed") } label: { Label("Delete", systemImage: "trash") }
                }
            } } header: { Text(title) }
        }
    }
}

struct ServiceEditSheet: View {
    let row: Rec?
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var what = ""
    @State private var group = ""
    @State private var from = Date()
    @State private var hasEnd = false
    @State private var until = Date()
    @State private var notes = ""
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What (chair, coffee, key holder \u{2026})", text: $what).accessibilityIdentifier("service-what")
                    PeopleFlow { ForEach(["Chair", "Coffee", "Key holder", "Greeter", "Secretary"], id: \.self) { w in PeopleChip(label: w, active: what == w, color: Theme.meeting) { what = w } } }
                    TextField("Which group", text: $group).accessibilityIdentifier("service-group")
                }
                Section {
                    DatePicker("From", selection: $from, displayedComponents: .date).accessibilityIdentifier("service-from")
                    Toggle("It has an end date", isOn: $hasEnd).accessibilityIdentifier("service-hasend")
                    if hasEnd { DatePicker("Until", selection: $until, in: from..., displayedComponents: .date).accessibilityIdentifier("service-until") }
                }
                Section("Notes") { TextField("Anything worth remembering", text: $notes, axis: .vertical).lineLimit(2...6).accessibilityIdentifier("service-notes") }
                if row != nil { Section { Button("Delete", role: .destructive) { confirmDelete = true }.accessibilityIdentifier("service-delete") } }
            }
            .navigationTitle(row == nil ? "Service" : "This service").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("service-cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.buttonStyle(.borderedProminent).tint(Theme.meeting)
                        .disabled(what.trimmingCharacters(in: .whitespaces).isEmpty).accessibilityIdentifier("service-save")
                }
            }
            .alert("Delete this one?", isPresented: $confirmDelete) {
                Button("Delete", role: .destructive) { if let row { store.remove(.service, row.id, toast: "Service removed") }; dismiss() }
                Button("Cancel", role: .cancel) {}
            }
            .onAppear {
                guard let r = row else { return }
                what = r.s("what"); group = r.s("group"); notes = r.s("notes")
                from = Day.date(r.s("from")) ?? Date()
                if let u = r.sOpt("until"), let d = Day.date(u) { hasEnd = true; until = d }
            }
        }
        .presentationDetents([.large])
    }

    private func save() {
        var r = row ?? Rec(["id": .str(uid("svc"))])
        r.set("what", what.trimmingCharacters(in: .whitespacesAndNewlines))
        r.set("group", group.trimmingCharacters(in: .whitespacesAndNewlines))
        r.set("from", Day.iso(from))
        r.set("until", hasEnd ? Day.iso(max(until, from)) : nil)
        r.set("notes", notes.trimmingCharacters(in: .whitespacesAndNewlines))
        store.save(.service, r)
        dismiss()
    }
}

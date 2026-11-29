import SwiftUI

// Pick 18 (swipe a note), pick 19 (drag to put the "to bring up" list in order).

extension View {
    /// In a List: swipe right = "Talked about" / "Back on the list" (notes that wait for someone), swipe left = Delete with Undo.
    func noteSwipeActions(_ note: Rec) -> some View {
        let done = note.sOpt("discussedAt") != nil
        let tag = note.s("tag")
        return self
            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                if !tag.isEmpty {
                    Button { Notes.toggleTalked(note) } label: {
                        Label(done ? "Back on the list" : "Talked about", systemImage: done ? "arrow.uturn.backward" : "checkmark.circle")
                    }
                    .tint(done ? .gray : Notes.tagColor(tag))
                    .accessibilityIdentifier("note-swipe-done-\(note.id)")
                }
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                Button(role: .destructive) { Notes.delete(note) } label: { Label("Delete", systemImage: "trash") }
                    .accessibilityIdentifier("note-swipe-delete-\(note.id)")
            }
    }
}

/// The same two swipes for cards that sit in a plain scrolling page (the meeting and check-in screens, which are not Lists).
struct NoteSwipeRow<Content: View>: View {
    let note: Rec
    @ViewBuilder var content: Content
    @State private var dx: CGFloat = 0
    private let trigger: CGFloat = 90

    var body: some View {
        let done = note.sOpt("discussedAt") != nil
        let tag = note.s("tag")
        content
            .offset(x: dx)
            .background {
                ZStack {
                    if dx > 4, !tag.isEmpty {
                        RoundedRectangle(cornerRadius: 12).fill(done ? Color.gray : Notes.tagColor(tag))
                            .overlay(alignment: .leading) {
                                Label(done ? "Back on the list" : "Talked about", systemImage: done ? "arrow.uturn.backward" : "checkmark.circle")
                                    .font(.subheadline.weight(.semibold)).foregroundStyle(.white).padding(.leading, 14)
                            }
                    } else if dx < -4 {
                        RoundedRectangle(cornerRadius: 12).fill(Color.red)
                            .overlay(alignment: .trailing) {
                                Label("Delete", systemImage: "trash").font(.subheadline.weight(.semibold)).foregroundStyle(.white).padding(.trailing, 14)
                            }
                    }
                }
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 24)
                    .onChanged { v in
                        guard abs(v.translation.width) > abs(v.translation.height) * 1.5 else { return }
                        dx = max(-140, min(140, v.translation.width))
                    }
                    .onEnded { v in
                        let w = v.translation.width
                        withAnimation(.easeOut(duration: 0.18)) { dx = 0 }
                        guard abs(w) > abs(v.translation.height) * 1.5 else { return }
                        if w > trigger, !tag.isEmpty { Notes.toggleTalked(note) } else if w < -trigger { Notes.delete(note) }
                    }
            )
            .accessibilityAction(named: done ? "Back on the list" : "Talked about") { if !tag.isEmpty { Notes.toggleTalked(note) } }
            .accessibilityAction(named: "Delete") { Notes.delete(note) }
    }
}

/// "To bring up": the waiting notes (swipe right = talked about, left = delete), with Write one down / Copy this list / Arrange under them.
struct NotesWaitingList: View {
    let tag: String
    let waiting: [Rec]
    let empty: Text
    let tint: Color
    var idPrefix: String
    var edit: (Rec) -> Void
    var write: () -> Void
    @State private var arranging = false

    var body: some View {
        ForEach(waiting) { n in NoteSwipeRow(note: n) { NoteCard(note: n) { edit(n) } } }
        if waiting.isEmpty {
            empty.font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("\(idPrefix)-raise-empty")
        } else {
            Text("Swipe a note right when you have talked about it, left to delete it.")
                .font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("\(idPrefix)-swipe-hint")
        }
        HStack(spacing: 10) {
            Button("Write one down", action: write).buttonStyle(.bordered).tint(tint).frame(minHeight: 44).accessibilityIdentifier("\(idPrefix)-write")
            if !waiting.isEmpty {
                Button("Copy this list") { copyOut(Notes.talkList(waiting, tag: tag), said: "List copied") }
                    .buttonStyle(.bordered).tint(tint).frame(minHeight: 44).accessibilityIdentifier("\(idPrefix)-copy")
            }
        }
        if waiting.count > 1 {
            Button { arranging = true } label: { Label("Arrange \u{2014} drag to put them in order", systemImage: "arrow.up.arrow.down").frame(maxWidth: .infinity) }
                .buttonStyle(.bordered).tint(tint).frame(minHeight: 44).accessibilityIdentifier("\(idPrefix)-arrange")
                .sheet(isPresented: $arranging) { NotesArrangeSheet(tag: tag, title: tag == "meeting" ? "To bring up at a meeting" : "To bring up with my \(tag)") }
        }
    }
}

/// Arrange mode: the waiting list with its drag handles showing, so the gesture is plain. Cancel and Save.
struct NotesArrangeSheet: View {
    let tag: String
    let title: String
    @Environment(\.dismiss) private var dismiss
    @State private var list: [Rec] = []

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(list) { n in
                        HStack(spacing: 10) {
                            Capsule().fill(Notes.tagColor(tag)).frame(width: 3, height: 28)
                            Text(n.s("body")).font(.body).lineLimit(3)
                        }
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("arrange-row-\(n.id)")
                    }
                    .onMove { from, to in list = Notes.reordered(list, from: from, to: to) }
                } header: { Text(title) } footer: {
                    Text("Press the three lines at the right of a note and drag it up or down. The top one comes first in the call, and in \u{201C}Copy this list\u{201D}.")
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Arrange").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("arrange-cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Notes.saveOrder(list); dismiss() }.buttonStyle(.borderedProminent).tint(Notes.tagColor(tag)).accessibilityIdentifier("arrange-save")
                }
            }
            .onAppear { list = Notes.waiting(for: tag) }
        }
        .presentationDetents([.medium, .large])
    }
}

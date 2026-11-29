import SwiftUI

/// The Read tab: Continue reading, bookmarks, and the book's contents (front matter, chapters, the personal stories).
struct ContentsScreen: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var router: Router
    private let lib = Library.shared

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 2) {
                    Text(lib.book.title).font(.title3.weight(.semibold))
                    Text(lib.book.edition ?? "First Edition (1939)").font(.subheadline).foregroundStyle(.secondary)
                }
                if let p = store.position, let s = lib.section(p.sectionId) {
                    Button { router.read(p.sectionId, para: p.paraIndex) } label: {
                        Label { VStack(alignment: .leading) { Text("Continue reading").font(.body.weight(.semibold)); Text(lib.place(s.id)).font(.caption).foregroundStyle(.secondary) } }
                        icon: { Image(systemName: "book.fill").foregroundStyle(Theme.read) }
                    }
                    .accessibilityIdentifier("contents-continue")
                }
            }
            let marks = store.rows(.bookmarks).sorted { $0.s("createdAt") > $1.s("createdAt") }
            if !marks.isEmpty {
                Section("Bookmarks") {
                    ForEach(marks) { m in
                        let ref = BookRef(sectionId: m.s("sectionId"), anchor: m.s("anchor"), paraIndex: m.i("paraIndex"))
                        let para = lib.resolve(ref)
                        Button { router.read(ref.sectionId, para: para) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(lib.place(ref.sectionId)).font(.subheadline.weight(.medium))
                                if let para, let s = lib.section(ref.sectionId) {
                                    Text(Notes.firstWords(s.paragraphs[para], 16)).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                                }
                            }
                        }
                        .swipeActions { Button("Remove", role: .destructive) { store.remove(.bookmarks, m.id, toast: "Bookmark removed") } }
                    }
                }
            }
            let shown2 = store.rows(.highlights).sorted { $0.s("createdAt") > $1.s("createdAt") }.compactMap { r -> (Rec, String, Int)? in
                guard let h = ReaderLogic.resolved([r], sectionId: r.s("sectionId")).first else { return nil }
                return (r, ReaderLogic.text(of: h, sectionId: r.s("sectionId")), h.para)
            }
            if !shown2.isEmpty {
                Section("Highlights") {
                    ForEach(shown2, id: \.0.id) { r, words, para in
                        Button { router.read(r.s("sectionId"), para: para) } label: {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "circle.fill").font(.caption).foregroundStyle(ReaderLogic.colour(r.s("color"))).padding(.top, 4)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(lib.place(r.s("sectionId"))).font(.subheadline.weight(.medium)).foregroundStyle(.primary)
                                    Text(Notes.firstWords(words, 20)).font(.caption).foregroundStyle(.secondary).lineLimit(3)
                                }
                            }
                            .frame(minHeight: 44, alignment: .leading)
                        }
                        .accessibilityIdentifier("highlight-\(r.id)")
                        .swipeActions { Button("Remove", role: .destructive) { store.remove(.highlights, r.id, toast: "Highlight removed") } }
                    }
                }
            }
            group("Before the chapters", lib.sections.filter { $0.kind == "front" })
            group("The chapters", lib.sections.filter { $0.kind == "chapter" })
            group("The personal stories", lib.sections.filter { $0.kind == "story" || $0.kind == "part" })
            group("After", lib.sections.filter { !["front", "chapter", "story", "part"].contains($0.kind) })
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Read")
    }

    @ViewBuilder private func group(_ title: String, _ items: [Book.Section]) -> some View {
        if !items.isEmpty {
            Section(title) {
                ForEach(items) { s in
                  HStack(spacing: 0) {
                    if s.kind == "story" {
                        let read = ReaderLogic.isRead(s.id, in: store.list("storiesRead"))
                        Button { store.set("storiesRead", ReaderLogic.toggled(s.id, in: store.list("storiesRead"))) } label: {
                            Image(systemName: read ? "checkmark.circle.fill" : "circle").font(.title3)
                                .foregroundStyle(read ? Theme.read : Color.secondary)
                                .frame(width: 44, height: 44)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(read ? "Read" : "Not read yet").accessibilityHint("Marks this story as read or not read")
                        .accessibilityIdentifier("story-read-\(s.id)")
                    }
                    Button { router.read(s.id, para: 0) } label: {
                        HStack(spacing: 10) {
                            if s.kind == "chapter", let n = s.number {
                                Text("\(n)").font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(Theme.read).frame(width: 22)
                            }
                            Text(s.title).foregroundStyle(.primary)
                            Spacer()
                            let count = store.rows(.notes).filter { $0.s("sectionId") == s.id }.count
                            if count > 0 {
                                Label("\(count)", systemImage: "note.text").font(.caption).foregroundStyle(Theme.notes).labelStyle(.titleAndIcon)
                            }
                        }
                    }
                    .accessibilityIdentifier("section-\(s.id)")
                  }
                }
            }
        }
    }
}

/// Search the book: every paragraph holding the words, grouped by chapter, the words marked.
struct SearchScreen: View {
    @EnvironmentObject var router: Router
    @EnvironmentObject var store: Store
    @State private var query = ""
    private let lib = Library.shared

    var body: some View {
        let found = ReaderLogic.combinedSearch(query, notes: store.rows(.notes), lib: lib)
        let hits = found.hits
        List {
            if query.trimmingCharacters(in: .whitespaces).count < 2 {
                Text("Type two letters or more. Quotes and capitals do not matter.").font(.subheadline).foregroundStyle(.secondary)
            } else if found.isEmpty {
                Text("Nothing in your notes or the book matches “\(query)”.").font(.subheadline).foregroundStyle(.secondary)
                    .accessibilityIdentifier("search-empty")
            } else {
                if !found.notes.isEmpty {
                    Section("Your notes") {
                        ForEach(found.notes) { n in
                            Button { router.open(.note(n.id)) } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(marked(snippet(n.s("body")))).font(.subheadline).foregroundStyle(.primary)
                                    if let p = Notes.place(n) { Text(lib.place(p.sectionId)).font(.caption).foregroundStyle(.secondary) }
                                }
                                .frame(minHeight: 44, alignment: .leading)
                            }
                            .accessibilityIdentifier("search-note-\(n.id)")
                        }
                    }
                }
                if !hits.isEmpty {
                    Section("In the book") {
                        Text(hits.count >= 300 ? "300 or more places" : hits.count == 1 ? "1 place" : "\(hits.count) places")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    ForEach(Array(Dictionary(grouping: hits, by: \.sectionId).sorted { (lib.sectionNumber($0.key) ?? 0) < (lib.sectionNumber($1.key) ?? 0) }), id: \.key) { sid, items in
                        Section(lib.place(sid)) {
                            ForEach(items) { h in
                                Button { router.read(h.sectionId, para: h.paraIndex) } label: {
                                    Text(marked(snippet(h.text))).font(Theme.bookFont(size: 15, serif: true)).foregroundStyle(.primary)
                                        .frame(minHeight: 44, alignment: .leading)
                                }
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search the book and your notes")
        .navigationTitle("Search")
    }

    /// The words around the match, not the whole paragraph.
    private func snippet(_ text: String) -> String {
        guard let r = text.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) else { return Notes.firstWords(text, 30) }
        let start = text.index(r.lowerBound, offsetBy: -min(90, text.distance(from: text.startIndex, to: r.lowerBound)))
        let end = text.index(r.upperBound, offsetBy: min(140, text.distance(from: r.upperBound, to: text.endIndex)))
        return (start > text.startIndex ? "…" : "") + text[start..<end] + (end < text.endIndex ? "…" : "")
    }

    private func marked(_ s: String) -> AttributedString {
        var a = AttributedString(s)
        var from = a.startIndex
        while let r = a[from...].range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) {
            a[r].backgroundColor = .yellow.opacity(0.4)
            from = r.upperBound
        }
        return a
    }
}

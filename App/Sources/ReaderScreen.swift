import SwiftUI
import UIKit

/// The book, a chapter at a time, in pages you swipe (look option 4, like Apple Books).
/// Select words → Add note / Bookmark. A paragraph with a note carries a small orange note mark; tap it to read the note.
struct ReaderScreen: View {
    let sectionId: String
    let startPara: Int?

    @EnvironmentObject var store: Store
    @EnvironmentObject var router: Router
    @State private var current: String = ""
    @State private var pages: [Page] = []
    @State private var pageIndex = 0
    @State private var size: CGSize = .zero
    @State private var showOptions = false
    @State private var noteTarget: NoteTarget?
    @State private var notesFor: NoteTarget?
    @State private var highlight: Int?
    /// A page the app turned to itself (opening a passage, a reference): just looking — the reading place does not move until you swipe.
    @State private var turnedByApp: Int?
    @Environment(\.colorScheme) private var scheme

    private let lib = Library.shared

    var body: some View {
        let section = lib.section(current.isEmpty ? sectionId : current)
        GeometryReader { geo in
            ZStack {
                if pages.isEmpty {
                    ProgressView()
                } else {
                    TabView(selection: $pageIndex) {
                        ForEach(pages.indices, id: \.self) { i in
                            PageView(page: pages[i], highlight: highlight, onNote: { p in noteTarget = NoteTarget(sectionId: current, para: p) },
                                     onBookmark: { p in bookmark(p) }, onOpenNotes: { p in notesFor = NoteTarget(sectionId: current, para: p) })
                                .tag(i)
                                .accessibilityIdentifier("reader-page-\(i)")
                        }
                        if let next = nextSection {
                            nextPage(next).tag(pages.count)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                }
            }
            .onAppear { size = geo.size; rebuild(at: startPara) }
            .onChange(of: geo.size) { _, s in if abs(s.width - size.width) > 1 || abs(s.height - size.height) > 1 { size = s; rebuild(at: firstPara) } }
        }
        .safeAreaInset(edge: .bottom) {
            if let section, !pages.isEmpty {
                HStack {
                    Text(pageIndex < pages.count ? "Page \(pageIndex + 1) of \(pages.count)" : "End of \(section.title)")
                    Spacer()
                    Text("\(percentThrough)%")
                }
                .font(.caption).foregroundStyle(.secondary)
                .padding(.horizontal, 20).padding(.bottom, 4)
                .accessibilityIdentifier("reader-progress")
            }
        }
        .background(Color(.systemBackground))
        .navigationTitle(section?.title ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { bookmark(firstPara) } label: { Image(systemName: isMarked ? "bookmark.fill" : "bookmark") }
                    .accessibilityLabel(isMarked ? "Bookmarked" : "Bookmark this page").accessibilityIdentifier("reader-bookmark")
                Button { showOptions = true } label: { Image(systemName: "textformat.size") }
                    .accessibilityLabel("Text options").accessibilityIdentifier("reader-text-options")
            }
        }
        .sheet(isPresented: $showOptions, onDismiss: { rebuild(at: firstPara) }) { TextOptionsSheet() }
        .sheet(item: $noteTarget, onDismiss: { rebuild(at: firstPara) }) { t in NoteEditor(note: nil, sectionId: t.sectionId, paraIndex: t.para) }
        .sheet(item: $notesFor, onDismiss: { rebuild(at: firstPara) }) { t in ParagraphNotesSheet(target: t) }
        .onChange(of: pageIndex) { _, i in
            if i == turnedByApp { turnedByApp = nil; return }
            if i < pages.count { store.setPosition(current, pages[i].firstPara) }
        }
        .onChange(of: scheme) { _, _ in rebuild(at: firstPara) }
        .onAppear { if current.isEmpty { current = sectionId } }
    }

    // MARK: Pages

    private var firstPara: Int { pageIndex < pages.count ? pages[pageIndex].firstPara : 0 }
    private var percentThrough: Int {
        guard let s = lib.section(current), s.paragraphs.count > 1 else { return 0 }
        if pageIndex >= pages.count { return 100 }
        return Int((Double(pages[pageIndex].firstPara) / Double(s.paragraphs.count - 1) * 100).rounded())
    }
    private var nextSection: Book.Section? {
        guard let i = lib.sectionNumber(current), i + 1 < lib.sections.count else { return nil }
        return lib.sections[i + 1]
    }
    private var isMarked: Bool {
        guard pageIndex < pages.count else { return false }
        let p = pages[pageIndex]
        return store.rows(.bookmarks).contains { $0.s("sectionId") == current && (p.firstPara...p.lastPara).contains($0.i("paraIndex") ?? -1) }
    }

    private func nextPage(_ next: Book.Section) -> some View {
        VStack(spacing: 16) {
            Spacer()
            Text("End of \(lib.section(current)?.title ?? "")").font(.headline).foregroundStyle(.secondary)
            Button { open(next.id, at: 0) } label: { Label("Next: \(lib.place(next.id))", systemImage: "arrow.right") }
                .buttonStyle(MainButtonStyle(color: Theme.read)).frame(maxWidth: 360)
                .accessibilityIdentifier("reader-next-section")
            Button("Contents") { router.paths[.read] = [] }.foregroundStyle(Theme.read)
            Spacer()
        }
        .padding(24)
    }

    private func open(_ id: String, at para: Int) {
        current = id
        highlight = nil
        store.setPosition(id, para)
        rebuild(at: para)
    }

    private func rebuild(at para: Int?) {
        if current.isEmpty { current = sectionId }
        guard let s = lib.section(current), size.width > 50 else { return }
        let marks = Set(store.rows(.notes).compactMap { n -> Int? in
            guard let p = Notes.place(n), p.sectionId == current else { return nil }; return p.para })
        let style = ReaderStyle(size: store.number("fontSize"), spacing: store.number("lineHeight"), serif: store.text("typeface") != "sans")
        let pageSize = CGSize(width: min(size.width, 680) - 2 * ReaderStyle.inset, height: size.height - 70)
        pages = Paginator.pages(for: s, noted: marks, style: style, pageSize: pageSize)
        let target = para ?? 0
        let page = pages.firstIndex { $0.firstPara <= target && target <= $0.lastPara } ?? 0
        if page != pageIndex { turnedByApp = page }
        pageIndex = page
        if let p = startPara, para == p, current == sectionId { flash(p) }
    }

    private func flash(_ p: Int) {
        highlight = p
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { if highlight == p { highlight = nil } }
    }

    private func bookmark(_ para: Int) {
        if let have = store.rows(.bookmarks).first(where: { $0.s("sectionId") == current && $0.i("paraIndex") == para }) {
            store.remove(.bookmarks, have.id, toast: "Bookmark removed")
            return
        }
        var r = Rec()
        r.set("sectionId", current); r.set("paraIndex", para)
        r.set("anchor", lib.section(current).map { Library.anchor(for: $0.paragraphs[para]) } ?? "")
        store.save(.bookmarks, r)
        store.showToast("Bookmarked", action: "")
    }
}

struct NoteTarget: Identifiable, Hashable { var id: String { "\(sectionId)#\(para)" }; let sectionId: String; let para: Int }

/// Size, spacing and typeface of the book text (shared settings, the web app's keys).
struct ReaderStyle {
    static let inset: CGFloat = 22
    var size: Double
    var spacing: Double
    var serif: Bool

    func font(_ s: CGFloat? = nil, bold: Bool = false) -> UIFont {
        let base = UIFont.systemFont(ofSize: s ?? CGFloat(size), weight: bold ? .semibold : .regular)
        if serif, let d = base.fontDescriptor.withDesign(.serif) { return UIFont(descriptor: d, size: s ?? CGFloat(size)) }
        return base
    }
}

/// One page: the attributed text on it and the paragraphs it covers.
struct Page: Hashable {
    let text: NSAttributedString
    let firstPara: Int
    let lastPara: Int
    let paraStarts: [Int: Int]   // paragraph → its first character on this page
}

enum Paginator {
    /// Lays the chapter out once with TextKit, page-sized box after page-sized box, and cuts it there.
    static func pages(for section: Book.Section, noted: Set<Int>, style: ReaderStyle, pageSize: CGSize) -> [Page] {
        let full = NSMutableAttributedString()
        var paraRanges: [NSRange] = []
        let para = NSMutableParagraphStyle()
        para.lineHeightMultiple = CGFloat(max(1.2, style.spacing)) * 0.9
        para.paragraphSpacing = CGFloat(style.size) * 0.7
        let title = NSMutableParagraphStyle(); title.paragraphSpacing = CGFloat(style.size) * 1.2
        if section.kind == "chapter", let n = section.number {
            full.append(NSAttributedString(string: "Chapter \(n)\n", attributes: [.font: style.font(CGFloat(style.size) * 0.8), .foregroundColor: UIColor.secondaryLabel]))
        }
        full.append(NSAttributedString(string: section.title + "\n", attributes: [.font: style.font(CGFloat(style.size) * 1.45, bold: true), .foregroundColor: UIColor.label, .paragraphStyle: title]))
        for (i, p) in section.paragraphs.enumerated() {
            let start = full.length
            if noted.contains(i) {
                let att = NSTextAttachment()
                att.image = UIImage(systemName: "note.text", withConfiguration: UIImage.SymbolConfiguration(pointSize: CGFloat(style.size) * 0.75, weight: .semibold))?
                    .withTintColor(.systemOrange, renderingMode: .alwaysOriginal)
                let mark = NSMutableAttributedString(attachment: att)
                mark.addAttribute(.link, value: URL(string: "b12s://notes/\(i)")!, range: NSRange(location: 0, length: mark.length))
                full.append(mark)
                full.append(NSAttributedString(string: " ", attributes: [.font: style.font()]))
            }
            full.append(NSAttributedString(string: p + (i == section.paragraphs.count - 1 ? "" : "\n"),
                                           attributes: [.font: style.font(), .foregroundColor: UIColor.label, .paragraphStyle: para]))
            paraRanges.append(NSRange(location: start, length: full.length - start))
        }

        let storage = NSTextStorage(attributedString: full)
        let layout = NSLayoutManager()
        storage.addLayoutManager(layout)
        var pages: [Page] = []
        var guardCount = 0
        while guardCount < 2000 {
            guardCount += 1
            let container = NSTextContainer(size: pageSize)
            container.lineFragmentPadding = 0
            layout.addTextContainer(container)
            let glyphs = layout.glyphRange(for: container)
            if glyphs.length == 0 { break }
            let chars = layout.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
            let paras = paraRanges.indices.filter { NSIntersectionRange(paraRanges[$0], chars).length > 0 }
            var starts: [Int: Int] = [:]
            for p in paras { starts[p] = max(0, paraRanges[p].location - chars.location) }
            // The paragraph at the top of the page (even when it began on the page before).
            let first = paras.first ?? (pages.last?.lastPara ?? 0)
            pages.append(Page(text: full.attributedSubstring(from: chars), firstPara: first, lastPara: paras.last ?? first, paraStarts: starts))
            if NSMaxRange(chars) >= full.length { break }
        }
        return pages
    }
}

/// One page of text: selectable, with Add note and Bookmark in the selection menu.
struct PageView: UIViewRepresentable {
    let page: Page
    let highlight: Int?
    var onNote: (Int) -> Void
    var onBookmark: (Int) -> Void
    var onOpenNotes: (Int) -> Void

    func makeUIView(context: Context) -> UIView {
        let holder = UIView()
        let tv = UITextView()
        tv.isEditable = false
        tv.isScrollEnabled = false
        tv.backgroundColor = .clear
        tv.textContainerInset = .zero
        tv.textContainer.lineFragmentPadding = 0
        tv.delegate = context.coordinator
        tv.linkTextAttributes = [:]
        tv.translatesAutoresizingMaskIntoConstraints = false
        tv.accessibilityIdentifier = "reader-text"
        holder.addSubview(tv)
        NSLayoutConstraint.activate([
            tv.topAnchor.constraint(equalTo: holder.safeAreaLayoutGuide.topAnchor, constant: 10),
            tv.centerXAnchor.constraint(equalTo: holder.centerXAnchor),
            tv.widthAnchor.constraint(equalTo: holder.widthAnchor, constant: -2 * ReaderStyle.inset).withPriority(.defaultHigh),
            tv.widthAnchor.constraint(lessThanOrEqualToConstant: 680 - 2 * ReaderStyle.inset),
        ])
        context.coordinator.textView = tv
        return holder
    }

    func updateUIView(_ v: UIView, context: Context) {
        context.coordinator.parent = self
        guard let tv = context.coordinator.textView else { return }
        let text = NSMutableAttributedString(attributedString: page.text)
        if let h = highlight, let start = page.paraStarts[h] {
            let end = page.paraStarts.filter { $0.key > h }.map(\.value).min() ?? text.length
            text.addAttribute(.backgroundColor, value: UIColor.systemYellow.withAlphaComponent(0.35), range: NSRange(location: start, length: max(0, end - start)))
        }
        tv.attributedText = text
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: PageView
        weak var textView: UITextView?
        init(parent: PageView) { self.parent = parent }

        /// The paragraph a character on this page belongs to.
        func para(at loc: Int) -> Int {
            parent.page.paraStarts.filter { $0.value <= loc }.max { $0.value < $1.value }?.key ?? parent.page.firstPara
        }

        func textView(_ textView: UITextView, editMenuForTextIn range: NSRange, suggestedActions: [UIMenuElement]) -> UIMenu? {
            let p = para(at: range.location)
            let note = UIAction(title: "Add note", image: UIImage(systemName: "note.text.badge.plus")) { [weak self] _ in self?.parent.onNote(p) }
            let mark = UIAction(title: "Bookmark", image: UIImage(systemName: "bookmark")) { [weak self] _ in self?.parent.onBookmark(p) }
            return UIMenu(children: [note, mark] + suggestedActions)
        }

        func textView(_ textView: UITextView, primaryActionFor textItem: UITextItem, defaultAction: UIAction) -> UIAction? {
            if case .link(let url) = textItem.content, url.scheme == "b12s", let p = Int(url.lastPathComponent) {
                return UIAction { [weak self] _ in self?.parent.onOpenNotes(p) }
            }
            return defaultAction
        }
    }
}

private extension NSLayoutConstraint {
    func withPriority(_ p: UILayoutPriority) -> NSLayoutConstraint { priority = p; return self }
}

/// The notes on one paragraph, opened from its note mark.
struct ParagraphNotesSheet: View {
    let target: NoteTarget
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var editing: Rec?
    @State private var adding = false

    var body: some View {
        NavigationStack {
            List {
                if let s = Library.shared.section(target.sectionId), target.para < s.paragraphs.count {
                    Text(Notes.firstWords(s.paragraphs[target.para], 30)).font(Theme.bookFont(size: 15, serif: true)).italic().foregroundStyle(.secondary)
                }
                ForEach(store.rows(.notes).filter { n in Notes.place(n).map { $0.sectionId == target.sectionId && $0.para == target.para } ?? false }) { n in
                    NoteCard(note: n, onEdit: { editing = n })
                }
            }
            .navigationTitle("Notes here").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .topBarLeading) { Button("Add note", systemImage: "plus") { adding = true } }
            }
            .sheet(item: $editing) { NoteEditor(note: $0) }
            .sheet(isPresented: $adding) { NoteEditor(note: nil, sectionId: target.sectionId, paraIndex: target.para) }
        }
        .environmentObject(Router.shared)
        .presentationDetents([.medium, .large])
    }
}

/// Size, spacing and typeface — the web app's "Text options".
struct TextOptionsSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Section("Size") {
                    Stepper(value: Binding(get: { store.number("fontSize") }, set: { store.set("fontSize", $0) }), in: 14...30, step: 1) {
                        Text("\(Int(store.number("fontSize"))) points")
                    }
                    .accessibilityIdentifier("text-size")
                }
                Section("Spacing") {
                    Picker("Spacing", selection: Binding(get: { store.number("lineHeight") }, set: { store.set("lineHeight", $0) })) {
                        Text("Tight").tag(1.45); Text("Normal").tag(1.65); Text("Airy").tag(1.9)
                    }
                    .pickerStyle(.segmented)
                }
                Section("Typeface") {
                    Picker("Typeface", selection: Binding(get: { store.text("typeface") == "sans" ? "sans" : "serif" }, set: { store.set("typeface", $0) })) {
                        Text("Book").tag("serif"); Text("Plain").tag("sans")
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    // A real passage from the book, never words typed from memory.
                    Text(Library.shared.passage()?["text"]?.string ?? "")
                        .font(Theme.bookFont(size: store.number("fontSize"), serif: store.text("typeface") != "sans"))
                        .lineSpacing(CGFloat(store.number("lineHeight") - 1) * store.number("fontSize") * 0.6)
                } header: { Text("Preview") }
            }
            .navigationTitle("Text options").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.accessibilityIdentifier("text-options-done") } }
        }
        .presentationDetents([.medium, .large])
    }
}

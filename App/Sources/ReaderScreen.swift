import SwiftUI
import UIKit

/// The book, a chapter at a time, in pages you swipe (look option 4, like Apple Books).
/// Select words → Highlight (five colours) / Add note / Bookmark / Share as picture. A paragraph with a note carries a small orange note mark; tap it to read the note.
/// 3.2: two pages side by side on a wide, sideways iPad; read aloud; a slider to jump; paper page colour; Back to where you came from;
/// on a wide iPad also Contents on the left and this chapter's notes and highlights on the right.
struct ReaderScreen: View {
    let sectionId: String
    let startPara: Int?

    @EnvironmentObject var store: Store
    @EnvironmentObject var router: Router
    @State private var current: String = ""
    @State private var pages: [Page] = []
    @State private var spread = 0
    @State private var size: CGSize = .zero
    @State private var showOptions = false
    @State private var noteTarget: NoteTarget?
    @State private var notesFor: NoteTarget?
    @State private var highlight: Int?
    @State private var shareTarget: ReaderShareTarget?
    @State private var editingMark: String?
    @State private var sideOn = true
    @StateObject private var speaker = ReaderSpeaker()
    /// A spread the app turned to itself (opening a passage, a reference, the voice): just looking — the reading place does not move until you swipe.
    @State private var turnedByApp: Int?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.horizontalSizeClass) private var hSize

    private let lib = Library.shared

    private var perSpread: Int { ReaderLogic.pagesPerSpread(width: size.width, height: size.height) }
    private var pageIndex: Int { spread * perSpread }
    private var spreadCount: Int { ReaderLogic.spreadCount(pages: pages.count, perSpread: perSpread) }
    private var colour: ReaderLogic.PageColour { ReaderLogic.pageColour(store.text("pageColour")) }
    private var columnWidth: CGFloat { perSpread == 2 ? min(size.width / 2, 560) : min(size.width, 680) }
    private func showSide(_ total: CGFloat) -> Bool { hSize == .regular && total >= 1000 && sideOn }

    var body: some View {
        let section = lib.section(current.isEmpty ? sectionId : current)
        let bg = ReaderLogic.background(colour, scheme: scheme)
        GeometryReader { outer in
            let side = showSide(outer.size.width)
            HStack(spacing: 0) {
                if side {
                    ReaderContentsColumn(current: current) { open($0, at: 0) }.frame(width: 260)
                    Divider()
                }
                pager
                if side {
                    Divider()
                    ReaderNotesColumn(sectionId: current.isEmpty ? sectionId : current) { p in jump(to: p) }.frame(width: 300)
                }
            }
        }
        .safeAreaInset(edge: .bottom) { bottomBar(section, bg) }
        .background(bg.ignoresSafeArea())
        .navigationTitle(section?.title ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(router.cameFrom != nil)
        .toolbarBackground(bg, for: .navigationBar)
        .toolbarBackground(colour == .follow ? .automatic : .visible, for: .navigationBar)
        .toolbarColorScheme(ReaderLogic.barScheme(colour), for: .navigationBar)
        .toolbar { readerToolbar }
        .sheet(isPresented: $showOptions, onDismiss: { rebuild(at: firstPara) }) { TextOptionsSheet() }
        .sheet(item: $noteTarget, onDismiss: { rebuild(at: firstPara) }) { t in NoteEditor(note: nil, sectionId: t.sectionId, paraIndex: t.para) }
        .sheet(item: $notesFor, onDismiss: { rebuild(at: firstPara) }) { t in ParagraphNotesSheet(target: t) }
        .sheet(item: $shareTarget) { ReaderShareSheet(target: $0) }
        .confirmationDialog("Highlight", isPresented: Binding(get: { editingMark != nil }, set: { if !$0 { editingMark = nil } }), titleVisibility: .visible) {
            ForEach(ReaderLogic.highlightColours, id: \.self) { c in
                Button(ReaderLogic.colourWord(c)) { recolour(editingMark, c) }
            }
            Button("Remove highlight", role: .destructive) { if let id = editingMark { store.remove(.highlights, id, toast: "Highlight removed") } }
            Button("Cancel", role: .cancel) {}
        }
        .onChange(of: spread) { _, i in
            if i == turnedByApp { turnedByApp = nil; return }
            if pageIndex < pages.count { store.setPosition(current, pages[pageIndex].firstPara) }
        }
        .onChange(of: scheme) { _, _ in rebuild(at: firstPara) }
        .onAppear {
            if current.isEmpty { current = sectionId }
            speaker.onPage = { i in
                let s = i / max(1, perSpread)
                if s != spread { turnedByApp = s; spread = s }
            }
        }
        .onDisappear { speaker.stop() }
    }

    @ViewBuilder private func bottomBar(_ section: Book.Section?, _ bg: Color) -> some View {
            if let section, !pages.isEmpty {
                VStack(spacing: 0) {
                    if speaker.active { ReaderAloudBar(speaker: speaker) }
                    HStack(spacing: 10) {
                        Text(spread < spreadCount ? ReaderLogic.progressText(spread: spread, pages: pages.count, perSpread: perSpread) : "End of \(section.title)")
                            .lineLimit(1).minimumScaleFactor(0.8)
                            .accessibilityIdentifier("reader-progress")
                        if pages.count > 1 {
                            jumpSlider
                        } else { Spacer() }
                        Text("\(percentThrough)%").monospacedDigit()
                    }
                    .font(.caption).foregroundStyle(.secondary)
                    .padding(.horizontal, 20).frame(minHeight: 44)
                }
                .background(bg)
            }
    }

    private var jumpSlider: some View {
        Slider(value: Binding(get: { Double(min(pageIndex, pages.count - 1)) },
                              set: { spread = max(0, min(Int($0.rounded()) / perSpread, spreadCount - 1)) }),
               in: 0...Double(max(1, pages.count - 1)), step: 1)
            .tint(Theme.read)
            .accessibilityLabel("Jump within this chapter")
            .accessibilityIdentifier("reader-slider")
    }

    @ToolbarContentBuilder private var readerToolbar: some ToolbarContent {
            if let from = router.cameFrom {
                ToolbarItem(placement: .topBarLeading) {
                    Button { goBack(from) } label: { Label(ReaderLogic.backLabel(from), systemImage: "chevron.left").labelStyle(.titleAndIcon) }
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("reader-back-to")
                }
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                if hSize == .regular, outerWideEnough {
                    Button { sideOn.toggle() } label: { Label(sideOn ? "Hide columns" : "Columns", systemImage: "sidebar.squares.left").labelStyle(.titleAndIcon) }
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("reader-columns")
                }
                Button { speaker.toggle(pages: pages, from: pageIndex) } label: {
                    let playing = speaker.active && !speaker.paused
                    if hSize == .regular {
                        Label(playing ? "Pause" : "Read aloud", systemImage: playing ? "pause.fill" : "play.fill")
                    } else {
                        Image(systemName: playing ? "pause.fill" : "play.fill")
                    }
                }
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityLabel(speaker.active && !speaker.paused ? "Pause reading aloud" : "Read aloud")
                .accessibilityIdentifier("reader-aloud")
                Button { bookmark(firstPara) } label: { Image(systemName: isMarked ? "bookmark.fill" : "bookmark") }
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityLabel(isMarked ? "Bookmarked" : "Bookmark this page").accessibilityIdentifier("reader-bookmark")
                Button { showOptions = true } label: { Image(systemName: "textformat.size") }
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityLabel("Text options").accessibilityIdentifier("reader-text-options")
            }
    }

    /// The columns button only makes sense where there is room for them.
    private var outerWideEnough: Bool { size.width + (sideOn ? 560 : 0) >= 1000 }

    private var pager: some View {
        GeometryReader { geo in
            ZStack {
                if pages.isEmpty {
                    ProgressView()
                } else {
                    TabView(selection: $spread) {
                        ForEach(0..<spreadCount, id: \.self) { s in
                            spreadView(s).tag(s)
                        }
                        if nextSection != nil || isStory {
                            nextPage(nextSection).tag(spreadCount)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                }
            }
            .onAppear { size = geo.size; rebuild(at: startPara) }
            .onChange(of: geo.size) { _, s in if abs(s.width - size.width) > 1 || abs(s.height - size.height) > 1 { size = s; rebuild(at: firstPara) } }
        }
    }

    private func spreadView(_ s: Int) -> some View {
        let first = s * perSpread
        return HStack(spacing: 0) {
            pageView(first)
            if perSpread == 2 {
                Rectangle().fill(Color.secondary.opacity(0.25)).frame(width: 0.5).padding(.vertical, 24)
                if first + 1 < pages.count { pageView(first + 1) } else { Color.clear }
            }
        }
        .frame(maxWidth: columnWidth * CGFloat(perSpread))
        .frame(maxWidth: .infinity)
    }

    private func pageView(_ i: Int) -> some View {
        PageView(page: pages[i], highlight: highlight, marks: marks(on: pages[i]),
                 onNote: { p in noteTarget = NoteTarget(sectionId: current, para: p) },
                 onBookmark: { p in bookmark(p) }, onOpenNotes: { p in notesFor = NoteTarget(sectionId: current, para: p) },
                 onHighlight: { p, st, len, c in addHighlight(para: p, start: st, length: len, color: c) },
                 onShare: { t in shareTarget = ReaderShareTarget(text: t, chapter: lib.place(current)) },
                 onTapMark: { editingMark = $0 })
            .accessibilityIdentifier("reader-page-\(i)")
    }

    // MARK: Pages

    private var firstPara: Int { pageIndex < pages.count ? pages[pageIndex].firstPara : 0 }
    private var percentThrough: Int {
        guard let s = lib.section(current), s.paragraphs.count > 1 else { return 0 }
        if spread >= spreadCount { return 100 }
        return Int((Double(pages[min(pageIndex, pages.count - 1)].firstPara) / Double(s.paragraphs.count - 1) * 100).rounded())
    }
    private var nextSection: Book.Section? {
        guard let i = lib.sectionNumber(current), i + 1 < lib.sections.count else { return nil }
        return lib.sections[i + 1]
    }
    private var isStory: Bool { lib.section(current)?.kind == "story" }
    private var isMarked: Bool {
        guard pageIndex < pages.count else { return false }
        let first = pages[pageIndex], last = pages[min(pageIndex + perSpread - 1, pages.count - 1)]
        return store.rows(.bookmarks).contains { $0.s("sectionId") == current && (first.firstPara...last.lastPara).contains($0.i("paraIndex") ?? -1) }
    }

    private func marks(on page: Page) -> [PageMark] {
        ReaderLogic.resolved(store.rows(.highlights), sectionId: current).compactMap { h in
            page.pageRange(para: h.para, start: h.start, length: h.length).map { PageMark(id: h.id, range: $0, color: h.color) }
        }
    }

    @ViewBuilder private func nextPage(_ next: Book.Section?) -> some View {
        VStack(spacing: 16) {
            Spacer()
            Text("End of \(lib.section(current)?.title ?? "")").font(.headline).foregroundStyle(.secondary)
            if isStory {
                let read = ReaderLogic.isRead(current, in: store.list("storiesRead"))
                Button { store.set("storiesRead", ReaderLogic.toggled(current, in: store.list("storiesRead"))) } label: {
                    Label(read ? "Marked as read" : "Mark as read", systemImage: read ? "checkmark.circle.fill" : "checkmark.circle").frame(minHeight: 28)
                }
                .buttonStyle(MainButtonStyle(color: Theme.read)).frame(maxWidth: 360)
                .accessibilityIdentifier("reader-mark-read")
            }
            if let next {
                Button { open(next.id, at: 0) } label: { Label("Next: \(lib.place(next.id))", systemImage: "arrow.right") }
                    .buttonStyle(MainButtonStyle(color: Theme.read)).frame(maxWidth: 360)
                    .accessibilityIdentifier("reader-next-section")
            }
            Button("Contents") { router.paths[.read] = [] }.foregroundStyle(Theme.read).frame(minHeight: 44)
            Spacer()
        }
        .padding(24)
    }

    private func open(_ id: String, at para: Int) {
        speaker.stop()
        current = id
        highlight = nil
        store.setPosition(id, para)
        rebuild(at: para)
    }

    private func jump(to para: Int) {
        let page = pages.firstIndex { $0.firstPara <= para && para <= $0.lastPara } ?? 0
        let s = page / perSpread
        if s != spread { turnedByApp = s; spread = s }
        flash(para)
    }

    private func goBack(_ from: (tab: TabID, path: [Route])) {
        speaker.stop()
        router.cameFrom = nil
        router.paths[from.tab] = from.path
        router.tab = from.tab
    }

    private func rebuild(at para: Int?) {
        if current.isEmpty { current = sectionId }
        guard let s = lib.section(current), size.width > 50 else { return }
        speaker.stop()
        let marksSet = Set(store.rows(.notes).compactMap { n -> Int? in
            guard let p = Notes.place(n), p.sectionId == current else { return nil }; return p.para })
        let style = ReaderStyle(size: store.number("fontSize"), spacing: store.number("lineHeight"), serif: store.text("typeface") != "sans",
                                ink: ReaderLogic.ink(colour), faint: ReaderLogic.faintInk(colour))
        let pageSize = CGSize(width: columnWidth - 2 * ReaderStyle.inset, height: size.height - 70)
        pages = Paginator.pages(for: s, noted: marksSet, style: style, pageSize: pageSize)
        let target = para ?? 0
        let page = pages.firstIndex { $0.firstPara <= target && target <= $0.lastPara } ?? 0
        let sp = page / perSpread
        if sp != spread { turnedByApp = sp }
        spread = sp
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

    private func addHighlight(para: Int, start: Int, length: Int, color: String) {
        guard let s = lib.section(current), para < s.paragraphs.count else { return }
        let same = ReaderLogic.resolved(store.rows(.highlights), sectionId: current).first { $0.para == para && $0.start == start && $0.length == length }
        if let same { recolour(same.id, color); return }
        store.save(.highlights, ReaderLogic.makeHighlight(sectionId: current, para: para, start: start, length: length, color: color, paragraph: s.paragraphs[para]))
    }

    private func recolour(_ id: String?, _ color: String) {
        guard let id, var r = store.row(.highlights, id) else { return }
        r.set("color", color)
        store.save(.highlights, r)
    }
}

struct NoteTarget: Identifiable, Hashable { var id: String { "\(sectionId)#\(para)" }; let sectionId: String; let para: Int }

/// Size, spacing, typeface and ink of the book text (shared settings, the web app's keys).
struct ReaderStyle {
    static let inset: CGFloat = 22
    var size: Double
    var spacing: Double
    var serif: Bool
    var ink: UIColor = .label
    var faint: UIColor = .secondaryLabel

    func font(_ s: CGFloat? = nil, bold: Bool = false) -> UIFont {
        let base = UIFont.systemFont(ofSize: s ?? CGFloat(size), weight: bold ? .semibold : .regular)
        if serif, let d = base.fontDescriptor.withDesign(.serif) { return UIFont(descriptor: d, size: s ?? CGFloat(size)) }
        return base
    }
}

/// One page: the attributed text on it and the paragraphs it covers.
struct Page: Hashable {
    /// A stretch of one paragraph's own words on this page.
    struct Segment: Hashable { let para: Int; let pageLoc: Int; let paraLoc: Int; let length: Int }

    let text: NSAttributedString
    let firstPara: Int
    let lastPara: Int
    let paraStarts: [Int: Int]   // paragraph → its first character on this page
    var segments: [Segment] = []

    /// A selection on the page → the paragraph and the character range inside it (cut at the paragraph's end).
    func paraSelection(_ r: NSRange) -> (para: Int, start: Int, length: Int)? {
        guard let seg = segments.first(where: { r.location >= $0.pageLoc && r.location < $0.pageLoc + $0.length }) ?? segments.first(where: { $0.pageLoc >= r.location }) else { return nil }
        let lo = max(r.location, seg.pageLoc)
        let hi = min(NSMaxRange(r), seg.pageLoc + seg.length)
        guard hi > lo else { return nil }
        return (seg.para, lo - seg.pageLoc + seg.paraLoc, hi - lo)
    }

    /// A stored range inside a paragraph → where it sits on this page, if it does.
    func pageRange(para: Int, start: Int, length: Int) -> NSRange? {
        for seg in segments where seg.para == para {
            let lo = max(start, seg.paraLoc), hi = min(start + length, seg.paraLoc + seg.length)
            if hi > lo { return NSRange(location: seg.pageLoc + lo - seg.paraLoc, length: hi - lo) }
        }
        return nil
    }
}

struct PageMark: Hashable { let id: String; let range: NSRange; let color: String }

enum Paginator {
    /// Lays the chapter out once with TextKit, page-sized box after page-sized box, and cuts it there.
    static func pages(for section: Book.Section, noted: Set<Int>, style: ReaderStyle, pageSize: CGSize) -> [Page] {
        let full = NSMutableAttributedString()
        var paraRanges: [NSRange] = []
        var textRanges: [NSRange] = []   // the paragraph's own words (without the note mark in front)
        let para = NSMutableParagraphStyle()
        para.lineHeightMultiple = CGFloat(max(1.2, style.spacing)) * 0.9
        para.paragraphSpacing = CGFloat(style.size) * 0.7
        let title = NSMutableParagraphStyle(); title.paragraphSpacing = CGFloat(style.size) * 1.2
        if section.kind == "chapter", let n = section.number {
            full.append(NSAttributedString(string: "Chapter \(n)\n", attributes: [.font: style.font(CGFloat(style.size) * 0.8), .foregroundColor: style.faint]))
        }
        full.append(NSAttributedString(string: section.title + "\n", attributes: [.font: style.font(CGFloat(style.size) * 1.45, bold: true), .foregroundColor: style.ink, .paragraphStyle: title]))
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
            let textStart = full.length
            full.append(NSAttributedString(string: p + (i == section.paragraphs.count - 1 ? "" : "\n"),
                                           attributes: [.font: style.font(), .foregroundColor: style.ink, .paragraphStyle: para]))
            paraRanges.append(NSRange(location: start, length: full.length - start))
            textRanges.append(NSRange(location: textStart, length: (p as NSString).length))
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
            var segs: [Page.Segment] = []
            for p in paras {
                let inter = NSIntersectionRange(textRanges[p], chars)
                if inter.length > 0 { segs.append(.init(para: p, pageLoc: inter.location - chars.location, paraLoc: inter.location - textRanges[p].location, length: inter.length)) }
            }
            // The paragraph at the top of the page (even when it began on the page before).
            let first = paras.first ?? (pages.last?.lastPara ?? 0)
            pages.append(Page(text: full.attributedSubstring(from: chars), firstPara: first, lastPara: paras.last ?? first, paraStarts: starts, segments: segs))
            if NSMaxRange(chars) >= full.length { break }
        }
        return pages
    }
}

/// One page of text: selectable, with Highlight, Add note, Bookmark and Share as picture in the selection menu.
struct PageView: UIViewRepresentable {
    let page: Page
    let highlight: Int?
    var marks: [PageMark] = []
    var onNote: (Int) -> Void
    var onBookmark: (Int) -> Void
    var onOpenNotes: (Int) -> Void
    var onHighlight: (Int, Int, Int, String) -> Void = { _, _, _, _ in }
    var onShare: (String) -> Void = { _ in }
    var onTapMark: (String) -> Void = { _ in }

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
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped(_:)))
        tap.delegate = context.coordinator
        tv.addGestureRecognizer(tap)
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
        for m in marks where NSMaxRange(m.range) <= text.length {
            text.addAttribute(.backgroundColor, value: ReaderLogic.uiColour(m.color).withAlphaComponent(0.35), range: m.range)
        }
        if let h = highlight, let start = page.paraStarts[h] {
            let end = page.paraStarts.filter { $0.key > h }.map(\.value).min() ?? text.length
            text.addAttribute(.backgroundColor, value: UIColor.systemYellow.withAlphaComponent(0.35), range: NSRange(location: start, length: max(0, end - start)))
        }
        if tv.attributedText != text { tv.attributedText = text }
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, UITextViewDelegate, UIGestureRecognizerDelegate {
        var parent: PageView
        weak var textView: UITextView?
        init(parent: PageView) { self.parent = parent }

        /// The paragraph a character on this page belongs to.
        func para(at loc: Int) -> Int {
            parent.page.paraStarts.filter { $0.value <= loc }.max { $0.value < $1.value }?.key ?? parent.page.firstPara
        }

        func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith o: UIGestureRecognizer) -> Bool { true }

        /// A tap on highlighted words: change the colour or remove.
        @objc func tapped(_ g: UITapGestureRecognizer) {
            guard let tv = textView, !parent.marks.isEmpty else { return }
            let pt = CGPoint(x: g.location(in: tv).x - tv.textContainerInset.left, y: g.location(in: tv).y - tv.textContainerInset.top)
            let lm = tv.layoutManager
            let glyph = lm.glyphIndex(for: pt, in: tv.textContainer)
            guard lm.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: tv.textContainer).contains(pt) else { return }
            let idx = lm.characterIndexForGlyph(at: glyph)
            if let m = parent.marks.last(where: { NSLocationInRange(idx, $0.range) }) { parent.onTapMark(m.id) }
        }

        func textView(_ textView: UITextView, editMenuForTextIn range: NSRange, suggestedActions: [UIMenuElement]) -> UIMenu? {
            let p = para(at: range.location)
            let sel = parent.page.paraSelection(range)
            let colours: [UIMenuElement] = ReaderLogic.highlightColours.map { c in
                UIAction(title: ReaderLogic.colourWord(c),
                         image: UIImage(systemName: "circle.fill")?.withTintColor(ReaderLogic.uiColour(c), renderingMode: .alwaysOriginal)) { [weak self] _ in
                    if let sel { self?.parent.onHighlight(sel.para, sel.start, sel.length, c) }
                }
            }
            let hl = UIMenu(title: "Highlight", image: UIImage(systemName: "highlighter"), children: colours)
            let note = UIAction(title: "Add note", image: UIImage(systemName: "note.text.badge.plus")) { [weak self] _ in self?.parent.onNote(p) }
            let mark = UIAction(title: "Bookmark", image: UIImage(systemName: "bookmark")) { [weak self] _ in self?.parent.onBookmark(p) }
            let share = UIAction(title: "Share as picture", image: UIImage(systemName: "photo")) { [weak self] _ in
                guard let tv = self?.textView, range.length > 0, NSMaxRange(range) <= (tv.text as NSString).length else { return }
                self?.parent.onShare((tv.text as NSString).substring(with: range).replacingOccurrences(of: "\u{FFFC}", with: ""))
            }
            return UIMenu(children: [hl, note, mark, share] + suggestedActions)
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
                Section("Page colour") {
                    Picker("Page colour", selection: Binding(get: { ReaderLogic.pageColour(store.text("pageColour")).rawValue }, set: { store.set("pageColour", $0) })) {
                        Text("Follow day and night").tag("follow"); Text("Paper").tag("paper"); Text("Night").tag("night")
                    }
                    .pickerStyle(.inline).labelsHidden()
                    .accessibilityIdentifier("page-colour")
                }
                Section("Typeface") {
                    Picker("Typeface", selection: Binding(get: { store.text("typeface") == "sans" ? "sans" : "serif" }, set: { store.set("typeface", $0) })) {
                        Text("Book").tag("serif"); Text("Plain").tag("sans")
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    // A real passage from the book, never words typed from memory.
                    let pc = ReaderLogic.pageColour(store.text("pageColour"))
                    Text(Library.shared.passage()?["text"]?.string ?? "")
                        .font(Theme.bookFont(size: store.number("fontSize"), serif: store.text("typeface") != "sans"))
                        .lineSpacing(CGFloat(store.number("lineHeight") - 1) * store.number("fontSize") * 0.6)
                        .foregroundStyle(pc == .follow ? Color.primary : Color(ReaderLogic.ink(pc)))
                        .listRowBackground(pc == .follow ? nil : ReaderLogic.background(pc, scheme: .light))
                } header: { Text("Preview") }
            }
            .navigationTitle("Text options").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.accessibilityIdentifier("text-options-done") } }
        }
        .presentationDetents([.medium, .large])
    }
}

import SwiftUI
import AVFoundation

/// Reads a chapter aloud with Apple's voice, a page at a time; the page follows along.
@MainActor
final class ReaderSpeaker: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published var active = false
    @Published var paused = false
    @Published var slow = false
    /// Called when the voice starts a page (its index in the chapter).
    var onPage: ((Int) -> Void)?

    private let synth = AVSpeechSynthesizer()
    private var queued: [AVSpeechUtterance: Int] = [:]
    private var texts: [String] = []
    private var current = 0

    override init() { super.init(); synth.delegate = self }

    static func rate(slow: Bool) -> Float { slow ? 0.38 : AVSpeechUtteranceDefaultSpeechRate }
    /// The words of a page without the little note marks.
    static func spoken(_ page: NSAttributedString) -> String {
        page.string.replacingOccurrences(of: "\u{FFFC}", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func start(pages: [Page], from: Int) {
        stop()
        texts = pages.map { ReaderSpeaker.spoken($0.text) }
        guard from < texts.count else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
        active = true; paused = false
        enqueue(from: from)
    }

    private func enqueue(from: Int) {
        synth.stopSpeaking(at: .immediate)
        queued = [:]
        for i in from..<texts.count where !texts[i].isEmpty {
            let u = AVSpeechUtterance(string: texts[i])
            u.voice = AVSpeechSynthesisVoice(language: "en-US")
            u.rate = ReaderSpeaker.rate(slow: slow)
            queued[u] = i
            synth.speak(u)
        }
    }

    func toggle(pages: [Page], from: Int) {
        if !active { start(pages: pages, from: from); return }
        if paused { synth.continueSpeaking(); paused = false } else { synth.pauseSpeaking(at: .word); paused = true }
    }

    /// Slower / Normal: carries on from the page being read.
    func setSlow(_ v: Bool) {
        slow = v
        guard active else { return }
        let was = paused
        enqueue(from: current)
        if was { synth.pauseSpeaking(at: .immediate) }
    }

    func stop() {
        synth.stopSpeaking(at: .immediate)
        queued = [:]; active = false; paused = false
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didStart u: AVSpeechUtterance) {
        Task { @MainActor in
            guard let i = self.queued[u] else { return }
            self.current = i
            self.onPage?(i)
        }
    }
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        Task { @MainActor in
            guard let i = self.queued[u] else { return }
            self.queued[u] = nil
            if i == self.texts.count - 1 || self.queued.isEmpty { self.active = false; self.paused = false }
        }
    }
}

/// The bar above the page numbers while the voice is reading.
struct ReaderAloudBar: View {
    @ObservedObject var speaker: ReaderSpeaker
    var body: some View {
        HStack(spacing: 10) {
            Label(speaker.paused ? "Paused" : "Reading aloud", systemImage: "speaker.wave.2").font(.subheadline.weight(.medium)).foregroundStyle(Theme.read)
            Spacer()
            Picker("Speed", selection: Binding(get: { speaker.slow }, set: { speaker.setSlow($0) })) {
                Text("Slower").tag(true); Text("Normal").tag(false)
            }
            .pickerStyle(.segmented).frame(maxWidth: 190)
            .accessibilityIdentifier("reader-aloud-speed")
            Button("Stop") { speaker.stop() }.font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                .accessibilityIdentifier("reader-aloud-stop")
        }
        .padding(.horizontal, 20)
    }
}

/// A passage as a calm picture card: book text in a serif on paper, the chapter, the book.
struct ReaderShareCard: View {
    let text: String
    let chapter: String
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("“" + ReaderLogic.cardText(text) + "”")
                .font(.system(size: 19, design: .serif)).lineSpacing(5)
                .foregroundStyle(Color(red: 0.24, green: 0.16, blue: 0.09))
            Rectangle().fill(Color(red: 0.24, green: 0.16, blue: 0.09).opacity(0.25)).frame(width: 36, height: 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(chapter).font(.system(size: 13, weight: .semibold, design: .serif))
                Text("Alcoholics Anonymous, 1939").font(.system(size: 12, design: .serif)).opacity(0.75)
            }
            .foregroundStyle(Color(red: 0.24, green: 0.16, blue: 0.09))
        }
        .padding(28)
        .frame(width: 360, alignment: .leading)
        .background(Color(red: 0.96, green: 0.93, blue: 0.84))
    }
}

struct ReaderShareTarget: Identifiable { let id = UUID(); let text: String; let chapter: String }

struct ReaderShareSheet: View {
    let target: ReaderShareTarget
    @Environment(\.dismiss) private var dismiss
    @State private var image: UIImage?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let image {
                        Image(uiImage: image).resizable().scaledToFit().frame(maxWidth: 360)
                            .clipShape(RoundedRectangle(cornerRadius: 12)).shadow(radius: 3, y: 1)
                            .accessibilityIdentifier("share-card")
                        ShareLink(item: Image(uiImage: image), preview: SharePreview("A passage", image: Image(uiImage: image))) {
                            Label("Share picture", systemImage: "square.and.arrow.up").frame(maxWidth: 360)
                        }
                        .buttonStyle(MainButtonStyle(color: Theme.read))
                        .accessibilityIdentifier("share-card-share")
                    } else { ProgressView() }
                }
                .padding()
            }
            .navigationTitle("Share as picture").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("share-card-cancel") } }
            .task {
                let r = ImageRenderer(content: ReaderShareCard(text: target.text, chapter: target.chapter))
                r.scale = 3
                image = r.uiImage
            }
        }
        .presentationDetents([.large])
    }
}

/// Left column on a wide iPad: the book's contents; tap to read there.
struct ReaderContentsColumn: View {
    let current: String
    var onOpen: (String) -> Void
    private let lib = Library.shared
    var body: some View {
        List {
            ForEach(lib.sections) { s in
                Button { onOpen(s.id) } label: {
                    HStack(spacing: 8) {
                        if s.kind == "chapter", let n = s.number {
                            Text("\(n)").font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(Theme.read).frame(width: 22)
                        }
                        Text(s.title).font(.subheadline).foregroundStyle(s.id == current ? Theme.read : .primary)
                            .fontWeight(s.id == current ? .semibold : .regular)
                    }
                    .frame(minHeight: 44, alignment: .leading)
                }
                .listRowBackground(s.id == current ? Theme.read.opacity(0.12) : nil)
                .accessibilityIdentifier("reader-side-section-\(s.id)")
            }
        }
        .listStyle(.plain)
    }
}

/// Right column on a wide iPad: the notes and highlights of this chapter; tap to jump to the words.
struct ReaderNotesColumn: View {
    let sectionId: String
    var onJump: (Int) -> Void
    @EnvironmentObject var store: Store
    private let lib = Library.shared
    var body: some View {
        let notes = store.rows(.notes).compactMap { n -> (Rec, Int)? in
            guard let p = Notes.place(n), p.sectionId == sectionId else { return nil }; return (n, p.para) }
            .sorted { $0.1 < $1.1 }
        let marks = ReaderLogic.resolved(store.rows(.highlights), sectionId: sectionId).sorted { ($0.para, $0.start) < ($1.para, $1.start) }
        List {
            Section("Notes in this chapter") {
                if notes.isEmpty { Text("None yet. Select words and choose Add note.").font(.footnote).foregroundStyle(.secondary) }
                ForEach(notes, id: \.0.id) { n, p in
                    Button { onJump(p) } label: {
                        Text(Notes.firstWords(n.s("body"), 24)).font(.subheadline).foregroundStyle(.primary).frame(minHeight: 44, alignment: .leading)
                    }
                    .accessibilityIdentifier("reader-side-note-\(n.id)")
                }
            }
            Section("Highlights in this chapter") {
                if marks.isEmpty { Text("None yet. Select words and choose Highlight.").font(.footnote).foregroundStyle(.secondary) }
                ForEach(marks) { h in
                    Button { onJump(h.para) } label: {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "circle.fill").font(.caption2).foregroundStyle(ReaderLogic.colour(h.color)).padding(.top, 5)
                            Text(Notes.firstWords(ReaderLogic.text(of: h, sectionId: sectionId), 20)).font(.subheadline).foregroundStyle(.primary)
                        }
                        .frame(minHeight: 44, alignment: .leading)
                    }
                    .accessibilityIdentifier("reader-side-highlight-\(h.id)")
                }
            }
        }
        .listStyle(.insetGrouped)
    }
}

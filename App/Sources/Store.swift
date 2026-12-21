import Foundation
import SwiftUI

/// Everything that is yours, and the only thing allowed to touch disk.
/// One file in iCloud Drive (iPhone and iPad read the same one), merged row by row before every write,
/// a proved safety copy each day (30 kept) — the pattern of AMS Tracking / FermentLog, kept whole.
@MainActor
final class Store: ObservableObject {
    static let shared = Store()

    @Published private(set) var data = BigData()
    @Published var toast: Toast?
    @Published private(set) var cloudState = ""
    @Published private(set) var syncPlace = "This device"
    @Published private(set) var lastSynced: Date?
    @Published private(set) var syncing = false
    @Published private(set) var saveProblem: String?
    @Published private(set) var safetyCopies: [URL] = []
    /// Ticks every minute so clocks and "so far" lines move on screen.
    @Published private(set) var tick = Date()

    var needsUpdate: Bool { data.format > BigData.currentFormat }
    let isTestRun: Bool
    private(set) var home: URL
    private var dataURL: URL
    private(set) var copiesURL: URL
    /// The folder Martin chose in iCloud Drive (this device's own choice, kept as a bookmark), or nil = the app's hidden iCloud space.
    @Published private(set) var chosenFolder: URL?
    static let bookmarkKey = "dataFolderBookmark"
    /// No folder chosen on this device yet: Today asks for one.
    var needsFolder: Bool { !isTestRun && chosenFolder == nil }
    private let coordinator = NSFileCoordinator()
    private var saveWork: Task<Void, Never>?
    private var toastWork: Task<Void, Never>?
    private var watcher: FileWatcher?
    private var ticker: Timer?

    static let containerID = "iCloud.io.github.marsch124.amsbig12s"
    static let fileName = "big12s.json"

    init(root: URL? = nil) {
        let args = ProcessInfo.processInfo.arguments
        isTestRun = args.contains("-uiTesting") || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        let chosen = (root == nil && !isTestRun) ? Store.resolveChosenFolder() : nil
        home = chosen ?? root ?? Store.defaultRoot(freshForTests: isTestRun)
        let fm = FileManager.default
        try? fm.createDirectory(at: home, withIntermediateDirectories: true)
        dataURL = home.appendingPathComponent(Store.fileName)
        copiesURL = home.appendingPathComponent(chosen == nil ? "Safety copies" : "BU")
        try? fm.createDirectory(at: copiesURL, withIntermediateDirectories: true)
        chosenFolder = chosen
        load()
        if isTestRun {
            if args.contains("-sample") { data = SampleData.make() }
        } else if root == nil {
            watcher = FileWatcher(url: dataURL) { [weak self] in Task { @MainActor in self?.load() } }
        }
        recordVisit()
        ticker = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                let now = Date()
                if Calendar.current.component(.minute, from: now) != Calendar.current.component(.minute, from: self.tick) { self.tick = now }
            }
        }
    }

    private static func defaultRoot(freshForTests: Bool) -> URL {
        let fm = FileManager.default
        if freshForTests { return fm.temporaryDirectory.appendingPathComponent("AMSBig12S-Test-\(UUID().uuidString)") }
        if let cloud = fm.url(forUbiquityContainerIdentifier: containerID) {
            let docs = cloud.appendingPathComponent("Documents")
            try? fm.createDirectory(at: docs, withIntermediateDirectories: true)
            return docs
        }
        return fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("AMSBig12S")
    }

    // MARK: Where the data lives

    /// The folder chosen on this device, opened again from its bookmark (Apple lets an app into a folder only after you picked it).
    private static func resolveChosenFolder() -> URL? {
        guard let mark = UserDefaults.standard.data(forKey: bookmarkKey) else { return nil }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: mark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale) else { return nil }
        _ = url.startAccessingSecurityScopedResource()
        if stale, let fresh = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
            UserDefaults.standard.set(fresh, forKey: bookmarkKey)
        }
        return url
    }

    /// Use this folder from now on: the data file goes in it, backups and safety copies in its BU folder.
    /// What this device already holds is merged into what the folder holds — nothing is lost; the old place is left as it was.
    @discardableResult
    func chooseFolder(_ url: URL) -> String? {
        _ = url.startAccessingSecurityScopedResource()
        do {
            let mark = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
            UserDefaults.standard.set(mark, forKey: Store.bookmarkKey)
        } catch { return "That folder cannot be kept: \(error.localizedDescription)" }
        saveWork?.cancel()
        writeCopy(named: "Before moving")
        if let old = chosenFolder, old != url { old.stopAccessingSecurityScopedResource() }
        home = url
        dataURL = url.appendingPathComponent(Store.fileName)
        copiesURL = url.appendingPathComponent("BU")
        try? FileManager.default.createDirectory(at: copiesURL, withIntermediateDirectories: true)
        chosenFolder = url
        watcher = FileWatcher(url: dataURL) { [weak self] in Task { @MainActor in self?.load() } }
        load()          // merges the folder's file into what is here
        saveNow()       // and writes the joined whole into the folder
        return nil
    }

    /// "iCloud Drive › Documents › 03 Home › … › AMS S12"
    var placeName: String {
        guard let f = chosenFolder else { return isTestRun ? "Test run" : "The app's own iCloud space (hidden)" }
        let path = f.path
        if let r = path.range(of: "com~apple~CloudDocs/") { return "iCloud Drive › " + path[r.upperBound...].split(separator: "/").joined(separator: " › ") }
        return f.lastPathComponent
    }

    /// Create backup: the web app's shape, written straight into BU when a folder is chosen.
    func saveBackupToFolder() -> String? {
        guard chosenFolder != nil else { return nil }
        let url = copiesURL.appendingPathComponent("ams-big-12s-backup-" + Store.stamp().replacingOccurrences(of: " ", with: "-") + ".json")
        do { try exportBackup().write(to: url, options: .atomic); return url.lastPathComponent } catch { return nil }
    }

    // MARK: Load & save

    func load() {
        if inCloud { try? FileManager.default.startDownloadingUbiquitousItem(at: dataURL) }
        var loaded: BigData?
        var err: NSError?
        coordinator.coordinate(readingItemAt: dataURL, options: [], error: &err) { url in
            if let raw = try? Data(contentsOf: url) { loaded = try? JSONDecoder().decode(BigData.self, from: raw) }
        }
        if let loaded { data = BigData.merged(data, loaded); lastSynced = Date() }
        mergeConflictCopies()
        syncPlace = inCloud ? "iCloud Drive" : "This device"
        purgeRemoved()
        refreshCopies()
        refreshCloudState()
    }

    var inCloud: Bool { dataURL.path.contains("Mobile Documents") }

    func refreshCloudState() {
        guard inCloud else { cloudState = isTestRun ? "Test run" : "Not in iCloud — turn on iCloud Drive for Big 12S on every device"; return }
        let keys: Set<URLResourceKey> = [.ubiquitousItemDownloadingStatusKey, .ubiquitousItemIsDownloadingKey, .ubiquitousItemIsUploadingKey,
                                         .ubiquitousItemIsUploadedKey, .ubiquitousItemDownloadingErrorKey, .ubiquitousItemUploadingErrorKey]
        guard let v = try? dataURL.resourceValues(forKeys: keys) else { cloudState = "No shared file yet"; return }
        if let e = v.ubiquitousItemUploadingError { cloudState = "Upload failed: \(e.localizedDescription)"; return }
        if let e = v.ubiquitousItemDownloadingError { cloudState = "Download failed: \(e.localizedDescription)"; return }
        if v.ubiquitousItemIsDownloading == true { cloudState = "Downloading…"; return }
        if v.ubiquitousItemIsUploading == true { cloudState = "Uploading…"; return }
        if let s = v.ubiquitousItemDownloadingStatus, s != .current { cloudState = "A newer version is waiting in iCloud"; return }
        if v.ubiquitousItemIsUploaded == false { cloudState = "Waiting to upload"; return }
        cloudState = "Up to date"
    }

    private var hasNewestVersion: Bool {
        guard inCloud, let v = try? dataURL.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey, .ubiquitousItemIsDownloadingKey]) else { return true }
        return v.ubiquitousItemIsDownloading != true && (v.ubiquitousItemDownloadingStatus ?? .current) == .current
    }

    /// Two devices writing at the same moment: iCloud sets one write aside as a conflict copy. Merged in, then cleared.
    private func mergeConflictCopies() {
        guard !isTestRun, inCloud else { return }
        let copies = NSFileVersion.unresolvedConflictVersionsOfItem(at: dataURL) ?? []
        guard !copies.isEmpty else { return }
        for v in copies {
            if let raw = try? Data(contentsOf: v.url), let other = try? JSONDecoder().decode(BigData.self, from: raw) {
                data = BigData.merged(data, other)
            }
            v.isResolved = true
        }
        try? NSFileVersion.removeOtherVersionsOfItem(at: dataURL)
        scheduleSave()
    }

    /// Settings › Sync now (and every return to the app): fetch the newest version, merge, write back.
    func syncNow() {
        guard !syncing else { return }
        syncing = true
        Task { [weak self] in
            guard let self else { return }
            if inCloud {
                try? FileManager.default.startDownloadingUbiquitousItem(at: dataURL)
                for _ in 0..<20 where !hasNewestVersion {
                    refreshCloudState()
                    try? await Task.sleep(nanoseconds: 500_000_000)
                }
            }
            saveWork?.cancel()
            load()
            if data.savedAt > 0 { saveNow() }
            lastSynced = Date()
            refreshCloudState()
            syncing = false
        }
    }

    func scheduleSave() {
        saveWork?.cancel()
        saveWork = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    func saveNow(merge: Bool = true) {
        saveWork?.cancel()
        data.savedAt = nowMs()
        data.devices[Store.deviceName] = data.savedAt
        var toWrite = data
        var err: NSError?
        var problem: String?
        var held = false
        coordinator.coordinate(writingItemAt: dataURL, options: .forMerging, error: &err) { url in
            if merge, let raw = try? Data(contentsOf: url) {
                if let onDisk = try? JSONDecoder().decode(BigData.self, from: raw) {
                    toWrite = BigData.merged(onDisk, toWrite)
                } else if !raw.isEmpty {
                    // A file this app cannot read is never written over blind — parked in Safety copies first.
                    try? raw.write(to: copiesURL.appendingPathComponent("Could not read " + Store.stamp() + ".json"), options: .atomic)
                }
            }
            guard toWrite.format <= BigData.currentFormat else { held = true; return }
            do { try JSONEncoder.pretty.encode(toWrite).write(to: url, options: .atomic) } catch { problem = error.localizedDescription }
        }
        if let err { problem = err.localizedDescription }
        data = toWrite
        if held { refreshCloudState(); return }
        if problem != nil, saveProblem == nil { showToast("Could not save. Your changes are not stored yet.", action: "") }
        if saveProblem != problem { saveProblem = problem }
        dailySafetyCopy()
        refreshCloudState()
        CravingLive.sync(self)
        WalkGlance.write(self)
    }

    // MARK: Safety copies — each one read back before it counts

    static func stamp() -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH.mm.ss"
        return f.string(from: Date())
    }

    private func dailySafetyCopy() {
        let url = copiesURL.appendingPathComponent("Daily " + Day.iso() + ".json")
        guard !FileManager.default.fileExists(atPath: url.path) else { return }
        writeCopy(to: url)
    }

    @discardableResult
    func writeCopy(named: String? = nil, to target: URL? = nil) -> Bool {
        let url = target ?? copiesURL.appendingPathComponent((named ?? "Copy") + " " + Store.stamp() + ".json")
        guard !needsUpdate, let payload = try? JSONEncoder.pretty.encode(data) else { return false }
        try? payload.write(to: url, options: .atomic)
        guard let back = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(BigData.self, from: back),
              decoded.rowCount == data.rowCount else {
            try? FileManager.default.removeItem(at: url)
            return false
        }
        pruneCopies()
        return true
    }

    private func pruneCopies() {
        let all = (try? FileManager.default.contentsOfDirectory(at: copiesURL, includingPropertiesForKeys: nil)) ?? []
        let daily = all.filter { $0.lastPathComponent.hasPrefix("Daily ") }.sorted { $0.lastPathComponent > $1.lastPathComponent }
        for old in daily.dropFirst(30) { try? FileManager.default.removeItem(at: old) }
        refreshCopies()
    }

    func refreshCopies() {
        let all = (try? FileManager.default.contentsOfDirectory(at: copiesURL, includingPropertiesForKeys: nil)) ?? []
        safetyCopies = all.filter { $0.pathExtension == "json" && !$0.lastPathComponent.hasPrefix("ams-big-12s-backup") }.sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    func peek(_ url: URL) -> BigData? {
        guard let raw = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(BigData.self, from: raw)
    }

    /// Put a safety copy back: merged in, so nothing written since is lost.
    func restoreCopy(_ url: URL) -> Bool {
        guard let copy = peek(url) else { return false }
        writeCopy(named: "Before restoring")
        data = BigData.merged(data, copy)
        scheduleSave()
        return true
    }

    /// Removals are kept 60 days (long enough to reach every device), then forgotten.
    private func purgeRemoved() {
        let cutoff = nowMs() - 60 * 86_400_000
        let old = data.removed.filter { $0.value < cutoff }
        guard !old.isEmpty else { return }
        for (key, _) in old {
            let parts = key.split(separator: "/", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { continue }
            data.lists[parts[0]]?.removeAll { $0.id == parts[1] && $0.changedMs <= (data.removed[key] ?? 0) }
            data.removed[key] = nil
        }
        scheduleSave()
    }

    // MARK: Rows — one way in

    func rows(_ kind: Kind) -> [Rec] { data.rows(kind) }
    func row(_ kind: Kind, _ id: String) -> Rec? { data.rows(kind).first { $0.id == id } }

    /// Adds the row, or replaces the one with the same id. Stamped as changed now (`_mt`, and `updatedAt`
    /// where the web app keeps one), so it wins the merge on the other devices.
    func save(_ kind: Kind, _ row: Rec) {
        var r = row
        if r.id.isEmpty { r.id = uid(Store.prefix[kind] ?? "row") }
        r.set("_mt", nowMs())
        if kind != .messages && kind != .bookmarks {
            if r.s("createdAt").isEmpty { r.set("createdAt", ISO.string()) }
            if kind != .notes || r.f["updatedAt"] != nil { r.set("updatedAt", ISO.string()) }
        } else if kind == .bookmarks, r.s("createdAt").isEmpty { r.set("createdAt", ISO.string()) }
        var list = data.lists[kind.rawValue] ?? []
        if let i = list.firstIndex(where: { $0.id == r.id }) { list[i] = r } else { list.append(r) }
        data.lists[kind.rawValue] = list
        data.removed["\(kind.rawValue)/\(r.id)"] = nil
        scheduleSave()
    }

    /// Removes a row (on every device). `undo` in the toast puts it back exactly as it was.
    func remove(_ kind: Kind, _ id: String, toast text: String? = nil) {
        guard let was = row(kind, id) else { return }
        data.removed["\(kind.rawValue)/\(id)"] = nowMs()
        scheduleSave()
        if let text { showToast(text) { [weak self] in self?.save(kind, was) } }
    }

    /// "iPhone" / "iPad" — what Settings calls this device in "last written".
    static var deviceName: String { UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone" }

    static let prefix: [Kind: String] = [.gratitude: "grat", .groups: "grp", .service: "svc", .highlights: "hl", .notes: "note", .bookmarks: "bm", .inventory: "inv", .cravings: "crav",
                                         .meetings: "meet", .checkins: "chk", .breaks: "brk", .messages: "msg", .tradlog: "tlog"]

    // MARK: Settings (shared between devices, the web app's keys)

    func setting(_ key: String) -> JV { data.settings[key] ?? Defaults.settings[key] ?? .null }
    func text(_ key: String) -> String { setting(key).string ?? "" }
    func list(_ key: String) -> [String] { setting(key).array?.compactMap(\.string) ?? [] }
    func flag(_ key: String) -> Bool { setting(key).bool ?? false }
    func number(_ key: String) -> Double { setting(key).number ?? 0 }

    func set(_ key: String, _ value: Any?) {
        data.settings.set(key, value)
        data.settings.set("_mt", nowMs())
        scheduleSave()
    }

    /// A binding straight onto one text setting (for forms).
    func textBinding(_ key: String) -> Binding<String> {
        Binding(get: { self.text(key) }, set: { self.set(key, $0) })
    }

    // MARK: Reading place

    var position: (sectionId: String, paraIndex: Int)? {
        let s = data.position.s("sectionId")
        guard !s.isEmpty else { return nil }
        return (s, data.position.i("paraIndex") ?? 0)
    }
    func setPosition(_ sectionId: String, _ paraIndex: Int, ratio: Double = 0) {
        if position?.sectionId == sectionId && position?.paraIndex == paraIndex { return }
        data.position = Rec(["sectionId": .str(sectionId), "paraIndex": .num(Double(paraIndex)), "ratio": .num(ratio),
                             "updatedAt": .str(ISO.string()), "_mt": .num(nowMs())])
        scheduleSave()
    }

    // MARK: Questions put away and questions of your own (stepPrefs: { hidden: {qid: true}, custom: {stepId: [{id,text}]} })

    func setStepPrefs(_ change: (inout Rec) -> Void) {
        change(&data.stepPrefs)
        data.stepPrefs.set("_mt", nowMs())
        scheduleSave()
    }

    // MARK: Visits

    func recordVisit() {
        let today = Day.iso()
        guard !data.visits.contains(today) else { return }
        data.visits.append(today); data.visits.sort()
        if !isTestRun || ProcessInfo.processInfo.arguments.contains("-sample") { scheduleSave() }
    }

    // MARK: The web app's backup (in and out)

    struct ImportSummary { var counts: [Kind: Int] = [:]; var total: Int { counts.values.reduce(0, +) } }

    /// Reads a backup made by the web app (or by this app's Export). Merged: what is here stays,
    /// the newer of any two rows with the same id wins. A safety copy is written first.
    func importBackup(_ raw: Data) throws -> ImportSummary {
        guard let any = try? JSONDecoder().decode(JV.self, from: raw), let top = any.object else { throw BackupError.notJSON }
        guard top["app"]?.string == "AMS Big 12S" else { throw BackupError.notOurs }
        if (top["schema"]?.number ?? 1) > 1 { throw BackupError.newer }
        writeCopy(named: "Before import")
        var incoming = BigData()
        var summary = ImportSummary()
        for kind in Kind.allCases {
            let rows = (top[kind.rawValue]?.array ?? []).compactMap { $0.object.map { Rec($0) } }.filter { !$0.id.isEmpty }
            if !rows.isEmpty { incoming.lists[kind.rawValue] = rows; summary.counts[kind] = rows.count }
        }
        if let p = top["position"]?.object, data.position.f.isEmpty { var r = Rec(p); r.set("_mt", nowMs()); incoming.position = r }
        incoming.visits = top["visits"]?.array?.compactMap(\.string) ?? []
        data = BigData.merged(data, incoming)
        // Settings: the backup's fill in every key this device has not set itself.
        // The web app's look (morning, sepia …) does not carry over; this app follows the iPhone's day and night.
        if var s = top["settings"]?.object {
            s["theme"] = nil
            for (k, v) in data.settings.f { s[k] = v }
            data.settings = Rec(s); data.settings.set("_mt", nowMs())
        }
        // Questions put away / of your own: joined, never fewer than either side had.
        if let sp = top["stepPrefs"]?.object {
            var hidden = data.stepPrefs.obj("hidden"); for (k, v) in sp["hidden"]?.object ?? [:] where hidden[k] == nil { hidden[k] = v }
            var custom = data.stepPrefs.obj("custom")
            for (step, qs) in sp["custom"]?.object ?? [:] {
                var mine = custom[step]?.array ?? []
                let ids = Set(mine.compactMap { $0["id"]?.string })
                for q in qs.array ?? [] where !ids.contains(q["id"]?.string ?? "") { mine.append(q) }
                custom[step] = .arr(mine)
            }
            data.stepPrefs.set("hidden", JV.obj(hidden)); data.stepPrefs.set("custom", JV.obj(custom)); data.stepPrefs.set("_mt", nowMs())
        }
        scheduleSave()
        return summary
    }

    /// The backup file, in the web app's own shape (schema 1), so it can be read back by either app.
    func exportBackup() -> Data {
        var top: [String: JV] = [
            "app": .str("AMS Big 12S"), "schema": .num(1), "appVersion": .str(AppInfo.version),
            "exportedAt": .str(ISO.string()), "includesBookText": .bool(false),
        ]
        var s = Defaults.settings
        for (k, v) in data.settings.f where k != "_mt" { s[k] = v }
        top["settings"] = .obj(s)
        top["position"] = data.position.f.isEmpty ? .null : .obj(data.position.f.filter { $0.key != "_mt" })
        top["stepPrefs"] = .obj(data.stepPrefs.f.filter { $0.key != "_mt" }.merging(["hidden": .obj([:]), "custom": .obj([:])]) { a, _ in a })
        for kind in Kind.allCases {
            top[kind.rawValue] = .arr(rows(kind).map { .obj($0.f.filter { $0.key != "_mt" }) })
        }
        top["visits"] = .arr(data.visits.map { .str($0) })
        return (try? JSONEncoder.pretty.encode(JV.obj(top))) ?? Data()
    }

    enum BackupError: LocalizedError {
        case notJSON, notOurs, newer
        var errorDescription: String? {
            switch self {
            case .notJSON: return "That file is not a backup this app can read."
            case .notOurs: return "That does not look like an AMS Big 12S backup."
            case .newer: return "That backup was made by a newer version of the app. Update the app first."
            }
        }
    }

    // MARK: The toast — one line at the bottom, with Undo

    func showToast(_ text: String, action: String = "Undo", seconds: Double = 5, undo: (() -> Void)? = nil) {
        toastWork?.cancel()
        withAnimation(.easeOut(duration: 0.2)) { toast = Toast(text: text, actionLabel: action, action: undo) }
        toastWork = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.hideToast()
        }
    }
    func hideToast() { toastWork?.cancel(); withAnimation(.easeIn(duration: 0.2)) { toast = nil } }

    func resetForTests() { data = BigData() }
}

struct Toast: Equatable, Identifiable {
    let id = UUID()
    let text: String
    var actionLabel = "Undo"
    let action: (() -> Void)?
    static func == (a: Toast, b: Toast) -> Bool { a.id == b.id }
}

/// Tells the store when the shared file changes — written by another device through iCloud Drive.
final class FileWatcher: NSObject, NSFilePresenter {
    let presentedItemURL: URL?
    let presentedItemOperationQueue = OperationQueue()
    private let changed: () -> Void
    private let query = NSMetadataQuery()

    init(url: URL, changed: @escaping () -> Void) {
        presentedItemURL = url
        self.changed = changed
        super.init()
        presentedItemOperationQueue.maxConcurrentOperationCount = 1
        NSFileCoordinator.addFilePresenter(self)
        if url.path.contains("Mobile Documents") {
            query.searchScopes = [NSMetadataQueryUbiquitousDocumentsScope]
            query.predicate = NSPredicate(format: "%K == %@", NSMetadataItemFSNameKey, url.lastPathComponent)
            NotificationCenter.default.addObserver(self, selector: #selector(queryUpdated), name: .NSMetadataQueryDidUpdate, object: query)
            NotificationCenter.default.addObserver(self, selector: #selector(queryUpdated), name: .NSMetadataQueryDidFinishGathering, object: query)
            DispatchQueue.main.async { self.query.start() }
        }
    }
    deinit { NSFileCoordinator.removeFilePresenter(self); query.stop() }
    func presentedItemDidChange() { changed() }
    @objc private func queryUpdated() {
        if let url = presentedItemURL { try? FileManager.default.startDownloadingUbiquitousItem(at: url) }
        changed()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.changed() }
    }
}

enum AppInfo {
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "3.0" }
    static var build: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1" }
}

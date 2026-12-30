import AppKit
import SwiftUI

private let fm = FileManager.default
private let home = fm.homeDirectoryForCurrentUser

struct Candidate: Identifiable, Sendable {
    let url: URL
    let category: String
    var bytes: Int64?
    var isFolder = false
    var canBrowse = false
    var needsMeasurement = false
    var id: URL { url }

    var sizeLabel: String {
        bytes.map(formatSize) ?? "—"
    }
}

private func formatSize(_ bytes: Int64) -> String {
    bytes == 0 ? "0 bytes" : ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
}

struct ItemSummary {
    let count: Int
    let bytes: Int64
    let unknownCount: Int
    let calculating: Bool

    init(_ items: [Candidate]) {
        count = items.count
        bytes = items.reduce(0) { $0 + ($1.bytes ?? 0) }
        unknownCount = items.filter { $0.bytes == nil }.count
        calculating = items.contains { $0.needsMeasurement }
    }

    var sizeLabel: String {
        if calculating { return "Calculating…" }
        if unknownCount == 0 { return formatSize(bytes) }
        if unknownCount == count { return "Size unavailable" }
        return "\(formatSize(bytes)) + \(unknownCount) unknown"
    }

    var label: String {
        "\(count) \(count == 1 ? "item" : "items") · \(sizeLabel)"
    }
}

struct InstalledApp: Identifiable, Sendable {
    let url: URL
    let name: String
    let bundleID: String?
    var id: URL { url }
}

enum Scanner {
    static let currentAppURL = Bundle.main.bundleURL.resolvingSymlinksInPath()

    static var currentApp: InstalledApp {
        InstalledApp(url: currentAppURL, name: "TinClean", bundleID: Bundle.main.bundleIdentifier)
    }

    static func children(_ url: URL) -> [URL] {
        (try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: nil,
                                     options: [.skipsHiddenFiles])) ?? []
    }

    static func isLocal(_ url: URL) -> Bool {
        let path = url.standardizedFileURL.path
        return path == url.resolvingSymlinksInPath().standardizedFileURL.path
    }

    static func candidate(_ url: URL, _ category: String) -> Candidate? {
        guard isLocal(url), fm.fileExists(atPath: url.path) else { return nil }
        return Candidate(url: url, category: category, bytes: size(url))
    }

    static func size(_ url: URL) -> Int64? {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isDirectoryKey, .fileSizeKey]
        guard let root = try? url.resourceValues(forKeys: keys) else { return nil }
        if root.isRegularFile == true { return root.fileSize.map(Int64.init) }
        guard root.isDirectory == true else { return nil }
        var incomplete = false
        guard let files = fm.enumerator(at: url, includingPropertiesForKeys: Array(keys),
                                        errorHandler: { _, _ in incomplete = true; return true }) else { return nil }
        var bytes: Int64 = 0
        for case let file as URL in files {
            if Task.isCancelled { return nil }
            guard let values = try? file.resourceValues(forKeys: keys) else {
                incomplete = true
                continue
            }
            if values.isRegularFile == true {
                guard let size = values.fileSize else { return nil }
                bytes += Int64(size)
            }
        }
        return incomplete ? nil : bytes
    }

    static func folderSize(_ url: URL) async -> Int64? {
        size(url)
    }

    static func browse(_ folder: URL) throws -> [Candidate] {
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isPackageKey, .isSymbolicLinkKey, .fileSizeKey]
        return try fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys),
                                          options: [.skipsHiddenFiles]).map { url in
            let info = try? url.resourceValues(forKeys: keys)
            let isFolder = info?.isDirectory == true
            let isLink = info?.isSymbolicLink == true
            let canBrowse = isFolder && !isLink && info?.isPackage != true
            let type = isLink ? "Symbolic Link" : canBrowse ? "Folder" : isFolder ? "Package" :
                url.pathExtension.isEmpty ? "File" : url.pathExtension.uppercased()
            let bytes = (isFolder || isLink) ? nil : info?.fileSize.map(Int64.init)
            return Candidate(url: url, category: type, bytes: bytes,
                             isFolder: isFolder, canBrowse: canBrowse,
                             needsMeasurement: isFolder && !isLink)
        }.sorted {
            if $0.canBrowse != $1.canBrowse { return $0.canBrowse }
            return $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent)
                == .orderedAscending
        }
    }

    static func contains(_ root: URL, _ url: URL) -> Bool {
        let path = root.standardizedFileURL.path
        return url.standardizedFileURL.path.hasPrefix(path == "/" ? "/" : path + "/")
            && url.standardizedFileURL.path != path
    }

    static func canTrashFromBrowser(_ url: URL, bundle: URL = Bundle.main.bundleURL) -> Bool {
        guard isLocal(url), url.path != bundle.path, !contains(url, bundle),
              url.path != home.appendingPathComponent("Library").path else { return false }
        let roots = [home, URL(fileURLWithPath: "/Users/Shared")]
        if roots.contains(where: { contains($0, url) }) { return true }
        let volume = try? url.resourceValues(forKeys: [.volumeURLKey, .volumeIsReadOnlyKey])
        guard let root = volume?.volume, volume?.volumeIsReadOnly == false,
              root.deletingLastPathComponent().path == "/Volumes" else { return false }
        return contains(root, url)
    }

    static func moveToTrash(_ url: URL, browsing: Bool) throws -> URL? {
        guard isLocal(url), !browsing || canTrashFromBrowser(url) else {
            throw CocoaError(.fileWriteNoPermission, userInfo: [NSFilePathErrorKey: url.path])
        }
        var destination: NSURL?
        try fm.trashItem(at: url, resultingItemURL: &destination)
        return destination as URL?
    }

    static func cleanup(in directory: URL = home) -> [Candidate] {
        let roots = [("Library/Caches", "Cache"), ("Library/Logs", "Logs")]
        return roots.flatMap { path, category in
            let root = directory.appendingPathComponent(path)
            guard isLocal(root) else { return [Candidate]() }
            return children(root).compactMap { candidate($0, category) }.sorted {
                ($0.bytes ?? 0) > ($1.bytes ?? 0)
            }
        }
    }

    static func apps() -> [InstalledApp] {
        let roots = [URL(fileURLWithPath: "/Applications"), home.appendingPathComponent("Applications")]
        let installed: [InstalledApp] = roots.flatMap(children).compactMap { url in
            guard url.pathExtension.lowercased() == "app", isLocal(url),
                  url.path != currentAppURL.path, let bundle = Bundle(url: url) else { return nil }
            let name = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
                ?? url.deletingPathExtension().lastPathComponent
            return InstalledApp(url: url, name: name, bundleID: bundle.bundleIdentifier)
        }
        return ([currentApp] + installed).sorted {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    static func related(to app: InstalledApp, in directory: URL = home) -> [Candidate] {
        var results = [candidate(app.url, "Application")].compactMap { $0 }
        guard let id = app.bundleID, id.contains("."),
              id.unicodeScalars.allSatisfy({ CharacterSet(charactersIn:
                  "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-").contains($0) }),
              id != ".", id != ".." else { return results }
        let roots = [
            ("Caches", id, "Cache"),
            ("Logs", id, "Logs"),
            ("Preferences", id + ".plist", "Preferences"),
            ("Saved Application State", id + ".savedState", "Saved State"),
            ("Application Support", id, "App Data"),
            ("Containers", id, "App Data")
        ]
        let library = directory.appendingPathComponent("Library")
        results += roots.compactMap { folder, name, category in
            candidate(library.appendingPathComponent(folder).appendingPathComponent(name), category)
        }
        return results
    }
}

@MainActor
final class CleanerModel: ObservableObject {
    enum Mode: String, CaseIterable {
        case cleanup = "Cleanup"
        case uninstall = "Uninstall Apps"
        case browse = "Disk Browser"
    }

    enum ScanScope: Sendable {
        case account
        case application(InstalledApp)

        var label: String {
            switch self {
            case .account: return "Current account’s caches and logs"
            case .application(let app): return "\(app.name) and its related files"
            }
        }

        func results(in directory: URL = home) -> [Candidate] {
            switch self {
            case .account: return Scanner.cleanup(in: directory)
            case .application(let app): return Scanner.related(to: app, in: directory)
            }
        }
    }

    struct Completion: Identifiable {
        let id = UUID()
        let title: String
        let message: String
        let failures: [String]
        let quitAfterUninstall: Bool
        let appToReveal: URL?
    }

    @Published var mode = Mode.cleanup
    @Published var apps: [InstalledApp] = []
    @Published var appURL: URL?
    @Published var items: [Candidate] = []
    @Published var selected: Set<URL> = []
    @Published var folder = home
    @Published var busy = false
    @Published var confirm = false
    @Published var status = ""
    @Published var completion: Completion?

    var chosen: [Candidate] { items.filter { selected.contains($0.id) } }
    var selectionSummary: ItemSummary { ItemSummary(chosen) }
    var browserItem: Candidate? { selected.count == 1 ? chosen.first : nil }
    var nextFolderToMeasure: URL? {
        items.first { $0.needsMeasurement && selected.contains($0.id) }?.url
    }
    var canTrash: Bool { !selected.isEmpty && nextFolderToMeasure == nil }
    var removingTinClean: Bool {
        mode == .uninstall && chosen.contains { $0.url.path == Scanner.currentAppURL.path }
    }

    func canSelect(_ item: Candidate) -> Bool {
        mode != .browse || Scanner.canTrashFromBrowser(item.url)
    }

    func reset() {
        items = []
        selected = []
        status = ""
    }

    func changeMode() {
        reset()
        switch mode {
        case .cleanup:
            break
        case .uninstall:
            apps = Scanner.apps()
            if apps.contains(where: { $0.id == appURL }) {
                scan()
            } else {
                appURL = nil
            }
        case .browse:
            browse(folder)
        }
    }

    var scanScope: ScanScope? {
        switch mode {
        case .cleanup: return .account
        case .uninstall: return apps.first { $0.id == appURL }.map(ScanScope.application)
        case .browse: return nil
        }
    }

    func scan() {
        guard !busy, let scope = scanScope else { return }
        busy = true
        reset()
        Task {
            let found = await Task.detached { scope.results() }.value
            items = found
            status = found.isEmpty ? "No items found." : "Items found: \(found.count)"
            busy = false
        }
    }

    func browse(_ destination: URL) {
        guard !busy, mode == .browse else { return }
        let target = destination.resolvingSymlinksInPath().standardizedFileURL
        busy = true
        Task {
            do {
                let found = try await Task.detached { try Scanner.browse(target) }.value
                folder = target
                items = found
                selected = []
                status = found.isEmpty ? "This folder is empty." : "Items: \(found.count)"
            } catch {
                status = "Could not open \(target.path). \(error.localizedDescription)"
            }
            busy = false
        }
    }

    func measureNextFolder() async {
        guard let url = nextFolderToMeasure else { return }
        let bytes = await Scanner.folderSize(url)
        guard !Task.isCancelled, let index = items.firstIndex(where: { $0.id == url }) else { return }
        items[index].bytes = bytes
        items[index].needsMeasurement = false
    }

    func recalculate(_ item: Candidate) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index].needsMeasurement = true
    }

    var confirmationMessage: String {
        let summary = selectionSummary.label
        if removingTinClean {
            return "\(summary)\n\nTinClean and any other checked items will move to the Trash. You can quit TinClean after reviewing the result."
        }
        if mode == .browse, let item = browserItem {
            return "\(summary)\n\n\(item.url.path)"
        }
        return "\(summary)\n\nYou can restore these items from the Trash."
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.title = "Choose a Folder or Drive"
        panel.prompt = "Open"
        panel.directoryURL = folder
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = false
        if panel.runModal() == .OK, let url = panel.url { browse(url) }
    }

    func trash() {
        guard canTrash else { return }
        let selfUninstall = removingTinClean
        let pending = chosen
        let currentMode = mode
        let targetApp = apps.first { $0.id == appURL }
        let running = NSWorkspace.shared.runningApplications.compactMap { app -> URL? in
            if selfUninstall && app.processIdentifier == ProcessInfo.processInfo.processIdentifier {
                return nil
            }
            return app.bundleURL?.resolvingSymlinksInPath()
        }
        if running.contains(where: { url in
            url.path == targetApp?.url.path && currentMode == .uninstall ||
                pending.contains { $0.url.path == url.path || Scanner.contains($0.url, url) }
        }) {
            status = "Quit the running app and try again."
            return
        }
        busy = true
        Task {
            let (moved, failures, appToReveal) = await Task.detached {
                var moved = Set<URL>()
                var failures: [String] = []
                for item in pending {
                    do {
                        _ = try Scanner.moveToTrash(item.url, browsing: currentMode == .browse)
                        moved.insert(item.id)
                    } catch {
                        failures.append("\(item.url.path) — \(error.localizedDescription)")
                        if currentMode == .uninstall && item.id == targetApp?.id {
                            return (moved, failures, Optional(item.url))
                        }
                    }
                }
                return (moved, failures, nil as URL?)
            }.value
            let movedSummary = ItemSummary(pending.filter { moved.contains($0.id) })
            items.removeAll { moved.contains($0.id) }
            selected.subtract(moved)
            status = "Moved to Trash: \(movedSummary.label)."
            if !failures.isEmpty { status += " Failed: \(failures.count)." }
            if appToReveal != nil && pending.count > 1 {
                status += " Related items were left in place."
            }
            let title: String
            if moved.isEmpty {
                title = "Could Not Move Items"
            } else if !failures.isEmpty {
                title = "Some Items Could Not Be Moved"
            } else if currentMode == .cleanup {
                title = "Cleanup Complete"
            } else if let targetApp, moved.contains(targetApp.id), currentMode == .uninstall {
                title = "Uninstalled \(targetApp.name)"
            } else {
                title = "Moved to Trash"
            }
            busy = false
            completion = Completion(
                title: title,
                message: moved.isEmpty ? status : status + "\n\nItems in the Trash still use disk space.",
                failures: failures,
                quitAfterUninstall: selfUninstall && moved.contains(Scanner.currentAppURL),
                appToReveal: appToReveal
            )
        }
    }
}

@MainActor
struct CleanerView: View {
    @StateObject private var model = CleanerModel()
    @AppStorage("darkAppearance") private var darkAppearance = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            if model.mode == .browse {
                browserToolbar
            } else {
                scanToolbar
            }
            resultsTable
                .disabled(model.busy)
            if !model.status.isEmpty {
                Text(model.status)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            footer
        }
        .padding(20)
        .frame(minWidth: 900, minHeight: 490)
        .task(id: model.nextFolderToMeasure) {
            await model.measureNextFolder()
        }
        .preferredColorScheme(darkAppearance ? .dark : .light)
        .alert(model.removingTinClean ? "Uninstall TinClean?" : "Move the selected items to Trash?",
               isPresented: $model.confirm) {
            Button("Cancel", role: .cancel) {}
            Button("Move to Trash", role: .destructive, action: model.trash)
        } message: {
            Text(model.confirmationMessage)
        }
        .sheet(item: $model.completion) { result in
            VStack(alignment: .leading, spacing: 14) {
                Text(result.title).font(.title2.bold())
                Text(result.message)
                if !result.failures.isEmpty {
                    List(result.failures.indices, id: \.self) { index in
                        Text(result.failures[index]).textSelection(.enabled)
                    }
                    .frame(height: 175)
                }
                if result.appToReveal != nil {
                    Text("Move the app to Trash in Finder. If macOS asks, authorize the move with an administrator account. Then use Scan Again to review related items.")
                        .foregroundStyle(.secondary)
                }
                HStack {
                    if let url = result.appToReveal {
                        Button("Show App in Finder") {
                            NSWorkspace.shared.activateFileViewerSelecting([url])
                        }
                    }
                    Spacer()
                    Button(result.quitAfterUninstall ? "Quit TinClean" : "Close") {
                        if result.quitAfterUninstall { NSApp.terminate(nil) }
                        model.completion = nil
                    }
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(22)
            .frame(width: 470)
            .preferredColorScheme(darkAppearance ? .dark : .light)
        }
    }

    var header: some View {
        HStack {
            Picker("Task", selection: $model.mode) {
                ForEach(CleanerModel.Mode.allCases, id: \.self) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .frame(maxWidth: 460)
            .disabled(model.busy)
            .onChange(of: model.mode) { _ in model.changeMode() }
            Spacer()
            Button {
                darkAppearance.toggle()
            } label: {
                Label(darkAppearance ? "Light Mode" : "Dark Mode",
                      systemImage: darkAppearance ? "sun.max" : "moon")
            }
        }
    }

    var scanToolbar: some View {
        HStack {
            if model.mode == .uninstall {
                Picker("Application", selection: $model.appURL) {
                    Text("Choose an app…").tag(nil as URL?)
                    ForEach(model.apps) { app in
                        Text(app.url.path == Scanner.currentAppURL.path ? "TinClean (this app)" : app.name)
                            .tag(Optional(app.id))
                    }
                }
                .frame(maxWidth: 300)
                .disabled(model.busy)
                .onChange(of: model.appURL) { _ in
                    if model.mode == .uninstall { model.scan() }
                }
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("Scan Scope").font(.caption.bold())
                Text(model.scanScope?.label ?? "Choose an app to see its related files.")
                    .foregroundStyle(.secondary)
                    .help(model.scanScope?.label ?? "Choose an app to see its related files.")
            }
            Spacer()
            if model.busy { ProgressView().controlSize(.small) }
            Button(model.mode == .cleanup ? "Scan" : "Scan Again", action: model.scan)
                .disabled(model.busy || (model.mode == .uninstall && model.appURL == nil))
        }
    }

    var browserToolbar: some View {
        HStack {
            Button {
                model.browse(model.folder.deletingLastPathComponent())
            } label: {
                Label("Parent Folder", systemImage: "arrow.up")
            }
            .disabled(model.folder.path == "/")
            Menu("Locations") {
                Button("Home Folder") { model.browse(home) }
                Button("Startup Disk") { model.browse(URL(fileURLWithPath: "/")) }
                Button("Mounted Drives") { model.browse(URL(fileURLWithPath: "/Volumes")) }
                Divider()
                Button("Choose Folder…", action: model.chooseFolder)
            }
            Text(model.folder.path)
                .font(.callout.monospaced())
                .lineLimit(1)
                .truncationMode(.middle)
                .textSelection(.enabled)
                .help(model.folder.path)
            Spacer()
            if model.busy { ProgressView().controlSize(.small) }
            Button("Refresh") { model.browse(model.folder) }
        }
        .disabled(model.busy)
    }

    var resultsTable: some View {
        Table(model.items) {
            TableColumn("Select") { (item: Candidate) in
                Toggle(isOn: Binding(
                    get: { model.selected.contains(item.id) },
                    set: { checked in
                        if checked { model.selected.insert(item.id) }
                        else { model.selected.remove(item.id) }
                    }
                )) {
                    Text(item.url.lastPathComponent)
                }
                .labelsHidden()
                .toggleStyle(.checkbox)
                .disabled(!model.canSelect(item))
            }
            .width(min: 44, ideal: 52, max: 65)
            TableColumn("Name") { (item: Candidate) in
                Text(item.url.lastPathComponent)
                    .lineLimit(1)
                    .help(item.url.lastPathComponent)
            }
            .width(min: 140, ideal: 200)
            TableColumn("Path") { (item: Candidate) in
                Text(item.url.path)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(item.url.path)
            }
            .width(min: 220, ideal: 350)
            TableColumn("Type") { (item: Candidate) in
                Text(item.category)
            }
            .width(min: 95, ideal: 110)
            TableColumn("Size") { (item: Candidate) in
                Text(item.sizeLabel).monospacedDigit()
            }
            .width(min: 85, ideal: 100)
            TableColumn("Actions") { (item: Candidate) in
                HStack(spacing: 8) {
                    if model.mode == .browse && item.canBrowse {
                        Button { model.browse(item.url) } label: {
                            Text("Browse")
                                .foregroundStyle(darkAppearance
                                    ? Color(red: 0.34, green: 0.87, blue: 0.73)
                                    : Color(red: 0.00, green: 0.38, blue: 0.32))
                        }
                        .buttonStyle(.plain)
                        .help("Open this folder in TinClean")
                    }
                    Button("Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([item.url])
                    }
                    .buttonStyle(.link)
                    .help("Show in Finder")
                }
            }
            .width(min: 88, ideal: 95)
        }
    }

    var footer: some View {
        HStack {
            if model.mode == .cleanup {
                Button("Select All") { model.selected = Set(model.items.map(\.id)) }
                    .disabled(model.items.isEmpty || model.busy)
            }
            if model.mode == .browse, let item = model.browserItem {
                if item.isFolder {
                    Button("Calculate Size") { model.recalculate(item) }
                        .disabled(model.busy || item.needsMeasurement)
                }
                Button("Copy Path") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(item.url.path, forType: .string)
                }
            }
            Button("Clear Selection") { model.selected = [] }
                .disabled(model.selected.isEmpty || model.busy)
            Spacer()
            Text("Selected: \(model.selectionSummary.label)")
                .fontWeight(.medium)
                .monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
                .padding(.trailing, 6)
            Button("Move to Trash", role: .destructive) { model.confirm = true }
                .disabled(!model.canTrash || model.busy)
                .help(model.mode == .browse
                      ? "Check items in your home folder, the Shared folder, or a writable external drive."
                      : "Move the selected items to Trash")
        }
    }
}

@main
struct CleanerApp {
    @MainActor
    static func main() throws {
        guard CommandLine.arguments.contains("--smoke-test") else {
            CleanerUI.main()
            return
        }

        let fixture = fm.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: fixture, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: fixture) }
        let caches = fixture.appendingPathComponent("Library/Caches")
        try fm.createDirectory(at: caches, withIntermediateDirectories: true)
        let cache = caches.appendingPathComponent("com.example.demo")
        try Data([1, 2, 3]).write(to: cache)
        try fm.createSymbolicLink(at: caches.appendingPathComponent("alias"), withDestinationURL: cache)
        let unrelated = caches.appendingPathComponent("com.example.demo.other")
        try Data().write(to: unrelated)
        let appURL = fixture.appendingPathComponent("Demo.app")
        try fm.createDirectory(at: appURL, withIntermediateDirectories: true)
        let app = InstalledApp(url: appURL, name: "Demo", bundleID: "com.example.demo")

        precondition(Scanner.apps().contains { $0.url.path == Scanner.currentAppURL.path })
        let model = CleanerModel()
        model.apps = [app]
        model.appURL = app.id
        model.mode = .uninstall
        precondition(Set(model.scanScope?.results(in: fixture).map { $0.url.path } ?? []) ==
                     Set([appURL.path, cache.path]))
        model.mode = .cleanup
        let cleanup = model.scanScope?.results(in: fixture) ?? []
        precondition(model.appURL == app.id)
        precondition(Set(cleanup.map { $0.url.lastPathComponent }) == Set([cache.lastPathComponent, unrelated.lastPathComponent]))
        precondition(cleanup.first?.bytes == 3)
        model.items = cleanup
        precondition(model.selectionSummary.label == "0 items · 0 bytes")
        model.selected = Set(cleanup.map(\.id))
        precondition(model.selectionSummary.count == 2 && model.selectionSummary.bytes == 3)
        precondition(model.confirmationMessage.contains(model.selectionSummary.label))
        model.items[1].bytes = 4_000_000_000
        precondition(model.selectionSummary.bytes == 4_000_000_003)
        model.items[1].bytes = nil
        precondition(model.selectionSummary.unknownCount == 1 && model.selectionSummary.bytes == 3)
        model.selected.remove(cleanup[0].id)
        precondition(model.selectionSummary.sizeLabel == "Size unavailable")
        model.reset()
        precondition(model.selectionSummary.bytes == 0 && model.selectionSummary.count == 0)
        let rows = try Scanner.browse(caches)
        precondition(rows.count == 3)
        precondition(rows.first(where: { $0.url.lastPathComponent == cache.lastPathComponent })?.bytes == 3)
        precondition(rows.contains { $0.category == "Symbolic Link" && !$0.canBrowse })
        precondition(!Scanner.canTrashFromBrowser(home))
        precondition(!Scanner.canTrashFromBrowser(URL(fileURLWithPath: "/System/Library")))
        precondition(Scanner.canTrashFromBrowser(home.appendingPathComponent("Documents"),
                     bundle: URL(fileURLWithPath: "/Applications/TinClean.app")))
        precondition(Scanner.contains(fixture, cache) && !Scanner.contains(caches, caches))

        let trashed = try Scanner.moveToTrash(cache, browsing: false)
        precondition(!fm.fileExists(atPath: cache.path))
        guard let trashed else { throw CocoaError(.fileNoSuchFile) }
        try fm.moveItem(at: trashed, to: cache)
        precondition(fm.fileExists(atPath: cache.path))
        print("Scan scope after switching from Uninstall Apps to Cleanup, browsing, trash protection and restore passed")
    }
}

struct CleanerUI: App {
    var body: some Scene { Window("TinClean", id: "main") { CleanerView() } }
}

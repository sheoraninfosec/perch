import AppKit
import Combine

/// Where the Content desk looks, and when posts are due. Chosen by the user; nothing is guessed.
final class ContentDeskOptions: ObservableObject {
    static let shared = ContentDeskOptions()
    private let d: UserDefaults

    /// The post log, an .xlsx. Empty: not chosen yet.
    @Published var logPath: String { didSet { d.set(logPath, forKey: "contentDeskLog") } }
    /// The News Radar's folder: for its ledger, and the command that starts it. Optional.
    @Published var radarFolder: String { didSet { d.set(radarFolder, forKey: "contentDeskRadarFolder") } }
    /// Minutes after midnight.
    @Published var morning: Int { didSet { d.set(morning, forKey: "contentDeskMorning") } }
    @Published var evening: Int { didSet { d.set(evening, forKey: "contentDeskEvening") } }

    init(defaults: UserDefaults = .standard) {
        d = defaults
        logPath = defaults.string(forKey: "contentDeskLog") ?? ""
        radarFolder = defaults.string(forKey: "contentDeskRadarFolder") ?? ""
        morning = defaults.object(forKey: "contentDeskMorning") as? Int ?? 9 * 60
        evening = defaults.object(forKey: "contentDeskEvening") as? Int ?? 21 * 60
    }

    func chooseLog() {
        choose(message: "Choose your post log, an Excel workbook with Date, Slot and Status columns", folders: false) { self.logPath = $0 }
    }

    func chooseRadarFolder() {
        choose(message: "Choose your AI News Radar folder", folders: true) { self.radarFolder = $0 }
    }

    private func choose(message: String, folders: Bool, _ done: @escaping (String) -> Void) {
        let panel = NSOpenPanel()
        panel.message = message
        panel.canChooseDirectories = folders
        panel.canChooseFiles = !folders
        panel.allowsMultipleSelection = false
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        done(url.path)
        ContentDeskStore.shared.refresh()
    }
}

/// Reads the post log, the ledger and the News Radar when the page opens. It has no timer, never
/// writes to any of them, and talks only to this Mac.
final class ContentDeskStore: ObservableObject {
    static let shared = ContentDeskStore()

    enum Log: Equatable { case notChosen, loading, missing, unreadable, ready([DeskPost]) }
    enum Radar: Equatable { case loading, notRunning, stillFetching, unreadable, ready([RadarStory]) }

    @Published private(set) var log: Log = .loading
    @Published private(set) var ledger: DeskLedger?
    @Published private(set) var radar: Radar = .loading

    private let queue = DispatchQueue(label: "perch.contentdesk", qos: .userInitiated)
    /// Only the newest read may answer: an older, slower one is dropped.
    private var turn = 0

    /// The radar's own search, newest day of AI security. 127.0.0.1, never a name that could resolve elsewhere.
    static let radarURL = URL(string: "http://127.0.0.1:8787/api/search?q=AI%20vulnerabilities&hours=24&limit=300")!

    func refresh() {
        turn += 1
        let mine = turn
        let logPath = ContentDeskOptions.shared.logPath, folder = ContentDeskOptions.shared.radarFolder
        queue.async { [weak self] in
            let log = Self.readLog(logPath), ledger = Self.readLedger(folder)
            DispatchQueue.main.async {
                guard let self, self.turn == mine else { return }
                if self.log != log { self.log = log }
                if self.ledger != ledger { self.ledger = ledger }
                self.askRadar(mine)
            }
        }
    }

    /// Links already posted, drafted or in the ledger, so the page offers something new.
    private var used: Set<String> {
        var links = ledger?.stories.map(\.link) ?? []
        if case .ready(let posts) = log { links += posts.map(\.source) }
        return Set(links.filter { !$0.isEmpty }.map(RadarFeed.linkKey))
    }

    private func askRadar(_ mine: Int) {
        let used = used
        var request = URLRequest(url: Self.radarURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 4)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        Self.session.dataTask(with: request) { [weak self] data, response, error in
            let result: Radar
            if error != nil {
                result = .notRunning
            } else if let data, (response as? HTTPURLResponse)?.statusCode == 200 {
                do { result = .ready(RadarFeed.ranked(try RadarFeed.stories(data), used: used, now: Date())) }
                catch RadarFeed.Failure.stillFetching { result = .stillFetching }
                catch { result = .unreadable }
            } else {
                result = .unreadable
            }
            DispatchQueue.main.async {
                guard let self, self.turn == mine, self.radar != result else { return }
                self.radar = result
            }
        }.resume()
    }

    /// Keeps nothing on disk: no cache, no cookies.
    private static let session = URLSession(configuration: .ephemeral)

    static func readLog(_ path: String) -> Log {
        guard !path.isEmpty else { return .notChosen }
        guard FileManager.default.fileExists(atPath: path) else { return .missing }
        // An .xlsx is a zip; macOS's own unzip prints one part of it.
        func part(_ name: String) -> Data? {
            let r = SystemShortcutRunner.execute("/usr/bin/unzip", ["-p", path, name], timeout: 5)
            return r.ok ? Data(r.out.utf8) : nil
        }
        guard let sheet = part("xl/worksheets/sheet1.xml"),
              let posts = try? PostLog.posts(sheet: sheet, sharedStrings: part("xl/sharedStrings.xml")) else { return .unreadable }
        return .ready(posts)
    }

    static func readLedger(_ folder: String) -> DeskLedger? {
        guard !folder.isEmpty else { return nil }
        let url = URL(fileURLWithPath: folder).appendingPathComponent("content-desk/ledger.csv")
        return (try? String(contentsOf: url, encoding: .utf8)).flatMap(DeskLedger.init(csv:))
    }

    /// What to paste in Terminal to start the radar; nil until its folder is chosen.
    static func startCommand(folder: String) -> String? {
        guard !folder.isEmpty else { return nil }
        return "node '" + (folder + "/server.js").replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

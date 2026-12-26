import Foundation

// The Content desk's pure half: reading the post log, the content-desk ledger and the News
// Radar's answer, and deciding what the page says. No files, no network, no clock of its own,
// so all of it is tested.

/// One of the day's two posts.
enum DeskSlot: String, CaseIterable, Identifiable {
    case morning = "AM", evening = "PM"
    var id: String { rawValue }
    var title: String { self == .morning ? "Morning post" : "Evening post" }
}

enum DeskStatus: Equatable {
    case draft, posted, skipped
    /// A word in the log's Status column that Perch doesn't know, shown as written.
    case other(String)

    init(_ text: String) {
        switch text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "draft", "drafted": self = .draft
        case "posted", "published": self = .posted
        case "skipped": self = .skipped
        default: self = .other(text.trimmingCharacters(in: .whitespacesAndNewlines))
        }
    }

    /// When a slot has several rows, the one that says most about it.
    var rank: Int {
        switch self {
        case .posted: return 3
        case .draft: return 2
        case .other: return 1
        case .skipped: return 0
        }
    }
}

/// A row of the post log.
struct DeskPost: Equatable {
    var number: String
    /// "2026-12-26": the log has days, not moments, so no time zone can shift them.
    var day: String
    var slot: DeskSlot
    var hook: String
    var status: DeskStatus
    var source: String
}

// MARK: - The post log (.xlsx)

/// Reads the log's first sheet. Columns are found by their headings, so they can move.
enum PostLog {
    enum Failure: Error, Equatable {
        /// Not a sheet, or not one with Date, Slot and Status columns.
        case notAPostLog
    }

    static func posts(sheet: Data, sharedStrings: Data?) throws -> [DeskPost] {
        let shared = sharedStrings.map(SharedStrings.read) ?? []
        guard let rows = SheetRows.read(sheet, shared: shared), let head = rows.first else { throw Failure.notAPostLog }
        func column(_ matches: (String) -> Bool) -> String? {
            head.first { matches($0.value.trimmingCharacters(in: .whitespaces).lowercased()) }?.key
        }
        guard let day = column({ $0 == "date" }), let slot = column({ $0 == "slot" }),
              let status = column({ $0 == "status" }) else { throw Failure.notAPostLog }
        let number = column { $0 == "no." || $0 == "no" }
        let hook = column { $0.hasPrefix("hook") }
        let source = column { $0.hasPrefix("source url") }
        return rows.dropFirst().compactMap { row in
            guard let d = row[day].flatMap(dayKey), let s = row[slot].flatMap({ DeskSlot(rawValue: $0.trimmingCharacters(in: .whitespaces).uppercased()) }),
                  let state = row[status], !state.isEmpty else { return nil }
            return DeskPost(number: number.flatMap { row[$0] } ?? "", day: d, slot: s,
                            hook: hook.flatMap { row[$0] } ?? "", status: DeskStatus(state),
                            source: source.flatMap { row[$0] } ?? "")
        }
    }

    /// A date cell as "yyyy-MM-dd": Excel's day count, or the date written out.
    static func dayKey(_ cell: String) -> String? {
        let text = cell.trimmingCharacters(in: .whitespaces)
        if let serial = Double(text), serial >= 1, serial < 200_000 {
            // Excel counts days from 30 December 1899.
            return key(Date(timeIntervalSince1970: (serial.rounded(.down) - 25_569) * 86_400), in: TimeZone(identifier: "UTC")!)
        }
        let start = String(text.prefix(10))
        return start.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil ? start : nil
    }

    static func key(_ date: Date, in zone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Every string of a workbook's shared table, in order.
    private final class SharedStrings: NSObject, XMLParserDelegate {
        private var all: [String] = [], current = "", inText = false

        static func read(_ data: Data) -> [String] {
            let reader = SharedStrings(), parser = XMLParser(data: data)
            parser.delegate = reader
            return parser.parse() ? reader.all : []
        }

        func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String]) {
            if name == "si" { current = "" }
            if name == "t" { inText = true }
        }
        func parser(_ parser: XMLParser, foundCharacters string: String) { if inText { current += string } }
        func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
            if name == "t" { inText = false }
            if name == "si" { all.append(current) }
        }
    }

    /// Rows as [column letters: text], leaving out empty ones.
    private final class SheetRows: NSObject, XMLParserDelegate {
        private let shared: [String]
        private var rows: [[String: String]] = [], row: [String: String] = [:]
        private var column = "", type = "", text = "", reading = false

        private init(shared: [String]) { self.shared = shared }

        static func read(_ data: Data, shared: [String]) -> [[String: String]]? {
            let reader = SheetRows(shared: shared), parser = XMLParser(data: data)
            parser.delegate = reader
            return parser.parse() ? reader.rows : nil
        }

        func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String]) {
            switch name {
            case "row": row = [:]
            case "c":
                column = (attributes["r"] ?? "").filter(\.isLetter)
                type = attributes["t"] ?? "n"
                text = ""
            // A value or written-in text; never a formula (`f`).
            case "v", "t": reading = true
            default: break
            }
        }
        func parser(_ parser: XMLParser, foundCharacters string: String) { if reading { text += string } }
        func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
            switch name {
            case "v", "t": reading = false
            case "c":
                var value = text
                if type == "s" { value = Int(text).flatMap { shared.indices.contains($0) ? shared[$0] : nil } ?? "" }
                if !value.isEmpty, !column.isEmpty { row[column] = value }
            case "row": if !row.isEmpty { rows.append(row) }
            default: break
            }
        }
    }
}

// MARK: - The content desk's ledger (.csv)

/// Stories the content desk has already used: `date,story_key,title,primary_link,…,linkedin_date,youtube`.
struct DeskLedger: Equatable {
    struct Story: Equatable { var title: String; var link: String; var linkedInDate: String }
    var stories: [Story] = []

    /// Nil when it isn't a ledger.
    init?(csv: String) {
        let rows = Self.rows(csv)
        guard let head = rows.first, let title = head.firstIndex(of: "title"), let link = head.firstIndex(of: "primary_link"),
              let date = head.firstIndex(of: "linkedin_date") else { return nil }
        stories = rows.dropFirst().compactMap { row in
            guard row.count > max(title, link, date) else { return nil }
            return Story(title: row[title], link: row[link], linkedInDate: row[date])
        }
    }

    /// Stories planned for LinkedIn on a day ("2026-12-21 draft" is on "2026-12-21").
    func planned(on day: String) -> [Story] { stories.filter { $0.linkedInDate.hasPrefix(day) } }

    /// CSV with quoted fields, doubled quotes and either line ending.
    static func rows(_ csv: String) -> [[String]] {
        var out: [[String]] = [], row: [String] = [], field = "", quoted = false
        var chars = Array(csv.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n"))
        if chars.last != "\n" { chars.append("\n") }
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if quoted {
                if c == "\"" {
                    if i + 1 < chars.count, chars[i + 1] == "\"" { field.append("\""); i += 1 } else { quoted = false }
                } else { field.append(c) }
            } else if c == "\"" { quoted = true
            } else if c == "," { row.append(field); field = ""
            } else if c == "\n" {
                row.append(field); field = ""
                if row != [""] { out.append(row) }
                row = []
            } else { field.append(c) }
            i += 1
        }
        return out
    }
}

// MARK: - News Radar

struct RadarStory: Equatable, Identifiable {
    var title: String
    var link: URL
    var summary: String
    var source: String
    var category: String
    var published: Date
    var id: String { RadarFeed.linkKey(link.absoluteString) }
}

enum RadarFeed {
    private struct Answer: Decodable { var items: [Entry]; var lastRefresh: Double? }
    private struct Entry: Decodable {
        var title: String?, link: String?, summary: String?, source: String?, category: String?
        var published: Double?
    }

    enum Failure: Error, Equatable {
        case notTheRadar
        /// It has only just started and hasn't fetched anything.
        case stillFetching
    }

    /// Only web links are kept, since the page opens them.
    static func stories(_ data: Data) throws -> [RadarStory] {
        guard let answer = try? JSONDecoder().decode(Answer.self, from: data) else { throw Failure.notTheRadar }
        guard answer.lastRefresh != nil || !answer.items.isEmpty else { throw Failure.stillFetching }
        return answer.items.compactMap { e in
            guard let title = e.title, !title.isEmpty, let published = e.published, let link = e.link.flatMap(URL.init(string:)),
                  ["http", "https"].contains(link.scheme?.lowercased() ?? ""), link.host != nil else { return nil }
            return RadarStory(title: title, link: link, summary: e.summary ?? "", source: e.source ?? "",
                              category: e.category ?? "", published: Date(timeIntervalSince1970: published / 1000))
        }
    }

    /// The best stories first, without any already used. Videos and status pages aren't stories to post.
    static func ranked(_ stories: [RadarStory], used: Set<String>, now: Date, limit: Int = 5) -> [RadarStory] {
        var seen = used
        let scored: [(story: RadarStory, points: Double)] = stories
            .filter { !["video", "status"].contains($0.category) }
            .map { (story: $0, points: score($0, now: now)) }
        let best = scored.sorted { a, b in
            a.points != b.points ? a.points > b.points : a.story.published > b.story.published
        }
        let fresh: [RadarStory] = best.compactMap { seen.insert($0.story.id).inserted ? $0.story : nil }
        return Array(fresh.prefix(limit))
    }

    /// How much a story matters to an AI security page: being used in attacks first, then
    /// severity, then attacks on AI itself; each half day of age takes one point away.
    static func score(_ story: RadarStory, now: Date) -> Double {
        let text = "\(story.title) \(story.summary)".lowercased()
        func has(_ words: [String]) -> Bool { words.contains { text.contains($0) } }
        var points = 0.0
        if has(["exploited in the wild", "actively exploited", "under active exploitation"]) { points += 4 }
        if has(["critical"]) { points += 3 } else if has(["[high]", "zero-day", "0-day"]) { points += 1.5 }
        if has(["prompt injection", "jailbreak", "model extraction", "model theft", "poisoning", "backdoor"]) { points += 2 }
        switch story.category {
        case "security": points += 2
        case "advisory", "research", "news": points += 1
        default: break
        }
        return points - max(now.timeIntervalSince(story.published), 0) / 43_200
    }

    /// The same page whatever its query, fragment, scheme or trailing slash.
    static func linkKey(_ link: String) -> String {
        var s = link.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let cut = s.firstIndex(where: { $0 == "?" || $0 == "#" }) { s = String(s[..<cut]) }
        for prefix in ["https://", "http://", "www."] where s.hasPrefix(prefix) { s.removeFirst(prefix.count) }
        while s.hasSuffix("/") { s.removeLast() }
        return s
    }
}

// MARK: - What the page says

/// A slot as the page shows it.
struct DeskLine: Equatable, Identifiable {
    enum Mood { case done, ready, missing, skipped, neutral }
    let slot: DeskSlot
    let due: Date
    let title: String
    let value: String
    let mood: Mood
    let detail: String
    var id: String { slot.rawValue }
}

enum DeskPlan {
    static func lines(posts: [DeskPost], now: Date, morning: Int, evening: Int, calendar: Calendar) -> [DeskLine] {
        let day = PostLog.key(now, in: calendar.timeZone)
        let start = calendar.startOfDay(for: now)
        return DeskSlot.allCases.map { slot in
            let minutes = slot == .morning ? morning : evening
            let due = calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: start) ?? start
            // Of several rows for one slot the most advanced wins, and of equals the last written.
            var post: DeskPost?
            for p in posts where p.day == day && p.slot == slot && p.status.rank >= (post?.status.rank ?? -1) { post = p }
            return line(slot, post: post, due: due, now: now)
        }
    }

    /// Never says a post went out unless the log does: Perch can't see LinkedIn.
    static func line(_ slot: DeskSlot, post: DeskPost?, due: Date, now: Date) -> DeskLine {
        let late = now > due
        let title = post.map { $0.hook.isEmpty ? slot.title : $0.hook } ?? slot.title
        func make(_ value: String, _ mood: DeskLine.Mood, _ detail: String) -> DeskLine {
            DeskLine(slot: slot, due: due, title: title, value: value, mood: mood, detail: detail)
        }
        switch post?.status {
        case nil: return make("No draft", .missing, late ? "nothing in the log" : PageFormat.until(due, now: now))
        case .draft?: return make("Drafted", .ready, late ? "not marked posted" : PageFormat.until(due, now: now))
        case .posted?: return make("Posted", .done, "")
        case .skipped?: return make("Skipped", .skipped, "")
        case .other(let word)?: return make(word, .neutral, late ? "" : PageFormat.until(due, now: now))
        }
    }

    static func headline(_ lines: [DeskLine]) -> String {
        let done = lines.filter { $0.mood == .done }.count, ready = lines.filter { $0.mood == .ready }.count
        let missing = lines.filter { $0.mood == .missing }.count
        if done == lines.count { return "Both posts are out" }
        if missing == lines.count { return "No drafts for today yet" }
        var parts: [String] = []
        if done > 0 { parts.append("\(done) posted") }
        if ready > 0 { parts.append("\(ready) drafted") }
        if missing > 0 { parts.append("\(missing) to draft") }
        return parts.isEmpty ? "Nothing left to post today" : parts.joined(separator: " · ")
    }
}

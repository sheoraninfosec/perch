import Testing
import Foundation
@testable import Perch

@Suite("Content desk")
struct ContentDeskTests {
    private static let utc: Calendar = {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c
    }()
    /// 2026-12-26 at an hour, UTC. Excel's day 46382.
    private static func at(_ hour: Double) -> Date { Date(timeIntervalSince1970: 1_798_243_200 + hour * 3600) }

    private static func cell(_ ref: String, _ text: String) -> String { "<c r=\"\(ref)\" t=\"inlineStr\"><is><t>\(text)</t></is></c>" }
    private static func sheet(_ rows: String) -> Data {
        Data("""
        <?xml version="1.0"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>
        <row r="1">\(cell("A1", "No."))\(cell("B1", "Date"))\(cell("C1", "Slot"))\(cell("E1", "Hook (on image)"))\(cell("G1", "Source URL (log only)"))\(cell("J1", "Status"))</row>
        \(rows)</sheetData></worksheet>
        """.utf8)
    }

    // MARK: the post log

    @Test func readsWrittenInTextDatesAndSkipsFormulaOnlyRows() throws {
        let data = Self.sheet("""
        <row r="2">\(Self.cell("A2", "012"))<c r="B2"><v>46382</v></c>\(Self.cell("C2", "AM"))\(Self.cell("E2", "Bots &amp; bugs"))\(Self.cell("G2", "https://example.com/a"))\(Self.cell("J2", "Draft"))</row>
        <row r="3"><c r="M3"><f>IF(K3="","",K3/I3)</f><v></v></c></row>
        """)
        let posts = try PostLog.posts(sheet: data, sharedStrings: nil)
        #expect(posts == [DeskPost(number: "012", day: "2026-12-26", slot: .morning, hook: "Bots & bugs", status: .draft, source: "https://example.com/a")])
    }

    /// Excel and Numbers move text into a shared table when they save; columns may move too.
    @Test func readsSharedStringsWhereverTheColumnsAre() throws {
        let shared = Data("<sst><si><t>Status</t></si><si><t>Slot</t></si><si><t>Date</t></si><si><r><t>Pos</t></r><r><t>ted</t></r></si><si><t>PM</t></si></sst>".utf8)
        let data = Data("""
        <worksheet><sheetData><row><c r="A1" t="s"><v>0</v></c><c r="B1" t="s"><v>1</v></c><c r="C1" t="s"><v>2</v></c></row>
        <row><c r="A2" t="s"><v>3</v></c><c r="B2" t="s"><v>4</v></c><c r="C2"><v>46382.5</v></c></row></sheetData></worksheet>
        """.utf8)
        let posts = try PostLog.posts(sheet: data, sharedStrings: shared)
        #expect(posts.count == 1)
        #expect(posts.first?.status == .posted && posts.first?.slot == .evening && posts.first?.day == "2026-12-26")
    }

    @Test func anythingElseIsNotAPostLog() {
        #expect(throws: PostLog.Failure.notAPostLog) { try PostLog.posts(sheet: Data("hello".utf8), sharedStrings: nil) }
        let other = Data("<worksheet><sheetData><row>\(Self.cell("A1", "Name"))</row></sheetData></worksheet>".utf8)
        #expect(throws: PostLog.Failure.notAPostLog) { try PostLog.posts(sheet: other, sharedStrings: nil) }
    }

    @Test func datesAreDaysAndNothingElse() {
        #expect(PostLog.dayKey("46382") == "2026-12-26")
        #expect(PostLog.dayKey("2026-12-26T00:00:00") == "2026-12-26")
        #expect(PostLog.dayKey("soon") == nil)
        #expect(PostLog.dayKey("") == nil)
    }

    // MARK: today's posts

    private func post(_ slot: DeskSlot, _ status: DeskStatus, day: String = "2026-12-26", hook: String = "Hook") -> DeskPost {
        DeskPost(number: "", day: day, slot: slot, hook: hook, status: status, source: "")
    }
    private func lines(_ posts: [DeskPost], hour: Double) -> [DeskLine] {
        DeskPlan.lines(posts: posts, now: Self.at(hour), morning: 540, evening: 1260, calendar: Self.utc)
    }

    @Test func aDraftIsNeverCalledPostedOnceItsTimePasses() {
        let l = lines([post(.morning, .draft)], hour: 12)
        #expect(l[0].value == "Drafted" && l[0].detail == "not marked posted")
        #expect(l[1].value == "No draft" && l[1].detail == "in 9 h")
        #expect(DeskPlan.headline(l) == "1 drafted · 1 to draft")
    }

    @Test func onlyTodayCounts() {
        let l = lines([post(.morning, .posted, day: "2026-12-25")], hour: 8)
        #expect(l.allSatisfy { $0.mood == .missing })
        #expect(DeskPlan.headline(l) == "No drafts for today yet")
    }

    @Test func aSkippedStoryDoesNotHideTheOneThatReplacedIt() {
        let l = lines([post(.evening, .draft, hook: "Kept"), post(.evening, .skipped, hook: "Dropped")], hour: 8)
        #expect(l[1].title == "Kept" && l[1].mood == .ready)
    }

    @Test func unknownStatusesAreShownAsWritten() {
        let l = lines([post(.morning, DeskStatus("In review")), post(.evening, DeskStatus(" posted "))], hour: 8)
        #expect(l[0].value == "In review" && l[0].mood == .neutral)
        #expect(l[1].mood == .done)
    }

    @Test func headlinesForAFinishedDay() {
        #expect(DeskPlan.headline(lines([post(.morning, .posted), post(.evening, .posted)], hour: 22)) == "Both posts are out")
        #expect(DeskPlan.headline(lines([post(.morning, .skipped), post(.evening, .skipped)], hour: 22)) == "Nothing left to post today")
    }

    // MARK: the ledger

    @Test func ledgerReadsQuotedFieldsAndFindsTheDay() throws {
        let csv = "date,title,primary_link,linkedin_date\r\n2026-12-20,\"One, \"\"two\"\"\",https://example.com/a,2026-12-26 draft\r\n2026-12-20,Other,https://example.com/b,\r\n"
        let ledger = try #require(DeskLedger(csv: csv))
        #expect(ledger.stories.count == 2)
        #expect(ledger.planned(on: "2026-12-26").map(\.title) == ["One, \"two\""])
        #expect(DeskLedger(csv: "a,b\n1,2") == nil)
    }

    // MARK: News Radar

    private func story(_ title: String, _ link: String, category: String = "news", hoursAgo: Double = 1) -> RadarStory {
        RadarStory(title: title, link: URL(string: link)!, summary: "", source: "S", category: category, published: Self.at(12 - hoursAgo))
    }

    @Test func radarKeepsOnlyDatedWebLinks() throws {
        let json = """
        {"lastRefresh": 1, "items": [
          {"title": "Good", "link": "https://example.com/a", "published": 1798286400000, "source": "S", "category": "security"},
          {"title": "File", "link": "file:///etc/passwd", "published": 1798286400000},
          {"title": "Undated", "link": "https://example.com/b", "published": null}]}
        """
        let stories = try RadarFeed.stories(Data(json.utf8))
        #expect(stories.map(\.title) == ["Good"])
        #expect(stories.first?.published == Self.at(12))
    }

    @Test func radarSaysWhenItHasNothingYetOrIsSomethingElse() {
        #expect(throws: RadarFeed.Failure.stillFetching) { try RadarFeed.stories(Data(#"{"items": [], "lastRefresh": null}"#.utf8)) }
        #expect(throws: RadarFeed.Failure.notTheRadar) { try RadarFeed.stories(Data("<html>".utf8)) }
    }

    @Test func exploitedAndCriticalStoriesLeadAndUsedOnesAreLeftOut() {
        let all = [story("Ordinary news", "https://example.com/1", hoursAgo: 0),
                   story("Critical bug exploited in the wild", "https://example.com/2", hoursAgo: 10),
                   story("Prompt injection in a chat app", "https://example.com/3", category: "security", hoursAgo: 5),
                   story("Critical but already posted", "https://www.example.com/4/?utm=x"),
                   story("A critical video", "https://example.com/5", category: "video")]
        let ranked = RadarFeed.ranked(all, used: [RadarFeed.linkKey("http://example.com/4")], now: Self.at(12))
        #expect(ranked.map(\.id) == ["example.com/2", "example.com/3", "example.com/1"])
    }

    // MARK: on the island

    @Test func thePageBelongsToItsFeatureAndFits() {
        #expect(Feature.owning(.tile(.contentDesk)) == .contentDesk)
        #expect(Feature.contentDesk.pageTile == .contentDesk && !Feature.contentDesk.canAlert)
        #expect(Item.tile(.contentDesk).baseSize(customs: []) == ContentDeskTile.size)
        #expect(Item.tileHeights.contains(ContentDeskTile.size.height))
    }

    @Test func startCommandSurvivesQuotesAndSpaces() {
        #expect(ContentDeskStore.startCommand(folder: "") == nil)
        #expect(ContentDeskStore.startCommand(folder: "/a b/it's") == "node '/a b/it'\\''s/server.js'")
    }

    /// The whole path: a real zip, read back through unzip.
    @Test func readsARealWorkbookFile() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let sheets = dir.appendingPathComponent("xl/worksheets")
        try FileManager.default.createDirectory(at: sheets, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        try Self.sheet("<row r=\"2\"><c r=\"B2\"><v>46382</v></c>\(Self.cell("C2", "PM"))\(Self.cell("E2", "6% → 92%"))\(Self.cell("J2", "Posted"))</row>")
            .write(to: sheets.appendingPathComponent("sheet1.xml"))
        let zip = Process()
        zip.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        zip.currentDirectoryURL = dir
        zip.arguments = ["-qr", "log.xlsx", "xl"]
        try zip.run(); zip.waitUntilExit()
        let path = dir.appendingPathComponent("log.xlsx").path
        guard case .ready(let posts) = ContentDeskStore.readLog(path) else { Issue.record("not read"); return }
        #expect(posts.map(\.hook) == ["6% → 92%"])
        #expect(ContentDeskStore.readLog(path + "x") == .missing)
        #expect(ContentDeskStore.readLog("") == .notChosen)
        #expect(ContentDeskStore.readLog(sheets.appendingPathComponent("sheet1.xml").path) == .unreadable)
    }
}

import SwiftUI

/// "Content desk": today's two posts and where each one stands, from the user's own post log,
/// and the AI security story most worth writing about next, from their News Radar.
struct ContentDeskTile: View {
    static let size = CGSize(width: 452, height: 202)

    @ObservedObject private var store = ContentDeskStore.shared
    @ObservedObject private var options = ContentDeskOptions.shared
    /// Which of the ranked stories is showing.
    @State private var picked = 0
    @State private var copied = false

    var body: some View {
        // "in 25 min" is the only thing that moves: once a minute, while the page is open.
        TimelineView(.everyMinute) { context in
            VStack(alignment: .leading, spacing: 8) {
                posts(context.date)
                Spacer(minLength: 0)
                radarCard(context.date)
            }
        }
        .padding(.horizontal, 6)
        .padding(.top, 4)
        .personal()
        .onAppear { picked = 0; copied = false; store.refresh() }
    }

    // MARK: today's posts

    @ViewBuilder private func posts(_ now: Date) -> some View {
        switch store.log {
        case .ready(let all):
            let lines = DeskPlan.lines(posts: all, now: now, morning: options.morning, evening: options.evening, calendar: .current)
            header(DeskPlan.headline(lines), ledgerNote(now)) {
                PagePill(title: "Open Log", symbol: "tablecells") { NSWorkspace.shared.open(URL(fileURLWithPath: options.logPath)) }
            }
            VStack(spacing: 2) { ForEach(lines) { row($0) } }
        case .notChosen:
            setup("Choose your post log", "The Excel workbook where each post has a date, slot and status")
        case .missing:
            setup("Can't find your post log", "It may have been moved or renamed")
        case .unreadable:
            setup("Can't read your post log", "It needs Date, Slot and Status columns, and Perch needs access to its folder")
        case .loading:
            header("Content desk", "Reading your post log…") { EmptyView() }
        }
    }

    private func header<T: View>(_ title: String, _ detail: String, @ViewBuilder trailing: @escaping () -> T) -> some View {
        PageHeader(symbol: Feature.contentDesk.symbol, tint: Feature.contentDesk.tint, title: title, detail: detail, trailing: trailing)
    }

    private func setup(_ title: String, _ detail: String) -> some View {
        header(title, detail) {
            PagePill(title: "Choose…", symbol: "folder", tint: PKTint.blue, text: .white) { options.chooseLog() }
        }
    }

    /// The ledger is a second place drafts are kept, so say so instead of leaving a gap unexplained.
    private func ledgerNote(_ now: Date) -> String {
        let count = store.ledger?.planned(on: PostLog.key(now, in: Calendar.current.timeZone)).count ?? 0
        return count == 0 ? "From your post log" : "Content desk ledger: \(count) \(count == 1 ? "story" : "stories") planned today"
    }

    private func row(_ line: DeskLine) -> some View {
        let time = line.due.formatted(date: .omitted, time: .shortened)
        let look = Self.look(line.mood)
        return PageRow(icon: { PageIcon(symbol: look.symbol, tint: look.tint) }, title: line.title,
                       subtitle: ([line.title == line.slot.title ? nil : line.slot.title, time, line.detail].compactMap { $0 })
                           .filter { !$0.isEmpty }.joined(separator: " · "),
                       value: line.value, valueTint: look.tint, valueWidth: 76)
    }

    /// A symbol as well as a colour for each state.
    private static func look(_ mood: DeskLine.Mood) -> (symbol: String, tint: Color) {
        switch mood {
        case .done: return ("checkmark", PKTint.green)
        case .ready: return ("doc.text.fill", PKTint.blue)
        case .missing: return ("pencil", PKTint.orange)
        case .skipped: return ("forward.fill", PKTint.grey)
        case .neutral: return ("circle.fill", PKTint.grey)
        }
    }

    // MARK: the next story

    private func radarCard(_ now: Date) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            switch store.radar {
            case .ready(let stories) where !stories.isEmpty: story(stories, now)
            case .ready: note("No new AI security stories", "Nothing from the last day that you haven't used")
            case .loading: note("News Radar", "Looking for the top story…")
            case .stillFetching: note("News Radar is starting", "It's fetching its sources. Open this page again in a moment")
            case .unreadable: note("Can't read News Radar", "Something else answered on port 8787")
            case .notRunning: notRunning
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 78, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.07)))
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private func story(_ stories: [RadarStory], _ now: Date) -> some View {
        let s = stories[picked % stories.count]
        PageLabel(["Story to consider", s.source, PageFormat.ago(s.published, now: now)].filter { !$0.isEmpty }.joined(separator: " · "))
        Text(s.title).font(.system(size: 11.5, weight: .semibold)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            .help(s.title)
        HStack(spacing: 6) {
            PagePill(title: "Open", symbol: "arrow.up.right", tint: PKTint.blue, text: .white, height: 20) { NSWorkspace.shared.open(s.link) }
            if stories.count > 1 {
                PagePill(title: "Next Story", symbol: "arrow.right", height: 20) { picked = (picked + 1) % stories.count }
            }
        }
    }

    @ViewBuilder private var notRunning: some View {
        if let command = ContentDeskStore.startCommand(folder: options.radarFolder) {
            note("News Radar isn't running", "Paste its start command in Terminal, then open this page again")
            PagePill(title: copied ? "Copied" : "Copy Command", symbol: copied ? "checkmark" : "doc.on.doc", height: 20) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(command, forType: .string)
                copied = true
            }
        } else {
            note("News Radar isn't running", "Choose its folder to see how to start it")
            PagePill(title: "Choose Folder…", symbol: "folder", height: 20) { options.chooseRadarFolder() }
        }
    }

    @ViewBuilder private func note(_ title: String, _ detail: String) -> some View {
        Text(title).font(.system(size: 11.5, weight: .semibold)).lineLimit(1)
        Text(detail).font(.system(size: 9.5, weight: .medium)).foregroundStyle(.primary.opacity(0.5)).lineLimit(2)
    }
}

/// Settings › Features › Content desk: which files it reads, and when posts are due.
struct ContentDeskOptionsRow: View {
    @ObservedObject private var options = ContentDeskOptions.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            file("Post log", options.logPath) { options.chooseLog() }
            file("News Radar folder", options.radarFolder) { options.chooseRadarFolder() }
            HStack(spacing: 14) {
                DatePicker("Morning post", selection: time($options.morning), displayedComponents: .hourAndMinute)
                DatePicker("Evening post", selection: time($options.evening), displayedComponents: .hourAndMinute)
            }
            .font(.callout).fixedSize()
        }
    }

    private func file(_ name: String, _ path: String, choose: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            Text(name).font(.callout).foregroundStyle(.secondary)
            Text(path.isEmpty ? "Not chosen" : (path as NSString).lastPathComponent).font(.callout).lineLimit(1).truncationMode(.middle)
                .help(path)
            Button("Choose…", action: choose).accessibilityLabel("Choose \(name)")
        }
    }

    private func time(_ minutes: Binding<Int>) -> Binding<Date> {
        let calendar = Calendar.current
        return Binding(get: {
            calendar.date(bySettingHour: minutes.wrappedValue / 60, minute: minutes.wrappedValue % 60, second: 0, of: Date()) ?? Date()
        }, set: {
            let c = calendar.dateComponents([.hour, .minute], from: $0)
            minutes.wrappedValue = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        })
    }
}

import SwiftUI
import AppKit

private extension PrivacySignal {
    /// The colours macOS uses for its own indicators.
    var tint: Color {
        switch self {
        case .microphone: return IslandColors.orange
        case .camera: return IslandColors.green
        case .screen: return Color(red: 0.75, green: 0.45, blue: 1.0)
        }
    }
}

private extension PrivacyFinding {
    /// A different shape for each answer, so it reads without colour.
    var symbol: String {
        switch self {
        case .good: return "checkmark.circle.fill"
        case .attention: return "exclamationmark.triangle.fill"
        case .info: return "circle"
        case .unknown: return "questionmark.circle"
        }
    }
    var tint: Color {
        switch self {
        case .good: return IslandColors.green
        case .attention: return IslandColors.yellow
        case .info, .unknown: return .primary.opacity(0.45)
        }
    }
}

/// The Privacy page: what's using the microphone, camera and screen now, and which of the
/// Mac's protections are on.
struct PrivacyTile: View {
    static let size = CGSize(width: 452, height: 192)

    @ObservedObject private var m = PrivacyMonitor.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                ForEach(PrivacySignal.allCases) { signalCard($0) }
            }
            Text("Protections").font(.system(size: 9.5, weight: .semibold)).foregroundStyle(.primary.opacity(0.5))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), alignment: .leading, spacing: 5) {
                ForEach(PrivacyCheck.allCases) { check($0) }
            }
            Spacer(minLength: 0)
            Text("Cookies, trackers and location aren't checked yet")
                .font(.system(size: 9.5, weight: .medium)).foregroundStyle(.primary.opacity(0.5)).lineLimit(1)
        }
        .padding(.horizontal, 4)
        .padding(.top, 2)
        .onAppear { m.attach() }
        .onDisappear { m.acknowledgeDrops() }
    }

    private func signalCard(_ signal: PrivacySignal) -> some View {
        let use = m.snapshot[signal]
        return Button { NSWorkspace.shared.open(signal.settingsURL) } label: {
            HStack(spacing: 7) {
                Image(systemName: signal.symbol).font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(use.isActive ? signal.tint : .primary.opacity(0.4)).frame(width: 18)
                VStack(alignment: .leading, spacing: 1) {
                    Text(headline(signal, use)).font(.system(size: 11, weight: .bold)).lineLimit(1)
                    Text(detail(signal, use)).font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(.primary.opacity(0.55)).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8).frame(height: 42)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(use.isActive ? signal.tint.opacity(0.18) : Color.primary.opacity(0.07)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(helpText(signal, use))
        .accessibilityLabel("\(signal.title): \(headline(signal, use)). \(detail(signal, use))")
        .accessibilityHint("Opens System Settings")
    }

    private func headline(_ signal: PrivacySignal, _ use: PrivacyUse) -> String {
        switch use {
        case .unknown: return "Can't check"
        case .idle: return "Not in use"
        case .inUse(let names): return names.isEmpty ? "In use" : names.joined(separator: ", ")
        }
    }

    private func detail(_ signal: PrivacySignal, _ use: PrivacyUse) -> String {
        if case .inUse(let names) = use { return names.isEmpty ? "\(signal.title) · app not named" : signal.title }
        if let last = m.lastUse[signal] {
            return "\(signal.title) · until \(last.ended.formatted(date: .omitted, time: .shortened))"
        }
        return signal.title
    }

    private func helpText(_ signal: PrivacySignal, _ use: PrivacyUse) -> String {
        if case .inUse(let names) = use {
            return names.isEmpty ? "macOS reports this is in use, but not by which app" : names.joined(separator: ", ")
        }
        return m.lastUse[signal].map { "Last used by \($0.names)" } ?? "Choose which apps may use this"
    }

    private func check(_ c: PrivacyCheck) -> some View {
        let finding = m.findings[c] ?? .unknown
        return HStack(spacing: 5) {
            Image(systemName: finding.symbol).font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(finding.tint).frame(width: 12)
            Text(c.title).font(.system(size: 10, weight: .semibold)).lineLimit(1).layoutPriority(1)
            Text(finding.text).font(.system(size: 9.5, weight: .medium)).foregroundStyle(.primary.opacity(0.5))
                .lineLimit(1).truncationMode(.tail)
            Spacer(minLength: 0)
        }
        .frame(height: 15)
        .help("\(c.title): \(finding.text)")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(c.title): \(finding.text)")
    }
}

/// One line under the Glance: who's using what now, or that nothing is. Click for the page.
struct PrivacyLine: View {
    @ObservedObject private var m = PrivacyMonitor.shared
    @EnvironmentObject var bus: ActionBus

    var body: some View {
        Button { bus.perform(.showPrivacy) } label: {
            HStack(spacing: 9) {
                let active = m.snapshot.active
                if active.isEmpty {
                    let known = PrivacySignal.allCases.allSatisfy { m.snapshot[$0] != .unknown }
                    item(known ? "checkmark.shield.fill" : "questionmark.circle", .primary.opacity(0.5), m.snapshot.quietLine)
                } else {
                    ForEach(active) { s in item(s.symbol, s.tint, label(s)) }
                }
                if let c = PrivacyCheck.allCases.first(where: { m.drops.dropped.contains($0) }) {
                    item("exclamationmark.shield.fill", IslandColors.yellow, "\(c.title) off")
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onAppear { m.attach() }
        .accessibilityLabel(m.snapshot.spoken)
        .accessibilityHint("Opens the Privacy page")
    }

    private func label(_ s: PrivacySignal) -> String {
        guard case .inUse(let names) = m.snapshot[s], !names.isEmpty else { return s.title }
        return PrivacySnapshot.names(m.snapshot[s])
    }

    private func item(_ symbol: String, _ tint: Color, _ text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).font(.system(size: 10, weight: .semibold)).foregroundStyle(tint)
            Text(text).font(.system(size: 10.5, weight: .semibold)).lineLimit(1).truncationMode(.tail)
        }
    }
}

/// The mark on the closed island: an icon for each thing in use, or a shield when a
/// protection has gone off.
struct PrivacyMark: View {
    @ObservedObject private var m = PrivacyMonitor.shared

    var body: some View {
        HStack(spacing: 4) {
            ForEach(m.snapshot.active) { s in
                Image(systemName: s.symbol).font(.system(size: 9.5, weight: .bold)).foregroundStyle(s.tint)
            }
            if m.snapshot.active.isEmpty, !m.drops.dropped.isEmpty {
                Image(systemName: "exclamationmark.shield.fill").font(.system(size: 11, weight: .bold))
                    .foregroundStyle(IslandColors.yellow)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.snapshot.active.isEmpty && !m.drops.dropped.isEmpty ? "A protection went off" : m.snapshot.spoken)
    }
}

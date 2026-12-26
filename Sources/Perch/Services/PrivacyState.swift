import Foundation

/// The things that can be watching or listening right now, and that macOS lets an app see.
enum PrivacySignal: String, CaseIterable, Identifiable {
    case microphone, camera, screen
    var id: String { rawValue }

    var title: String {
        switch self {
        case .microphone: return "Microphone"
        case .camera: return "Camera"
        case .screen: return "Screen"
        }
    }

    var symbol: String {
        switch self {
        case .microphone: return "mic.fill"
        case .camera: return "video.fill"
        case .screen: return "rectangle.inset.filled.and.person.filled"
        }
    }

    /// The System Settings page where access is granted or taken away.
    var settingsURL: URL {
        let anchor: String
        switch self {
        case .microphone: anchor = "Privacy_Microphone"
        case .camera: anchor = "Privacy_Camera"
        case .screen: anchor = "Privacy_ScreenCapture"
        }
        return URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)")!
    }
}

/// Whether one of them is in use. "Couldn't check" is its own answer, never shown as "not in use".
enum PrivacyUse: Equatable {
    case unknown
    case idle
    /// Who is using it. Empty when macOS says it's in use but not by which app.
    case inUse([String])

    var isActive: Bool { if case .inUse = self { return true }; return false }
}

struct PrivacySnapshot: Equatable {
    var microphone: PrivacyUse = .unknown
    var camera: PrivacyUse = .unknown
    var screen: PrivacyUse = .unknown

    subscript(signal: PrivacySignal) -> PrivacyUse {
        get {
            switch signal {
            case .microphone: return microphone
            case .camera: return camera
            case .screen: return screen
            }
        }
        set {
            switch signal {
            case .microphone: microphone = newValue
            case .camera: camera = newValue
            case .screen: screen = newValue
            }
        }
    }

    var active: [PrivacySignal] { PrivacySignal.allCases.filter { self[$0].isActive } }

    /// What to say when nothing is in use. Anything that couldn't be checked is named, so the
    /// line never claims more than Perch knows.
    var quietLine: String {
        let unknown = PrivacySignal.allCases.filter { self[$0] == .unknown }
        guard unknown.isEmpty else {
            return "Can't check " + unknown.map { $0.title.lowercased() }.joined(separator: ", ")
        }
        return "Mic, camera and screen not in use"
    }

    /// One sentence for VoiceOver.
    var spoken: String {
        guard !active.isEmpty else { return quietLine }
        return active.map { "\($0.title) in use by \(Self.names(self[$0]))" }.joined(separator: ". ")
    }

    static func names(_ use: PrivacyUse) -> String {
        guard case .inUse(let names) = use, let first = names.first else { return "an app macOS doesn't name" }
        return names.count == 1 ? first : "\(first) and \(names.count - 1) more"
    }
}

/// A setting that protects this Mac, or leaves it open.
enum PrivacyCheck: String, CaseIterable, Identifiable {
    case fileVault, firewall, stealth, gatekeeper, integrity, vpn
    case dns, networkExtension, remoteLogin, screenSharing, siri, ads
    var id: String { rawValue }

    var title: String {
        switch self {
        case .fileVault: return "FileVault"
        case .firewall: return "Firewall"
        case .stealth: return "Stealth mode"
        case .gatekeeper: return "Gatekeeper"
        case .integrity: return "System integrity"
        case .vpn: return "VPN"
        case .dns: return "DNS"
        case .networkExtension: return "Net extension"
        case .remoteLogin: return "Remote login"
        case .screenSharing: return "Screen sharing"
        case .siri: return "Siri"
        case .ads: return "Apple ads"
        }
    }

    /// The ones worth a mark on the closed island if they were on and then went off.
    static let watched: Set<PrivacyCheck> = [.fileVault, .firewall, .gatekeeper, .integrity, .vpn]
}

/// How a check came out, with a word or two on what was found.
enum PrivacyFinding: Equatable {
    case good(String)
    case attention(String)
    /// Neither right nor wrong: a choice, stated.
    case info(String)
    case unknown

    var isGood: Bool { if case .good = self { return true }; return false }

    var text: String {
        switch self {
        case .good(let s), .attention(let s), .info(let s): return s
        case .unknown: return "Can't check"
        }
    }
}

/// Reads the answers of macOS's own command-line tools. Anything unexpected is `.unknown`.
enum PrivacyParse {
    static func fileVault(_ out: String?) -> PrivacyFinding {
        guard let out else { return .unknown }
        if out.contains("FileVault is On") { return .good("On") }
        if out.contains("FileVault is Off") { return .attention("Off") }
        return .unknown
    }

    /// State 1 is on; 2 also blocks all incoming connections.
    static func firewall(_ out: String?) -> PrivacyFinding {
        guard let out else { return .unknown }
        if out.contains("State = 2") { return .good("Blocks all") }
        if out.contains("State = 1") { return .good("On") }
        if out.contains("State = 0") { return .attention("Off") }
        return .unknown
    }

    static func stealth(_ out: String?) -> PrivacyFinding {
        guard let out = out?.lowercased(), out.contains("stealth") else { return .unknown }
        if out.contains("disabled") || out.contains("is off") { return .info("Off") }
        if out.contains("enabled") || out.contains("is on") { return .good("On") }
        return .unknown
    }

    static func gatekeeper(_ out: String?) -> PrivacyFinding {
        guard let out else { return .unknown }
        if out.contains("assessments enabled") { return .good("On") }
        if out.contains("assessments disabled") { return .attention("Off") }
        return .unknown
    }

    /// A custom configuration also says "enabled" on its parts, so only the exact answer counts.
    static func integrity(_ out: String?) -> PrivacyFinding {
        guard let out else { return .unknown }
        if out.contains("status: enabled.") { return .good("On") }
        if out.contains("status: disabled") { return .attention("Off") }
        return out.contains("Custom Configuration") ? .attention("Partly off") : .unknown
    }

    /// `launchctl print-disabled system`: `"com.openssh.sshd" => disabled` (older: `=> true`,
    /// meaning disabled). A service that isn't listed was never switched, so what counts then is
    /// whether it's loaded: `loaded` is the answer of `launchctl print system/<label>`.
    static func service(_ label: String, in out: String?, loaded: @autoclosure () -> String? = nil) -> PrivacyFinding {
        guard let out, out.contains("disabled services") else { return .unknown }
        guard let line = out.split(separator: "\n").first(where: { $0.contains("\"\(label)\"") }) else {
            guard let answer = loaded() else { return .unknown }
            if answer.contains("Could not find service \"\(label)\"") { return .good("Off") }
            return answer.hasPrefix("system/\(label) = {") ? .attention("On") : .unknown
        }
        let value = line.components(separatedBy: "=>").last?.trimmingCharacters(in: .whitespaces)
        switch value {
        case "disabled", "true": return .good("Off")
        case "enabled", "false": return .attention("On")
        default: return .unknown
        }
    }

    /// Names of the running network extensions (LuLu, Little Snitch, some VPNs) from
    /// `systemextensionsctl list`.
    static func networkExtensions(_ out: String?) -> PrivacyFinding {
        guard let out, out.contains("extension(s)") else { return .unknown }
        var inNetwork = false
        var names: [String] = []
        for line in out.split(separator: "\n") {
            if line.hasPrefix("---") { inNetwork = line.contains("network_extension"); continue }
            guard inNetwork, line.contains("[activated enabled]") else { continue }
            let fields = line.split(separator: "\t").map { $0.trimmingCharacters(in: .whitespaces) }
            if fields.count >= 2 { names.append(fields[fields.count - 2]) }
        }
        return names.isEmpty ? .info("None") : .good(names.joined(separator: ", "))
    }

    /// Tunnel interfaces exist even without a VPN, so what counts is whether the Mac's traffic
    /// leaves through one. Offline is no answer: losing Wi-Fi isn't the VPN dropping.
    static func vpn(primaryInterface: String?) -> PrivacyFinding {
        guard let name = primaryInterface else { return .unknown }
        return ["utun", "ppp", "ipsec", "tun", "tap"].contains { name.hasPrefix($0) } ? .good("On") : .info("Off")
    }

    static func dns(_ servers: [String]) -> PrivacyFinding {
        guard let first = servers.first else { return .unknown }
        return .info(first)
    }

    static func choice(_ on: Bool?) -> PrivacyFinding {
        on.map { .info($0 ? "On" : "Off") } ?? .unknown
    }
}

/// Notices a protection that was on and went off. A check that couldn't be made changes nothing.
struct PrivacyDrops: Equatable {
    private(set) var dropped: Set<PrivacyCheck> = []
    private var wasGood: Set<PrivacyCheck> = []

    mutating func update(_ findings: [PrivacyCheck: PrivacyFinding]) {
        for check in PrivacyCheck.watched {
            guard let finding = findings[check], finding != .unknown else { continue }
            if finding.isGood {
                wasGood.insert(check)
                dropped.remove(check)
            } else if wasGood.remove(check) != nil {
                dropped.insert(check)
            }
        }
    }

    /// Seen on the Privacy page: the mark has done its job.
    mutating func acknowledge() { dropped = [] }
}

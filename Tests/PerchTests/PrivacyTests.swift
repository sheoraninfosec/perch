import CoreGraphics
import Foundation
import Testing
@testable import Perch

@Suite("Privacy: reading macOS's answers")
struct PrivacyParseTests {
    @Test func fileVault() {
        #expect(PrivacyParse.fileVault("FileVault is On.\n") == .good("On"))
        #expect(PrivacyParse.fileVault("FileVault is Off.\n") == .attention("Off"))
    }

    @Test func firewallStates() {
        #expect(PrivacyParse.firewall("Firewall is enabled. (State = 1)") == .good("On"))
        #expect(PrivacyParse.firewall("Firewall is blocking all non-essential incoming connections. (State = 2)") == .good("Blocks all"))
        #expect(PrivacyParse.firewall("Firewall is disabled. (State = 0)") == .attention("Off"))
    }

    @Test func stealthInEitherWording() {
        #expect(PrivacyParse.stealth("Stealth mode enabled") == .good("On"))
        #expect(PrivacyParse.stealth("Firewall stealth mode is on") == .good("On"))
        #expect(PrivacyParse.stealth("Stealth mode disabled") == .info("Off"))
        #expect(PrivacyParse.stealth("Firewall stealth mode is off") == .info("Off"))
    }

    @Test func gatekeeperAndIntegrity() {
        #expect(PrivacyParse.gatekeeper("assessments enabled\n") == .good("On"))
        #expect(PrivacyParse.gatekeeper("assessments disabled\n") == .attention("Off"))
        #expect(PrivacyParse.integrity("System Integrity Protection status: enabled.\n") == .good("On"))
        #expect(PrivacyParse.integrity("System Integrity Protection status: disabled.\n") == .attention("Off"))
        #expect(PrivacyParse.integrity("System Integrity Protection status: unknown (Custom Configuration).\n\tKext Signing: enabled")
                == .attention("Partly off"))
    }

    /// A tool that fails or changes its wording must never read as safe.
    @Test func anythingUnexpectedIsUnknown() {
        for parse in [PrivacyParse.fileVault, PrivacyParse.firewall, PrivacyParse.stealth, PrivacyParse.gatekeeper,
                      PrivacyParse.integrity, PrivacyParse.networkExtensions] {
            #expect(parse(nil) == .unknown)
            #expect(parse("") == .unknown)
            #expect(parse("something new") == .unknown)
        }
        #expect(PrivacyParse.dns([]) == .unknown)
        #expect(PrivacyParse.choice(nil) == .unknown)
    }

    @Test func services() {
        let out = "\tdisabled services = {\n\t\t\"com.openssh.sshd\" => disabled\n\t\t\"com.apple.screensharing\" => enabled\n\t\t\"old\" => true\n\t}"
        #expect(PrivacyParse.service("com.openssh.sshd", in: out) == .good("Off"))
        #expect(PrivacyParse.service("com.apple.screensharing", in: out) == .attention("On"))
        #expect(PrivacyParse.service("old", in: out) == .good("Off"))
        #expect(PrivacyParse.service("com.apple.smbd", in: out) == .unknown)
    }

    @Test func unlistedServicesGoByWhetherTheyAreLoaded() {
        let ssh = "com.openssh.sshd"
        let unlisted = "\tdisabled services = {\n\t\t\"com.apple.ftpd\" => disabled\n\t}"
        let running = "system/com.openssh.sshd = {\n\tactive count = 1\n}"
        let missing = "Bad request.\nCould not find service \"com.openssh.sshd\" in domain for system\n"
        #expect(PrivacyParse.service(ssh, in: unlisted, loaded: running) == .attention("On"))
        #expect(PrivacyParse.service(ssh, in: unlisted, loaded: missing) == .good("Off"))
        for odd in [nil, "", "something new", "Bad request.\n", "Could not find service \"other\" in domain for system",
                    "system/other = {\n}"] as [String?] {
            #expect(PrivacyParse.service(ssh, in: unlisted, loaded: odd) == .unknown)
        }
    }

    @Test func aListedServiceWinsOverWhetherItIsLoaded() {
        let ssh = "com.openssh.sshd"
        let running = "system/com.openssh.sshd = {\n}"
        let missing = "Could not find service \"com.openssh.sshd\" in domain for system"
        func listed(_ value: String) -> String { "\tdisabled services = {\n\t\t\"com.openssh.sshd\" => \(value)\n\t}" }
        #expect(PrivacyParse.service(ssh, in: listed("disabled"), loaded: running) == .good("Off"))
        #expect(PrivacyParse.service(ssh, in: listed("enabled"), loaded: missing) == .attention("On"))
        #expect(PrivacyParse.service(ssh, in: listed("maybe"), loaded: missing) == .unknown)
        // Without a readable list there's no saying the service is unlisted.
        #expect(PrivacyParse.service(ssh, in: nil, loaded: missing) == .unknown)
        #expect(PrivacyParse.service(ssh, in: "something new", loaded: missing) == .unknown)
    }

    @Test func networkExtensionsOnlyCountsRunningNetworkOnes() {
        let out = """
        3 extension(s)
        --- com.apple.system_extension.network_extension
        enabled\tactive\tteamID\tbundleID (version)\tname\t[state]
        *\t*\tVBG97UB4TA\tcom.objective-see.lulu.extension (2.6)\tLuLu\t[activated enabled]
        \t\tABCDE12345\tcom.example.old (1.0)\tOld\t[terminated waiting to uninstall on reboot]
        --- com.apple.system_extension.endpoint_security
        *\t*\tABCDE12345\tcom.example.es (1.0)\tGuard\t[activated enabled]
        """
        #expect(PrivacyParse.networkExtensions(out) == .good("LuLu"))
        #expect(PrivacyParse.networkExtensions("0 extension(s)\n") == .info("None"))
    }

    @Test func vpnFollowsTheMainRoute() {
        #expect(PrivacyParse.vpn(primaryInterface: "utun4") == .good("On"))
        #expect(PrivacyParse.vpn(primaryInterface: "en0") == .info("Off"))
        #expect(PrivacyParse.vpn(primaryInterface: nil) == .unknown)
    }
}

@Suite("Privacy: what's in use")
struct PrivacySnapshotTests {
    @Test func unknownIsNeverCalledNotInUse() {
        #expect(PrivacySnapshot(microphone: .idle, camera: .unknown, screen: .idle).quietLine == "Can't check camera")
        #expect(PrivacySnapshot(microphone: .idle, camera: .idle, screen: .idle).quietLine == "Mic, camera and screen not in use")
    }

    @Test func namesTheApps() {
        #expect(PrivacySnapshot.names(.inUse(["Zoom"])) == "Zoom")
        #expect(PrivacySnapshot.names(.inUse(["Chrome", "Zoom"])) == "Chrome and 1 more")
        #expect(PrivacySnapshot.names(.inUse([])) == "an app macOS doesn't name")
    }

    @Test func aProtectionGoingOffIsNoticedOnce() {
        var d = PrivacyDrops()
        d.update([.vpn: .info("Off")])
        #expect(d.dropped.isEmpty)   // never on, so nothing dropped
        d.update([.vpn: .good("On")])
        d.update([.vpn: .unknown])
        #expect(d.dropped.isEmpty)
        d.update([.vpn: .info("Off")])
        #expect(d.dropped == [.vpn])
        d.acknowledge()
        d.update([.vpn: .info("Off")])
        #expect(d.dropped.isEmpty)
        d.update([.vpn: .good("On")])
        d.update([.vpn: .info("Off")])
        d.update([.vpn: .good("On")])
        #expect(d.dropped.isEmpty)   // back on
    }
}

@Suite("Privacy: layout")
struct PrivacyLayoutTests {
    @Test func theLineGoesUnderEverythingAndOnlyOnce() {
        for canvas in [CanvasGeometry.defaultHover(), CanvasGeometry.defaultHoverMusic()] {
            let once = CanvasGeometry.addingPrivacyLine(to: canvas, customs: [])
            let line = once.placements.last!.frame(customs: [])
            #expect(canvas.placements.allSatisfy { !$0.frame(customs: []).intersects(line) })
            #expect(CanvasGeometry.addingPrivacyLine(to: once, customs: []) == once)
        }
    }

    @Test func theMarkSitsBesideTheCameraAndPastTheMusicControls() {
        let camera = CanvasGeometry.camera(notch, physical: true)!
        let alone = CanvasGeometry.addingPrivacyMark(to: [], notch: notch, physical: true, customs: [])
        #expect(alone.count == 1 && alone[0].frame(customs: []).minX >= camera.maxX)
        let next = Placement(item: .part(.next), x: 150, y: 16)
        let both = CanvasGeometry.addingPrivacyMark(to: [next], notch: notch, physical: true, customs: [])
        #expect(both.count == 2 && !both[1].frame(customs: []).intersects(next.frame(customs: [])))
        #expect(CanvasGeometry.addingPrivacyMark(to: both, notch: notch, physical: true, customs: []) == both)
    }
}

import AppKit
import CoreAudio
import CoreMediaIO
import Foundation
import SystemConfiguration

/// What is using the microphone, camera and screen right now, and which protections are on.
///
/// The microphone, camera and network report changes themselves, so nothing is polled for them
/// beyond a slow re-read in case an event is missed. Screen capture has no event; it rides on
/// QuietWatch's existing three-second check. Protections are read on launch, when something
/// shows them, and every 15 minutes. Nothing is written to disk or sent anywhere.
final class PrivacyMonitor: ObservableObject {
    static let shared = PrivacyMonitor()

    @Published private(set) var snapshot = PrivacySnapshot()
    @Published private(set) var findings: [PrivacyCheck: PrivacyFinding] = [:]
    @Published private(set) var drops = PrivacyDrops()
    /// The last time each was used since Perch started, kept in memory only.
    @Published private(set) var lastUse: [PrivacySignal: (names: String, ended: Date)] = [:]

    /// Something the closed island should mark.
    var notable: Bool { !snapshot.active.isEmpty || !drops.dropped.isEmpty }

    private let queue = DispatchQueue(label: "perch.privacy", qos: .utility)
    private var started = false
    private var timer: Timer?
    private var ticks = 0
    private var checkedAt = Date.distantPast
    private var networkStore: SCDynamicStore?

    // Touched only on `queue`.
    private var refreshPending = false
    private var watchedAudio: Set<AudioObjectID> = []
    private var watchedCameras: Set<CMIOObjectID> = []

    private init() {}

    func start() {
        guard !started else { return }
        started = true
        queue.async { [self] in
            listenAudio(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyProcessObjectList)
            listenAudio(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDevices)
            listenCamera(CMIOObjectID(kCMIOObjectSystemObject), CMIOObjectPropertySelector(kCMIOHardwarePropertyDevices))
            readSignals()
        }
        watchNetwork()
        checkProtections()
        let t = Timer(timeInterval: 900, repeats: true) { [weak self] _ in self?.checkProtections() }
        t.tolerance = 180
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    /// A view showing any of this appeared: make sure it's current.
    func attach() {
        scheduleRead()
        if Date().timeIntervalSince(checkedAt) > 60 { checkProtections() }
    }

    func acknowledgeDrops() {
        if !drops.dropped.isEmpty { drops.acknowledge() }
    }

    /// QuietWatch's three-second tick. Every fifth one also re-reads the microphone and camera.
    func tick() {
        setUse(.screen, QuietWatch.screenIsBeingCaptured() ? .inUse([]) : .idle)
        ticks += 1
        if ticks % 5 == 0 { scheduleRead() }
    }

    // MARK: microphone and camera

    /// Events come in bursts (a call opens several streams at once), so one read covers them.
    private func scheduleRead() {
        queue.async { [self] in
            guard !refreshPending else { return }
            refreshPending = true
            queue.asyncAfter(deadline: .now() + 0.15) { [self] in
                refreshPending = false
                readSignals()
            }
        }
    }

    private func readSignals() {
        let microphone = readMicrophone()
        let camera = readCamera()
        DispatchQueue.main.async { [self] in
            setUse(.microphone, Self.withoutVisualizer(microphone))
            setUse(.camera, camera)
        }
    }

    private func setUse(_ signal: PrivacySignal, _ use: PrivacyUse) {
        let old = snapshot[signal]
        guard old != use else { return }
        if old.isActive, !use.isActive { lastUse[signal] = (PrivacySnapshot.names(old), Date()) }
        snapshot[signal] = use
    }

    /// The live visualizer reads what the Mac plays through an input stream, which looks like
    /// a microphone here. Perch is listed whenever it could really be listening.
    private static func withoutVisualizer(_ use: PrivacyUse) -> PrivacyUse {
        guard case .inUse(let names) = use, AudioSpectrum.shared.isRunning,
              VoiceService.shared.phase.isIdle else { return use }
        let others = names.filter { $0 != Brand.name }
        return others.isEmpty ? .idle : .inUse(others)
    }

    private func readMicrophone() -> PrivacyUse {
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard let processes = Self.audioList(system, kAudioHardwarePropertyProcessObjectList) else { return .unknown }
        let devices = Self.audioList(system, kAudioHardwarePropertyDevices) ?? []
        // Gone processes and devices take their listeners with them.
        watchedAudio.formIntersection(processes + devices)
        for p in processes where watchedAudio.insert(p).inserted { listenAudio(p, kAudioProcessPropertyIsRunningInput) }
        for d in devices where watchedAudio.insert(d).inserted { listenAudio(d, kAudioDevicePropertyDeviceIsRunningSomewhere) }

        var names: [String] = []
        for p in processes {
            guard Self.audioValue(p, kAudioProcessPropertyIsRunningInput, UInt32(0)) ?? 0 != 0 else { continue }
            let name = Self.audioValue(p, kAudioProcessPropertyPID, pid_t(-1)).flatMap(Self.appName(pid:)) ?? "Unknown app"
            if !names.contains(name) { names.append(name) }
        }
        return names.isEmpty ? .idle : .inUse(names.sorted())
    }

    private func readCamera() -> PrivacyUse {
        guard let devices = Self.cameraDevices() else { return .unknown }
        watchedCameras.formIntersection(devices)
        let running = CMIOObjectPropertySelector(kCMIODevicePropertyDeviceIsRunningSomewhere)
        for d in devices where watchedCameras.insert(d).inserted { listenCamera(d, running) }

        let states = devices.map { Self.cameraIsRunning($0) }
        if states.contains(true) { return .inUse([]) }   // macOS doesn't say which app
        return states.contains(nil) ? .unknown : .idle
    }

    // MARK: who

    private typealias ResponsibleFn = @convention(c) (pid_t) -> pid_t
    /// Safari's and other web views' audio runs in a shared macOS helper; this says which app
    /// it works for. Private, looked up at runtime; without it the helper's own name is shown.
    private static let responsible: ResponsibleFn? = {
        guard let sym = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_get_pid_responsible_for_pid") else { return nil }
        return unsafeBitCast(sym, to: ResponsibleFn.self)
    }()
    static var responsibleAppAvailable: Bool { responsible != nil }

    private static func appName(pid: pid_t) -> String? {
        guard pid > 0 else { return nil }
        if pid == getpid() { return Brand.name }
        let owner = responsible.map { $0(pid) } ?? pid
        for candidate in [owner, pid] where candidate > 0 {
            guard let path = executablePath(candidate) else { continue }
            if let app = VitalsEngine.appBundlePath(forExecutable: path) {
                return FileManager.default.displayName(atPath: app).replacingOccurrences(of: ".app", with: "")
            }
        }
        return executablePath(pid).map { ($0 as NSString).lastPathComponent }
    }

    private static func executablePath(_ pid: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: 4096)
        return proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 ? String(cString: buffer) : nil
    }

    // MARK: CoreAudio

    private static func audioAddress(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal,
                                   mElement: kAudioObjectPropertyElementMain)
    }

    private static func audioList(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> [AudioObjectID]? {
        var address = audioAddress(selector)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(object, &address, 0, nil, &size) == noErr else { return nil }
        guard size > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &ids) == noErr else { return nil }
        return Array(ids.prefix(Int(size) / MemoryLayout<AudioObjectID>.size))
    }

    private static func audioValue<T: BitwiseCopyable>(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, _ initial: T) -> T? {
        var address = audioAddress(selector)
        var value = initial
        var size = UInt32(MemoryLayout<T>.size)
        return AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr ? value : nil
    }

    private func listenAudio(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) {
        var address = Self.audioAddress(selector)
        AudioObjectAddPropertyListenerBlock(object, &address, queue) { [weak self] _, _ in self?.scheduleRead() }
    }

    // MARK: CoreMediaIO

    private static func cameraAddress(_ selector: CMIOObjectPropertySelector) -> CMIOObjectPropertyAddress {
        CMIOObjectPropertyAddress(mSelector: selector,
                                  mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
                                  mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain))
    }

    private static func cameraDevices() -> [CMIOObjectID]? {
        var address = cameraAddress(CMIOObjectPropertySelector(kCMIOHardwarePropertyDevices))
        let system = CMIOObjectID(kCMIOObjectSystemObject)
        var size: UInt32 = 0, used: UInt32 = 0
        guard CMIOObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr else { return nil }
        guard size > 0 else { return [] }
        var ids = [CMIOObjectID](repeating: 0, count: Int(size) / MemoryLayout<CMIOObjectID>.size)
        guard CMIOObjectGetPropertyData(system, &address, 0, nil, size, &used, &ids) == noErr else { return nil }
        return Array(ids.prefix(Int(used) / MemoryLayout<CMIOObjectID>.size))
    }

    private static func cameraIsRunning(_ device: CMIOObjectID) -> Bool? {
        var address = cameraAddress(CMIOObjectPropertySelector(kCMIODevicePropertyDeviceIsRunningSomewhere))
        var value: UInt32 = 0, used: UInt32 = 0
        let size = UInt32(MemoryLayout<UInt32>.size)
        guard CMIOObjectGetPropertyData(device, &address, 0, nil, size, &used, &value) == noErr else { return nil }
        return value != 0
    }

    private func listenCamera(_ object: CMIOObjectID, _ selector: CMIOObjectPropertySelector) {
        var address = Self.cameraAddress(selector)
        CMIOObjectAddPropertyListenerBlock(object, &address, queue) { [weak self] _, _ in self?.scheduleRead() }
    }

    // MARK: protections

    /// A VPN connecting or dropping changes the Mac's main route; re-check once it settles.
    private func watchNetwork() {
        var context = SCDynamicStoreContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
                                            retain: nil, release: nil, copyDescription: nil)
        let changed: SCDynamicStoreCallBack = { _, _, info in
            guard let info else { return }
            let monitor = Unmanaged<PrivacyMonitor>.fromOpaque(info).takeUnretainedValue()   // a singleton: never freed
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { monitor.checkNetwork() }
        }
        guard let store = SCDynamicStoreCreate(nil, "Perch" as CFString, changed, &context) else { return }
        let keys = ["State:/Network/Global/IPv4", "State:/Network/Global/DNS"] as CFArray
        SCDynamicStoreSetNotificationKeys(store, keys, nil)
        SCDynamicStoreSetDispatchQueue(store, .main)
        networkStore = store
    }

    private func checkNetwork() {
        queue.async { [self] in
            let network = readNetwork()
            DispatchQueue.main.async { [self] in apply(findings.merging(network) { $1 }) }
        }
    }

    func checkProtections() {
        checkedAt = Date()
        queue.async { [self] in
            let firewall = "/usr/libexec/ApplicationFirewall/socketfilterfw"
            let services = Self.run("/bin/launchctl", ["print-disabled", "system"])
            var found = readNetwork()
            found[.fileVault] = PrivacyParse.fileVault(Self.run("/usr/bin/fdesetup", ["status"]))
            found[.firewall] = PrivacyParse.firewall(Self.run(firewall, ["--getglobalstate"]))
            found[.stealth] = PrivacyParse.stealth(Self.run(firewall, ["--getstealthmode"]))
            found[.gatekeeper] = PrivacyParse.gatekeeper(Self.run("/usr/sbin/spctl", ["--status"]))
            found[.integrity] = PrivacyParse.integrity(Self.run("/usr/bin/csrutil", ["status"]))
            found[.networkExtension] = PrivacyParse.networkExtensions(Self.run("/usr/bin/systemextensionsctl", ["list"]))
            for (check, label) in [(PrivacyCheck.remoteLogin, "com.openssh.sshd"), (.screenSharing, "com.apple.screensharing")] {
                found[check] = PrivacyParse.service(label, in: services,
                                                    loaded: Self.run("/bin/launchctl", ["print", "system/\(label)"]))
            }
            found[.siri] = PrivacyParse.choice(Self.preference("Assistant Enabled", in: "com.apple.assistant.support"))
            found[.ads] = PrivacyParse.choice(Self.preference("allowApplePersonalizedAdvertising", in: "com.apple.AdLib"))
            DispatchQueue.main.async { [self] in apply(found) }
        }
    }

    private func apply(_ new: [PrivacyCheck: PrivacyFinding]) {
        if findings != new { findings = new }
        var next = drops
        next.update(new)
        if next != drops { drops = next }
    }

    private func readNetwork() -> [PrivacyCheck: PrivacyFinding] {
        func value(_ key: String) -> [String: Any]? {
            SCDynamicStoreCopyValue(nil, key as CFString) as? [String: Any]
        }
        let interface = value("State:/Network/Global/IPv4")?["PrimaryInterface"] as? String
            ?? value("State:/Network/Global/IPv6")?["PrimaryInterface"] as? String
        let servers = value("State:/Network/Global/DNS")?["ServerAddresses"] as? [String] ?? []
        return [.vpn: PrivacyParse.vpn(primaryInterface: interface), .dns: PrivacyParse.dns(servers)]
    }

    private static func preference(_ key: String, in domain: String) -> Bool? {
        CFPreferencesCopyAppValue(key as CFString, domain as CFString) as? Bool
    }

    private static func run(_ tool: String, _ args: [String]) -> String? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe   // spctl answers here when Gatekeeper is off
        do { try p.run() } catch { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        try? pipe.fileHandleForReading.close()
        return String(data: data, encoding: .utf8)
    }
}

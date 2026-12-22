import Foundation
import SwiftUI
import ServiceManagement
import CoreGraphics
import os
import S98Kit

let log = Logger(subsystem: "dev.ijlalahmad.kludgesmith", category: "app")

/// One connected keyboard and what we know about it.
@MainActor
@Observable
final class Keyboard: Identifiable {
    let device: S98Device
    var info: DeviceInfo?
    var profile: Profile?
    var lastClockSync: Date?
    var error: String?
    /// When `profile` was last read from or written to the keyboard.
    var profileFetchedAt: Date?
    /// The colour table this keyboard last received (nil = not sent this session).
    var sentEffectColors: EffectColorTable?

    nonisolated var id: UInt64 { device.id }
    var model: S98Model { device.model }
    var name: String { model.name }
    var port: String { device.transport.portDescription }
    var isReady: Bool { info != nil && profile != nil }

    init(_ device: S98Device) { self.device = device }
}

@MainActor
@Observable
final class AppModel {
    // MARK: State

    let hub = S98Hub()
    private let stats = SystemStats()
    private let wireless = WirelessWatcher()
    /// Name of an S98 connected over Bluetooth (keystrokes only: no settings channel there).
    var wirelessName: String?

    var keyboards: [Keyboard] = []
    var selectedID: UInt64?
    /// Keyboards are plugged in but macOS refuses to open them.
    var permissionNeeded = false
    /// Access was granted while running but macOS still refuses: a relaunch is required.
    var relaunchSuggested = false

    var config: Config = ConfigStore.load() {
        didSet {
            guard config != oldValue else { return }
            ConfigStore.save(config)
            if music.running, config.music.source != oldValue.music.source || config.music.mics != oldValue.music.mics {
                startMusic()            // capture devices changed: restart
            } else if config.music != oldValue.music || config.colorCorrection != oldValue.colorCorrection {
                syncMusicTargets()
            }
        }
    }

    let music = MusicEngine()

    var activity: String?
    var banner: Banner?
    var screenProgress: Double?
    var launchAtLogin = SMAppService.mainApp.status == .enabled
    /// Developer snapshots: never write anything to a keyboard.
    var readOnly = false

    struct Banner: Identifiable, Equatable {
        enum Kind { case success, error, info }
        let id = UUID()
        let kind: Kind
        let text: String
    }

    var selected: Keyboard? { keyboards.first { $0.id == selectedID } ?? keyboards.first }
    var isConnected: Bool { selected != nil }
    var profile: Profile? { selected?.profile }
    var info: DeviceInfo? { selected?.info }
    var lastClockSync: Date? { keyboards.compactMap(\.lastClockSync).max() }
    var selectedVerified: Bool { selected?.model.verified ?? false }

    /// Frames of what's on the keyboard screen now (from the last successful upload).
    var screenPreview: [CGImage] = []
    var screenPreviewMs = 200

    init() {
        // One-time migration: the first versions stored a flat per-key design.
        if config.layers == nil { config.layers = LayerStack.from(config.perKey) }
        // Screen modes arrived later: infer the active one from what was last uploaded.
        if config.screenMode == nil {
            let t = config.screenTitle
            if t == nil || t == "Daily card" { config.screenMode = config.dateCard.enabled ? .card : .library }
            else if ArtLibrary.all.contains(where: { $0.title == t }) { config.screenMode = .library }
            else { config.screenMode = .custom }
        }
        if let src = ScreenImage.load(ConfigStore.screenPreviewURL) {
            screenPreview = src.frames
            screenPreviewMs = max(100, src.durationsMs.first ?? 200)
        }
    }

    private func rememberScreen(_ images: [CGImage], ms: Int, title: String) {
        guard !images.isEmpty else { return }
        screenPreview = images
        screenPreviewMs = max(100, ms)
        config.screenTitle = title
        config.screenUploadedAt = Date()
        let url = ConfigStore.screenPreviewURL
        Task.detached(priority: .utility) { _ = ArtRenderer.exportGIF(images, msPerFrame: ms, to: url) }
    }

    private var clockTimer: Timer?
    private var volumeTimer: Timer?
    private var permissionTimer: Timer?
    private var lastVolume: Int?
    private var lightingWrite: Task<Void, Never>?
    private var pendingChanges: [(inout Profile) -> Void] = []
    private var screenTask: Task<Void, Never>?
    /// An upload cut short because the keyboard went away; resumed when it is back on USB.
    private var interruptedUpload: PendingUpload?
    /// A scheduled card upload is waiting for the keyboard to wake (lights asleep).
    private var waitingForWake = false

    private struct PendingUpload {
        let frames: [[UInt8]], delayMs: Int, label: String, preview: [CGImage], previewMs: Int
        let onSuccess: (() -> Void)?
    }
    private var activityToken: NSObjectProtocol?
    private var started = false

    // MARK: Lifecycle

    func start() {
        guard !started else { return }
        started = true
        StallWatchdog.shared.start()
        hub.onChange = { [weak self] in Task { @MainActor in self?.hubChanged() } }
        hub.start()
        wireless.onChange = { [weak self] in Task { @MainActor in self?.wirelessName = self?.wireless.connectedName } }
        wireless.start()
        // Keep the clock ticking while the app sits in the background (no App Nap).
        activityToken = ProcessInfo.processInfo.beginActivity(options: [.userInitiatedAllowingIdleSystemSleep],
                                                             reason: "Keyboard clock sync")
        scheduleClock()
        volumeTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.volumeTick() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in await self?.syncClockAll() }
        }
    }

    private func hubChanged() {
        let conns = hub.connections
        // Drop unplugged keyboards, add new ones.
        keyboards.removeAll { kb in !conns.contains { $0.id == kb.id } }
        for c in conns where !keyboards.contains(where: { $0.id == c.id }) {
            let kb = Keyboard(S98Device(c))
            keyboards.append(kb)
            log.info("keyboard attached: \(kb.name, privacy: .public) \(kb.port, privacy: .public)")
            Task { await self.prepare(kb) }
        }
        keyboards.sort { $0.device.transport.locationID < $1.device.transport.locationID }
        if selectedID == nil || !keyboards.contains(where: { $0.id == selectedID }) {
            selectedID = (keyboards.first { $0.device.transport.locationID == config.lastSelectedLocation } ?? keyboards.first)?.id
        }
        if keyboards.isEmpty { screenTask?.cancel(); stopMusic() } else { syncMusicTargets() }

        let blocked = !hub.blocked.isEmpty
        if blocked && !permissionNeeded {
            log.info("keyboard blocked by macOS privacy (Input Monitoring)")
            S98Hub.requestAccess()
            watchPermission()
        }
        permissionNeeded = blocked
        if !blocked { relaunchSuggested = false; permissionTimer?.invalidate() }
    }

    private func watchPermission() {
        permissionTimer?.invalidate()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.permissionNeeded, S98Hub.accessGranted else { return }
                self.hub.retryBlocked()
                // Granted, yet macOS still refuses: it only applies after a relaunch.
                if !self.hub.blocked.isEmpty { self.relaunchSuggested = true }
            }
        }
    }

    func select(_ kb: Keyboard) {
        selectedID = kb.id
        config.lastSelectedLocation = kb.device.transport.locationID
    }

    private func prepare(_ kb: Keyboard) async {
        do {
            kb.info = try await kb.device.info()
            kb.profile = try await kb.device.profile()
            kb.profileFetchedAt = Date()
            kb.error = nil
            log.info("\(kb.name, privacy: .public) firmware \(kb.info?.firmware ?? "?", privacy: .public)")
            await syncClock(kb)
            if let pending = interruptedUpload {
                // The cable came out during an upload: finish it now that the keyboard is back.
                interruptedUpload = nil
                uploadScreen(frames: pending.frames, delayMs: pending.delayMs, label: pending.label,
                             preview: pending.preview, previewMs: pending.previewMs, onSuccess: pending.onSuccess)
            } else {
                await screenScheduleIfNeeded()
            }
            if screenPreview.isEmpty, config.dateCard.lastUploadedAt != nil {
                await refreshWeather()
                let imgs = DailyCardRenderer.frames(config.dateCard, data: cardData())
                rememberScreen(imgs, ms: imgs.count > 1 ? DailyCardRenderer.frameMs : 1000, title: "Daily card")
                config.screenUploadedAt = config.dateCard.lastUploadedAt
            }
        } catch {
            kb.error = error.localizedDescription
            show(error)
        }
    }

    func refresh() async {
        guard let kb = selected else { return }
        await prepare(kb)
    }

    func openPrivacySettings() {
        S98Hub.requestAccess()
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!)
    }

    func relaunch() {
        let path = Bundle.main.bundlePath
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", "sleep 0.7; /usr/bin/open \"\(path)\""]
        try? p.run()
        NSApp.terminate(nil)
    }

    // MARK: Feedback

    func show(_ error: Error) {
        log.error("\(error.localizedDescription, privacy: .public)")
        banner = Banner(kind: .error, text: error.localizedDescription)
    }

    func notify(_ text: String) { banner = Banner(kind: .success, text: text) }

    private func perform(_ label: String, success: String? = nil, _ work: (Keyboard) async throws -> Void) async {
        guard !readOnly else { return }
        guard let kb = selected else { show(S98Error.notConnected); return }
        activity = label
        defer { activity = nil }
        do {
            try await work(kb)
            if let success { notify(success) }
        } catch {
            show(error)
        }
    }

    // MARK: Lighting

    /// Update the local profile and push it shortly after the last change. Sliders send many
    /// updates, and each write lands in the keyboard's flash, so they are coalesced.
    func editLighting(_ change: @escaping (inout Profile) -> Void) {
        guard let kb = selected, var p = kb.profile else { return }
        change(&p)
        kb.profile = p
        pendingChanges.append(change)
        lightingWrite?.cancel()
        lightingWrite = Task {
            // Short pause so a burst of clicks/drags becomes one write.
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled else { return }
            let changes = pendingChanges
            pendingChanges.removeAll()
            let colours = LEDColor.corrected(config.effectColors, enabled: config.colorCorrection)
            let sendColours = colours != kb.sentEffectColors
            await perform("Applying…") { kb in
                // Read-modify-write. Re-read only if our copy is a few seconds old: Fn shortcuts on
                // the keyboard may have changed other fields meanwhile.
                var base: Profile
                if let cached = kb.profile, let at = kb.profileFetchedAt, Date().timeIntervalSince(at) < 4 {
                    base = cached
                    // `cached` already contains the local edits; reapplying them is harmless.
                } else {
                    base = try await kb.device.profile()
                }
                for c in changes { c(&base) }
                if sendColours {
                    try await kb.device.write(effectColors: colours, profile: base)
                    kb.sentEffectColors = colours
                } else {
                    try await kb.device.write(profile: base)
                }
                kb.profile = base
                kb.profileFetchedAt = Date()
            }
        }
    }

    func setEffect(_ e: LightingEffect) {
        if e == .custom {
            Task { await applyPerKey() }
        } else {
            editLighting { $0.effect = e }
        }
    }

    func setEffectColour(_ c: RGB, slot: Int, for e: LightingEffect) {
        guard config.effectColors[e, slot] != c || profile?.colourSlot(for: e) != slot else { return }
        config.effectColors[e, slot] = c
        editLighting { $0.setColourSlot(slot, for: e) }
    }

    // MARK: Per-key

    /// The layered design (created from the old flat design the first time).
    var layerStack: LayerStack {
        get { config.layers ?? LayerStack() }
        set {
            config.layers = newValue
            config.perKey = newValue.flatten()
        }
    }

    func applyPerKey() async {
        let colours = LEDColor.corrected(config.perKey, enabled: config.colorCorrection)
        await perform("Writing per-key colours…", success: "Per-key colours applied") { kb in
            try await kb.device.write(perKey: colours)
            var fresh = try await kb.device.profile()
            fresh.effect = .custom
            if fresh.brightness(for: .custom) == 0 { fresh.setBrightness(5, for: .custom) }
            try await kb.device.write(profile: fresh)
            kb.profile = fresh
        }
    }

    // MARK: Key map

    func writeKeymap(_ table: KeyTable, _ layer: KeyLayer) async {
        let m = config.matrix(table, layer)
        await perform("Writing \(table.name) \(layer.name) layer…", success: "\(table.name) \(layer.name) layer saved to the keyboard") { kb in
            try await kb.device.write(keymatrix: m, table: table, layer: layer)
        }
    }

    func resetKeymap(_ table: KeyTable, _ layer: KeyLayer) async {
        config.keymaps[Config.key(table, layer)] = nil
        await writeKeymap(table, layer)
    }

    // MARK: Device settings

    func factoryReset() async {
        await perform("Factory reset…", success: "Keyboard reset to factory settings") { kb in
            try await kb.device.factoryReset()
            config.keymaps = [:]
            try await Task.sleep(for: .seconds(1.5))
            kb.profile = try await kb.device.profile()
        }
    }

    func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            show(error)
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    // MARK: Music sync

    var verifiedDevices: [S98Device] { keyboards.filter { $0.model.verified }.map(\.device) }

    func startMusic() {
        guard !readOnly else { return }
        music.start(settings: config.music, devices: verifiedDevices, correction: config.colorCorrection)
        if let e = music.error { banner = Banner(kind: .error, text: e) }
    }

    func stopMusic() { if music.running { music.stop() } }

    func toggleMusic() { music.running ? stopMusic() : startMusic() }

    /// Restart capture if the audio source changed; otherwise just hand the engine new settings.
    private func syncMusicTargets() {
        guard music.running else { return }
        music.update(settings: config.music, devices: verifiedDevices, correction: config.colorCorrection)
    }

    func setMusicSource(_ s: AudioCapture.Source) { config.music.source = s }

    // MARK: Clock

    /// The keyboard keeps time on its own, so one sync per minute, on the minute, is plenty:
    /// it corrects drift and makes the 12-hour wrap (12:59 → 1:00) land at the right moment.
    /// (The vendor app sends this packet every second.)
    func scheduleClock() {
        clockTimer?.invalidate()
        let now = Date()
        let next = Calendar.current.nextDate(after: now, matching: DateComponents(second: 0), matchingPolicy: .nextTime) ?? now.addingTimeInterval(60)
        let timer = Timer(fire: next.addingTimeInterval(0.15), interval: 0, repeats: false) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if self.config.clockSync { await self.syncClockAll() }
                await self.refreshProfilesQuietly()
                await self.screenScheduleIfNeeded()
                self.scheduleClock()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        clockTimer = timer
    }

    /// Pick up changes made with Fn shortcuts on the keyboard itself (read-only, skipped while busy).
    private func refreshProfilesQuietly() async {
        guard pendingChanges.isEmpty, activity == nil, screenProgress == nil else { return }
        for kb in keyboards {
            if let p = try? await kb.device.profile() { kb.profile = p; kb.profileFetchedAt = Date() }
        }
    }

    /// Volume is read locally every 2 s; the keyboard only hears about it when it changes.
    private func volumeTick() {
        if waitingForWake, keyIdleSeconds < 4 {
            // A key was pressed: the keyboard's lights and screen are back on.
            waitingForWake = false
            Task { await screenScheduleIfNeeded() }
        }
        guard config.clockSync, config.sendVolume, !keyboards.isEmpty else { return }
        let v = stats.volume()
        defer { lastVolume = v }
        if let last = lastVolume, last != v { Task { await syncClockAll() } }
    }

    /// Hour as it will appear on the screen.
    func displayHour(_ h: Int) -> Int { config.twelveHour ? (h % 12 == 0 ? 12 : h % 12) : h }

    private func clockPacket() -> [UInt8] {
        let c = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second, .weekday], from: Date())
        return S98Protocol.systemInfo(
            year: c.year!, month: c.month!, day: c.day!, hour: displayHour(c.hour!), minute: c.minute!,
            second: c.second!, weekday: (c.weekday! - 1) % 7,
            volume: config.sendVolume ? stats.volume() : 0,
            cpu: config.sendStats ? stats.cpu() : 0,
            memory: config.sendStats ? stats.memory() : 0)
    }

    func syncClockAll(manual: Bool = false) async {
        for kb in keyboards { await syncClock(kb, manual: manual) }
    }

    func syncClock(_ kb: Keyboard, manual: Bool = false) async {
        guard !readOnly else { return }
        // Don't interleave with a screen upload on the same keyboard.
        guard screenProgress == nil || kb.id != selectedID else { return }
        do {
            try await kb.device.sendSystemInfo(clockPacket())
            kb.lastClockSync = Date()
            if manual { notify("Clock synced") }
        } catch {
            if manual { show(error) }
        }
    }

    // MARK: Screen

    var isUploading: Bool { screenProgress != nil }

    func uploadScreen(frames: [[UInt8]], delayMs: Int, label: String, preview: [CGImage] = [], previewMs: Int = 200,
                      onSuccess: (() -> Void)? = nil) {
        guard !readOnly, let kb = selected, screenTask == nil else { return }
        screenProgress = 0
        screenTask = Task {
            defer { screenProgress = nil; screenTask = nil }
            do {
                try await kb.device.uploadScreen(frames: frames, delayMs: delayMs) { p in
                    Task { @MainActor in if self.screenProgress != nil { self.screenProgress = p } }
                }
                onSuccess?()
                rememberScreen(preview, ms: previewMs, title: label)
                notify("\(label) uploaded. The keyboard may show “loading” for a moment.")
            } catch {
                if !keyboards.contains(where: { $0.id == kb.id }) {
                    // Unplugged (or switched to wireless) mid-upload. The screen may show a partial
                    // image until a full upload lands; redo it as soon as the keyboard is back on USB.
                    interruptedUpload = PendingUpload(frames: frames, delayMs: delayMs, label: label, preview: preview,
                                                      previewMs: previewMs, onSuccess: onSuccess)
                    banner = Banner(kind: .info, text: "\(label) upload was interrupted. It will finish when the keyboard is back on USB.")
                } else if error is CancellationError || (error as? S98Error).map({ if case .cancelled = $0 { true } else { false } }) == true {
                    notify("Upload cancelled")
                } else {
                    show(error)
                }
            }
        }
    }

    /// Upload again whatever should be on the screen (fixes a glitched or half-written image).
    /// The daily card is redrawn so its date and weather are current.
    func resendScreen() {
        guard isConnected, !isUploading else { return }
        if config.screenTitle == "Daily card" {
            Task { await uploadDateCard() }
            return
        }
        let frames = screenPreview.compactMap(ScreenImage.rgb565)
        guard !frames.isEmpty else { return }
        let delay = frames.count > 1 ? ScreenImage.delay(forFrameMs: screenPreviewMs) : 0
        uploadScreen(frames: frames, delayMs: delay, label: config.screenTitle ?? "Screen image",
                     preview: screenPreview, previewMs: screenPreviewMs)
    }

    /// Seconds since the last key press on any keyboard (no keystroke content is read).
    private var keyIdleSeconds: Double {
        CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: .keyDown)
    }

    /// The keyboard has probably turned its lights and screen off (idle longer than its light-sleep time).
    var keyboardLikelyAsleep: Bool {
        guard let minutes = selected?.profile?.sleepMinutes, minutes > 0 else { return false }
        return keyIdleSeconds > minutes * 60
    }

    func cancelUpload() { screenTask?.cancel() }

    // MARK: Daily card

    var weather: WeatherSnapshot?
    var weatherError: String?

    func cardData(_ date: Date = Date()) -> DailyCardData {
        let c = config.dateCard
        let w = (weather?.placeID == c.place?.id && weather?.fahrenheit == c.fahrenheit) ? weather : nil
        return DailyCardData(date: date, weather: w, placeName: c.place?.name, twelveHour: config.twelveHour)
    }

    /// Fetch weather for the card's city when it's missing or older than 30 minutes.
    func refreshWeather(force: Bool = false) async {
        guard let place = config.dateCard.place else { weather = nil; return }
        let f = config.dateCard.fahrenheit
        if !force, let w = weather, w.placeID == place.id, w.fahrenheit == f, Date().timeIntervalSince(w.fetchedAt) < 1800 { return }
        do {
            weather = try await WeatherService.forecast(for: place, fahrenheit: f)
            weatherError = nil
        } catch {
            weatherError = error.localizedDescription
        }
    }

    /// Upload the card when it's due (once a day by default, gentle on the keyboard's flash).
    func dailyDateCardIfNeeded() async {
        let c = config.dateCard
        guard !readOnly, screenMode == .card, c.enabled, isConnected, !isUploading else { return }
        let now = Date()
        // Files from the first version only recorded the day.
        if c.lastUploadedAt == nil, let day = c.lastUploadedDay {
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
            if day == f.string(from: now) { return }
        }
        if let last = c.lastUploadedAt {
            let sameDay = Calendar.current.isDate(last, inSameDayAs: now)
            if c.refresh == .daily ? sameDay : (sameDay && now.timeIntervalSince(last) < c.refresh.interval) { return }
        }
        // Due, but the keyboard's lights and screen are asleep: wait for the next key press instead
        // of writing to a sleeping screen.
        if keyboardLikelyAsleep { waitingForWake = true; return }
        await uploadDateCard()
    }

    func uploadDateCard() async {
        await refreshWeather()
        let images = DailyCardRenderer.frames(config.dateCard, data: cardData())
        let frames = images.compactMap(ScreenImage.rgb565)
        guard !frames.isEmpty else { return }
        let delay = frames.count > 1 ? ScreenImage.delay(forFrameMs: DailyCardRenderer.frameMs) : 0
        uploadScreen(frames: frames, delayMs: delay, label: "Daily card", preview: images,
                     previewMs: frames.count > 1 ? DailyCardRenderer.frameMs : 1000) { [weak self] in
            self?.config.dateCard.lastUploadedAt = Date()
            self?.config.screenMode = .card
        }
    }

    // MARK: Screen modes and rotation

    /// The active screen mode (only its automatic updates run).
    var screenMode: ScreenMode { config.screenMode ?? .card }

    /// Run the active mode's automatic update. Called every minute, when the keyboard is plugged in
    /// and when it wakes; does nothing while the keyboard is unplugged, so a due change just waits.
    func screenScheduleIfNeeded() async {
        switch screenMode {
        case .card: await dailyDateCardIfNeeded()
        case .rotation: await rotationIfNeeded()
        case .library, .custom: break
        }
    }

    /// When the rotation will show its next animation (nil = right away / nothing to rotate).
    var rotationNextChange: Date? {
        guard let last = config.rotation.lastChangedAt else { return nil }
        return config.rotation.interval.next(after: last)
    }

    private func rotationIfNeeded() async {
        let r = config.rotation
        guard !readOnly, screenMode == .rotation, isConnected, !isUploading, !r.items.isEmpty else { return }
        if let last = r.lastChangedAt, !r.interval.isDue(since: last) { return }
        if keyboardLikelyAsleep { waitingForWake = true; return }
        await showNextInRotation()
    }

    /// Upload the next animation of the rotation now (also used to start it). The rotation only
    /// advances, and becomes the active mode, once the upload has fully landed.
    func showNextInRotation() async {
        guard !readOnly, isConnected, !isUploading else { return }
        let valid = config.rotation.items.filter { id in ArtLibrary.all.contains { $0.id == id } }
        guard let pick = config.rotation.pickNext(valid: valid),
              let preset = ArtLibrary.all.first(where: { $0.id == pick.id }) else { return }
        let n = config.rotation.frames
        let result = await Task.detached(priority: .userInitiated) { ArtRenderer.frames(preset, count: n, scale: 1) }.value
        let data = result.images.compactMap(ScreenImage.rgb565)
        guard !data.isEmpty else { return }
        uploadScreen(frames: data, delayMs: data.count > 1 ? ScreenImage.delay(forFrameMs: result.msPerFrame) : 0,
                     label: preset.title, preview: result.images, previewMs: result.msPerFrame) { [weak self] in
            guard let self else { return }
            var after = pick.after
            after.items = self.config.rotation.items          // keep edits made during the upload
            after.order = self.config.rotation.order
            after.interval = self.config.rotation.interval
            after.frames = self.config.rotation.frames
            after.lastChangedAt = Date()
            self.config.rotation = after
            self.config.screenMode = .rotation
        }
    }

    /// Add or remove a library animation from the rotation.
    func toggleInRotation(_ id: String) {
        if let i = config.rotation.items.firstIndex(of: id) {
            config.rotation.items.remove(at: i)
            config.rotation.bag.removeAll { $0 == id }
        } else {
            config.rotation.items.append(id)
        }
    }
}

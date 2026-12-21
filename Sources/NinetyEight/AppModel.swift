import Foundation
import SwiftUI
import ServiceManagement
import os
import S98Kit

let log = Logger(subsystem: "com.ninetyeight.app", category: "app")

/// One connected keyboard and what we know about it.
@MainActor
@Observable
final class Keyboard: Identifiable {
    let device: S98Device
    var info: DeviceInfo?
    var profile: Profile?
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
        }
    }


    var activity: String?
    var banner: Banner?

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
    var selectedVerified: Bool { selected?.model.verified ?? false }


    init() {
        // One-time migration: the first versions stored a flat per-key design.
        if config.layers == nil { config.layers = LayerStack.from(config.perKey) }
    }


    private var permissionTimer: Timer?
    private var lightingWrite: Task<Void, Never>?
    private var pendingChanges: [(inout Profile) -> Void] = []
    private var started = false

    // MARK: Lifecycle

    func start() {
        guard !started else { return }
        started = true
        hub.onChange = { [weak self] in Task { @MainActor in self?.hubChanged() } }
        hub.start()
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

                await self.refreshProfilesQuietly()

    /// Pick up changes made with Fn shortcuts on the keyboard itself (read-only, skipped while busy).
    private func refreshProfilesQuietly() async {
        guard pendingChanges.isEmpty, activity == nil, screenProgress == nil else { return }
        for kb in keyboards {
            if let p = try? await kb.device.profile() { kb.profile = p; kb.profileFetchedAt = Date() }
        }
    }
}

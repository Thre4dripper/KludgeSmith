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


    init() {
    }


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
    }

    private func prepare(_ kb: Keyboard) async {
        do {
            kb.info = try await kb.device.info()
            kb.profile = try await kb.device.profile()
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

}

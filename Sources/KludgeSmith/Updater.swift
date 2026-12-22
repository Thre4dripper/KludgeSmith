import Foundation
import Observation
import Sparkle

/// In-app updates through Sparkle. The feed is `appcast.xml` on the latest GitHub release; Sparkle
/// downloads the new version, checks its EdDSA signature against the public key in Info.plist,
/// replaces the app and relaunches it.
@MainActor
@Observable
final class Updater {
    /// Updates need a packaged app with a feed and a public key; local and dev builds don't offer them.
    let available: Bool
    private(set) var canCheck = false
    var checksAutomatically = false {
        didSet {
            guard let controller, controller.updater.automaticallyChecksForUpdates != checksAutomatically else { return }
            controller.updater.automaticallyChecksForUpdates = checksAutomatically
        }
    }

    @ObservationIgnored private var controller: SPUStandardUpdaterController?
    @ObservationIgnored private var observation: NSKeyValueObservation?

    init() {
        let info = Bundle.main.infoDictionary ?? [:]
        let feed = info["SUFeedURL"] as? String ?? ""
        let key = info["SUPublicEDKey"] as? String ?? ""
        available = Bundle.main.bundleURL.pathExtension == "app" && !feed.isEmpty && !key.isEmpty && !DevFlags.active
        guard available else { return }
        let controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        self.controller = controller
        checksAutomatically = controller.updater.automaticallyChecksForUpdates
        observation = controller.updater.observe(\.canCheckForUpdates, options: [.initial, .new]) { [weak self] updater, _ in
            let can = updater.canCheckForUpdates
            Task { @MainActor in self?.canCheck = can }
        }
    }

    /// Shows Sparkle's window: "up to date", or the new version's notes with an Install button.
    func checkForUpdates() { controller?.checkForUpdates(nil) }

    var lastCheck: Date? { controller?.updater.lastUpdateCheckDate }
}

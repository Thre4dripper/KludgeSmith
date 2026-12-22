import Foundation
import IOKit
import IOKit.hid

/// A keyboard that's connected without its USB cable, so the app can say what needs the cable.
struct WirelessLink: Equatable {
    enum Kind { case bluetooth, dongle }
    let kind: Kind
    let name: String

    /// "Bluetooth" or "the 2.4 GHz dongle", for sentences like "connected over …".
    var via: String { kind == .bluetooth ? "Bluetooth" : "the 2.4 GHz dongle" }
}

/// Notices an S98 connected wirelessly. Neither link has the S98's settings channel (feature report 9):
/// - Bluetooth: the firmware exposes keyboard, media and mouse reports only, with no feature reports.
/// - The 2.4 GHz dongle (Sinowealth, USB 258a:0150): its vendor interface has feature reports 5, 6 and 10 but
///   no report 9. Reports 5 and 6 are the legacy Sinowealth commands reported to brick keyboards, so the app
///   never sends anything to the dongle.
/// So the app can't change anything over either; it only tells the user what needs the cable.
/// Devices are never opened: matching notifications are enough to see them come and go.
final class WirelessWatcher: @unchecked Sendable {
    /// The 2.4 GHz receiver the S98 ships with. It can't tell which keyboard is paired with it.
    static let dongleVendorID = 0x258A, dongleProductID = 0x0150

    private let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
    private var links: [UInt64: WirelessLink] = [:]          // registry ID → link
    var onChange: (() -> Void)?

    /// The wireless keyboard to mention, if any (Bluetooth first: it names the model).
    var connected: WirelessLink? {
        links.values.sorted { ($0.kind == .bluetooth ? 0 : 1, $0.name) < ($1.kind == .bluetooth ? 0 : 1, $1.name) }.first
    }

    func start() {
        let match: [String: Any] = [kIOHIDPrimaryUsagePageKey: 1, kIOHIDPrimaryUsageKey: 6]   // keyboards
        IOHIDManagerSetDeviceMatching(manager, match as CFDictionary)
        let ctx = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(manager, { ctx, _, _, dev in
            guard let ctx else { return }
            Unmanaged<WirelessWatcher>.fromOpaque(ctx).takeUnretainedValue().update(dev, present: true)
        }, ctx)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, { ctx, _, _, dev in
            guard let ctx else { return }
            Unmanaged<WirelessWatcher>.fromOpaque(ctx).takeUnretainedValue().update(dev, present: false)
        }, ctx)
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
    }

    private func update(_ dev: IOHIDDevice, present: Bool) {
        var id: UInt64 = 0
        IORegistryEntryGetRegistryEntryID(IOHIDDeviceGetService(dev), &id)
        if !present {
            if links.removeValue(forKey: id) != nil { onChange?() }
            return
        }
        let transport = IOHIDDeviceGetProperty(dev, kIOHIDTransportKey as CFString) as? String ?? ""
        let product = IOHIDDeviceGetProperty(dev, kIOHIDProductKey as CFString) as? String ?? ""
        let vendorID = IOHIDDeviceGetProperty(dev, kIOHIDVendorIDKey as CFString) as? Int ?? 0
        let productID = IOHIDDeviceGetProperty(dev, kIOHIDProductIDKey as CFString) as? Int ?? 0
        if transport.localizedCaseInsensitiveContains("bluetooth"), product.uppercased().contains("S98") {
            links[id] = WirelessLink(kind: .bluetooth, name: product)
        } else if vendorID == Self.dongleVendorID, productID == Self.dongleProductID {
            links[id] = WirelessLink(kind: .dongle, name: "Your keyboard")
        } else {
            return
        }
        onChange?()
    }
}

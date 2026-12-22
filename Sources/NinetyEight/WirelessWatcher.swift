import Foundation
import IOKit
import IOKit.hid

/// Notices an S98 connected over Bluetooth. Over Bluetooth the S98 firmware exposes keyboard,
/// media and mouse reports only (no feature reports, so no settings channel), so the app can't
/// change anything there. It can only tell the user what needs the cable.
/// The device is never opened: matching notifications are enough to see it come and go.
final class WirelessWatcher: @unchecked Sendable {
    private let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
    private var names: [UInt64: String] = [:]          // registry ID → product name
    var onChange: (() -> Void)?

    /// Product name of a Bluetooth-connected S98, if any.
    var connectedName: String? { names.values.sorted().first }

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
            if names.removeValue(forKey: id) != nil { onChange?() }
            return
        }
        let transport = IOHIDDeviceGetProperty(dev, kIOHIDTransportKey as CFString) as? String ?? ""
        let product = IOHIDDeviceGetProperty(dev, kIOHIDProductKey as CFString) as? String ?? ""
        guard transport.localizedCaseInsensitiveContains("bluetooth"), product.uppercased().contains("S98") else { return }
        names[id] = product
        onChange?()
    }
}

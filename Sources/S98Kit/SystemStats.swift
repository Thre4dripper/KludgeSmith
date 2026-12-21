import Foundation
import CoreAudio
import AudioToolbox
import Darwin

/// Values the keyboard screen can show next to the clock.
public final class SystemStats: @unchecked Sendable {
    private var lastTicks: (used: UInt64, total: UInt64)?

    public init() {}

    /// Output volume 0…100 of the default output device (0 when muted or unknown).
    public func volume() -> Int {
        var dev = AudioObjectID(0)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                              mScope: kAudioObjectPropertyScopeGlobal,
                                              mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &dev) == noErr else { return 0 }

        var muted: UInt32 = 0
        size = UInt32(MemoryLayout<UInt32>.size)
        addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute, mScope: kAudioDevicePropertyScopeOutput,
                                          mElement: kAudioObjectPropertyElementMain)
        if AudioObjectHasProperty(dev, &addr), AudioObjectGetPropertyData(dev, &addr, 0, nil, &size, &muted) == noErr, muted != 0 {
            return 0
        }

        var vol = Float32(0)
        size = UInt32(MemoryLayout<Float32>.size)
        addr = AudioObjectPropertyAddress(mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
                                          mScope: kAudioDevicePropertyScopeOutput,
                                          mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectHasProperty(dev, &addr),
              AudioObjectGetPropertyData(dev, &addr, 0, nil, &size, &vol) == noErr else { return 0 }
        return Int((vol * 100).rounded())
    }

    /// CPU use 0…100 since the previous call.
    public func cpu() -> Int {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let r = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard r == KERN_SUCCESS else { return 0 }
        let user = UInt64(info.cpu_ticks.0), sys = UInt64(info.cpu_ticks.1)
        let idle = UInt64(info.cpu_ticks.2), nice = UInt64(info.cpu_ticks.3)
        let used = user + sys + nice, total = used + idle
        defer { lastTicks = (used, total) }
        guard let last = lastTicks, total > last.total else { return 0 }
        return Int((Double(used - last.used) / Double(total - last.total) * 100).rounded())
    }

    /// Memory pressure-ish: (active + wired + compressed) / physical, 0…100.
    public func memory() -> Int {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let r = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard r == KERN_SUCCESS else { return 0 }
        let page = UInt64(vm_kernel_page_size)
        let used = (UInt64(stats.active_count) + UInt64(stats.wire_count) + UInt64(stats.compressor_page_count)) * page
        return Int((Double(used) / Double(ProcessInfo.processInfo.physicalMemory) * 100).rounded())
    }
}

import Foundation
import CoreAudio
import AudioToolbox
import AVFoundation

/// A microphone / input device the Mac knows about.
struct InputDevice: Identifiable, Hashable {
    let id: AudioDeviceID
    let uid: String
    let name: String
    let channels: Int

    static func all() -> [InputDevice] {
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices, mScope: kAudioObjectPropertyScopeGlobal,
                                              mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size) == noErr else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.compactMap { id in
            let ch = inputChannels(id)
            guard ch > 0, let uid = string(id, kAudioDevicePropertyDeviceUID), !uid.hasPrefix("ninetyeight.") else { return nil }
            return InputDevice(id: id, uid: uid, name: string(id, kAudioObjectPropertyName) ?? "Input \(id)", channels: ch)
        }
    }

    private static func inputChannels(_ id: AudioDeviceID) -> Int {
        var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreamConfiguration, mScope: kAudioObjectPropertyScopeInput,
                                              mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &addr, 0, nil, &size) == noErr, size > 0 else { return 0 }
        let raw = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: 16)
        defer { raw.deallocate() }
        guard AudioObjectGetPropertyData(id, &addr, 0, nil, &size, raw) == noErr else { return 0 }
        let abl = UnsafeMutableAudioBufferListPointer(raw.assumingMemoryBound(to: AudioBufferList.self))
        return abl.reduce(0) { $0 + Int($1.mNumberChannels) }
    }

    private static func string(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        var addr = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &value) == noErr, let value else { return nil }
        return value.takeRetainedValue() as String
    }
}

/// Feeds Float samples (left, right) from everything the Mac is playing (Core Audio process tap,
/// macOS 14.2+, "System Audio Recording" permission), the default microphone, or several
/// microphones at once (one stream per device, tagged with its UID).
final class AudioCapture: @unchecked Sendable {
    enum Source: String, CaseIterable, Identifiable, Codable {
        case system = "System audio", microphone = "Microphone", mics = "Mics on keyboard"
        var id: String { rawValue }
    }

    enum Failure: LocalizedError {
        case unsupported, tap(OSStatus), aggregate(OSStatus), io(OSStatus), mic(String)
        var errorDescription: String? {
            switch self {
            case .unsupported: "System audio capture needs macOS 14.2 or newer."
            case .tap(let s): "Couldn't tap system audio (\(s)). Allow NinetyEight under Privacy & Security ▸ Screen & System Audio Recording."
            case .aggregate(let s): "Couldn't set up the audio tap device (\(s))."
            case .io(let s): "Couldn't start audio capture (\(s))."
            case .mic(let m): "Microphone: \(m)"
            }
        }
    }

    /// Called on an audio thread with left and right samples (identical for mono sources).
    var onStereo: (([Float], [Float], Double) -> Void)?
    /// Called on an audio thread for each microphone in `.mics` mode.
    var onMic: ((String, [Float], Double) -> Void)?
    private(set) var sampleRate: Double = 48_000

    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?
    private var engines: [AVAudioEngine] = []
    private let queue = DispatchQueue(label: "ninetyeight.audio", qos: .userInteractive)

    func start(_ source: Source, mics: [InputDevice] = []) throws {
        stop()
        switch source {
        case .system:
            guard #available(macOS 14.2, *) else { throw Failure.unsupported }
            try startSystemTap()
        case .microphone:
            try startMicrophone(device: nil) { [weak self] l, r, rate in self?.onStereo?(l, r, rate) }
        case .mics:
            guard !mics.isEmpty else { throw Failure.mic("place at least one microphone on the keyboard") }
            for d in mics {
                try startMicrophone(device: d) { [weak self] l, r, rate in
                    var mono = l
                    for i in 0..<min(l.count, r.count) { mono[i] = (l[i] + r[i]) / 2 }
                    self?.onMic?(d.uid, mono, rate)
                }
            }
        }
    }

    func stop() {
        if let procID, aggregateID != kAudioObjectUnknown {
            AudioDeviceStop(aggregateID, procID)
            AudioDeviceDestroyIOProcID(aggregateID, procID)
        }
        procID = nil
        if aggregateID != kAudioObjectUnknown { AudioHardwareDestroyAggregateDevice(aggregateID) }
        aggregateID = kAudioObjectUnknown
        if #available(macOS 14.2, *), tapID != kAudioObjectUnknown { AudioHardwareDestroyProcessTap(tapID) }
        tapID = kAudioObjectUnknown
        for e in engines { e.inputNode.removeTap(onBus: 0); e.stop() }
        engines.removeAll()
    }

    // MARK: System audio (process tap)

    @available(macOS 14.2, *)
    private func startSystemTap() throws {
        let desc = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
        desc.uuid = UUID()
        desc.name = "NinetyEight music sync"
        desc.isPrivate = true
        desc.muteBehavior = .unmuted
        var tap = AudioObjectID(kAudioObjectUnknown)
        var err = AudioHardwareCreateProcessTap(desc, &tap)
        guard err == noErr else { throw Failure.tap(err) }
        tapID = tap

        var asbd = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        var addr = AudioObjectPropertyAddress(mSelector: kAudioTapPropertyFormat, mScope: kAudioObjectPropertyScopeGlobal,
                                              mElement: kAudioObjectPropertyElementMain)
        if AudioObjectGetPropertyData(tap, &addr, 0, nil, &size, &asbd) == noErr, asbd.mSampleRate > 0 {
            sampleRate = asbd.mSampleRate
        }

        var agg: [String: Any] = [
            kAudioAggregateDeviceNameKey: "NinetyEight Music Tap",
            kAudioAggregateDeviceUIDKey: "ninetyeight.tap.\(UUID().uuidString)",
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapDriftCompensationKey: true, kAudioSubTapUIDKey: desc.uuid.uuidString]],
        ]
        if let out = Self.defaultOutputUID() {
            agg[kAudioAggregateDeviceMainSubDeviceKey] = out
            agg[kAudioAggregateDeviceSubDeviceListKey] = [[kAudioSubDeviceUIDKey: out]]
        }
        var aggID = AudioObjectID(kAudioObjectUnknown)
        err = AudioHardwareCreateAggregateDevice(agg as CFDictionary, &aggID)
        guard err == noErr else { throw Failure.aggregate(err) }
        aggregateID = aggID

        var proc: AudioDeviceIOProcID?
        let isFloat = asbd.mFormatFlags & kAudioFormatFlagIsFloat != 0 || asbd.mFormatID == 0
        err = AudioDeviceCreateIOProcIDWithBlock(&proc, aggID, queue) { [weak self] _, inData, _, _, _ in
            guard let self, isFloat else { return }
            let abl = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: inData))
            guard let first = abl.first, let p = first.mData else { return }
            var left: [Float], right: [Float]
            if abl.count > 1, let p2 = abl[1].mData {
                // non-interleaved: buffer 0 = left, buffer 1 = right
                let n = Int(first.mDataByteSize) / MemoryLayout<Float>.size
                left = Array(UnsafeBufferPointer(start: p.assumingMemoryBound(to: Float.self), count: n))
                right = Array(UnsafeBufferPointer(start: p2.assumingMemoryBound(to: Float.self), count: n))
            } else {
                let ch = Int(max(1, first.mNumberChannels))
                let n = Int(first.mDataByteSize) / MemoryLayout<Float>.size / ch
                let s = p.assumingMemoryBound(to: Float.self)
                left = [Float](repeating: 0, count: n); right = left
                for i in 0..<n { left[i] = s[i * ch]; right[i] = s[i * ch + min(1, ch - 1)] }
            }
            self.onStereo?(left, right, self.sampleRate)
        }
        guard err == noErr, let proc else { throw Failure.io(err) }
        procID = proc
        err = AudioDeviceStart(aggID, proc)
        guard err == noErr else { throw Failure.io(err) }
    }

    private static func defaultOutputUID() -> String? {
        var dev = AudioObjectID(0)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                              mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &dev) == noErr else { return nil }
        var uid: Unmanaged<CFString>?
        size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        addr.mSelector = kAudioDevicePropertyDeviceUID
        guard AudioObjectGetPropertyData(dev, &addr, 0, nil, &size, &uid) == noErr, let uid else { return nil }
        return uid.takeRetainedValue() as String
    }

    // MARK: Microphones

    /// One AVAudioEngine per device (`nil` = the system's default input).
    private func startMicrophone(device: InputDevice?, deliver: @escaping ([Float], [Float], Double) -> Void) throws {
        let engine = AVAudioEngine()
        let input = engine.inputNode
        if let device {
            guard let au = input.audioUnit else { throw Failure.mic("no audio unit for \(device.name)") }
            var id = device.id
            let st = AudioUnitSetProperty(au, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0,
                                          &id, UInt32(MemoryLayout<AudioDeviceID>.size))
            guard st == noErr else { throw Failure.mic("\(device.name) unavailable (\(st))") }
        }
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw Failure.mic("\(device?.name ?? "input") has no signal format") }
        let rate = format.sampleRate
        if device == nil { sampleRate = rate }
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            guard let ch = buffer.floatChannelData else { return }
            let n = Int(buffer.frameLength), chans = Int(buffer.format.channelCount)
            let left = Array(UnsafeBufferPointer(start: ch[0], count: n))
            let right = chans > 1 ? Array(UnsafeBufferPointer(start: ch[1], count: n)) : left
            deliver(left, right, rate)
        }
        do { try engine.start() } catch { throw Failure.mic("\(device?.name ?? "input"): \(error.localizedDescription)") }
        engines.append(engine)
    }
}

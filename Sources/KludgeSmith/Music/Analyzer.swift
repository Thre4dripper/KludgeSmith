import Foundation
import Accelerate

/// What one rendered frame needs to know about the music.
struct AnalysisFrame {
    enum Section: String { case groove = "Groove", breakdown = "Breakdown", buildup = "Build-up", drop = "Drop" }

    var level = [Float](repeating: 0, count: Analyzer.bandCount)   // smoothed band level 0…1 (bars, brightness)
    var punch = [Float](repeating: 0, count: Analyzer.bandCount)   // level above its floor (flashes, sparks)
    var lows: Float = 0, mids: Float = 0, highs: Float = 0          // band thirds (split at 20 % / 50 %)
    var beatRange: Float = 0, bass: Float = 0, midRange: Float = 0, highRange: Float = 0   // <100 Hz, 100–250, 250–3k, 3–10k
    var volumeBeat = false                                          // LedFx-style "volume beat"
    var kick = false, snare = false, hat = false                    // drum onsets since the last frame
    var tempoBeat = false                                           // the beat clock ticked since the last frame
    var bpm: Double = 0                                             // 0 = no confident tempo yet
    var phase: Double = 0                                           // position within the beat, 0…1
    var beatInBar = 0                                               // 0 = downbeat
    var beatCount = 0
    var section: Section = .groove
    var buildup: Double = 0                                         // 0…1 how far a build-up has risen
    var pitchHz: Double = 0                                         // dominant pitch (80 Hz–2 kHz)
    var silent = true
}

/// Audio analysis modelled on open-source audio-reactive lighting (LedFx, scottlawsonbc's
/// audio-reactive-led-strip, WLED Sound Reactive) and aubio's onset/tempo methods. Re-implemented
/// from the published algorithms (no code copied):
///   • 4096-pt Hann FFT every 512 samples, 21 mel bands (matt_mel scale, 30 Hz–15 kHz) + treble shelf
///   • one shared auto-gain, peak isolation, level / floor / punch exponential filters
///   • spectral-flux kick / snare / hi-hat detectors with adaptive thresholds (2048-pt FFT)
///   • tempo from ~6 s of onset envelope (autocorrelation → comb filter, 120 BPM prior) + PLL beat phase
///   • downbeat accents, and breakdown / build-up / drop section heuristics
final class Analyzer: @unchecked Sendable {
    static let bandCount = 21
    let tempoEnabled: Bool

    private let lock = NSLock()
    private let ringSize = 8192
    private var ring: [Float]
    private var writeIdx = 0
    private var sinceHop = 0
    private let hop = 512
    private var sampleRate: Double = 48_000
    private var hopRate: Double { sampleRate / Double(hop) }

    private let bigN = 4096, smallN = 2048
    private let fftBig: vDSP.FFT<DSPSplitComplex>
    private let fftSmall: vDSP.FFT<DSPSplitComplex>
    private let winBig: [Float], winSmall: [Float]
    private var mel: [[(bin: Int, w: Float)]] = []
    private var bandHz: [Double] = []
    private var shelf: [Float] = []
    private var melRate = 0.0

    // band state
    private var gain: Float = 1e-3
    private var bandGain = [Float](repeating: 1e-3, count: bandCount)
    private var sharedLevel = [Float](repeating: 0, count: bandCount)    // shared gain only (true balance)
    private var level = [Float](repeating: 0, count: bandCount)
    private var floorL = [Float](repeating: 0, count: bandCount)
    private var punch = [Float](repeating: 0, count: bandCount)
    private var ranges = [Float](repeating: 0, count: 4)
    private var sensitivity: Float = 1
    private var smoothing: Float = 0.65

    // events
    private var lowHist: [Float] = []
    private var lastVolumeBeatHop = -1000
    private var prevLog: [Float] = []
    private struct Drum {
        var lo: Double, hi: Double, alpha: Float, delta: Float, gapMs: Double, minRel: Float = 0.12
        var hist: [Float] = [], runMax: Float = 1e-6, prev: Float = 0, lastHop = -1000
    }
    private var kickD = Drum(lo: 30, hi: 120, alpha: 2.2, delta: 0.05, gapMs: 120, minRel: 0.2)
    private var lowMagHist: [Float] = []
    private var lowMagMax: Float = 1e-6
    private var snareComb = Drum(lo: 0, hi: 0, alpha: 1.5, delta: 0, gapMs: 80, minRel: 0.2)
    private var hatD = Drum(lo: 8000, hi: 15000, alpha: 1.2, delta: 0.02, gapMs: 50)

    // tempo / beat clock
    private var odf: [Float] = []
    private var hopCount = 0
    private var lastTempoHop = 0
    private var periodHops: Double = 0          // 0 = unknown
    private var candidate: Double = 0
    private var phase: Double = 0
    private var beatCount = 0
    private var accent = [Float](repeating: 0, count: 4)
    private var downSlot = 0
    private var kickOffsets: [Double] = []
    private var silentHops = 0
    private var lowBeforeBeat: Float = 0

    // sections (per beat)
    private struct BeatStat { var kick: Bool; var energyDB: Float; var bassShare: Float; var centroid: Float; var perc: Int; var section: AnalysisFrame.Section = .groove }
    private var beats: [BeatStat] = []
    private var kickThisBeat = false, percThisBeat = 0
    private var energyAcc: Float = 0, bassAcc: Float = 0, centAcc: Float = 0, accN: Float = 0
    private var section: AnalysisFrame.Section = .groove
    private var sectionBeats = 0, beatsSinceDrop = 1000
    private var buildupAmt: Double = 0
    private var pitch: Double = 0

    // latches read (and cleared) by snapshot()
    private var latchKick = false, latchSnare = false, latchHat = false, latchVolume = false, latchTempo = false
    private var silent = true

    // compatibility for simple consumers
    private(set) var frame = AnalysisFrame()
    var levels: [Float] { frame.level }
    var bass: Float { min(1, frame.beatRange * 0.6 + frame.bass * 0.4) }
    var beat: Bool { frame.volumeBeat || frame.kick }

    init(tempo: Bool = true) {
        tempoEnabled = tempo
        ring = [Float](repeating: 0, count: ringSize)
        fftBig = vDSP.FFT(log2n: 12, radix: .radix2, ofType: DSPSplitComplex.self)!
        fftSmall = vDSP.FFT(log2n: 11, radix: .radix2, ofType: DSPSplitComplex.self)!
        winBig = vDSP.window(ofType: Float.self, usingSequence: .hanningDenormalized, count: bigN, isHalfWindow: false)
        winSmall = vDSP.window(ofType: Float.self, usingSequence: .hanningDenormalized, count: smallN, isHalfWindow: false)
    }

    // MARK: Input (audio thread)

    func push(_ samples: [Float], sampleRate: Double) {
        lock.lock(); defer { lock.unlock() }
        if sampleRate != self.sampleRate || mel.isEmpty { self.sampleRate = sampleRate; buildMel() }
        for s in samples {
            ring[writeIdx] = s
            writeIdx = (writeIdx + 1) % ringSize
            sinceHop += 1
            if sinceHop >= hop { sinceHop = 0; processHop() }
        }
    }

    /// Render thread: settings for the next hops, and the latest frame (events since the last call).
    @discardableResult
    func analyze(sensitivity: Float, smoothing: Float) -> AnalysisFrame {
        lock.lock(); defer { lock.unlock() }
        self.sensitivity = sensitivity
        self.smoothing = smoothing
        var f = AnalysisFrame()
        f.level = level; f.punch = punch
        let n = Self.bandCount, a = Int(Double(n) * 0.2), b = Int(Double(n) * 0.5)
        func mean(_ r: Range<Int>) -> Float { r.isEmpty ? 0 : level[r].reduce(0, +) / Float(r.count) }
        f.lows = mean(0..<a); f.mids = mean(a..<b); f.highs = mean(b..<n)
        f.beatRange = ranges[0]; f.bass = ranges[1]; f.midRange = ranges[2]; f.highRange = ranges[3]
        f.volumeBeat = latchVolume; f.kick = latchKick; f.snare = latchSnare; f.hat = latchHat; f.tempoBeat = latchTempo
        latchVolume = false; latchKick = false; latchSnare = false; latchHat = false; latchTempo = false
        if periodHops > 0 {
            f.bpm = 60 * hopRate / periodHops
            // show the beat slightly early to cover USB + LED latency (~50 ms)
            f.phase = (phase + 0.05 * hopRate / periodHops).truncatingRemainder(dividingBy: 1)
        }
        f.beatCount = beatCount
        f.beatInBar = ((beatCount - downSlot) % 4 + 4) % 4
        f.section = section
        f.buildup = buildupAmt
        f.pitchHz = pitch
        f.silent = silent
        frame = f
        return f
    }

    func reset() {
        lock.lock(); defer { lock.unlock() }
        ring = [Float](repeating: 0, count: ringSize)
        level = [Float](repeating: 0, count: Self.bandCount); floorL = level; punch = level; sharedLevel = level
        gain = 1e-3; bandGain = [Float](repeating: 1e-3, count: Self.bandCount); odf = []; periodHops = 0; phase = 0; beatCount = 0; beats = []; section = .groove
        prevLog = []; lowHist = []
        frame = AnalysisFrame()
    }

    // MARK: Filters

    /// Exponential filter step. Alphas are given per 60 Hz frame (LedFx/scottlawsonbc convention)
    /// and converted to this analyser's hop rate.
    private func ef(_ value: inout Float, _ target: Float, rise: Float, decay: Float) {
        let a = target > value ? rise : decay
        let k = 1 - pow(1 - a, Float(60 / hopRate))
        value += (target - value) * k
    }

    // MARK: Mel bank

    private func buildMel() {
        let n = Self.bandCount
        func toMel(_ f: Double) -> Double { 3700 * Foundation.log(1 + f / 230) / Foundation.log(12.0) }          // "matt_mel"
        func fromMel(_ m: Double) -> Double { 230 * (pow(12, m / 3700) - 1) }
        let lo = toMel(30), hi = toMel(15_000)
        let edges = (0...(n + 1)).map { fromMel(lo + (hi - lo) * Double($0) / Double(n + 1)) }
        let binHz = sampleRate / Double(bigN)
        mel = []; bandHz = []; shelf = []
        for b in 0..<n {
            let f0 = edges[b], f1 = edges[b + 1], f2 = edges[b + 2]
            var taps: [(Int, Float)] = []
            let i0 = max(1, Int(f0 / binHz)), i2 = min(bigN / 2 - 1, Int(ceil(f2 / binHz)))
            for i in i0...max(i0, i2) {
                let f = Double(i) * binHz
                let w = f < f1 ? (f - f0) / max(1, f1 - f0) : (f2 - f) / max(1, f2 - f1)
                if w > 0 { taps.append((i, Float(w))) }
            }
            if taps.isEmpty { taps = [(max(1, Int(f1 / binHz)), 1)] }
            mel.append(taps)
            bandHz.append(f1)
            // treble shelf: zero at 700 Hz, pole at 2 kHz (bass ≈ −9 dB relative to treble)
            let h = sqrt(1 + pow(f1 / 700, 2)) / sqrt(1 + pow(f1 / 2000, 2))
            shelf.append(Float(h / (2000.0 / 700.0)))
        }
        melRate = sampleRate
    }

    // MARK: Per hop

    private func frameSamples(_ count: Int, window: [Float]) -> [Float] {
        var out = [Float](repeating: 0, count: count)
        let start = (writeIdx - count + ringSize) % ringSize
        for i in 0..<count { out[i] = ring[(start + i) % ringSize] * window[i] }
        return out
    }

    private func magnitudes(_ x: [Float], _ fft: vDSP.FFT<DSPSplitComplex>) -> [Float] {
        let n = x.count
        var re = [Float](repeating: 0, count: n / 2), im = re, mags = re
        re.withUnsafeMutableBufferPointer { rp in
            im.withUnsafeMutableBufferPointer { ip in
                var split = DSPSplitComplex(realp: rp.baseAddress!, imagp: ip.baseAddress!)
                x.withUnsafeBufferPointer { xp in
                    xp.baseAddress!.withMemoryRebound(to: DSPComplex.self, capacity: n / 2) { vDSP_ctoz($0, 2, &split, 1, vDSP_Length(n / 2)) }
                }
                fft.forward(input: split, output: &split)
                vDSP.absolute(split, result: &mags)
            }
        }
        vDSP.multiply(2 / Float(n), mags, result: &mags)
        return mags
    }

    private func processHop() {
        hopCount += 1
        let n = Self.bandCount

        // --- loudness gate
        let raw = frameSamples(hop, window: [Float](repeating: 1, count: hop))
        let rms = sqrt(raw.reduce(0) { $0 + $1 * $1 } / Float(hop))
        silent = rms < 1e-4          // ≈ −80 dBFS
        silentHops = silent ? silentHops + 1 : 0

        // --- bands (4096-pt)
        let big = magnitudes(frameSamples(bigN, window: winBig), fftBig)
        var b = [Float](repeating: 0, count: n)
        for i in 0..<n {
            var s: Float = 0
            for t in mel[i] { s += big[t.bin] * t.w }
            b[i] = s * shelf[i]
        }
        // shared auto-gain from the (lightly blurred) loudest band; decays over ~1.7 s
        var blurredMax: Float = 0
        for i in 0..<n {
            let v = (b[max(0, i - 1)] * 0.27 + b[i] * 0.46 + b[min(n - 1, i + 1)] * 0.27)
            blurredMax = max(blurredMax, v)
        }
        ef(&gain, max(blurredMax, 1e-5), rise: 0.99, decay: 0.01)
        let sens = max(0.3, sensitivity)
        let g = gain / sens
        let decayAlpha = 0.3 + (1 - smoothing) * 0.6        // smoothing 0 → fast fall, 0.9 → slow fall
        for i in 0..<n {
            // Two gains, mixed: the shared one keeps the real balance between bands (a bass drop
            // still looks bass-heavy); a per-band one (~2 s memory, floored 28 dB under the loudest
            // band, like WLED's pink-noise correction) lets treble use its full range too.
            ef(&bandGain[i], max(b[i], gain * 0.04), rise: 0.99, decay: 0.006)
            let shared = min(1.2, b[i] / g), own = min(1.2, b[i] / (bandGain[i] / sens))
            ef(&sharedLevel[i], silent ? 0 : pow(shared, 1.4), rise: 0.99, decay: decayAlpha)
            var v = silent ? 0 : 0.45 * shared + 0.55 * own
            v = pow(v, 1.4)                                  // peak isolation (contrast)
            ef(&level[i], v, rise: 0.99, decay: decayAlpha)
            ef(&floorL[i], level[i], rise: 0.01, decay: 0.99)
            ef(&punch[i], max(0, level[i] - floorL[i]) * 1.6, rise: 0.99, decay: 0.15)
        }
        // classic ranges
        var acc = [Float](repeating: 0, count: 4), cnt = [Float](repeating: 0, count: 4)
        for i in 0..<n {
            let f = bandHz[i]
            let r = f < 100 ? 0 : f < 250 ? 1 : f < 3000 ? 2 : f < 10_000 ? 3 : -1
            if r >= 0 { acc[r] += level[i]; cnt[r] += 1 }
        }
        for r in 0..<4 { ef(&ranges[r], cnt[r] > 0 ? acc[r] / cnt[r] : 0, rise: 0.97, decay: 0.2) }

        // --- LedFx "volume beat": lows ≥ 1.5 × their 0.2 s mean, loudest band ≥ 0.5, ≥ 100 ms apart
        let lows = (0..<n).filter { bandHz[$0] < 100 }.reduce(Float(0)) { $0 + sharedLevel[$1] }
        let span = max(4, Int(0.2 * hopRate))
        let lowMean = lowHist.isEmpty ? lows : lowHist.reduce(0, +) / Float(lowHist.count)
        if lows >= 0.3, lows >= lowMean * 1.5, (sharedLevel.max() ?? 0) >= 0.5, Double(hopCount - lastVolumeBeatHop) >= 0.1 * hopRate {
            latchVolume = true; lastVolumeBeatHop = hopCount; kickThisBeat = true
        }
        lowHist.append(lows); if lowHist.count > span { lowHist.removeFirst() }

        // --- onsets (2048-pt, SuperFlux-style: rise against the max-filtered previous frame)
        let small = magnitudes(frameSamples(smallN, window: winSmall), fftSmall)
        let logs = small.map { Foundation.log(1 + 100 * $0) }
        let binHz = sampleRate / Double(smallN)
        var bandFlux: (Double, Double) -> Float = { _, _ in 0 }
        if prevLog.count == logs.count {
            let prev = prevLog
            bandFlux = { lo, hi in
                let i0 = max(1, Int(lo / binHz)), i1 = min(logs.count - 2, Int(hi / binHz))
                guard i1 >= i0 else { return 0 }
                var s: Float = 0
                for i in i0...i1 { s += max(0, logs[i] - max(prev[i - 1], prev[i], prev[i + 1])) }
                return s / Float(i1 - i0 + 1)
            }
            let all = bandFlux(30, 15_000)
            odf.append(all)
            let keep = Int(6 * hopRate)
            if odf.count > keep { odf.removeFirst(odf.count - keep) }
            // kick: low-band flux, but only when it is shaped like a kick —
            //  • mostly low (a crash or clap on its own is broadband),
            //  • a real jump in low-band energy (≥ 1.8× its level over the last ~40 ms; rules out
            //    two low notes beating against each other),
            //  • loud enough to matter (≥ 30 % of the loudest low end in the last ~30 s).
            let kf = bandFlux(kickD.lo, kickD.hi), mf = bandFlux(400, 4000)
            let k0 = max(1, Int(kickD.lo / binHz)), k1 = max(k0, Int(kickD.hi / binHz))
            let lowMag = small[k0...k1].reduce(0, +) / Float(k1 - k0 + 1)
            lowMagMax = max(lowMag, lowMagMax * Float(pow(0.5, 1 / (30 * hopRate))))
            let recentLow = lowMagHist.min() ?? lowMag
            lowMagHist.append(lowMag); if lowMagHist.count > 4 { lowMagHist.removeFirst() }
            let kickShaped = kf > 1.2 * mf && lowMag >= 1.8 * recentLow && lowMag >= 0.3 * lowMagMax
            fire(&kickD, kickShaped ? kf : 0) { latchKick = true; kickThisBeat = true; onKick() }
            // snare: geometric mean of body (150–400 Hz) and rattle (2–6 kHz) flux — needs both at once
            let sl = bandFlux(150, 400), sh = bandFlux(2000, 6000)
            fire(&snareComb, sqrt(sl * sh)) { latchSnare = true; percThisBeat += 1 }
            fire(&hatD, bandFlux(hatD.lo, hatD.hi)) { latchHat = true; percThisBeat += 1 }
        }
        prevLog = logs

        // --- stats for sections, dominant pitch
        let total = b.reduce(0, +)
        let bassShare = total > 0 ? (0..<n).filter { bandHz[$0] < 250 }.reduce(Float(0)) { $0 + b[$1] } / total : 0
        var num: Float = 0, den: Float = 0
        for i in 0..<n { num += Float(bandHz[i]) * b[i]; den += b[i] }
        energyAcc += 20 * log10(max(rms, 1e-7)); bassAcc += bassShare; centAcc += den > 0 ? num / den : 0; accN += 1
        let bigBin = sampleRate / Double(bigN)
        let p0 = Int(80 / bigBin), p1 = Int(2000 / bigBin)
        if let k = (p0...p1).max(by: { big[$0] < big[$1] }), big[k] > 1e-5 { pitch = pitch * 0.85 + Double(k) * bigBin * 0.15 }

        // --- beat clock
        if tempoEnabled { tempoStep() }
    }

    /// Fire when the (normalised) value rises through δ + α·mean(last 0.4 s), with a minimum gap.
    private func fire(_ d: inout Drum, _ raw: Float, _ action: () -> Void) {
        d.runMax = max(raw, d.runMax * Float(pow(0.5, 1 / (6 * hopRate))))     // halves every 6 s
        let v = raw / max(1e-6, d.runMax)
        let m = d.hist.isEmpty ? v : d.hist.reduce(0, +) / Float(d.hist.count)
        let threshold = d.delta + d.alpha * m
        if !silent, d.prev < threshold, v >= threshold, Double(hopCount - d.lastHop) >= d.gapMs / 1000 * hopRate, v > d.minRel {
            d.lastHop = hopCount
            action()
        }
        d.prev = v
        d.hist.append(v); if d.hist.count > Int(0.4 * hopRate) { d.hist.removeFirst() }
    }

    // MARK: Tempo + phase (aubio / BTrack-style, simplified)

    private func onKick() {
        guard periodHops > 0 else { return }
        // phase error relative to the nearest beat (−0.5…0.5). Near the beat: nudge (PLL).
        // A stray off-beat kick is ignored; only if most recent kicks agree on the same offset is
        // the clock out of phase, and then it re-aligns once.
        let e = phase > 0.5 ? phase - 1 : phase
        kickOffsets.append(e); if kickOffsets.count > 8 { kickOffsets.removeFirst() }
        if abs(e) < 0.2 {
            phase -= 0.2 * e
        } else if kickOffsets.count >= 6 {
            let agree = kickOffsets.filter { o in let d = abs(o - e); return min(d, 1 - d) < 0.1 }.count
            if agree >= 5 { phase = 0; kickOffsets.removeAll() }
        }
        if phase < 0 { phase += 1 }
        if phase >= 1 { phase -= 1 }
        // downbeat accent: low-band rise lands in this beat's slot
        let slot = ((beatCount - (phase > 0.5 ? -1 : 0)) % 4 + 4) % 4
        let lows = level.prefix(4).reduce(0, +)
        accent[slot] += max(0, lows - lowBeforeBeat)
    }

    private func tempoStep() {
        if silentHops > Int(hopRate) { periodHops = 0; phase = 0; odf.removeAll(); return }
        // re-estimate every ~1.5 s once we have 3 s of onsets
        if hopCount - lastTempoHop > Int(1.5 * hopRate), odf.count > Int(3 * hopRate) {
            lastTempoHop = hopCount
            estimateTempo()
        }
        guard periodHops > 0 else { return }
        phase += 1 / periodHops
        if phase >= 1 {
            phase -= 1
            beatCount += 1
            latchTempo = true
            for i in 0..<4 { accent[i] *= 0.99 }
            downSlot = accent.indices.max { accent[$0] < accent[$1] } ?? 0
            lowBeforeBeat = level.prefix(4).reduce(0, +)
            closeBeat()
        }
    }

    private func estimateTempo() {
        let x = odf
        let n = x.count
        let m = x.reduce(0, +) / Float(n)
        let c = x.map { $0 - m }
        let lagMin = Int(60 * hopRate / 180), lagMax = min(n / 4 - 1, Int(60 * hopRate / 70))
        guard lagMax > lagMin + 2 else { return }
        var acf = [Float](repeating: 0, count: lagMax * 4 + 8)
        for lag in 0..<acf.count where lag < n {
            var s: Float = 0
            for i in 0..<(n - lag) { s += c[i] * c[i + lag] }
            acf[lag] = s / Float(n - lag)
        }
        let beta = 60 * hopRate / 120               // Rayleigh prior peaking at 120 BPM
        var best = 0.0, bestLag = 0
        var scores: [Double] = []
        for tau in lagMin...lagMax {
            var comb = 0.0
            for a in 1...4 {
                for bb in 1...(2 * a - 1) {
                    let idx = a * tau + bb - a          // a·τ − (a−1) … a·τ + (a−1)
                    if idx < acf.count { comb += Double(acf[idx]) / Double(2 * a - 1) }
                }
            }
            let t = Double(tau)
            let w = periodHops > 0 ? exp(-pow(t - periodHops, 2) / (2 * 3.9 * 3.9)) * 0.6 + 0.4
                                   : t / (beta * beta) * exp(-t * t / (2 * beta * beta)) * beta
            let score = comb * w
            scores.append(score)
            if score > best { best = score; bestLag = tau }
        }
        guard bestLag > 0, best > 0 else { return }
        let avg = scores.reduce(0, +) / Double(scores.count)
        guard best > avg * 1.4 else { return }       // not confident
        // parabolic refinement
        let i = bestLag - lagMin
        var lag = Double(bestLag)
        if i > 0, i < scores.count - 1 {
            let (y0, y1, y2) = (scores[i - 1], scores[i], scores[i + 1])
            let d = (y0 - y2) / (2 * (y0 - 2 * y1 + y2))
            if d.isFinite, abs(d) < 1 { lag += d }
        }
        if periodHops == 0 || abs(lag - periodHops) / periodHops < 0.08 {
            periodHops = periodHops == 0 ? lag : periodHops * 0.7 + lag * 0.3
            candidate = 0
        } else if candidate > 0, abs(lag - candidate) / candidate < 0.08 {
            periodHops = lag; candidate = 0              // two estimates in a row agree: switch tempo
        } else {
            candidate = lag
        }
    }

    // MARK: Sections

    private func closeBeat() {
        // "kick" here = any low-end hit this beat (kick onset or LedFx-style volume beat)
        let stat = BeatStat(kick: kickThisBeat, energyDB: accN > 0 ? energyAcc / accN : -90,
                            bassShare: accN > 0 ? bassAcc / accN : 0, centroid: accN > 0 ? centAcc / accN : 0, perc: percThisBeat)
        beats.append(stat); if beats.count > 64 { beats.removeFirst() }
        kickThisBeat = false; percThisBeat = 0; energyAcc = 0; bassAcc = 0; centAcc = 0; accN = 0
        beatsSinceDrop += 1; sectionBeats += 1
        guard beats.count >= 8 else { return }

        let last8 = Array(beats.suffix(8))
        let kickRatio = Float(last8.filter(\.kick).count) / 8
        let energies = beats.map(\.energyDB).sorted()
        let loudRef = energies[energies.count * 3 / 4]          // upper quartile: still "the loud part" in long breakdowns
        let energyNow = last8.map(\.energyDB).reduce(0, +) / 8
        func slope(_ v: [Float]) -> Float {
            let n = Float(v.count), xm = (n - 1) / 2, ym = v.reduce(0, +) / n
            var num: Float = 0, den: Float = 0
            for (i, y) in v.enumerated() { num += (Float(i) - xm) * (y - ym); den += (Float(i) - xm) * (Float(i) - xm) }
            return den > 0 ? num / den : 0
        }
        let centSlope = slope(last8.map(\.centroid)) / max(1, last8.map(\.centroid).reduce(0, +) / 8)
        let percSlope = slope(last8.map { Float($0.perc) })
        let energySlope = slope(last8.map(\.energyDB))

        // Build-up: rising brightness (riser) with accelerating percussion or rising level, no steady kick.
        let buildup = kickRatio < 0.5 && ((centSlope > 0.01 && percSlope > 0.1) || (centSlope > 0.02 && energySlope > 0.3)
                                           || (percSlope > 0.4 && energySlope > 0))
        // Breakdown: no steady kick and clearly quieter than the loud part of the song.
        let breakdown = !buildup && kickRatio < 0.25 && energyNow < loudRef - 3
        // Drop: after tension (≥ 4 build-up/breakdown beats in the last 32), the low end slams back:
        // low hits on both of the last 2 beats and bass share well above its level during the tension.
        let tensionBeats = beats.suffix(32).filter { $0.section == .buildup || $0.section == .breakdown }
        let tensionBass = tensionBeats.isEmpty ? 0 : tensionBeats.map(\.bassShare).reduce(0, +) / Float(tensionBeats.count)
        let last2 = beats.suffix(2)
        let bassNow = last2.map(\.bassShare).reduce(0, +) / 2
        let drop = tensionBeats.count >= 4 && beatsSinceDrop >= 16 && last2.allSatisfy(\.kick)
            && bassNow >= max(tensionBass * 1.4, tensionBass + 0.08) && (section == .buildup || section == .breakdown)

        let next: AnalysisFrame.Section
        if drop { next = .drop; beatsSinceDrop = 0 }
        else if section == .drop && sectionBeats < 32 && !breakdown && !buildup { next = .drop }
        else if buildup { next = .buildup }
        else if breakdown { next = .breakdown }
        else { next = .groove }
        if next != section { section = next; sectionBeats = 0 }
        beats[beats.count - 1].section = section
        buildupAmt = section == .buildup ? min(1, buildupAmt + 1.0 / 16) : max(0, buildupAmt - 0.25)
    }
}

// SKYFORGE — Apache-2.0
// Sample generator for `AudioParameters` + `AudioEvent`s. Pure Swift and allocation-free in `render`,
// so it can run on the audio thread and be tested on Linux. Mono output; the engine duplicates it.
//
// Engines are built from single cylinder firings. Each one is a pressure pulse with its own strength and a burst of
// exhaust noise; two resonators (the exhaust stack and the cowling) ring with it, and the propeller adds a
// blade-pass thump. Uneven strengths between cylinders give the half-order throb of a real flat engine at idle.
import Foundation

public struct ProceduralSynth: Sendable {
    public let sampleRate: Double
    private var hornPhase = 0.0
    private var noise: UInt32 = 0x1234_5678
    private var windLP = 0.0, windLP2 = 0.0
    private var rumbleLP = 0.0
    private var rainHP = 0.0
    private var cabinLP = 0.0
    private var gustPhase = 0.0
    private var smoothed = AudioParameters()
    private var hornGain = 0.0, gearHornGain = 0.0, gearHornPhase = 0.0
    private var second = EngineSound()
    private var engineA = EngineVoice(seed: 0x9E37_79B9), engineB = EngineVoice(seed: 0x7F4A_7C15)
    private var pumpPhase = 0.0, fanPhase = 0.0, gyroPhase = 0.0, flapPhase = 0.0, gearPhase = 0.0, fanLP = 0.0
    private var brakeLP = 0.0, brakePhase = 0.0
    private var voices: [Voice] = Array(repeating: Voice(), count: 12)

    private struct Voice: Sendable {
        var kind: Kind = .none
        var age = 0.0
        var amp = 0.0
        var lp = 0.0
        enum Kind: Sendable, Equatable { case none, touchdown, flap, thunder, control(ControlSound), gearLock, disconnect }
    }

    /// Two-pole resonator, unity gain at its peak.
    private struct Resonator: Sendable {
        var y1 = 0.0, y2 = 0.0, a1 = 0.0, a2 = 0.0, g = 0.0
        mutating func tune(_ hz: Double, _ q: Double, _ fs: Double) {
            let w = 2 * Double.pi * min(hz, fs * 0.45) / fs, r = exp(-w / (2 * q))
            a1 = 2 * r * cos(w); a2 = -r * r; g = (1 - r) * (1 - 2 * r * cos(2 * w) + r * r).squareRoot()
        }
        @inline(__always) mutating func step(_ x: Double) -> Double {
            let y = g * x + a1 * y1 + a2 * y2
            y2 = y1; y1 = y
            return y
        }
    }

    private struct EngineVoice: Sendable {
        var phase = 0.0                  // firings, 0 … cylinders
        var blade = 0.0, starterPhase = 0.0
        var pulse = 0.0, burst = 0.0, burstLP = 0.0, strength = 1.0, drift = 0.0, propLP = 0.0
        var stack = Resonator(), cowl = Resonator()
        var rng: UInt32
        init(seed: UInt32) { rng = seed }
        @inline(__always) mutating func white() -> Double {
            rng ^= rng << 13; rng ^= rng >> 17; rng ^= rng << 5
            return Double(Int32(bitPattern: rng)) / 2_147_483_648
        }
        /// How strongly each cylinder barks, repeating every two revolutions.
        static let cylinder: [Double] = [1.0, 0.86, 1.07, 0.91, 1.03, 0.88, 1.05, 0.93, 0.98]

        /// Per-buffer coefficients, then `step` per sample.
        struct Setup { var dt, firing, bladeHz, pulseDecay, burstDecay, bright, load, gain, burn, rough, starter, compression: Double; var cylinders: Int }
        mutating func setup(_ e: EngineSound, _ p: EngineProfile, fs: Double) -> Setup {
            let dt = 1 / fs, f = p.firingHz(e.rpm)
            let bright = (0.35 + 0.65 * e.load) * p.exhaustBrightness
            // Pulses shorten as the engine speeds up, so high rpm hums and idle putters.
            let width = min(0.0085, 0.32 / max(f, 8)) * (1.15 - 0.35 * bright)
            stack.tune(118 + 45 * e.load, 2.2, fs); cowl.tune(265 + 60 * e.load, 1.8, fs)
            return Setup(dt: dt, firing: f, bladeHz: p.bladePassHz(e.rpm), pulseDecay: exp(-dt / max(width, 0.0004)),
                         burstDecay: exp(-dt / (0.0022 + 0.004 * (1 - bright))), bright: bright, load: e.load, gain: e.gain,
                         burn: e.firing, rough: e.roughness, starter: e.starter, compression: e.rpm > 20 ? min(1, 300 / e.rpm) : 0, cylinders: p.cylinders)
        }
        @inline(__always) mutating func step(_ s: Setup) -> Double {
            let old = Int(phase)
            phase += s.firing * s.dt * (1 + 0.012 * drift)
            if Int(phase) != old {
                if phase >= Double(s.cylinders) { phase -= Double(s.cylinders) }
                let k = Int(phase) % Self.cylinder.count
                drift = 0.7 * drift + 0.3 * white() * (1 + 3 * s.rough)
                // A rough engine misses: some firings are weak.
                let miss = s.rough > 0 && white() * 0.5 + 0.5 < s.rough * 0.45 ? 0.15 : 1.0
                strength = Self.cylinder[k] * (1 + 0.10 * white()) * miss
                pulse += strength * s.burn
                burst = strength * s.burn
            }
            // Pressure pulse, its noise burst, and the two resonances they excite.
            pulse *= s.pulseDecay; burst *= s.burstDecay
            let w = white()
            burstLP += (w * burst - burstLP) * (0.22 + 0.5 * s.bright)
            let x = pulse - 0.42
            var y = 0.50 * stack.step(x * 2.2) + 0.42 * cowl.step(x * 2.0) * (0.6 + 0.4 * s.bright) + 0.16 * x * s.burn
            y += burstLP * (0.25 + 0.45 * s.bright)
            y *= s.burn
            // Turning over without burning: a soft whoosh per compression, and valve gear.
            if s.burn < 1 {
                let c = 0.5 - 0.5 * cos(2 * .pi * (phase - Double(Int(phase))))
                y += (1 - s.burn) * s.compression * (0.20 * c * w * 0.6 + 0.18 * (c - 0.5))
            }
            if s.starter > 0.001 {
                starterPhase += 2 * .pi * s.dt * (310 + 60 * sin(2 * .pi * phase))
                if starterPhase > 1e4 { starterPhase.formTruncatingRemainder(dividingBy: 2 * .pi) }
                y += s.starter * (0.16 * sin(starterPhase) + 0.10 * sin(2.02 * starterPhase) + 0.06 * sin(5 * starterPhase) + 0.05 * w)
            }
            // Propeller: a rounded thump each time a blade passes, with broadband swish at power.
            blade += 2 * .pi * s.bladeHz * s.dt
            if blade > 1e4 { blade.formTruncatingRemainder(dividingBy: 2 * .pi) }
            let thump = 0.5 + 0.5 * sin(blade)
            propLP += (white() - propLP) * 0.12
            let bladeLevel = min(1, s.bladeHz / 70)
            y += bladeLevel * bladeLevel * ((0.10 + 0.16 * s.load) * (thump * thump * thump * 2 - 0.62) + (0.10 + 0.30 * s.load) * propLP * thump)
            return y * max(s.gain, s.starter * 0.6)
        }
    }

    public init(sampleRate: Double = 48_000) { self.sampleRate = sampleRate }

    public mutating func trigger(_ e: AudioEvent) {
        let slot = voices.firstIndex { $0.kind == .none } ?? 0   // steal the first voice when all are busy
        switch e {
        case .touchdown(let i): voices[slot] = Voice(kind: .touchdown, age: 0, amp: 0.35 + 0.65 * i, lp: 0)
        case .flapMotor: voices[slot] = Voice(kind: .flap, age: 0, amp: 0.25, lp: 0)
        case .thunder(let d): voices[slot] = Voice(kind: .thunder, age: 0, amp: max(0.25, 1 - d / 8_000), lp: 0)
        case .control(let c): voices[slot] = Voice(kind: .control(c), age: 0, amp: 1, lp: 0)
        case .gearLock: voices[slot] = Voice(kind: .gearLock, age: 0, amp: 0.8, lp: 0)
        case .autopilotDisconnect: voices[slot] = Voice(kind: .disconnect, age: 0, amp: 0.22, lp: 0)
        }
    }

    @inline(__always) private mutating func white() -> Double {
        noise ^= noise << 13; noise ^= noise >> 17; noise ^= noise << 5
        return Double(Int32(bitPattern: noise)) / 2_147_483_648
    }

    /// Clicks: a sharp snap, a small body resonance, and a second contact for things with a detent on each side.
    /// (snap level, body Hz, body level, decay per second, delay of the second contact in s).
    private static func click(_ c: ControlSound) -> (snap: Double, hz: Double, body: Double, decay: Double, second: Double) {
        switch c {
        case .toggle: return (0.50, 1_900, 0.30, 140, 0.016)
        case .rocker: return (0.40, 1_150, 0.34, 110, 0.022)
        case .knob: return (0.22, 2_600, 0.16, 220, 0)
        case .key: return (0.16, 1_500, 0.14, 200, 0.045)
        case .lever: return (0.20, 420, 0.34, 60, 0)
        case .breaker: return (0.42, 900, 0.36, 120, 0)
        case .magneto: return (0.44, 1_400, 0.32, 120, 0.030)
        case .latch: return (0.50, 260, 0.60, 38, 0.060)
        case .trimTick: return (0.10, 3_100, 0.07, 300, 0)
        }
    }

    /// Fills `out[0..<frames]` with samples in [-1, 1].
    public mutating func render(_ out: UnsafeMutablePointer<Float>, frames: Int, params raw: AudioParameters) {
        let p = raw.sanitized
        guard frames > 0 else { return }
        let dt = 1 / sampleRate
        let twoPi = 2 * Double.pi
        // Per-buffer smoothing so parameter steps never click.
        let k = 1 - exp(-Double(frames) * dt / 0.05)
        func ease(_ a: inout EngineSound, _ b: EngineSound) {
            a.rpm += (b.rpm - a.rpm) * k; a.gain += (b.gain - a.gain) * k; a.load += (b.load - a.load) * k
            a.firing += (b.firing - a.firing) * k; a.starter += (b.starter - a.starter) * k; a.roughness += (b.roughness - a.roughness) * k
        }
        ease(&smoothed.engine, p.engine)
        let hasSecond = p.secondEngine != nil || second.gain > 0.001
        ease(&second, p.secondEngine ?? EngineSound(rpm: second.rpm))
        smoothed.windGain += (p.windGain - smoothed.windGain) * k
        smoothed.rainGain += (p.rainGain - smoothed.rainGain) * k
        smoothed.rumbleGain += (p.rumbleGain - smoothed.rumbleGain) * k
        smoothed.turbulence += (p.turbulence - smoothed.turbulence) * k
        smoothed.cabinOpenness += (p.cabinOpenness - smoothed.cabinOpenness) * k
        smoothed.stallDepth += (p.stallDepth - smoothed.stallDepth) * k
        let kSlow = 1 - exp(-Double(frames) * dt / 0.12)
        func slow(_ a: inout Double, _ b: Double) { a += (b - a) * kSlow }
        slow(&smoothed.systems.fuelPump, p.systems.fuelPump); slow(&smoothed.systems.avionics, p.systems.avionics)
        slow(&smoothed.systems.gyros, p.systems.gyros); slow(&smoothed.systems.flapMotor, p.systems.flapMotor)
        slow(&smoothed.systems.gearMotor, p.systems.gearMotor); slow(&smoothed.systems.brakes, p.systems.brakes)
        let sys = smoothed.systems

        // Cabin low-pass: headset-closed ~1.4 kHz … open ~6 kHz.
        let cutoff = 1_400 + 4_600 * smoothed.cabinOpenness
        let cabinA = 1 - exp(-twoPi * cutoff * dt)
        let runsA = smoothed.engine.rpm > 15 || smoothed.engine.starter > 0.01
        let runsB = hasSecond && (second.rpm > 15 || second.starter > 0.01)
        let setA = engineA.setup(smoothed.engine, p.profile, fs: sampleRate)
        let setB = engineB.setup(second, p.profile, fs: sampleRate)
        let level = hasSecond ? 0.52 : 0.66
        let reed = p.stallHornKind == .reed

        for n in 0..<frames {
            var x = 0.0
            if runsA { x += level * engineA.step(setA) }
            if runsB { x += level * engineB.step(setB) }

            // Wind: two-pole low-passed noise, modulated by slow gusts.
            let w = white()
            windLP += (w - windLP) * 0.06
            windLP2 += (windLP - windLP2) * 0.06
            gustPhase += twoPi * 0.4 * dt
            let gust = 1 - smoothed.turbulence * 0.5 * (1 - sin(gustPhase) * sin(gustPhase * 0.37 + 1))
            x += smoothed.windGain * 1.3 * windLP2 * 3.0 * gust

            // Rain: high-passed noise with sparse louder drops.
            if smoothed.rainGain > 0.0005 {
                let r = white()
                rainHP += (r - rainHP) * 0.5
                let hp = r - rainHP
                let drop = (white() > 0.9985 - 0.002 * smoothed.rainGain) ? 0.8 : 0
                x += smoothed.rainGain * (0.12 * hp + 0.05 * drop * white())
            }

            // Rolling rumble: very low noise.
            rumbleLP += (white() - rumbleLP) * 0.01
            x += smoothed.rumbleGain * 0.9 * rumbleLP

            // Systems. These go through the panel, not the cabin filter's engine side, so they stay audible.
            var close = 0.0
            if sys.fuelPump > 0.002 {
                pumpPhase += twoPi * 96 * dt
                let s1 = sin(pumpPhase)
                close += sys.fuelPump * (0.030 * s1 * abs(s1) + 0.018 * sin(4 * pumpPhase) + 0.010 * w)
                if pumpPhase > 1e4 { pumpPhase.formTruncatingRemainder(dividingBy: twoPi) }
            }
            if sys.avionics > 0.002 {
                fanLP += (w - fanLP) * 0.10
                fanPhase += twoPi * 392 * dt
                close += sys.avionics * (0.030 * fanLP + 0.0030 * sin(fanPhase))
                if fanPhase > 1e4 { fanPhase.formTruncatingRemainder(dividingBy: twoPi) }
            }
            if sys.gyros > 0.002 {
                gyroPhase += twoPi * (180 + 620 * sys.gyros) * dt
                close += sys.gyros * 0.0035 * (sin(gyroPhase) + 0.5 * sin(2 * gyroPhase))
                if gyroPhase > 1e4 { gyroPhase.formTruncatingRemainder(dividingBy: twoPi) }
            }
            if sys.flapMotor > 0.002 {
                flapPhase += twoPi * (120 + 65 * sys.flapMotor) * dt
                close += sys.flapMotor * (0.055 * sin(flapPhase) + 0.035 * sin(3 * flapPhase) + 0.020 * sin(7.03 * flapPhase)) * (0.85 + 0.15 * w)
                if flapPhase > 1e4 { flapPhase.formTruncatingRemainder(dividingBy: twoPi) }
            }
            if sys.gearMotor > 0.002 {
                gearPhase += twoPi * (150 + 90 * sys.gearMotor) * dt
                close += sys.gearMotor * (0.075 * sin(gearPhase) + 0.045 * sin(2.01 * gearPhase) + 0.030 * sin(6 * gearPhase) + 0.03 * w)
                if gearPhase > 1e4 { gearPhase.formTruncatingRemainder(dividingBy: twoPi) }
            }
            if sys.brakes > 0.002 {
                brakeLP += (w - brakeLP) * 0.05
                brakePhase += twoPi * (640 + 220 * brakeLP) * dt
                close += sys.brakes * (0.10 * brakeLP + 0.010 * sin(brakePhase))
                if brakePhase > 1e4 { brakePhase.formTruncatingRemainder(dividingBy: twoPi) }
            }

            // Stall warning: an electric horn at ~1.8 kHz with a 4 Hz warble, or a reed that climbs in pitch.
            hornGain += ((p.stallHorn ? 1 : 0) - hornGain) * (reed ? 0.0006 : 0.002)
            if hornGain > 0.001 {
                if reed {
                    let d = smoothed.stallDepth
                    hornPhase += twoPi * (520 + 210 * d) * dt * (1 + 0.006 * sin(gustPhase * 23))
                    let s1 = sin(hornPhase)
                    // A reed's buzz: a clipped sine with its even harmonic.
                    close += (0.07 + 0.13 * d) * hornGain * (tanh(3.2 * s1 + 0.6) - 0.35 + 0.25 * sin(2 * hornPhase + 0.4))
                } else {
                    hornPhase += twoPi * 1_800 * dt * (1 + 0.02 * sin(gustPhase * 10))
                    close += 0.12 * hornGain * (sin(hornPhase) + 0.4 * sin(3 * hornPhase))
                }
                if hornPhase > 1e4 { hornPhase.formTruncatingRemainder(dividingBy: twoPi) }
            }
            // Gear warning: a beeping horn, 90 beeps a minute.
            let beep = p.systems.gearHorn && sin(gustPhase * 3.75) > 0
            gearHornGain += ((beep ? 1 : 0) - gearHornGain) * 0.004
            if gearHornGain > 0.001 {
                gearHornPhase += twoPi * 940 * dt
                close += 0.13 * gearHornGain * (sin(gearHornPhase) + 0.35 * sin(3 * gearHornPhase))
                if gearHornPhase > 1e4 { gearHornPhase.formTruncatingRemainder(dividingBy: twoPi) }
            }

            // One-shot voices.
            for v in 0..<voices.count where voices[v].kind != .none {
                voices[v].age += dt
                let t = voices[v].age
                switch voices[v].kind {
                case .touchdown:
                    let env = exp(-t * 7)
                    let thump = sin(twoPi * (55 + 40 * exp(-t * 12)) * t)
                    // Tyre chirp: a short falling squeal as the wheels spin up.
                    let chirp = exp(-t * 22) * sin(twoPi * (1_150 - 1_500 * t) * t) * (0.6 + 0.4 * w)
                    voices[v].lp += (white() - voices[v].lp) * 0.2
                    x += voices[v].amp * env * (0.7 * thump + 0.35 * voices[v].lp)
                    close += voices[v].amp * 0.16 * chirp
                    if t > 0.9 { voices[v].kind = .none }
                case .flap:
                    let env = min(1, t * 20) * (t < 1.4 ? 1 : max(0, 1 - (t - 1.4) * 8))
                    x += voices[v].amp * env * (0.4 * sin(twoPi * 160 * t) + 0.2 * sin(twoPi * 480 * t)) * (0.7 + 0.3 * white())
                    if t > 1.6 { voices[v].kind = .none }
                case .thunder:
                    let env = min(1, t * 3) * exp(-t * 0.7)
                    voices[v].lp += (white() - voices[v].lp) * 0.015
                    x += voices[v].amp * env * voices[v].lp * 6 * (0.6 + 0.4 * sin(twoPi * 3 * t))
                    if t > 7 { voices[v].kind = .none }
                case .control(let c):
                    let s = Self.click(c)
                    func hit(_ t: Double) -> Double {
                        t < 0 ? 0 : s.snap * exp(-t * 900) * w + s.body * exp(-t * s.decay) * sin(twoPi * s.hz * t)
                    }
                    close += 0.55 * (hit(t) + (s.second > 0 ? 0.6 * hit(t - s.second) : 0))
                    if t > 0.25 { voices[v].kind = .none }
                case .gearLock:
                    let env = exp(-t * 16)
                    x += voices[v].amp * env * (0.8 * sin(twoPi * (70 + 60 * exp(-t * 30)) * t) + 0.3 * w * exp(-t * 60))
                    if t > 0.5 { voices[v].kind = .none }
                case .disconnect:
                    let on = t.truncatingRemainder(dividingBy: 0.25) < 0.16
                    close += on ? voices[v].amp * sin(twoPi * 1_250 * t) : 0
                    if t > 1.0 { voices[v].kind = .none }
                case .none: break
                }
            }

            // Cabin filter on the engine, wind and wheels; the cabin's own sounds are added after it. Then soft clip.
            cabinLP += (x - cabinLP) * cabinA
            out[n] = Float(tanh((cabinLP + close) * 1.1))
        }
    }
}

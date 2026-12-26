// SKYFORGE — Apache-2.0
import Foundation
import Testing
import SFFlightModel
import SFSystems
import SFWeather
@testable import SFAudio

@Suite struct AircraftSoundTests {
    typealias T = ProceduralSynthTests
    static func settled(_ p: AudioParameters, seconds: Double = 1) -> [Float] {
        var s = ProceduralSynth(), out: [Float] = []
        for _ in 0..<Int((seconds + 0.6) * 48_000 / 1_024) { out += T.render(&s, frames: 1_024, params: p) }
        return Array(out.suffix(Int(seconds * 48_000)))
    }
    /// Level at one frequency (Goertzel), relative to the sample count.
    static func tone(_ x: [Float], _ hz: Double) -> Double {
        let w = 2 * Double.pi * hz / 48_000
        var a = 0.0, b = 0.0
        for (n, v) in x.enumerated() { a += Double(v) * cos(w * Double(n)); b += Double(v) * sin(w * Double(n)) }
        return (a * a + b * b).squareRoot() * 2 / Double(max(1, x.count))
    }

    @Test func engineNoteFollowsItsFiringRate() {
        var p = AudioParameters(); p.cabinOpenness = 1
        p.engine = EngineSound(rpm: 2_400, load: 0.8, gain: 0.8)
        let x = Self.settled(p)
        // Four cylinders at 2 400 RPM fire 80 times a second.
        #expect(Self.tone(x, 80) > 4 * Self.tone(x, 71))
        #expect(x.allSatisfy { $0.isFinite && abs($0) <= 1 })
        // Loud, but not a square wave: the soft clip must not flatten the peaks.
        #expect(T.rms(x) > 0.05 && T.rms(x) < 0.45)
    }

    @Test func twoEnginesAreLouderThanOneAndOneCanStop() {
        var p = AudioParameters()
        p.engine = EngineSound(rpm: 2_400, load: 0.7, gain: 0.8)
        p.secondEngine = EngineSound(rpm: 0, gain: 0)
        let one = T.rms(Self.settled(p))
        p.secondEngine = EngineSound(rpm: 2_380, load: 0.7, gain: 0.8)
        #expect(T.rms(Self.settled(p)) > one * 1.15)
        #expect(one > 0.03)
    }

    @Test func aStoppedAircraftIsSilentAndEverySwitchIsHeard() {
        var p = AudioParameters(); p.engine.firing = 0
        #expect(T.rms(Self.settled(p)) < 1e-4)
        for c in ControlSound.allCases {
            var s = ProceduralSynth()
            s.trigger(.control(c))
            let click = T.render(&s, frames: 2_400, params: p)
            let after = Array(T.render(&s, frames: 24_000, params: p).suffix(4_800))
            #expect((click.map(abs).max() ?? 0) > 0.03, "\(c)")
            #expect(T.rms(after) < 1e-4, "\(c)")
        }
    }

    @Test func systemsMakeTheirOwnSounds() {
        func level(_ set: (inout SystemSounds) -> Void) -> Double {
            var p = AudioParameters(); p.engine.firing = 0; set(&p.systems)
            return T.rms(Self.settled(p, seconds: 0.5))
        }
        #expect(level { $0.fuelPump = 1 } > 0.008)
        #expect(level { $0.flapMotor = 1 } > 0.02)
        #expect(level { $0.gearMotor = 1 } > 0.02)
        #expect(level { $0.avionics = 1 } > 0.001)
        #expect(level { $0.gearHorn = true } > 0.03)
    }

    @Test func reedHornRisesWithTheStall() {
        var p = AudioParameters(); p.stallHorn = true; p.stallHornKind = .reed
        p.stallDepth = 0.1
        let early = T.rms(Self.settled(p))
        p.stallDepth = 1
        #expect(T.rms(Self.settled(p)) > early * 1.5 && early > 0.02)
    }

    @Test func systemsStateDrivesTheEngineSound() {
        var s = AircraftSystems(coldAndDark: AircraftSystemsLayout())
        let off = AircraftSoundState(s, throttle: 0.5)
        #expect(off.engines.count == s.engines.count)
        s.set(.battery, to: 1)
        var m = AudioModel()
        var o = FlightOutputs(); o.weightOnWheels = true
        _ = m.update(dt: 0.02, time: 0, state: AudioModelTests.state(), outputs: o, inputs: ControlInputs(), weather: .clear,
                     aircraft: AircraftSoundState(engines: [EngineSound(rpm: 150, firing: 0, starter: 1), EngineSound(rpm: 2_000)]))
        #expect(m.params.engine.starter == 1 && m.params.engine.firing == 0)
        #expect(m.params.secondEngine?.rpm == 2_000)
    }
}

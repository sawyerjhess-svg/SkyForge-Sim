// SKYFORGE — Apache-2.0
import Testing
import Foundation
@testable import SFQuickFlight
import SFSystems
import SFFlightModel
import SFInstruments
import SFInput

/// The whole Seminole flown through a session: engines, systems, gear and airframe together.
@Suite struct SeminoleFlightTests {
    static let world = QuickFlightWorld()
    private func session(_ start: QuickFlightStart = .runway, cold: Bool = false) -> QuickFlightSession {
        var s = QuickFlightSession(world: Self.world, start: start, aircraft: Seminole.config, approachSpeed: 45.3, approachFlaps: 0.625, coldAndDark: cold)
        s.setSpeeds(.seminole)
        return s
    }
    /// A steady hand on the controls: holds a pitch or a speed, wings at `bank`, and heading with the rudder.
    private func hold(_ s: inout QuickFlightSession, seconds: Double, throttle: Double, bank: Double = 0, heading: Double? = nil, speed: Double? = nil,
                      pitch: Double? = nil, flaps: Double = 0, stop: (QuickFlightSession) -> Bool = { _ in false }) {
        var integral = 0.0, yaw = 0.0
        let h0 = heading ?? s.data.headingDeg
        for _ in 0..<Int(seconds * 120) {
            var c = s.inputs
            let q = s.state.bodyRates
            var target = pitch ?? 0
            if let v = speed { integral = max(-12, min(12, integral + (s.data.indicatedAirspeedKt - v) * 0.004)); target = 5 + (s.data.indicatedAirspeedKt - v) * 0.7 + integral }
            c.elevator = max(-1, min(1, 0.15 + 0.07 * (target - s.data.pitchDeg) - 0.9 * q.y))
            c.aileron = max(-1, min(1, 0.06 * (bank - s.data.rollDeg) - 0.5 * q.x))
            var dh = h0 - s.data.headingDeg
            if dh > 180 { dh -= 360 }; if dh < -180 { dh += 360 }
            yaw = max(-1, min(1, yaw + dh * 0.0008))
            c.rudder = max(-1, min(1, 0.08 * dh + yaw - 1.2 * q.z))
            c.throttle = throttle; c.flaps = flaps
            s.setInputs(c)
            s.step()
            if stop(s) { return }
        }
    }

    @Test func takeoffRunIsNearThePublishedDistance() {
        var s = session()
        s.gearDownBelowSpeed = nil
        let p0 = s.state.positionNED
        func run(_ s: QuickFlightSession) -> Double { let d = s.state.positionNED - p0; return (d.x * d.x + d.y * d.y).squareRoot() / 0.3048 }
        hold(&s, seconds: 40, throttle: 1, pitch: 0) { $0.data.indicatedAirspeedKt >= Seminole.vr }
        let ground = run(s), t = s.time
        let h0 = s.heightAboveGround
        hold(&s, seconds: 20, throttle: 1, pitch: 8) { $0.heightAboveGround - h0 > 15.24 }
        let over50 = run(s)
        print("SEMINOLE takeoff: rotate at", Int(ground), "ft,", String(format: "%.1f s, 50 ft at", t), Int(over50), "ft", s.data.indicatedAirspeedKt)
        #expect((1_500...2_800).contains(over50), "over 50 ft in \(over50) ft; published 2,200")
    }

    @Test func climbsOnBothEnginesAndOnOne() {
        var s = session(.final)
        s.gearDownBelowSpeed = nil
        s.systems.set(.gear, to: 1)
        hold(&s, seconds: 45, throttle: 1, speed: 88)
        let z0 = s.state.altitude, t0 = s.time
        hold(&s, seconds: 20, throttle: 1, speed: 88)
        let both = (s.state.altitude - z0) / 0.3048 / (s.time - t0) * 60
        // Left engine fails: windmilling first, then feathered.
        s.systems.set(.mixture(1), to: 0)
        hold(&s, seconds: 25, throttle: 1, bank: 3, speed: 88)
        #expect(s.powerplant!.engines[1].rpm > 1_200, "windmills")
        let z1 = s.state.altitude, t1 = s.time
        hold(&s, seconds: 15, throttle: 1, bank: 3, speed: 88)
        let windmill = (s.state.altitude - z1) / 0.3048 / (s.time - t1) * 60
        s.systems.set(.propeller(1), to: 0); s.systems.set(.cowlFlaps(1), to: 0)
        var c = s.inputs; c.throttle = 1; s.setInputs(c)
        hold(&s, seconds: 30, throttle: 1, bank: 3, speed: 88)
        #expect(s.powerplant!.engines[1].isFeathered && s.powerplant!.engines[1].rpm < 5)
        let z2 = s.state.altitude, t2 = s.time
        hold(&s, seconds: 20, throttle: 1, bank: 3, speed: 88)
        let feathered = (s.state.altitude - z2) / 0.3048 / (s.time - t2) * 60
        print("SEMINOLE climb: both", Int(both), "windmilling", Int(windmill), "feathered", Int(feathered), "at", Int(s.state.altitude / 0.3048), "ft ias", s.data.indicatedAirspeedKt, "rudder", s.inputs.rudder)
        #expect((1_150...1_500).contains(both), "both engines \(both); published 1,340")
        #expect((100...330).contains(feathered), "one engine \(feathered); published 212")
        #expect(feathered - windmill > 90)
    }

    @Test func coldStartBothEngines() {
        var s = session(cold: true)
        #expect(s.powerplant!.engines.allSatisfy { $0.rpm == 0 })
        var steps: [String] = []
        for _ in 0..<80 {
            guard let n = s.systems.nextStep else { break }
            if steps.last != n.text { steps.append(n.text) }
            switch n.control {
            case .fuelSelector: s.systems.set(n.control, to: 1)
            case .magnetos: s.systems.set(n.control, to: 3)
            case .parkingBrake: s.systems.set(n.control, to: 0)
            default: s.systems.set(n.control, to: 1)
            }
            for _ in 0..<240 { s.step() }
        }
        print("SEMINOLE start:", steps.joined(separator: " > "))
        #expect(s.systems.nextStep == nil, "stuck at \(String(describing: s.systems.nextStep))")
        #expect(s.powerplant!.engines.allSatisfy { $0.firing && $0.rpm > 600 && $0.rpm < 1_100 }, "\(s.powerplant!.engines.map(\.rpm))")
        #expect(s.data.volts > 13 && s.data.suction > 3.5)
    }

    @Test func gearWarningFollowsPowerAndFlaps() {
        var s = session(.final)
        s.gearDownBelowSpeed = nil
        s.systems.set(.gear, to: 1)
        hold(&s, seconds: 9, throttle: 0.7, speed: 100)
        #expect(s.gearActuator.isUpAndLocked && !s.gearWarning)
        hold(&s, seconds: 3, throttle: 0.1, speed: 100)
        #expect(s.gearWarning && s.data.annunciators.contains("GEAR WARN"))
        s.systems.set(.gear, to: 2)
        hold(&s, seconds: 9, throttle: 0.1, speed: 100)
        #expect(!s.gearWarning && s.gearActuator.isDownAndLocked)
    }

    @Test func crossfeedDrawsFromTheOtherTank() {
        var s = session()
        s.systems.set(.fuelSelector(1), to: 2)     // left engine on crossfeed
        let before = s.systems.tanks
        hold(&s, seconds: 20, throttle: 0.2, pitch: 0)
        #expect(s.systems.tanks[0] == before[0] && s.systems.tanks[1] < before[1])
    }

    @Test func flapLeverHasFourNotches() {
        var s = session()
        var seen: [Double] = []
        for _ in 0..<4 {
            s.update(realDt: 1.0 / 60, device: .init(pressed: [TouchControls.flapsDown]))
            seen.append((s.inputs.flaps * 40).rounded())
            s.update(realDt: 1.0 / 60, device: .init())
        }
        #expect(seen == [10, 25, 40, 40])
    }

    @Test func approachStartIsSettled() {
        var s = session(.final)
        let v0 = s.data.indicatedAirspeedKt
        for _ in 0..<600 { s.step() }
        #expect(!s.crashed && abs(s.state.attitude.euler.roll) < 0.05, "roll \(s.state.attitude.euler.roll)")
        #expect(s.lastOutputs!.trueAirspeed > 40 && s.lastOutputs!.trueAirspeed < 52, "\(v0) \(s.lastOutputs!.trueAirspeed)")
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["SKYFORGE_SCAN"] != nil)) func cruiseSpeedScan() {
        var s = session(.final)
        s.gearDownBelowSpeed = nil; s.systems.set(.gear, to: 1)
        var st = s.state; st.positionNED.z = -2_133
        s.place(state: st, inputs: s.inputs)
        for i in 0...1 { s.systems.set(.mixture(i), to: 0.8); s.systems.set(.cowlFlaps(i), to: 0) }
        for _ in 0..<(120 * 150) {
            var c = s.inputs
            let z = (2_133 - s.state.altitude)
            c.throttle = 1; c.flaps = 0
            c.elevator = max(-1, min(1, 0.05 + 0.07 * (max(-5, min(5, 0.05 * z - 0.4 * -s.state.velocityNED.z)) + 1 - s.data.pitchDeg) - 0.9 * s.state.bodyRates.y))
            c.aileron = max(-1, min(1, -0.06 * s.data.rollDeg - 0.5 * s.state.bodyRates.x)); c.rudder = 0
            s.setInputs(c); s.step()
        }
        print("SEMINOLE cruise 7,000 ft:", s.data.trueAirspeedKt, "kt; engines", s.data.engines.map { "\(Int($0.rpm)) rpm \($0.manifoldInHg) in \($0.fuelFlowGPH) gph" }, "thrust", s.lastOutputs!.thrust, "alpha", s.lastOutputs!.alpha * 57.3, "beta", s.lastOutputs!.beta, "gear", s.inputs.gear, "alt", s.state.altitude, "elev", s.inputs.elevator, "vz", s.state.velocityNED.z, "roll", s.data.rollDeg)
        #expect(abs(s.data.trueAirspeedKt - 162) < 8)
    }
}

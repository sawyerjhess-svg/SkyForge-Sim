// SKYFORGE — Apache-2.0
import Testing
import Foundation
@testable import SFQuickFlight
import SFSystems
import SFFlightModel
import SFMath
import SFInstruments
import SFInput
import SFGameplay

/// The whole SF.260E flown through a session against its published numbers (sources in `SF260`).
@Suite struct SF260FlightTests {
    static let world = QuickFlightWorld()
    private func session(_ start: QuickFlightStart = .runway, cold: Bool = false) -> QuickFlightSession {
        var s = QuickFlightSession(world: Self.world, start: start, aircraft: SF260.config, approachSpeed: 43.7, approachFlaps: 0.4, coldAndDark: cold)
        s.setSpeeds(.sf260)
        s.gearDownBelowSpeed = nil
        return s
    }
    /// In the air at a height (m) and speed (kt true), gear and flaps up.
    private func flying(_ altitude: Double, _ knots: Double) -> QuickFlightSession {
        var s = session(.final)
        s.systems.set(.gear, to: 1)
        let t = s.model.trimLevel(trueAirspeed: knots * 0.514444, altitude: altitude, flaps: 0, gear: 0)
        s.place(state: AircraftState(positionNED: SIMD3(0, 0, -altitude), velocityBody: t.state.velocityBody, attitude: Quaternion(roll: 0, pitch: t.alpha, yaw: 0), bodyRates: .zero), inputs: t.inputs)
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
        let p0 = s.state.positionNED
        func run(_ s: QuickFlightSession) -> Double { let d = s.state.positionNED - p0; return (d.x * d.x + d.y * d.y).squareRoot() / 0.3048 }
        hold(&s, seconds: 30, throttle: 1, pitch: 0, flaps: 0.4) { $0.data.indicatedAirspeedKt >= SF260.vr }
        let h0 = s.heightAboveGround
        hold(&s, seconds: 15, throttle: 1, pitch: 9, flaps: 0.4) { $0.lastOutputs?.weightOnWheels == false }
        let roll = run(s)
        hold(&s, seconds: 15, throttle: 1, pitch: 11, flaps: 0.4) { $0.heightAboveGround - h0 > 15.24 }
        let over50 = run(s)
        #expect((700...1_250).contains(roll), "ground roll \(roll) ft; published 820 to 1,260")
        #expect((1_250...2_000).contains(over50), "over 50 ft in \(over50) ft; published 1,610 to 1,988")
    }

    @Test func climbsAndCruisesAtThePublishedSpeeds() {
        var s = flying(300, 120)
        hold(&s, seconds: 25, throttle: 1, speed: SF260.vy)
        let z0 = s.state.altitude, t0 = s.time
        hold(&s, seconds: 20, throttle: 1, speed: SF260.vy)
        let climb = (s.state.altitude - z0) / 0.3048 / (s.time - t0) * 60
        #expect((1_500...1_900).contains(climb), "\(climb) ft/min; published 1,500 to 1,800")
        // Level at full throttle, low and at 6,000 ft.
        for (feet, range) in [(1_500.0, 178.0...195.0), (6_000, 172.0...195.0)] {
            var c = flying(feet * 0.3048, 175)
            let height = c.state.altitude
            var climbError = 0.0, integral = 0.0
            for _ in 0..<(60 * 120) {
                var i = c.inputs
                climbError = max(-4, min(4, 0.1 * (height - c.state.altitude))) + c.state.velocityNED.z
                integral = max(-6, min(6, integral + climbError * 0.004))
                i.elevator = max(-1, min(1, 0.05 * (climbError * 0.8 + integral - c.data.pitchDeg) - 0.6 * c.state.bodyRates.y))
                i.aileron = max(-1, min(1, -0.06 * c.data.rollDeg - 0.4 * c.state.bodyRates.x)); i.rudder = 0
                i.throttle = 1; c.setInputs(i); c.step()
            }
            #expect(range.contains(c.data.trueAirspeedKt), "\(c.data.trueAirspeedKt) kt at \(feet) ft")
        }
    }

    @Test func stallsNearThePublishedSpeeds() {
        for (flaps, gear, target) in [(0.0, 1.0, SF260.vs1), (1.0, 2.0, SF260.vso)] {
            var s = flying(1_500, 95)
            s.systems.set(.gear, to: gear)
            hold(&s, seconds: 8, throttle: 0.3, speed: 85, flaps: flaps)
            var slowest = 200.0
            var pitch = s.data.pitchDeg
            for _ in 0..<70 {
                pitch = min(pitch + 0.4, 30)
                hold(&s, seconds: 0.5, throttle: 0.0, pitch: pitch, flaps: flaps) { $0.lastOutputs!.stalled }
                slowest = min(slowest, s.data.indicatedAirspeedKt)
                if s.lastOutputs!.stalled { break }
            }
            #expect(abs(slowest - target) < 7, "\(slowest) kt with flaps \(flaps); published \(target)")
        }
    }

    /// "Make it fast and fun to fly": a full roll in about three seconds, a loop from cruise within the airframe's limits.
    @Test func rollsQuicklyAndLoops() {
        var s = flying(1_500, 170)
        var c = s.inputs; c.aileron = 1; c.throttle = 1; s.setInputs(c)
        var fastest = 0.0, turned = 0.0, clock = 0.0
        while turned < 2 * .pi && clock < 10 { s.step(); clock += 1.0 / 120; turned += s.state.bodyRates.x / 120; fastest = max(fastest, s.state.bodyRates.x) }
        #expect(clock < 3.6 && fastest * 180 / .pi > 115 && fastest * 180 / .pi < 190, "\(clock) s, \(fastest * 180 / .pi) deg/s")

        s = flying(1_500, 180)
        var pitched = 0.0, most = 0.0, least = 300.0, top = s.state.altitude
        for _ in 0..<(40 * 120) where pitched < 2 * .pi {
            var c = s.inputs
            let g = s.lastOutputs?.loadFactor ?? 1
            c.elevator = max(0, min(1, 0.25 + ((s.data.indicatedAirspeedKt > 100 ? 4.0 : 2.0) - g) * 0.10 - 0.3 * s.state.bodyRates.y)); c.throttle = 1
            c.aileron = max(-1, min(1, -0.8 * s.state.bodyRates.x)); c.rudder = 0
            s.setInputs(c); s.step()
            pitched += s.state.bodyRates.y / 120; most = max(most, s.lastOutputs!.loadFactor); least = min(least, s.lastOutputs!.trueAirspeed / 0.514444); top = max(top, s.state.altitude)
        }
        #expect(pitched >= 2 * .pi && most < 5.5 && least > 50, "pitched \(pitched), \(most) g, slowest \(least) kt")
    }

    @Test func coldStartByTheNextSteps() {
        var s = session(cold: true)
        #expect(s.powerplant!.engines.count == 1 && s.powerplant!.engines[0].rpm == 0)
        for _ in 0..<60 {
            guard let n = s.systems.nextStep else { break }
            switch n.control {
            case .fuelSelector: s.systems.set(n.control, to: Double(s.systems.layout.fuelPositions.firstIndex(of: .both)!))
            case .magnetos: s.systems.set(n.control, to: 3)
            case .parkingBrake: s.systems.set(n.control, to: 0)
            default: s.systems.set(n.control, to: 1)
            }
            for _ in 0..<240 { s.step() }
        }
        #expect(s.systems.nextStep == nil, "stuck at \(String(describing: s.systems.nextStep))")
        #expect(s.powerplant!.engines[0].firing && s.powerplant!.engines[0].rpm > 550 && s.powerplant!.engines[0].rpm < 1_100)
        #expect(s.data.volts > 26 && s.data.annunciators.isEmpty)
    }

    @Test func gearWorksAndWarns() {
        var s = flying(1_000, 110)
        #expect(!s.gearWarning)
        hold(&s, seconds: 3, throttle: 0, speed: 100)
        #expect(s.gearWarning, "gear up at idle")
        s.systems.set(.gear, to: 2)
        hold(&s, seconds: SF260.gearTravelTime + 1, throttle: 0.2, speed: 100)
        #expect(s.inputs.gear > 0.999 && !s.gearWarning)
        hold(&s, seconds: 5, throttle: 0.4, speed: 95, flaps: 0.4)
        #expect(!s.gearWarning && abs(s.flapPosition - 0.4) < 1e-6)
    }

    /// The propeller has no feather position, and an engine that stops leaves a glide.
    @Test func glidesWithTheEngineStopped() {
        var s = flying(1_500, 110)
        s.systems.failEngine(0)
        hold(&s, seconds: 15, throttle: 0.5, speed: 100)
        let z0 = s.state.altitude, p0 = s.state.positionNED
        hold(&s, seconds: 20, throttle: 0.5, speed: 100)
        let d = s.state.positionNED - p0, ratio = (d.x * d.x + d.y * d.y).squareRoot() / (z0 - s.state.altitude)
        #expect((6...12).contains(ratio) && !s.powerplant!.engines[0].isFeathered)
    }
}

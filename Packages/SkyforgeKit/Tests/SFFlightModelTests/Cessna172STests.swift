// SKYFORGE — Apache-2.0
// The 172S against its published figures (handbook, EASA data sheet, product card; see `Cessna172S.swift`).
import Foundation
import Testing
import SFMath
import SFAtmosphere
@testable import SFFlightModel

@Suite struct Cessna172STests {
    static let kt = 0.514_444, ft = 0.3048
    let c = AircraftConfig.c172s
    var model: FlightModel { FlightModel(config: c) }

    /// Highest level speed (KTAS) with a share of rated sea-level power.
    func levelSpeed(altitudeFt: Double, power: Double) -> Double {
        var lo = 80.0, hi = 180.0
        let sigma = ISA.state(geometricAltitude: altitudeFt * Self.ft).density / ISA.seaLevelDensity
        let available = 1.132 * sigma - 0.132
        for _ in 0..<30 {
            let v = (lo + hi) / 2
            let t = model.trimLevel(trueAirspeed: v * Self.kt, altitude: altitudeFt * Self.ft)
            if t.inputs.throttle * available > power { hi = v } else { lo = v }
        }
        return (lo + hi) / 2
    }

    @Test func maximumAndCruiseSpeeds() {
        let top = levelSpeed(altitudeFt: 150, power: 1), cruise = levelSpeed(altitudeFt: 8_500, power: 0.75)
        #expect(abs(top - 126) < 2, "sea level \(top) kt")
        #expect(abs(cruise - 124) < 4, "8,500 ft at 75% \(cruise) kt")
    }

    @Test func climbRateAtSeaLevelAndCeiling() {
        func climb(_ altitude: Double, _ kcas: Double) -> Double {
            let rho = ISA.state(geometricAltitude: altitude).density
            let v = kcas * Self.kt * (ISA.seaLevelDensity / rho).squareRoot()
            let t = model.trimLevel(trueAirspeed: v, altitude: altitude)
            var full = t.inputs; full.throttle = 1
            let o0 = model.outputs(t.state, inputs: t.inputs, environment: FlightEnvironment()), o1 = model.outputs(t.state, inputs: full, environment: FlightEnvironment())
            return (o1.thrust - o0.thrust) * v / (c.mass * ISA.g0) / Self.ft * 60
        }
        #expect(abs(climb(50, 74) - 730) < 45, "\(climb(50, 74)) fpm")
        // The published ceiling is where 100 ft/min is left.
        #expect(abs(climb(14_000 * Self.ft, 68) - 100) < 90, "\(climb(14_000 * Self.ft, 68)) fpm at 14,000 ft")
    }

    @Test func stallSpeedsReadAsPublished() throws {
        let cal = try #require(c.airspeedCalibration)
        for (flaps, kcas, kias) in [(0.0, 53.0, 48.0), (1.0, 48.0, 40.0)] {
            let v = model.designStallSpeed(altitude: 0, flaps: flaps) / Self.kt
            #expect(abs(v - kcas) < 0.7, "\(v)")
            #expect(abs(cal.indicated(calibratedKt: v, flaps: flaps) - kias) < 1.2)
        }
        #expect(cal.indicated(calibratedKt: 160, flaps: 0) == 163 && cal.indicated(calibratedKt: 0, flaps: 0) == 0)
    }

    @Test func takeoffRoll() {
        // Short-field technique: full power, lift off at 51 KIAS or so with 10° of flap, sea level.
        var s = AircraftState(positionNED: SIMD3(0, 0, -1.22), velocityBody: .zero, attitude: .identity, bodyRates: .zero)
        var i = ControlInputs(throttle: 1, flaps: 1.0 / 3)
        let env = FlightEnvironment()
        for _ in 0..<(60 * 120) {
            let o = model.outputs(s, inputs: i, environment: env)
            let v = o.calibratedAirspeed / Self.kt
            i.rudder = min(1, max(-1, -6 * s.attitude.euler.yaw - 3 * s.bodyRates.z))
            i.aileron = min(1, max(-1, -4 * s.attitude.euler.roll - s.bodyRates.x))
            i.elevator = v > 50 ? 0.45 : 0
            if s.altitude > 1.45 { break }
            s = model.step(s, inputs: i, environment: env, dt: 1.0 / 120)
        }
        #expect(abs(s.positionNED.x / Self.ft - 960) < 150, "\(s.positionNED.x / Self.ft) ft")
    }

    @Test func glideRatioIsAboutNine() {
        // Engine out with the propeller windmilling, at 68 KIAS.
        var i = ControlInputs(); i.engineFailureMask = 1
        let v = 68 * Self.kt
        let t = model.trimLevel(trueAirspeed: v, altitude: 1_000 * Self.ft)
        i.elevator = t.inputs.elevator
        let o = model.outputs(t.state, inputs: i, environment: FlightEnvironment())
        // Take gravity out of the total force and project the rest on the flight path.
        let w = c.mass * ISA.g0, fx = o.forceBody.x + w * sin(t.alpha), fz = o.forceBody.z - w * cos(t.alpha)
        let drag = -(fx * cos(t.alpha) + fz * sin(t.alpha))
        let ratio = c.mass * ISA.g0 / drag
        #expect(ratio > 8.2 && ratio < 10.2, "\(ratio)")
    }

    @Test func trainerIsStableAndControllable() {
        for (kt, flaps) in [(65.0, 1.0), (74.0, 0.0), (110.0, 0.0)] {
            let t = model.trimLevel(trueAirspeed: kt * Self.kt, altitude: 300, flaps: flaps)
            #expect(t.converged && abs(t.inputs.elevator) < 0.7, "\(kt) kt elevator \(t.inputs.elevator)")
        }
    }
}

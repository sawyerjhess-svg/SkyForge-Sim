// SKYFORGE — Apache-2.0
import Testing
import Foundation
@testable import SFFlightModel

/// The Seminole's engine and propeller on their own, against published figures.
@Suite struct ConstantSpeedEngineTests {
    private let still = EngineAir(density: 1.225, pressure: 101_325, temperature: 288.15, axialSpeed: 0)
    private let climb = EngineAir(density: 1.225, pressure: 101_325, temperature: 288.15, axialSpeed: 45)

    @Test func fullPowerIsRatedPowerAndTheGovernorHolds() {
        var c = EngineControls(throttle: 1)
        var e = ConstantSpeedEngine.running(spec: Seminole.engine(right: false), controls: c, air: climb)
        for _ in 0..<1_200 { e.step(c, air: climb, dt: 1.0 / 120) }
        #expect(abs(e.rpm - 2_700) < 40, "\(e.rpm)")
        #expect((170...186).contains(e.shaftPower / 745.7), "\(e.shaftPower / 745.7) hp")
        c.propeller = 0.6
        for _ in 0..<1_200 { e.step(c, air: climb, dt: 1.0 / 120) }
        #expect((1_500...2_690).contains(e.rpm) && e.manifoldInHg > 25, "lower rpm at the same throttle: \(e.rpm)")
    }

    @Test func feathersInFlightInThePublishedTimeAndNotBelowTheLatches() {
        var c = EngineControls(throttle: 0.2)
        var e = ConstantSpeedEngine.running(spec: Seminole.engine(right: true), controls: c, air: climb)
        c.propeller = 0; c.mixture = 0; c.canFire = false; c.throttle = 0
        var t = 0.0
        while !e.isFeathered && t < 30 { e.step(c, air: climb, dt: 1.0 / 120); t += 1.0 / 120 }
        #expect((6...17).contains(t), "feathered in \(t) s; published 10 to 17")
        // Shut down on the ground the latches hold fine pitch, so the next start is not against feathered blades.
        c = EngineControls(throttle: 0)
        var g = ConstantSpeedEngine.running(spec: Seminole.engine(right: true), controls: c, air: still)
        c.mixture = 0; c.canFire = false
        for _ in 0..<2_400 { g.step(c, air: still, dt: 1.0 / 120) }
        c.propeller = 0
        for _ in 0..<2_400 { g.step(c, air: still, dt: 1.0 / 120) }
        #expect(!g.isFeathered && g.rpm < 50)
    }

    @Test func aWindmillingPropellerDragsAndAFeatheredOneBarely() {
        var c = EngineControls(throttle: 0); c.canFire = false; c.mixture = 0
        var e = ConstantSpeedEngine.running(spec: Seminole.engine(right: true), controls: EngineControls(throttle: 0.2), air: climb)
        for _ in 0..<600 { e.step(c, air: climb, dt: 1.0 / 120) }
        let windmill = e.force.thrust
        c.propeller = 0
        for _ in 0..<3_600 { e.step(c, air: climb, dt: 1.0 / 120) }
        #expect(windmill < -150 && e.force.thrust > windmill * 0.35, "\(windmill) then \(e.force.thrust) N")
    }

    /// The SF.260's: 260 hp, fuel injected, and a propeller that has no feather stop.
    @Test func theSixCylinderEngineGivesItsRatedPowerAndDoesNotFeather() {
        var c = EngineControls(throttle: 1)
        var e = ConstantSpeedEngine.running(spec: SF260.engine, controls: c, air: climb)
        for _ in 0..<1_200 { e.step(c, air: climb, dt: 1.0 / 120) }
        #expect(abs(e.rpm - 2_700) < 40, "\(e.rpm)")
        #expect((250...270).contains(e.shaftPower / 745.7), "\(e.shaftPower / 745.7) hp")
        c.propeller = 0; c.mixture = 0; c.canFire = false; c.throttle = 0
        for _ in 0..<2_400 { e.step(c, air: climb, dt: 1.0 / 120) }
        #expect(!e.isFeathered && e.rpm > 300, "the wind keeps turning it: \(e.rpm)")
    }

    @Test func staysFiniteWithBadInput() {
        var e = ConstantSpeedEngine.running(spec: Seminole.engine(right: true), controls: EngineControls(throttle: 1), air: climb)
        var c = EngineControls(throttle: .nan); c.mixture = .infinity; c.propeller = -.infinity
        for _ in 0..<240 { e.step(c, air: EngineAir(density: .nan, pressure: 0, temperature: -5, axialSpeed: .infinity), dt: 1.0 / 120) }
        #expect(e.rpm.isFinite && e.force.thrust.isFinite && e.manifoldPressure.isFinite)
    }
}

// SKYFORGE — Apache-2.0
import Testing
import Foundation
import SFFlightModel
import SFInput
import SFInstruments
import SFMath
import SFPreview
import SFSystems
@testable import SFQuickFlight

@Suite struct DetailedAircraftTests {
    static let model = QuickFlightWorld.aircraftModel(for: AircraftConfig.c172s.id)!

    static func session(cold: Bool = false) -> QuickFlightSession {
        QuickFlightSession(world: QuickFlightWorld(), start: .runway, aircraft: .c172s, approachSpeed: 33, approachFlaps: 1, wind: .zero, coldAndDark: cold)
    }

    @Test func theModelHasThePublishedSizeAndIsSound() {
        let m = Self.model, s = m.exteriorAtRest
        let xs = s.positions.map(\.x), ys = s.positions.map(\.y), zs = s.positions.map(\.z)
        #expect(abs(Double(ys.max()! - ys.min()!) - 11.0) < 0.15, "wing span")
        #expect(abs(Double(xs.max()! - xs.min()!) - 8.28) < 0.25, "length")
        #expect(abs(Double(zs.max()! - zs.min()!) - 2.72) < 0.35, "height")
        #expect(m.triangleCount > 200_000 && m.triangleCount < 500_000)
        for soup in [m.exterior, m.cabin] + (m.exteriorParts + m.cabinParts).map(\.mesh) {
            #expect(soup.triangleCount > 0)
            #expect(soup.positions.allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite })
            #expect(soup.normals.allSatisfy { abs(($0 * $0).sum() - 1) < 0.02 })
        }
    }

    @Test func everythingThatShouldMoveHasAPart() {
        let c = Self.model.channels
        for want in [RigChannel.leftAileron, .rightAileron, .elevator, .rudder, .flap, .trim, .yokePitch, .yokeRoll, .pedals, .flapLever, .parkingBrake, .noseSteer,
                     .wheelSpin, .throttle(0), .mixture(0), .propeller(0), .needle("compass"), .switch("key.0"), .switch("battery"), .switch("fuelSelector.0")] {
            #expect(c.contains(want), "\(want.name)")
        }
    }

    /// Every switch in the cabin works something in the systems model.
    @Test func everySwitchIsConnected() {
        let levers: Set = ["throttle.0", "flaps", "trim"]
        let s = AircraftSystems(ready: AircraftSystemsLayout(config: .c172s))
        for p in Self.model.cabinParts {
            guard let id = p.control, !levers.contains(id), !id.hasPrefix("key.") else { continue }
            #expect(SystemControlID(name: id) != nil, "\(id)")
            if !id.hasPrefix("mixture") { #expect(s.tapped(id) != nil, "\(id)") }
        }
    }

    @Test func controlNamesRoundTrip() {
        for g in AircraftSystems(ready: AircraftSystemsLayout(config: .c172s)).panel { for c in g.controls { #expect(SystemControlID(name: c.id.name) == c.id) } }
        #expect(SystemControlID(name: "generator") == nil && SystemControlID(name: "breaker.nothing") == nil && SystemControlID(name: "") == nil)
    }

    /// Looking steeply down past a window sill must meet the cabin or the glass. The airframe's inner faces are not
    /// drawn from the cabin, so a gap between the liner and the skin there shows the ground through the airplane.
    @Test func noDaylightUnderTheWindowSills() {
        let cabin = Self.model.cabin, glass = Self.model.exterior, eye = SIMD3<Float>(Self.model.eye)
        var open: [SIMD3<Float>] = []
        for azimuth in stride(from: Float(-94), through: -40, by: 3) {
            for elevation in stride(from: Float(-49), through: -34, by: 1) {
                let a = azimuth * .pi / 180, e = elevation * .pi / 180
                open.append(SIMD3(cos(e) * cos(a), cos(e) * sin(a), -sin(e)))
            }
        }
        func cross(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> SIMD3<Float> {
            SIMD3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
        }
        for (soup, glassOnly) in [(cabin, false), (glass, true)] {
            for t in 0..<soup.triangleCount where !glassOnly || soup.material[t] == .canopy {
                let p = soup.positions[3 * t]
                guard p.y < -0.2, p.z > -0.9, p.x > -1.2 else { continue }
                let u = soup.positions[3 * t + 1] - p, v = soup.positions[3 * t + 2] - p, s = eye - p, q = cross(s, u)
                open.removeAll { d in
                    let h = cross(d, v), det = (u * h).sum()
                    guard abs(det) > 1e-12 else { return false }
                    let b = (s * h).sum() / det, c = (d * q).sum() / det
                    return b >= 0 && c >= 0 && b + c <= 1 && (v * q).sum() / det > 0
                }
            }
        }
        #expect(open.isEmpty, "\(open.count) sight lines reach the ground")
    }

    /// Pulling the throttle back slows the propeller you see and hear, gradually.
    @Test func thePropellerSlowsWithTheThrottle() {
        var s = Self.session(), rig = RigAnimator()
        s.mapper = InputMapper(profiles: [.defaults, .touchDefaults, .keyboardMouseDefaults])
        s.systems.set(.parkingBrake, to: 1)
        func run(_ seconds: Double, throttle: Double) -> (rpm: Double, speed: Double, turn: Double) {
            var turn = 0.0, device = InputMapper.DeviceState()
            device.analog = [TouchControls.throttle: throttle]
            for _ in 0..<Int(seconds * 60) {
                s.update(realDt: 1.0 / 60, device: device)
                let before = rig.pose[.propellerFan(0)]
                s.animate(&rig, dt: 1.0 / 60)
                turn += (rig.pose[.propellerFan(0)] - before).remainder(dividingBy: 2 * .pi)
            }
            return (s.data.rpm, rig.pose[.propellerSpeed(0)], turn / seconds)
        }
        _ = run(5, throttle: 1)
        let full = run(2, throttle: 1), falling = run(0.2, throttle: 0)
        _ = run(4, throttle: 0)
        let idle = run(2, throttle: 0)
        #expect(full.rpm > 2_200 && idle.rpm < 900)
        #expect(falling.rpm < full.rpm - 100 && falling.rpm > idle.rpm + 500, "it loses speed over about a second, not at once")
        #expect(idle.speed < full.speed * 0.45 && idle.turn < full.turn * 0.55)
    }

    /// Screen frames don't line up with simulation steps; the airplane must still move evenly from frame to frame.
    @Test func motionIsEvenBetweenFrames() {
        var s = QuickFlightSession(world: QuickFlightWorld(), start: .final, aircraft: .c172s, approachSpeed: 34, approachFlaps: 0, wind: .zero)
        var last = s.positionENU, moves: [Double] = []
        for _ in 0..<120 {
            s.update(realDt: 1 / 59.0, device: InputMapper.DeviceState())
            let p = s.positionENU, d = p - last
            moves.append((d * d).sum().squareRoot()); last = p
        }
        let changes = zip(moves, moves.dropFirst()).map { abs($1 - $0) }
        #expect(moves[60] > 0.4 && changes.dropFirst(2).max()! < 0.01, "largest change \(changes.max()!) m")
    }

    /// Rudder on the runway turns the airplane; it never tips it over, at any speed on the ground.
    @Test(arguments: [10.0, 20, 30, 40, 50], [0.5, 1.0])
    func steeringOnTheRunwayDoesNotTipIt(knots: Double, rudder: Double) {
        let c = AircraftConfig.c172s, model = FlightModel(config: c), env = FlightEnvironment()
        var s = AircraftState(positionNED: SIMD3(0, 0, -1.2), velocityBody: SIMD3(knots * 0.5144, 0, 0), attitude: Quaternion(roll: 0, pitch: 0, yaw: 0), bodyRates: .zero)
        var input = ControlInputs(), worst = 0.0
        for i in 0..<(6 * 120) {
            input.rudder = i > 60 ? rudder : 0
            s = model.step(s, inputs: input, environment: env, dt: 1.0 / 120)
            worst = max(worst, abs(s.attitude.euler.roll) * 180 / .pi)
        }
        #expect(worst < 9, "rolled \(worst) degrees")
        #expect(s.attitude.euler.yaw * 180 / .pi > 8, "it still turns: \(s.attitude.euler.yaw * 180 / .pi)")
    }

    /// The default view shows both displays, whole, on a phone.
    @Test func theDefaultViewShowsTheDisplays() {
        let m = Self.model, v = CockpitView(m), a = Cockpit.axes(HeadLook(), lookDown: v.lookDown), t = tan(v.verticalFOVDegrees * .pi / 360), aspect = 19.5 / 9
        for s in m.screens where s.id != "standby" {
            for c in s.corners {
                let d = c - v.eye, f = (d * a.forward).sum()
                #expect(f > 0.2 && abs((d * a.right).sum() / f) < t * aspect && abs((d * a.up).sum() / f) < t, "\(s.id)")
            }
        }
        // The horizon stays in view.
        #expect(tan(v.lookDown) < t * 0.9)
    }

    @Test func tapsReachDisplaysAndSwitches() {
        let m = Self.model, map = CockpitTouchMap(m), v = CockpitView(m)
        func toward(_ p: SIMD3<Double>) -> SIMD3<Double> { let d = p - v.eye; return d / (d * d).sum().squareRoot() }
        for s in m.screens where s.id != "standby" { #expect(map.hit(eye: v.eye, ray: toward((s.corners[0] + s.corners[2]) / 2)) == .screen(s.id)) }
        for id in ["battery", "generator.0", "avionics", "beacon", "pitotHeat", "key.0"] {
            let t = map.targets.first { $0.id == id }!
            #expect(map.hit(eye: v.eye, ray: toward(t.centre)) == .control(id), "\(id)")
        }
        #expect(map.hit(eye: v.eye, ray: SIMD3(0, 0, -1)) == nil)
    }

    /// Switches alone take the aircraft from cold and dark to a running engine, and the parts follow.
    @Test func itStartsFromTheCockpitSwitches() {
        var s = Self.session(cold: true), rig = RigAnimator()
        func tap(_ id: String) { let t = s.systems.tapped(id)!; s.systems.set(t.id, to: t.value) }
        func run(_ seconds: Double) { for _ in 0..<Int(seconds * 120) { s.step() }; for _ in 0..<60 { s.animate(&rig, dt: 1.0 / 30) } }
        run(0.1)
        #expect(!s.data.displayPowered && rig.pose[.switch("battery")] == 0 && rig.pose[.propellerBlur(0)] == 0)
        for id in ["battery", "generator.0", "beacon", "fuelPump.0"] { tap(id) }
        while s.systems.value(.fuelSelector(0)) != 3 { tap("fuelSelector.0") }
        s.systems.set(.mixture(0), to: 1)
        run(2)
        for _ in 0..<4 { tap("key.0") }
        #expect(s.systems.keyPosition(0) == 4)
        run(6)
        s.systems.set(.starter(0), to: 0); tap("avionics")
        run(3)
        #expect(s.systems.engines[0].running && s.data.displayPowered)
        #expect(s.data.rpm > 500 && rig.pose[.propellerBlur(0)] > 0.5)
        #expect(rig.pose[.switch("key.0")] == 3 && rig.pose[.switch("battery")] == 1 && rig.pose[.switch("fuelSelector.0")] == 3 && rig.pose[.mixture(0)] > 0.95)
        let r = s.displayReadings
        #expect(r.engines.count == 1 && r.engines[0].oilPressurePSI > 25 && r.volts > 24 && r.fuel.count == 2 && r.suction != nil)
        // A running engine's key goes around the magnetos and never to off.
        for _ in 0..<6 { tap("key.0"); #expect(s.systems.engines[0].magnetos != .off) }
    }

    @Test func displaysDrawForEveryScreenAndGoDarkWithoutPower() {
        var s = Self.session()
        for _ in 0..<120 { s.step() }
        for screen in Self.model.screens {
            let lit = CockpitDisplays.draw(screen.id, data: s.data, readings: s.displayReadings, title: "N72SKY")
            #expect(lit.commands.count > 20)
            #expect(abs(lit.width / lit.height - Double(screen.pixelWidth) / Double(screen.pixelHeight)) < 1e-9)
            var off = s.data; off.displayPowered = false
            let dark = CockpitDisplays.draw(screen.id, data: off, readings: s.displayReadings)
            #expect((dark.commands.count < 3) == (screen.id != "standby"))
        }
        var bad = DisplayReadings(); bad.engines = [EngineReadings()]; bad.engines[0].rpm = .nan; bad.volts = .infinity; bad.position = Point2(.nan, 0); bad.time = .nan
        _ = MultiFunctionDisplay.draw(s.data, bad)
    }

    /// Wheels sit on the ground at rest: the struts carry the weight.
    @Test func gearCompressesUnderTheWeight() {
        var s = Self.session()
        for _ in 0..<360 { s.step() }
        #expect(s.gearCompression.allSatisfy { $0 > 0.005 && $0 < 0.3 }, "\(s.gearCompression)")
    }
}

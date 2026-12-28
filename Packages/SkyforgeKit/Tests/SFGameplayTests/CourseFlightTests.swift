import Testing
import Foundation
import SFMath
import SFFlightModel
import SFQuickFlight
import SFSystems
@testable import SFGameplay

extension LessonFlight {
    var objective: Int { director.runtime?.objectiveIndex ?? -1 }

    /// Flies a whole lesson the way its text says to, one objective after another, reading only what a pilot can see.
    mutating func flyTheLesson(limit: Double = 3_000) {
        while !isFinished && session.time < limit {
            let index = objective, began = session.time
            turned = 0; previousNose = nil
            guard let o = director.runtime?.currentObjective else { return }
            while !isFinished && objective == index && session.time < limit && session.time - began < 1_500 { flyObjective(o, since: began) }
            if objective == index && !isFinished { return }
        }
    }

    mutating func flyOnce() { if let o = director.runtime?.currentObjective { flyObjective(o, since: 0) } }
    private mutating func flyObjective(_ o: MissionObjective, since began: Double) {
        let p = local
        switch o.kind {
        case .checklist(let items): set(items)
        case .taxi(let w, let maxSpeed): taxi(to: w, speed: maxSpeed * 0.7)
        case .pickup:
            var u = ControlInputs(); u.brakes = 0.6; fly(u)
        case .towerClearance(.takeoff):
            var u = ControlInputs(); u.brakes = 1; fly(u)
        case .towerClearance(.land):
            // Keep going round toward the final approach while waiting.
            step(course: atan2(-p.right, -2_300 - p.along), up: 220, knots: 75, flaps: 1.0 / 3)
        case .shortTakeoff:
            takeOff(rotate: 51 * (session.aircraft.mass / 1_156.7).squareRoot(), pitch: 0.17, flaps: 1.0 / 3, until: 18)
        case .takeoff:
            if session.heightAboveGround < 15 { takeOff() } else { step(course: 0, up: 400, throttle: 1, knots: 74) }
        case .flyTo(let w):
            let engineOut = mission.engineFailureAt != nil
            let slow = o.id == "base" || o.id == "final"
            if engineOut {
                glide(course: atan2(w.right - p.right, w.along - p.along), knots: 68)
            } else if w.up - p.up > 60 {
                climb(course: atan2(w.right - p.right, w.along - p.along), knots: 76)
            } else {
                step(course: atan2(w.right - p.right, w.along - p.along), up: w.up, climbLimit: 3, knots: slow ? 72 : 90, flaps: slow ? 1.0 / 3 : 0)
            }
        case .lowLevelRoute(let points, _, _):
            let i = min(points.count - 1, Int((director.runtime?.progress ?? 0) * Double(points.count) + 0.01))
            step(course: atan2(points[i].right - p.right, points[i].along - p.along), up: points[i].up, knots: 85)
        case .holdLevel(let h):
            step(course: h.headingOffsetDeg * .pi / 180, up: h.up, knots: h.airspeed * Conv.msToKnots)
        case .levelTurn(let t):
            let nose = Self.wrap(session.state.attitude.euler.yaw - frame.heading) * 180 / .pi
            turned += previousNose.map { LevelFlightCheck.signed(nose - $0) } ?? 0
            previousNose = nose
            let left = abs(t.degrees) - abs(turned)
            let knots = t.rollOut.airspeed * Conv.msToKnots
            if left > t.bankDeg / 2 && session.time - began < 200 {
                step(course: 0, up: t.rollOut.up, knots: knots, bank: t.degrees > 0 ? t.bankDeg : -t.bankDeg)
            } else {
                step(course: t.rollOut.headingOffsetDeg * .pi / 180, up: t.rollOut.up, knots: knots)
            }
            return
        case .changeAltitude(let c):
            let course = c.levelOff.headingOffsetDeg * .pi / 180, knots = c.airspeed * Conv.msToKnots, toGo = c.levelOff.up - p.up
            if toGo > 25 { climb(course: course, knots: knots) }
            else if toGo < -30 && knots < 75 { glide(course: course, knots: knots) }
            else { step(course: course, up: c.levelOff.up, climbLimit: 2.6, knots: abs(toGo) > 30 ? knots : c.levelOff.airspeed * Conv.msToKnots) }
        case .holdAirspeed(let v, _, _): glide(course: .pi, knots: v * Conv.msToKnots)
        case .stall(let s): stall(powerOn: s.powerOn)
        case .goAround(_, let up):
            if director.runtime?.progress ?? 0 >= 0.5 || session.time - began > 5 && p.up < 20 {
                let e = session.state.attitude.euler, r = session.state.bodyRates
                var u = session.inputs
                u.throttle = 1; u.flaps = p.up > 60 ? 0 : 1.0 / 3
                u.elevator = max(-0.4, min(0.6, (0.13 - e.pitch) * 3 - r.y * 0.5))
                u.aileron = max(-1, min(1, -e.roll * 2 - r.x * 0.3))
                fly(u)
            } else {
                let path = max(0, 300 - p.along) * tan(3 * Double.pi / 180)
                step(course: max(-0.5, min(0.5, -p.right * 0.004)), up: path - 15, climbLimit: 4.5, knots: 65, flaps: 2.0 / 3)
            }
            _ = up
        case .land(let aim, _, _): 
            if mission.engineFailureAt == nil { land(aim: aim, knots: 65, flaps: 2.0 / 3) } else {
                // No power: glide in, and use the flaps once the runway is sure to be reached.
                let height = session.heightAboveGround - session.gearHeight
                if height < 6 { land(aim: aim, knots: 60, flaps: session.inputs.flaps); return }
                let high = p.up > (aim - p.along) * 0.14
                glide(course: max(-0.9, min(0.9, -p.right * 0.004)), knots: 66, flaps: high ? 1 : 0)
            }
        case .shortLanding(let aim, _, _, _): land(aim: aim - 60, knots: 62, flaps: 1)
        default: step(course: 0, up: p.up)
        }
    }

    private mutating func set(_ items: [CheckItem]) {
        var u = ControlInputs(); u.brakes = 1
        for item in items where !item.isDone(session.systems) {
            switch item {
            case .battery: session.systems.set(.battery, to: 1)
            case .beacon: session.systems.set(.beacon, to: 1)
            case .fuelBoth: session.systems.set(.fuelSelector(0), to: Double(session.systems.layout.fuelPositions.firstIndex(of: .both)!))
            case .mixtureRich: session.systems.set(.mixture(0), to: 1)
            case .magnetosBoth: session.systems.set(.magnetos(0), to: 3)
            case .engineRunning: session.systems.set(.starter(0), to: 1)
            case .alternator: session.systems.set(.generator(0), to: 1)
            case .avionics: session.systems.set(.avionics, to: 1)
            case .parkingBrakeSet: session.systems.set(.parkingBrake, to: 1)
            case .parkingBrakeOff: session.systems.set(.parkingBrake, to: 0)
            case .magnetoRight: session.systems.set(.magnetos(0), to: 1)
            case .magnetoLeft: session.systems.set(.magnetos(0), to: 2)
            case .navLights: session.systems.set(.navLights, to: 1)
            case .strobes: session.systems.set(.strobes, to: 1)
            case .landingLight: session.systems.set(.landingLight, to: 1)
            case .taxiLight: session.systems.set(.taxiLight, to: 1)
            case .runUpPower, .idlePower: break
            }
        }
        // The run-up is held on the throttle through the magneto checks.
        let runUp = items.contains(.runUpPower) || !items.contains(.idlePower) && session.inputs.throttle > 0.2
        u.throttle = runUp ? max(0.2, min(0.8, session.inputs.throttle + (1_800 - session.systems.engines[0].rpm) * 0.000_01)) : 0
        if items.contains(.magnetoRight) || items.contains(.magnetoLeft) { u.throttle = session.inputs.throttle }
        fly(u)
    }

    private mutating func taxi(to w: MissionWaypoint, speed: Double) {
        let p = local, v = session.state.velocityNED, now = hypot(v.x, v.y)
        let off = Self.wrap(frame.heading + atan2(w.right - p.right, w.along - p.along) - session.state.attitude.euler.yaw)
        let wanted = abs(off) > 0.5 ? 2.0 : speed
        var u = ControlInputs()
        u.throttle = max(0, min(0.4, 0.12 + (wanted - now) * 0.08))
        u.brakes = now > wanted + 1 ? 0.3 : 0
        u.rudder = max(-1, min(1, off * 2 - session.state.bodyRates.z * 0.5))
        fly(u)
    }

    /// Full power, with the nose holding the speed.
    mutating func climb(course: Double, knots wanted: Double) { onSpeed(course: course, knots: wanted, throttle: 1) }
    mutating func glide(course: Double, knots wanted: Double, flaps: Double = 0) { onSpeed(course: course, knots: wanted, throttle: 0, flaps: flaps) }

    private mutating func onSpeed(course: Double, knots wanted: Double, throttle: Double, flaps: Double = 0) {
        let e = session.state.attitude.euler, s = session.state, v = s.velocityNED
        let bank = max(-0.4, min(0.4, Self.wrap(frame.heading + course - atan2(v.y, v.x)) * 1.2))
        let base = throttle > 0.5 ? 0.13 : -0.02 - 0.09 * flaps
        let pitch = max(-0.15, min(0.25, base + (knots - wanted) * 0.012))
        var u = ControlInputs()
        u.throttle = throttle; u.flaps = flaps
        u.elevator = max(-1, min(1, (pitch - e.pitch) * 3 - s.bodyRates.y * 0.8 + 0.1))
        u.aileron = max(-1, min(1, (bank - e.roll) * 2 - s.bodyRates.x * 0.3))
        fly(u)
    }

    private mutating func stall(powerOn: Bool) {
        let e = session.state.attitude.euler, r = session.state.bodyRates
        var u = session.inputs
        u.flaps = 0; u.brakes = 0
        u.aileron = max(-1, min(1, -e.roll * 2 - r.x * 0.3))
        let broken = (director.runtime?.progress ?? 0) >= 0.5
        if broken {
            u.throttle = 1
            u.elevator = max(-0.5, min(0.5, ((knots < 62 ? -0.03 : 0.12) - e.pitch) * 3 - r.y * 0.8))
        } else {
            u.throttle = powerOn ? 1 : 0
            // The nose comes up a knot a second or so, and all the way back once slow.
            let pitch = e.pitch + 0.0
            let wanted = knots > 56 ? min(0.30, pitch + 0.02) : 0.45
            u.elevator = max(-0.2, min(1, (wanted - e.pitch) * (knots > 56 ? 4 : 6) - r.y * 1.5 + 0.2))
        }
        fly(u)
    }
}

/// Every flight in the course, flown over the real terrain at the default airport by a computer pilot that follows the
/// written steps. A lesson that cannot be passed, or that scrapes the hills, fails here.
@Suite struct CourseFlightTests {
    private static let region = Task { try await GroundSchoolTests.defaultAirport() }

    @Test(arguments: MissionCatalog.courseFlights.map(\.id)) func canBeFlown(_ id: String) async throws {
        let mission = try #require(MissionCatalog.mission(id: id))
        var f = LessonFlight(world: try await Self.region.value, mission: mission)
        f.flyTheLesson()
        let p = f.local, r = f.result
        if let run = f.director.runtime?.shortTakeoffRun { print("\(id): over 50 ft in \(Int(run)) m") }
        print("\(id): \(r?.success == true ? "passed" : "FAILED") \(r?.medal.displayName ?? "-") \(Int(r?.elapsed ?? f.session.time)) s, score \(r?.score ?? 0) of \(mission.maxBasePoints), lowest \(Int(min(f.leastHeight, 9_999))) m \(r?.breakdown ?? [:])")
        #expect(r?.success == true, """
            \(r?.failureReason ?? "unfinished"), objective \(f.objective) \(f.director.runtime?.currentObjective?.id ?? ""), \
            at \(Int(p.along)) \(Int(p.right)) \(Int(p.up)), \(Int(f.knots)) kt, \(f.director.runtime?.coaching ?? "")
            """)
        #expect((r?.elapsed ?? .infinity) < mission.parTime * 1.5, "slower than its par time allows")
        #expect(f.leastHeight > 90)
    }

    @Test func everyFlightIsSound() {
        for m in MissionCatalog.courseFlights { #expect(m.validationProblems.isEmpty, "\(m.id): \(m.validationProblems)") }
        #expect(Set(MissionCatalog.all.map(\.id)).count == MissionCatalog.all.count)
    }
}

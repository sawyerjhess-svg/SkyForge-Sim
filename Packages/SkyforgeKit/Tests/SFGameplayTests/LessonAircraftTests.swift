import Testing
import Foundation
import SFMath
import SFFlightModel
import SFQuickFlight
@testable import SFGameplay

/// A lesson flown the way the app flies it: the quick-flight session (systems, flap motor, instruments) in the flight
/// school's aircraft, with the director judging the mission. A simple autopilot holds a course, a height and a speed.
struct LessonFlight {
    var session: QuickFlightSession
    var director: GameplayDirector
    let frame: RunwayFrame
    private var throttle: Double

    init(world: any FlightWorld, mission: MissionDefinition) {
        let spec = FlightSchoolCurriculum.aircraft
        frame = RunwayFrame(world: world)
        let wind = mission.wind.windNED(runwayHeading: frame.heading)
        session = QuickFlightSession(world: world, start: .runway, aircraft: spec.config, approachSpeed: spec.approachSpeed,
                                     approachFlaps: spec.approachFlaps, wind: wind)
        let (state, inputs) = GameplaySession.makeInitialState(spawn: mission.spawn, aircraft: spec, frame: frame, wind: wind,
                                                               terrain: FlightWorldTerrain(world))
        session.place(state: state, inputs: inputs)
        throttle = inputs.throttle
        director = GameplayDirector(aircraft: spec, frame: frame, mission: mission)
        advance()
    }

    var knots: Double { session.data.indicatedAirspeedKt }
    var result: MissionResult? { director.runtime?.result }
    var isFinished: Bool { session.crashed || director.isFinished }
    var local: (along: Double, right: Double, up: Double) { frame.local(session.state.positionNED) }

    /// One step. `course` is radians right of the runway heading, or give a `bank` in degrees to turn at. Give either a
    /// fixed `throttle` or `knots` to hold.
    mutating func step(course: Double, up: Double, climbLimit: Double = 5, throttle fixed: Double? = nil, knots wanted: Double = 90,
                       flaps: Double = 0, bank fixedBank: Double? = nil) {
        let s = session.state, e = s.attitude.euler, v = s.velocityNED
        let track = hypot(v.x, v.y) > 5 ? atan2(v.y, v.x) : e.yaw
        let off = Self.wrap(frame.heading + course - track)
        let bank = fixedBank.map { $0 * .pi / 180 } ?? max(-0.4, min(0.4, off * 1.2))
        let climb = max(-climbLimit, min(climbLimit, (up - local.up) * 0.15))
        let speed = max(20, session.lastOutputs?.trueAirspeed ?? 20)
        let pitch = max(-0.12, min(0.2, climb / speed + (session.lastOutputs?.alpha ?? 0.05) + (climb + v.z) * 0.02))
        var u = session.inputs
        u.aileron = max(-1, min(1, (bank - e.roll) * 2 - s.bodyRates.x * 0.3))
        u.elevator = max(-1, min(1, (pitch - e.pitch) * 3 - s.bodyRates.y * 0.5 + 0.08))
        u.rudder = 0
        if let fixed { throttle = fixed } else {
            throttle = max(0, min(1, throttle + (wanted - knots) * 0.02 * QuickFlightSession.dt))
        }
        u.throttle = fixed ?? max(0, min(1, throttle + (wanted - knots) * 0.03))
        u.flaps = flaps
        u.brakes = 0
        fly(u)
    }

    mutating func fly(_ u: ControlInputs) {
        session.setInputs(u)
        advance()
    }

    private mutating func advance() {
        session.step()
        guard let o = session.lastOutputs else { return }
        director.advance(dt: QuickFlightSession.dt,
                         snapshot: FlightSnapshot(time: session.time, state: session.state, outputs: o, flaps: session.inputs.flaps,
                                                  heightAGL: session.heightAboveGround, crashed: session.crashed,
                                                  crashReason: session.crashed ? "Crashed into the ground" : nil),
                         weaponInput: WeaponInput())
    }

    /// Takes off at full power, raising the nose at the 172's rotation speed.
    mutating func takeOff() {
        while !isFinished && session.heightAboveGround < 15 && session.time < 90 {
            let e = session.state.attitude.euler, r = session.state.bodyRates
            var u = ControlInputs()
            u.throttle = 1
            u.elevator = knots >= 55 ? max(-0.3, min(0.5, (0.13 - e.pitch) * 3 - r.y * 0.5)) : 0
            u.aileron = max(-1, min(1, -e.roll * 2 - r.x * 0.3))
            u.rudder = max(-1, min(1, Self.wrap(frame.heading - e.yaw) * 2 - r.z * 0.5))
            fly(u)
        }
    }

    /// Flies toward a waypoint, slowing for the approach when asked.
    mutating func fly(to w: MissionWaypoint, objective: Int, knots: Double, flaps: Double = 0) {
        let limit = session.time + 300
        while !isFinished && director.runtime?.objectiveIndex == objective && session.time < limit {
            let p = local
            step(course: atan2(w.right - p.right, w.along - p.along), up: w.up, knots: knots, flaps: flaps)
        }
    }

    /// Follows the three-degree path to `aim`, flares, and stops.
    mutating func land(aim: Double, knots: Double, flaps: Double) {
        let limit = session.time + 300
        while !isFinished && session.time < limit {
            let p = local, height = session.heightAboveGround - session.gearHeight
            let onWheels = session.lastOutputs?.weightOnWheels ?? false
            if onWheels || height < 6 {
                let e = session.state.attitude.euler, r = session.state.bodyRates
                var u = session.inputs
                u.throttle = 0
                u.flaps = flaps
                u.brakes = onWheels && self.knots < 45 ? 0.5 : 0
                // Ease the sink rate off as the ground comes up, then hold the nose where it is on the wheels.
                let sink = session.state.velocityNED.z, wantedSink = max(0.5, height * 0.4)
                let speed = max(20, session.lastOutputs?.trueAirspeed ?? 20)
                let pitch = min(0.17, (session.lastOutputs?.alpha ?? 0) - wantedSink / speed + (sink - wantedSink) * 0.05)
                u.elevator = onWheels ? 0 : max(-0.2, min(0.9, (pitch - e.pitch) * 4 - r.y * 1.2 + 0.2))
                u.aileron = max(-1, min(1, -e.roll * 2 - r.x * 0.3))
                // On the wheels, steer back to the centreline as well as straight.
                let off = Self.wrap(frame.heading - e.yaw) - (onWheels ? p.right * 0.01 : 0)
                u.rudder = max(-1, min(1, off * 2 - r.z * 0.5))
                fly(u)
            } else {
                let path = max(0, aim - p.along) * tan(3 * Double.pi / 180) + session.gearHeight
                // Track the centreline by steering back toward it.
                step(course: max(-0.5, min(0.5, -p.right * 0.004)), up: path - 3 / 0.15 * 0.9, climbLimit: 4.5, knots: knots, flaps: flaps)
            }
        }
    }

    static func wrap(_ a: Double) -> Double { atan2(sin(a), cos(a)) }
}

/// Every flight school lesson has to be flyable in the flight school's aircraft, the Cessna 172.
@Suite struct LessonAircraftTests {
    private let world = QuickFlightWorld()

    private func mission(_ lesson: String) throws -> MissionDefinition {
        try #require(FlightSchoolCurriculum.lesson(id: lesson).flatMap { l in MissionCatalog.all.first { $0.id == l.missionID } })
    }

    @Test func everyLessonIsFlownInTheCessna172() throws {
        let plane = FlightSchoolCurriculum.aircraft
        #expect(plane.id == AircraftCatalog.c172s.id)
        #expect(PlayerProgress().isUnlocked(plane))
        for lesson in FlightSchoolCurriculum.lessons {
            let m = try mission(lesson.id)
            #expect(m.recommendedAircraft == plane.id, "\(lesson.id)")
            #expect(m.allowedRoles.isEmpty || m.allowedRoles.contains(plane.role), "\(lesson.id)")
        }
    }

    @Test func anAirborneStartUsesAFlapSettingTheLeverHas() throws {
        let m = MissionCatalog.precisionLanding
        for (plane, flaps) in [(AircraftCatalog.c172s, 2.0 / 3), (AircraftCatalog.sf1Trainer, 0.5)] {
            let start = GameplaySession.makeInitialState(spawn: m.spawn, aircraft: plane, frame: RunwayFrame(world: world), wind: .zero,
                                                         terrain: FlightWorldTerrain(world))
            #expect(abs(start.1.flaps - flaps) < 1e-9, "\(plane.name) \(start.1.flaps)")
        }
    }

    @Test func theDiscoveryFlightCanBeFlown() throws {
        var f = LessonFlight(world: world, mission: try mission("fs-discovery"))
        f.takeOff()
        let marker = MissionWaypoint(4_500, 1_200, 450, radius: 500)
        while !f.isFinished && f.session.time < 700 {
            let p = f.local
            // Climb straight ahead and settle at the height, then go to the marker.
            let climbing = (f.director.runtime?.objectiveIndex ?? 0) < 2
            f.step(course: climbing ? 0 : atan2(marker.right - p.right, marker.along - p.along), up: 450, knots: 80)
        }
        #expect(f.result?.success == true, "\(f.result?.failureReason ?? "unfinished"), objective \(f.director.runtime?.objectiveIndex ?? -1)")
    }

    @Test func theTrafficPatternCanBeFlown() throws {
        let m = try mission("fs-circuit")
        var f = LessonFlight(world: world, mission: m)
        for (i, o) in m.objectives.enumerated() {
            if case .flyTo(let w) = o.kind { f.fly(to: w, objective: i, knots: i < 2 ? 90 : 70, flaps: i < 2 ? 0 : 1.0 / 3) }
        }
        f.land(aim: 300, knots: 65, flaps: 2.0 / 3)
        #expect(f.result?.success == true, "\(f.result?.failureReason ?? "unfinished"), objective \(f.director.runtime?.objectiveIndex ?? -1), at \(f.local)")
    }

    @Test func theCrosswindLandingCanBeFlown() throws {
        var f = LessonFlight(world: world, mission: try mission("fs-crosswind"))
        f.land(aim: 300, knots: 65, flaps: 2.0 / 3)
        #expect(f.result?.success == true, "\(f.result?.failureReason ?? "unfinished") at \(f.local)")
    }

    @Test func theInstrumentApproachCanBeFlown() throws {
        var f = LessonFlight(world: world, mission: try mission("fs-instrument-approach"))
        while !f.isFinished && f.session.time < 400 {
            let p = f.local
            f.step(course: max(-0.5, min(0.5, -p.right * 0.004)), up: max(0, -p.along) * tan(3 * Double.pi / 180), climbLimit: 4.5, knots: 80)
        }
        #expect(f.result?.success == true, "\(f.result?.failureReason ?? "unfinished") at \(f.local)")
    }
}

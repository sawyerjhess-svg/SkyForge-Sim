import Testing
import Foundation
import SFMath
import SFFlightModel
import SFQuickFlight
import SFSystems
import SFATC
import SFTraffic
@testable import SFGameplay

/// A lesson flown the way the app flies it: the quick-flight session (systems, flap motor, instruments) in the flight
/// school's aircraft, with the director judging the mission. A simple autopilot holds a course, a height and a speed.
struct LessonFlight {
    var session: QuickFlightSession
    var director: GameplayDirector
    let frame: RunwayFrame
    let mission: MissionDefinition
    private var tower: TowerSession?
    private var throttle: Double
    /// How far round a turn is, for `flyTheLesson`.
    var turned = 0.0
    var previousNose: Double?
    /// Least height above the ground on the way, away from the runway.
    private(set) var leastHeight = Double.infinity

    init(world: any FlightWorld, mission: MissionDefinition) {
        let spec = MissionFlight.loaded(FlightSchoolCurriculum.aircraft, for: mission)
        self.mission = mission
        frame = RunwayFrame(world: world)
        session = MissionFlight.makeSession(world: world, start: .runway, aircraft: spec, mission: mission)
        throttle = session.inputs.throttle
        if mission.traffic {
            tower = TowerSession(runway: TrafficRunway(threshold: world.runwayThreshold, heading: world.runwayHeading,
                                                       length: world.runwayLengthMetres, elevation: world.runwayElevation),
                                 startsOnRunway: mission.spawn.onRunway)
        }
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
        MissionFlight.applyFailures(mission, to: &session)
        session.step()
        guard let o = session.lastOutputs else { return }
        if tower != nil {
            let report = OwnshipReport(config: session.aircraft, positionNED: session.state.positionNED,
                                       velocityNED: session.state.velocityNED, onGround: o.weightOnWheels)
            _ = tower?.step(dt: QuickFlightSession.dt, ownship: report, wind: ATCWind(windNED: session.environment.windNED))
            // The right readback is the one a pilot would pick: try each.
            if let prompt = tower?.prompt { answer(prompt) }
            if let status = tower?.status { director.noteTower(status) }
        }
        let p = local
        if p.along < -1_500 || p.along > frame.length + 1_000 || abs(p.right) > 500 { leastHeight = min(leastHeight, session.heightAboveGround) }
        director.advance(dt: QuickFlightSession.dt,
                         snapshot: FlightSnapshot(time: session.time, state: session.state, outputs: o, flaps: session.inputs.flaps,
                                                  heightAGL: session.heightAboveGround, crashed: session.crashed,
                                                  crashReason: session.crashed ? "Crashed into the ground" : nil, systems: session.systems),
                         weaponInput: WeaponInput())
    }

    /// The right readback repeats every number and word of the clearance that matters, so it is the one closest to it.
    private mutating func answer(_ prompt: OwnshipPrompt) {
        let said = Set(prompt.text.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }))
        let scores = prompt.options.map { o in Set(o.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber })).intersection(said).count }
        if let best = scores.max(), let i = scores.firstIndex(of: best) { _ = tower?.readback(choice: i) }
    }

    /// Takes off at full power, raising the nose at the 172's rotation speed.
    mutating func takeOff(rotate: Double = 55, pitch wanted: Double = 0.13, flaps: Double = 0, until height: Double = 15) {
        while !isFinished && session.heightAboveGround < height && session.time < 90 {
            let e = session.state.attitude.euler, r = session.state.bodyRates
            var u = ControlInputs()
            u.throttle = 1
            u.flaps = flaps
            u.elevator = knots >= rotate ? max(-0.3, min(0.7, (wanted - e.pitch) * 3 - r.y * 0.5)) : 0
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
        for lesson in FlightSchoolCurriculum.lessons where lesson.missionID != nil {
            let m = try mission(lesson.id)
            #expect(m.recommendedAircraft == plane.id, "\(lesson.id)")
            #expect(m.allowedRoles.isEmpty || m.allowedRoles.contains(plane.role), "\(lesson.id)")
        }
    }

    @Test func aLessonShowsNoRadarOrHealthBars() throws {
        let f = LessonFlight(world: world, mission: try mission("fs-discovery"))
        #expect(!f.director.hud(mach: 0.1, time: 0).showsCombat)
        var hud = f.director.hud(mach: 0.1, time: 0)
        hud.engineHealth = 0.5
        #expect(hud.showsCombat)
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
        var f = LessonFlight(world: world, mission: MissionCatalog.precisionLanding)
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

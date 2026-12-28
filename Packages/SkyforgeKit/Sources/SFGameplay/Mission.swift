// SKYFORGE — Apache-2.0
// Mission data model. Missions are written in the runway frame (metres along the runway from the
// threshold, to the right of the centreline, and up from the runway surface) so the same mission
// runs at any airport the app can fly from.
import Foundation
import SFMath
import SFFlightModel
import SFQuickFlight

/// Runway-aligned coordinates for a `FlightWorld`.
public struct RunwayFrame: Sendable, Codable, Equatable {
    public var threshold: SIMD2<Double>     // world x east, y north (m)
    public var heading: Double              // true heading of the runway (rad)
    public var length: Double               // m
    public var elevation: Double            // m AMSL
    public var halfWidth: Double = 23

    public init(threshold: SIMD2<Double>, heading: Double, length: Double, elevation: Double, halfWidth: Double = 23) {
        self.threshold = threshold; self.heading = heading; self.length = length
        self.elevation = elevation; self.halfWidth = halfWidth
    }

    public init(world: any FlightWorld) {
        self.init(threshold: world.runwayThreshold, heading: world.runwayHeading,
                  length: world.runwayLengthMetres, elevation: world.runwayElevation)
    }

    /// Unit vector along the runway as (east, north).
    public var direction: SIMD2<Double> { SIMD2(sin(heading), cos(heading)) }
    /// Unit vector to the right of the runway direction as (east, north).
    public var rightVector: SIMD2<Double> { SIMD2(direction.y, -direction.x) }

    /// NED position for runway coordinates (`up` is metres above the runway surface).
    public func ned(along: Double, right: Double, up: Double) -> SIMD3<Double> {
        let p = threshold + direction * along + rightVector * right
        return SIMD3(p.y, p.x, -(elevation + up))
    }

    /// Runway coordinates of an NED position.
    public func local(_ ned: SIMD3<Double>) -> (along: Double, right: Double, up: Double) {
        let q = SIMD2(ned.y, ned.x) - threshold
        let along = q.x * direction.x + q.y * direction.y
        let right = q.x * rightVector.x + q.y * rightVector.y
        return (along, right, -ned.z - elevation)
    }
}

public struct MissionWaypoint: Sendable, Codable, Equatable {
    public var along: Double
    public var right: Double
    public var up: Double
    public var radius: Double
    public init(_ along: Double, _ right: Double, _ up: Double, radius: Double = 400) {
        self.along = along; self.right = right; self.up = up; self.radius = radius
    }
    public func ned(_ f: RunwayFrame) -> SIMD3<Double> { f.ned(along: along, right: right, up: up) }
}

/// A person on the ground who needs finding (search and rescue). Positioned like waypoints, in runway coordinates.
public struct SurvivorSpawn: Sendable, Codable, Equatable, Identifiable {
    public var id: String
    public var along: Double
    public var right: Double
    public init(id: String, along: Double, right: Double) {
        self.id = id; self.along = along; self.right = right
    }
    public func ned(_ f: RunwayFrame) -> SIMD3<Double> { f.ned(along: along, right: right, up: 0) }
}

/// Limits for flying straight and level. Heights are metres above the runway, headings are degrees to the right of
/// the runway heading, and speeds are indicated airspeed (m/s), so the limits match what the pilot reads.
public struct LevelHold: Sendable, Codable, Equatable {
    public var up: Double
    public var altitudeTolerance: Double
    public var headingOffsetDeg: Double
    public var headingToleranceDeg: Double
    public var airspeed: Double
    public var airspeedTolerance: Double
    /// Seconds to stay inside all the limits.
    public var hold: Double

    public init(up: Double, altitudeTolerance: Double, headingOffsetDeg: Double = 0, headingToleranceDeg: Double,
                airspeed: Double, airspeedTolerance: Double, hold: Double) {
        self.up = up; self.altitudeTolerance = altitudeTolerance
        self.headingOffsetDeg = headingOffsetDeg; self.headingToleranceDeg = headingToleranceDeg
        self.airspeed = airspeed; self.airspeedTolerance = airspeedTolerance; self.hold = hold
    }

    var isSound: Bool {
        altitudeTolerance > 0 && headingToleranceDeg > 0 && airspeedTolerance > 0 && airspeed > airspeedTolerance && hold > 0
    }
}

/// A level turn onto a heading. The turn is counted from where it should start, so turning the wrong way does not finish
/// it, and a turn of more than half a circle works too.
public struct LevelTurn: Sendable, Codable, Equatable {
    /// Degrees to turn, positive to the right.
    public var degrees: Double
    /// Bank to turn at, in degrees.
    public var bankDeg: Double
    /// Height and speed for the whole turn, and the heading to roll out on and hold.
    public var rollOut: LevelHold

    public init(degrees: Double, bankDeg: Double, rollOut: LevelHold) {
        self.degrees = degrees; self.bankDeg = bankDeg; self.rollOut = rollOut
    }
}

/// A climb or descent at one airspeed, levelling off at a new height and holding it.
public struct AltitudeChange: Sendable, Codable, Equatable {
    /// Indicated airspeed on the way (m/s).
    public var airspeed: Double
    public var airspeedTolerance: Double
    /// Height, heading and speed to hold afterwards. The heading counts on the way too.
    public var levelOff: LevelHold

    public init(airspeed: Double, airspeedTolerance: Double, levelOff: LevelHold) {
        self.airspeed = airspeed; self.airspeedTolerance = airspeedTolerance; self.levelOff = levelOff
    }
}

/// A practice stall and its recovery.
public struct StallPractice: Sendable, Codable, Equatable {
    /// True for a stall in a climb at high power, false for one at idle.
    public var powerOn: Bool
    /// Height loss for full marks (m). Losing more costs points.
    public var heightLoss: Double
    /// Going lower than this above the ground ends the flight (m).
    public var minAGL: Double
    /// A stall counts only at or below this indicated airspeed (m/s), so a sharp pull at speed does not.
    public var entryAirspeed: Double
    /// Indicated airspeed that counts as flying again (m/s).
    public var recoveredAirspeed: Double

    public init(powerOn: Bool, heightLoss: Double, minAGL: Double, entryAirspeed: Double, recoveredAirspeed: Double) {
        self.powerOn = powerOn; self.heightLoss = heightLoss; self.minAGL = minAGL
        self.entryAirspeed = entryAirspeed; self.recoveredAirspeed = recoveredAirspeed
    }
}

/// A cylinder of controlled airspace to stay out of. Heights are metres above the runway.
public struct MissionAirspace: Sendable, Codable, Equatable {
    public var name: String
    public var along: Double
    public var right: Double
    public var radius: Double
    public var floor: Double
    public var ceiling: Double

    public init(name: String, along: Double, right: Double, radius: Double, floor: Double, ceiling: Double) {
        self.name = name; self.along = along; self.right = right; self.radius = radius
        self.floor = floor; self.ceiling = ceiling
    }
}

public enum ObjectiveKind: Sendable, Codable, Equatable {
    /// Become airborne and reach this height above the ground.
    case takeoff(minHeightAGL: Double)
    /// Hold an altitude above the runway for `hold` seconds.
    case reachAltitude(up: Double, tolerance: Double, hold: Double)
    case flyTo(MissionWaypoint)
    /// Fly through the radius below `maxAGL` at a speed between `minSpeed` and `maxSpeed` (m/s): a water-drop run.
    case dropRun(MissionWaypoint, maxAGL: Double, minSpeed: Double, maxSpeed: Double)
    /// Stop inside the radius at or below `maxSpeed` (m/s), on or near the ground, for `hold` seconds (a rescue pickup).
    case pickup(MissionWaypoint, maxSpeed: Double, hold: Double)
    /// Fly the waypoints in order while staying between the two heights above the ground.
    case lowLevelRoute(points: [MissionWaypoint], minAGL: Double, maxAGL: Double)
    /// Touch down on the runway at an acceptable sink rate, then stop.
    case land(aimAlong: Double, zoneHalfLength: Double, maxSinkRate: Double)
    /// Stay within `within` metres of a target for `hold` seconds.
    case identify(targetID: String, within: Double, hold: Double)
    case destroy(targetIDs: [String])
    /// Hold a slot on a friendly leader for `hold` seconds (the timer decays when out of tolerance).
    case formation(leaderID: String, slot: FormationSlot, spacing: Double, tolerance: Double, hold: Double)
    /// Stay alive and flying for `seconds`. A crash already ends the mission, so this only times the hold.
    case survive(seconds: Double)
    /// Keep the radar locked on a target for `hold` seconds continuously; the timer resets if the lock drops.
    case radarLock(targetID: String, hold: Double)
    /// Turn the velocity vector through one full loop in the vertical plane while staying above `minAGL`
    /// and at or above `minSpeed` (m/s). Fails if the aircraft gets too low or too slow.
    case loop(minAGL: Double, minSpeed: Double)
    /// Fly a straight-in approach on a glidepath from `gateDistance` metres out to the threshold. Stay within
    /// `tolerance` metres of the centreline and the glidepath (`glideslopeDeg`); fail after `graceTime` seconds out of band.
    case ifrApproach(gateDistance: Double, glideslopeDeg: Double, tolerance: Double, graceTime: Double)
    /// Pass through the disc of the waypoint's radius, in the plane perpendicular to `headingDeg` (direction of travel,
    /// degrees from the runway heading, positive to the right). Crossing the plane outside the disc fails the mission.
    case gate(MissionWaypoint, headingDeg: Double)
    /// Roll through one full turn about the longitudinal axis, above `minAGL` and at or above `minSpeed` (m/s),
    /// keeping the pitch drift under 30 degrees. Needs body rates in the flight sample.
    case aileronRoll(minAGL: Double, minSpeed: Double)
    /// Spot a survivor: stay within `within` metres horizontally of them, airborne and at or below `maxAGL`, for `hold` seconds.
    case spotSurvivor(survivorID: String, within: Double, maxAGL: Double, hold: Double)
    /// Hook up to a tanker's boom or drogue and take `kilograms` of fuel while in stable contact (see Refueling).
    case refuel(tankerID: String, method: RefuelMethod, kilograms: Double)
    /// Hold altitude, heading and airspeed together. The timer runs down while any one is outside its limits.
    case holdLevel(LevelHold)
    /// Turn at one height and speed, roll out on a heading and hold it with the wings level.
    case levelTurn(LevelTurn)
    /// Climb or descend at a set speed, then level off and hold.
    case changeAltitude(AltitudeChange)
    /// Set all of these switches and levers. Needs the aircraft's systems in the flight sample.
    case checklist([CheckItem])
    /// Taxi to the waypoint without going faster than `maxSpeed` (m/s over the ground).
    case taxi(MissionWaypoint, maxSpeed: Double)
    /// Hold an indicated airspeed (m/s) for `hold` seconds at any height, as in a glide.
    case holdAirspeed(Double, tolerance: Double, hold: Double)
    /// Stall the wing on purpose, then recover.
    case stall(StallPractice)
    /// Come down below `belowAGL` over the runway, then climb away to `up` without touching down.
    case goAround(belowAGL: Double, up: Double)
    /// Take off and be `height` above the ground within `distance` metres of where the run began.
    case shortTakeoff(distance: Double, height: Double)
    /// Land as in `land` and stop before `stopBy` metres past the threshold.
    case shortLanding(aimAlong: Double, zoneHalfLength: Double, maxSinkRate: Double, stopBy: Double)
    /// Read a clearance back to the tower correctly. Needs a mission with `traffic`.
    case towerClearance(TowerClearance)
}

/// A tower clearance the pilot has to read back.
public enum TowerClearance: String, Sendable, Codable, Equatable {
    case takeoff, land
}

public struct MissionObjective: Sendable, Codable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var kind: ObjectiveKind
    public var points: Int
    public var timeLimit: Double?
    public init(id: String, title: String, kind: ObjectiveKind, points: Int = 100, timeLimit: Double? = nil) {
        self.id = id; self.title = title; self.kind = kind; self.points = points; self.timeLimit = timeLimit
    }
}

public enum SpawnSpeed: Sendable, Codable, Equatable {
    case cruise, approach
    case fixed(Double)
}

public struct MissionSpawn: Sendable, Codable, Equatable {
    public var along: Double
    public var right: Double
    public var up: Double                   // m above the runway surface (ignored on the runway)
    public var headingOffset: Double        // rad from the runway heading
    public var speed: SpawnSpeed
    public var flaps: Double
    public var onRunway: Bool
    public init(along: Double, right: Double = 0, up: Double = 0, headingOffset: Double = 0,
                speed: SpawnSpeed = .cruise, flaps: Double = 0, onRunway: Bool = false) {
        self.along = along; self.right = right; self.up = up; self.headingOffset = headingOffset
        self.speed = speed; self.flaps = flaps; self.onRunway = onRunway
    }
}

/// Wind relative to the runway heading, so a crosswind stays a crosswind at any airport.
public struct MissionWind: Sendable, Codable, Equatable {
    public var fromRelativeDegrees: Double  // 0 = headwind, 90 = from the right
    public var knots: Double
    public init(fromRelativeDegrees: Double = 0, knots: Double = 0) {
        self.fromRelativeDegrees = fromRelativeDegrees; self.knots = knots
    }
    /// Wind velocity as NED (the direction the air moves toward).
    public func windNED(runwayHeading: Double) -> SIMD3<Double> {
        let from = runwayHeading + fromRelativeDegrees * .pi / 180
        let s = knots * Conv.knotsToMS
        return SIMD3(-cos(from) * s, -sin(from) * s, 0)
    }
}

public enum MissionTargetBehavior: Sendable, Codable, Equatable {
    case straight
    case orbit(turnRate: Double)
    case route(points: [MissionWaypoint], loop: Bool)
    case evade(maxTurnRate: Double)
    case dogfight(DogfightSettings)
    case follow(leaderID: String, slot: FormationSlot, spacing: Double)
}

public struct TargetSpawn: Sendable, Codable, Equatable {
    public var id: String
    public var role: TargetRole
    public var along: Double
    public var right: Double
    public var up: Double
    public var headingOffset: Double
    public var speed: Double
    public var behavior: MissionTargetBehavior
    public var health: Double
    public init(id: String, role: TargetRole, along: Double, right: Double, up: Double, headingOffset: Double = 0,
                speed: Double, behavior: MissionTargetBehavior = .straight, health: Double = 10) {
        self.id = id; self.role = role; self.along = along; self.right = right; self.up = up
        self.headingOffset = headingOffset; self.speed = speed; self.behavior = behavior; self.health = health
    }

    public func makeTarget(frame f: RunwayFrame) -> AITarget {
        let b: TargetBehavior
        switch behavior {
        case .straight: b = .straight
        case .orbit(let r): b = .orbit(turnRate: r)
        case .route(let pts, let loop): b = .route(points: pts.map { $0.ned(f) }, loop: loop)
        case .evade(let r): b = .evade(maxTurnRate: r)
        case .dogfight(let settings): b = .dogfight(settings)
        case .follow(let leader, let slot, let spacing): b = .follow(leaderID: leader, slot: slot, spacing: spacing)
        }
        return AITarget(id: id, role: role, position: f.ned(along: along, right: right, up: up),
                        heading: f.heading + headingOffset, speed: speed, behavior: b, health: health)
    }
}

public enum MissionCategory: String, Sendable, Codable, CaseIterable {
    case training, navigation, landing, military, rescue

    public var displayName: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
}

public struct MissionDefinition: Sendable, Codable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var category: MissionCategory
    public var briefing: String
    public var difficulty: Int                      // 1...5
    public var recommendedAircraft: String          // aircraft id
    public var allowedRoles: [AircraftRole]         // empty = any aircraft
    public var spawn: MissionSpawn
    public var wind: MissionWind
    public var targets: [TargetSpawn]
    public var objectives: [MissionObjective]
    public var parTime: Double                      // seconds for the full time bonus
    public var timeLimit: Double?
    public var areaRadius: Double?                  // fail beyond this distance from the threshold
    public var unlock: UnlockRequirement
    /// Cargo or passengers carried from the start. Applied to the aircraft's mass, inertia and CG.
    public var payload: [PayloadStation]
    /// Ground surface at the mission's airstrip (affects braking and rolling).
    public var surface: GroundSurface
    /// Seconds into the flight when the first engine fails and stays failed (engine-out training).
    public var engineFailureAt: Double?
    /// True when the field has traffic and a tower: AI arrivals and departures, approach control, and readbacks.
    public var traffic: Bool
    /// People to find on the ground (search and rescue). Referenced by `spotSurvivor` objectives.
    public var survivors: [SurvivorSpawn]
    /// Airspace that ends the flight when entered.
    public var airspace: [MissionAirspace]
    /// Begin on the runway with every system off.
    public var coldStart: Bool
    /// Fly in the dark.
    public var night: Bool
    /// All-up mass (kg) to fly at instead of the aircraft's own. The balance point stays the same.
    public var allUpMass: Double?
    /// A checkride: the examiner names the task but gives no advice on flying it.
    public var quiet: Bool

    public init(id: String, title: String, category: MissionCategory, briefing: String, difficulty: Int,
                recommendedAircraft: String, allowedRoles: [AircraftRole] = [], spawn: MissionSpawn,
                wind: MissionWind = MissionWind(), targets: [TargetSpawn] = [], objectives: [MissionObjective],
                parTime: Double, timeLimit: Double? = nil, areaRadius: Double? = 40_000, unlock: UnlockRequirement = .none,
                payload: [PayloadStation] = [], surface: GroundSurface = .paved, engineFailureAt: Double? = nil,
                traffic: Bool = false, survivors: [SurvivorSpawn] = [], airspace: [MissionAirspace] = [],
                coldStart: Bool = false, night: Bool = false, allUpMass: Double? = nil, quiet: Bool = false) {
        self.id = id; self.title = title; self.category = category; self.briefing = briefing
        self.difficulty = difficulty; self.recommendedAircraft = recommendedAircraft
        self.allowedRoles = allowedRoles; self.spawn = spawn; self.wind = wind; self.targets = targets
        self.objectives = objectives; self.parTime = parTime; self.timeLimit = timeLimit
        self.areaRadius = areaRadius; self.unlock = unlock
        self.payload = payload; self.surface = surface
        self.engineFailureAt = engineFailureAt; self.traffic = traffic
        self.survivors = survivors
        self.airspace = airspace; self.coldStart = coldStart; self.night = night; self.allUpMass = allUpMass; self.quiet = quiet
    }

    public var isMilitary: Bool { category == .military }

    public func allows(_ aircraft: PlaneSpec) -> Bool {
        allowedRoles.isEmpty || allowedRoles.contains(aircraft.role)
    }

    public var maxBasePoints: Int { objectives.reduce(0) { $0 + $1.points } }

    /// Problems that would make the mission unwinnable or meaningless; empty when it is sound.
    public var validationProblems: [String] {
        var out: [String] = []
        if objectives.isEmpty { out.append("no objectives") }
        if let at = engineFailureAt, at < 0 { out.append("engine failure time is negative") }
        if let m = allUpMass, !(m > 0) { out.append("bad all-up mass") }
        if coldStart && !spawn.onRunway { out.append("a cold start has to be on the runway") }
        for a in airspace where a.radius <= 0 || a.ceiling <= a.floor { out.append("\(a.name): bad airspace size") }
        let ids = Set(targets.map(\.id))
        if ids.count != targets.count { out.append("duplicate target ids") }
        let survivorIDs = Set(survivors.map(\.id))
        if survivorIDs.count != survivors.count { out.append("duplicate survivor ids") }
        if Set(objectives.map(\.id)).count != objectives.count { out.append("duplicate objective ids") }
        for t in targets {
            if case .follow(let leader, _, let spacing) = t.behavior {
                if !ids.contains(leader) || leader == t.id { out.append("\(t.id): follows an unknown or own leader") }
                if !(spacing > 0) { out.append("\(t.id): bad follow spacing") }
            }
        }
        for o in objectives {
            switch o.kind {
            case .refuel(let tanker, _, let kilograms):
                if !ids.contains(tanker) { out.append("\(o.id): unknown tanker id") }
                if !(kilograms > 0) { out.append("\(o.id): bad fuel quantity") }
            case .destroy(let t):
                if t.isEmpty { out.append("\(o.id): destroy with no targets") }
                if !Set(t).isSubset(of: ids) { out.append("\(o.id): unknown target id") }
            case .identify(let t, let within, let hold):
                if !ids.contains(t) { out.append("\(o.id): unknown target id") }
                if within <= 0 || hold < 0 { out.append("\(o.id): bad identify range") }
            case .formation(let l, _, let spacing, let tol, let hold):
                if !ids.contains(l) { out.append("\(o.id): unknown leader id") }
                if spacing <= 0 || tol <= 0 || hold <= 0 { out.append("\(o.id): bad formation numbers") }
            case .lowLevelRoute(let pts, let lo, let hi):
                if pts.isEmpty || lo >= hi { out.append("\(o.id): bad low-level route") }
            case .pickup(_, let speed, let hold):
                if speed <= 0 || hold < 0 { out.append("\(o.id): bad pickup limits") }
            case .land(_, let zone, let maxSink):
                if zone <= 0 || maxSink <= 0 { out.append("\(o.id): bad landing limits") }
            case .reachAltitude(_, let tol, let hold):
                if tol <= 0 || hold < 0 { out.append("\(o.id): bad altitude hold") }
            case .survive(let seconds):
                if !(seconds > 0) { out.append("\(o.id): survive time must be above zero") }
            case .radarLock(let t, let hold):
                if !ids.contains(t) { out.append("\(o.id): unknown target id") }
                if !(hold >= 0) { out.append("\(o.id): bad radar lock hold") }
            case .dropRun(_, let maxAGL, let minSpeed, let maxSpeed):
                if maxAGL <= 0 || minSpeed < 0 || maxSpeed <= minSpeed { out.append("\(o.id): bad drop run limits") }
            case .ifrApproach(let gate, let slope, let tol, let grace):
                if gate <= 0 || slope <= 0 || slope > 6 || tol <= 0 || grace < 0 { out.append("\(o.id): bad approach limits") }
            case .loop(let minAGL, let minSpeed):
                if minAGL <= 0 || minSpeed <= 0 { out.append("\(o.id): bad loop limits") }
            case .gate(let wp, _):
                if wp.radius <= 0 { out.append("\(o.id): bad gate radius") }
            case .aileronRoll(let minAGL, let minSpeed):
                if minAGL <= 0 || minSpeed <= 0 { out.append("\(o.id): bad roll limits") }
            case .spotSurvivor(let s, let within, let maxAGL, let hold):
                if !survivorIDs.contains(s) { out.append("\(o.id): unknown survivor id") }
                if within <= 0 || maxAGL <= 0 || hold < 0 { out.append("\(o.id): bad spot limits") }
            case .holdLevel(let l):
                if !l.isSound { out.append("\(o.id): bad level flight limits") }
            case .levelTurn(let t):
                if !t.rollOut.isSound || abs(t.degrees) <= t.rollOut.headingToleranceDeg || !(10...60).contains(t.bankDeg) {
                    out.append("\(o.id): bad turn limits")
                }
            case .changeAltitude(let c):
                if !c.levelOff.isSound || c.airspeedTolerance <= 0 || c.airspeed <= c.airspeedTolerance { out.append("\(o.id): bad climb limits") }
            case .checklist(let items):
                if items.isEmpty { out.append("\(o.id): empty checklist") }
            case .taxi(let wp, let speed):
                if wp.radius <= 0 || speed <= 0 { out.append("\(o.id): bad taxi limits") }
            case .holdAirspeed(let v, let tol, let hold):
                if tol <= 0 || v <= tol || hold <= 0 { out.append("\(o.id): bad airspeed limits") }
            case .stall(let p):
                if p.heightLoss <= 0 || p.minAGL <= 0 || p.entryAirspeed <= 0 || p.recoveredAirspeed <= 0 { out.append("\(o.id): bad stall limits") }
            case .goAround(let below, let up):
                if below <= 0 || up <= below { out.append("\(o.id): bad go-around heights") }
            case .shortTakeoff(let distance, let height):
                if distance <= 0 || height <= 0 { out.append("\(o.id): bad takeoff limits") }
            case .shortLanding(let aim, let zone, let maxSink, let stopBy):
                if zone <= 0 || maxSink <= 0 || stopBy <= aim { out.append("\(o.id): bad landing limits") }
            case .towerClearance:
                if !traffic { out.append("\(o.id): no tower at this field") }
            case .takeoff, .flyTo: break
            }
        }
        return out
    }
}

public enum MissionMedal: Int, Sendable, Codable, Comparable, CaseIterable {
    case none = 0, bronze, silver, gold

    public static func < (a: MissionMedal, b: MissionMedal) -> Bool { a.rawValue < b.rawValue }
    public var displayName: String {
        switch self { case .none: return "No medal"; case .bronze: return "Bronze"; case .silver: return "Silver"; case .gold: return "Gold" }
    }
}

public struct MissionResult: Sendable, Codable, Equatable {
    public var missionID: String
    public var aircraftID: String
    public var success: Bool
    public var failureReason: String?
    public var score: Int
    public var medal: MissionMedal
    public var elapsed: Double
    public var objectivesCompleted: Int
    /// Hostile aircraft destroyed during the mission.
    public var kills: Int
    public var breakdown: [String: Int]
    /// Damage taken, countermeasures used and missile accuracy over the sortie.
    public var combat: CombatTally

    public init(missionID: String, aircraftID: String, success: Bool, failureReason: String?, score: Int, medal: MissionMedal,
                elapsed: Double, objectivesCompleted: Int, kills: Int = 0, breakdown: [String: Int],
                combat: CombatTally = CombatTally()) {
        self.missionID = missionID; self.aircraftID = aircraftID; self.success = success
        self.failureReason = failureReason; self.score = score; self.medal = medal; self.elapsed = elapsed
        self.objectivesCompleted = objectivesCompleted; self.kills = kills; self.breakdown = breakdown
        self.combat = combat
    }

    /// Hand-written so results saved before combat existed (no "combat" key) still load.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        missionID = try c.decode(String.self, forKey: .missionID)
        aircraftID = try c.decode(String.self, forKey: .aircraftID)
        success = try c.decode(Bool.self, forKey: .success)
        failureReason = try c.decodeIfPresent(String.self, forKey: .failureReason)
        score = try c.decode(Int.self, forKey: .score)
        medal = try c.decode(MissionMedal.self, forKey: .medal)
        elapsed = try c.decode(Double.self, forKey: .elapsed)
        objectivesCompleted = try c.decode(Int.self, forKey: .objectivesCompleted)
        kills = try c.decode(Int.self, forKey: .kills)
        breakdown = try c.decode([String: Int].self, forKey: .breakdown)
        combat = try c.decodeIfPresent(CombatTally.self, forKey: .combat) ?? CombatTally()
    }
}

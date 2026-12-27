// SKYFORGE — Apache-2.0
// The flights that go with the Private Pilot lessons, all in the Cessna 172. Places are runway-frame metres and were
// chosen for the default airport, Monterey: open water lies behind and to the left of the runway, hills ahead and to the
// right. `CourseFlightTests` flies every one over the real terrain. Limits follow the FAA's Private Pilot test standards,
// FAA-S-ACS-6C, unless a comment says otherwise.
import Foundation

public extension MissionCatalog {
    /// The lesson flights in course order, without the ones that were there before the ground school.
    static let courseFlights: [MissionDefinition] = [
        climbsAndDescents, engineStart, instrumentBasics, slowFlightAndStalls, steepTurnsAndRectangle, taxiPractice, towerFlight,
        goAround, shortField, lightLoad, forcedLanding, airspaceRoute, crossCountry, diversion, nightPattern, privateCheckride,
    ]

    // MARK: Pieces

    /// Two hundred feet, the height limit for basic flying.
    private static let basicHeight = 200 * Conv.feetToMetres
    /// One hundred feet, the height limit for steep turns and slow flight.
    private static let closeHeight = 100 * Conv.feetToMetres
    private static let halfwayPattern = 1_300.0

    private static func hold(up: Double, knots: Double, seconds: Double, heading: Double = 0, headingTolerance: Double = 20,
                             height: Double = basicHeight, speed: Double = 10) -> LevelHold {
        LevelHold(up: up, altitudeTolerance: height, headingOffsetDeg: heading, headingToleranceDeg: headingTolerance,
                  airspeed: knots * Conv.knotsToMS, airspeedTolerance: speed * Conv.knotsToMS, hold: seconds)
    }

    private static func change(to up: Double, at knots: Double, then level: Double = 90, seconds: Double = 8, heading: Double = 0) -> ObjectiveKind {
        .changeAltitude(AltitudeChange(airspeed: knots * Conv.knotsToMS, airspeedTolerance: 10 * Conv.knotsToMS,
                                       levelOff: hold(up: up, knots: level, seconds: seconds, heading: heading)))
    }

    private static func turn(_ degrees: Double, bank: Double, onto heading: Double, up: Double, knots: Double,
                             height: Double = basicHeight) -> ObjectiveKind {
        .levelTurn(LevelTurn(degrees: degrees, bankDeg: bank,
                             rollOut: hold(up: up, knots: knots, seconds: 6, heading: heading, headingTolerance: 10, height: height)))
    }

    private static func fly(_ id: String, _ title: String, _ along: Double, _ right: Double, _ up: Double, radius: Double = 450) -> MissionObjective {
        MissionObjective(id: id, title: title, kind: .flyTo(MissionWaypoint(along, right, up, radius: radius)))
    }

    /// Slow enough to be a real stall (58 knots), then flying again at 60. Two hundred feet of height is plenty to lose.
    private static func practiceStall(powerOn: Bool) -> StallPractice {
        StallPractice(powerOn: powerOn, heightLoss: basicHeight, minAGL: 460, entryAirspeed: 58 * Conv.knotsToMS,
                      recoveredAirspeed: 60 * Conv.knotsToMS)
    }

    /// A left-hand pattern from the end of the runway to a two-kilometre final.
    private static let pattern: [MissionObjective] = [
        fly("crosswind", "Climb out and turn left", 3_300, -900, 290),
        fly("downwind", "Fly downwind at 1,000 ft", 1_000, -halfwayPattern, 305),
        fly("base", "Turn base", -1_300, -halfwayPattern, 230),
        fly("final", "Join final", -2_300, 0, 125, radius: 400),
    ]

    private static let landing = MissionObjective(id: "land", title: "Land and stop",
                                                  kind: .land(aimAlong: 300, zoneHalfLength: 250, maxSinkRate: 3), points: 200)

    private static func lesson(_ id: String, _ title: String, _ category: MissionCategory, _ briefing: String, spawn: MissionSpawn,
                               wind: MissionWind = MissionWind(), objectives: [MissionObjective], par: Double, limit: Double,
                               areaRadius: Double = 30_000, difficulty: Int = 2) -> MissionDefinition {
        MissionDefinition(id: id, title: title, category: category, briefing: briefing, difficulty: difficulty,
                          recommendedAircraft: FlightSchoolCurriculum.aircraft.id, allowedRoles: [.lightTrainer], spawn: spawn, wind: wind,
                          objectives: objectives, parTime: par, timeLimit: limit, areaRadius: areaRadius, unlock: .mission("first-flight"))
    }

    private static let onRunway = MissionSpawn(along: 60, onRunway: true)

    // MARK: Learn to control the airplane

    static let climbsAndDescents = lesson(
        "climbs-and-descents", "Climbs and Descents", .training,
        "Climb and descend 500 feet at a set speed, and stop at the right height each time.",
        spawn: MissionSpawn(along: -8_000, up: 750, speed: .fixed(47.0)),
        objectives: [
            MissionObjective(id: "settle", title: "Hold 90 knots, straight and level", kind: .holdLevel(hold(up: 750, knots: 90, seconds: 8))),
            MissionObjective(id: "climb", title: "Climb 500 ft at 74 knots", kind: change(to: 902.4, at: 74)),
            MissionObjective(id: "descend", title: "Descend 500 ft at 90 knots", kind: change(to: 750, at: 90)),
            MissionObjective(id: "climb-again", title: "Climb 500 ft at 74 knots", kind: change(to: 902.4, at: 74)),
            MissionObjective(id: "glide", title: "Glide down 500 ft at 68 knots", kind: change(to: 750, at: 68)),
        ], par: 420, limit: 900, difficulty: 1)

    static let engineStart: MissionDefinition = {
        var m = lesson(
            "engine-start", "Start, Taxi and Run-Up", .training,
            "Everything is off. Bring the airplane to life, check the engine, and taxi down the runway.",
            spawn: onRunway,
            objectives: [
                MissionObjective(id: "power", title: "Battery and beacon on", kind: .checklist([.battery, .beacon])),
                MissionObjective(id: "fuel", title: "Set fuel, mixture and magnetos", kind: .checklist([.fuelBoth, .mixtureRich, .magnetosBoth])),
                MissionObjective(id: "start", title: "Start the engine", kind: .checklist([.engineRunning])),
                MissionObjective(id: "after-start", title: "Alternator and avionics on", kind: .checklist([.alternator, .avionics])),
                MissionObjective(id: "run-up", title: "Run-up: brake set, 1,800 rpm", kind: .checklist([.parkingBrakeSet, .runUpPower])),
                MissionObjective(id: "right-magneto", title: "Check the right magneto", kind: .checklist([.magnetoRight])),
                MissionObjective(id: "both-again", title: "Back to both", kind: .checklist([.magnetosBoth])),
                MissionObjective(id: "left-magneto", title: "Check the left magneto", kind: .checklist([.magnetoLeft])),
                MissionObjective(id: "ready", title: "Both magnetos, power to idle", kind: .checklist([.magnetosBoth, .idlePower])),
                MissionObjective(id: "release", title: "Release the parking brake", kind: .checklist([.parkingBrakeOff])),
                MissionObjective(id: "taxi", title: "Taxi to the marker", kind: .taxi(MissionWaypoint(360, 0, 0, radius: 40), maxSpeed: 10)),
                MissionObjective(id: "stop", title: "Stop and hold for 3 seconds",
                                 kind: .pickup(MissionWaypoint(480, 0, 0, radius: 250), maxSpeed: 0.7, hold: 3)),
            ], par: 420, limit: 1_800, difficulty: 1)
        m.coldStart = true
        return m
    }()

    static let instrumentBasics = lesson(
        "instrument-basics", "Flying by the Instruments", .training,
        "Look only at the instruments. Hold height, heading and speed, turn at standard rate, then climb and descend.",
        spawn: MissionSpawn(along: -9_000, up: 900, speed: .fixed(47.4)),
        objectives: [
            MissionObjective(id: "level", title: "Hold height, heading and 90 knots", kind: .holdLevel(hold(up: 900, knots: 90, seconds: 20))),
            MissionObjective(id: "right", title: "Standard-rate turn right 180°", kind: turn(180, bank: 15, onto: 180, up: 900, knots: 90)),
            MissionObjective(id: "climb", title: "Climb 500 ft at 74 knots", kind: change(to: 1_052.4, at: 74, heading: 180)),
            MissionObjective(id: "left", title: "Standard-rate turn left 180°", kind: turn(-180, bank: 15, onto: 0, up: 1_052.4, knots: 90)),
            MissionObjective(id: "descend", title: "Descend 500 ft at 90 knots", kind: change(to: 900, at: 90)),
        ], par: 480, limit: 1_000)

    /// Practice stalls end above 1,500 feet, as the test standards ask.
    static let slowFlightAndStalls = lesson(
        "slow-flight-stalls", "Slow Flight and Stalls", .training,
        "Fly slowly on purpose, then stall the wing twice and recover, high above the water.",
        spawn: MissionSpawn(along: -9_000, up: 1_200, speed: .fixed(47.8)),
        objectives: [
            MissionObjective(id: "settle", title: "Hold 90 knots, straight and level", kind: .holdLevel(hold(up: 1_200, knots: 90, seconds: 8))),
            MissionObjective(id: "slow", title: "Slow flight at 60 knots, same height",
                             kind: .holdLevel(hold(up: 1_200, knots: 60, seconds: 20, headingTolerance: 15, height: closeHeight, speed: 7)), points: 150),
            MissionObjective(id: "power-off", title: "Power-off stall and recovery",
                             kind: .stall(practiceStall(powerOn: false)), points: 150),
            MissionObjective(id: "recover", title: "Back to level at 90 knots", kind: change(to: 1_200, at: 80)),
            MissionObjective(id: "power-on", title: "Power-on stall and recovery",
                             kind: .stall(practiceStall(powerOn: true)), points: 150),
        ], par: 420, limit: 1_000)

    static let steepTurnsAndRectangle = lesson(
        "steep-turns-rectangle", "Steep Turns and a Rectangle", .training,
        "Two full circles at 45 degrees of bank, then a rectangle over the ground with a wind trying to push you off it.",
        spawn: MissionSpawn(along: -15_000, right: -1_200, up: 900, speed: .fixed(50)),
        wind: MissionWind(fromRelativeDegrees: 90, knots: 10),
        objectives: [
            MissionObjective(id: "settle", title: "Hold 95 knots, straight and level",
                             kind: .holdLevel(hold(up: 900, knots: 95, seconds: 8, headingTolerance: 10))),
            MissionObjective(id: "right-360", title: "Turn right 360°, 45° bank",
                             kind: turn(360, bank: 45, onto: 0, up: 900, knots: 95, height: closeHeight), points: 150),
            MissionObjective(id: "left-360", title: "Turn left 360°, 45° bank",
                             kind: turn(-360, bank: 45, onto: 0, up: 900, knots: 95, height: closeHeight), points: 150),
            fly("down", "Descend to the first corner, 1,000 ft", -900, -1_200, 305),
            MissionObjective(id: "rectangle", title: "Fly the rectangle at 1,000 ft", kind: .lowLevelRoute(
                points: [MissionWaypoint(2_700, -1_200, 305), MissionWaypoint(2_700, -3_000, 305),
                         MissionWaypoint(-900, -3_000, 305), MissionWaypoint(-900, -1_200, 305)],
                minAGL: 120, maxAGL: 420), points: 150),
        ], par: 720, limit: 1_300)

    // MARK: Take off, land and handle trouble

    /// Taxiing on the runway itself, because the simulator's airport has no taxiway map to follow.
    static let taxiPractice = lesson(
        "taxi-practice", "Taxi Practice", .training,
        "Taxi at a walking pace, turn around on the runway, and come back to where you started.",
        spawn: onRunway,
        wind: MissionWind(fromRelativeDegrees: 45, knots: 8),
        objectives: [
            MissionObjective(id: "lights", title: "Taxi light on", kind: .checklist([.taxiLight])),
            MissionObjective(id: "out", title: "Taxi to the first marker", kind: .taxi(MissionWaypoint(400, 0, 0, radius: 40), maxSpeed: 8)),
            MissionObjective(id: "back", title: "Turn around and taxi back", kind: .taxi(MissionWaypoint(180, 0, 0, radius: 40), maxSpeed: 8)),
            MissionObjective(id: "stop", title: "Stop and hold for 3 seconds",
                             kind: .pickup(MissionWaypoint(100, 0, 0, radius: 200), maxSpeed: 0.7, hold: 3)),
        ], par: 300, limit: 900, difficulty: 1)

    static let towerFlight: MissionDefinition = {
        var m = lesson(
            "tower-flight", "Talking to the Tower", .training,
            "Read back your takeoff clearance, fly the pattern, and read back your landing clearance.",
            spawn: onRunway,
            objectives: [
                MissionObjective(id: "takeoff-clearance", title: "Get your takeoff clearance", kind: .towerClearance(.takeoff)),
                MissionObjective(id: "takeoff", title: "Take off", kind: .takeoff(minHeightAGL: 60)),
            ] + pattern.dropLast() + [
                MissionObjective(id: "landing-clearance", title: "Get your landing clearance", kind: .towerClearance(.land)),
                landing,
            ], par: 600, limit: 1_500)
        m.traffic = true
        return m
    }()

    static let goAround = lesson(
        "crosswind-go-around", "Crosswind and Go-Around", .landing,
        "A 10 knot crosswind from the right. The first approach ends in a go-around. Then come back and land.",
        spawn: MissionSpawn(along: -3_000, up: 165, speed: .approach, flaps: 0.5),
        wind: MissionWind(fromRelativeDegrees: 80, knots: 10),
        objectives: [
            MissionObjective(id: "go-around", title: "Come down to the runway, then go around", kind: .goAround(belowAGL: 25, up: 150), points: 150),
        ] + pattern + [
            MissionObjective(id: "land", title: "Land in the crosswind", kind: .land(aimAlong: 300, zoneHalfLength: 200, maxSinkRate: 2.8), points: 200),
        ], par: 600, limit: 1_300, difficulty: 3)

    /// The landing goes past the FAA's 100 feet for a short-field touchdown: a simulator on a phone deserves more room.
    static let shortField = lesson(
        "short-field", "Short-Field Takeoff and Landing", .landing,
        "Pretend the runway is short. Clear a 50 foot obstacle on takeoff, then land and stop in as little space as you can.",
        spawn: onRunway,
        objectives: [
            MissionObjective(id: "takeoff", title: "Clear 50 ft within 2,500 ft of runway", kind: .shortTakeoff(distance: 762, height: 15.24), points: 150),
        ] + pattern + [
            MissionObjective(id: "land", title: "Touch down on the spot and stop",
                             kind: .shortLanding(aimAlong: 300, zoneHalfLength: 150, maxSinkRate: 3, stopBy: 800), points: 200),
        ], par: 600, limit: 1_300, difficulty: 3)

    /// Every other lesson flies at the 172S's full 2,550 lb. This one is a pilot alone with half fuel, 2,000 lb.
    static let lightLoad: MissionDefinition = {
        var m = lesson(
            "light-load", "Flying Light", .training,
            "Today you are alone with half fuel, 550 pounds lighter than in the other lessons. Feel the difference.",
            spawn: onRunway,
            objectives: [
                MissionObjective(id: "takeoff", title: "Clear 50 ft within 1,700 ft of runway", kind: .shortTakeoff(distance: 518, height: 15.24)),
                MissionObjective(id: "climb", title: "Turn left and climb to 2,150 ft at 74 knots", kind: change(to: 610, at: 74, then: 80, heading: -90), points: 100),
                fly("downwind", "Fly downwind at 1,000 ft", 1_000, -halfwayPattern, 305, radius: 600),
                fly("base", "Turn base", -1_300, -halfwayPattern, 230),
                fly("final", "Join final", -2_300, 0, 125, radius: 400),
                landing,
            ], par: 700, limit: 1_500)
        m.allUpMass = 907.2
        return m
    }()

    static let forcedLanding: MissionDefinition = {
        var m = lesson(
            "engine-failure", "Engine Failure", .landing,
            "At 3,000 feet beside the runway the engine quits. Get the best glide speed, pick the runway, and land.",
            spawn: MissionSpawn(along: 3_600, right: -halfwayPattern, up: 914, headingOffset: .pi, speed: .fixed(47.4)),
            objectives: [
                MissionObjective(id: "glide", title: "Best glide, 68 knots", kind: .holdAirspeed(68 * Conv.knotsToMS, tolerance: 8 * Conv.knotsToMS, hold: 12)),
                fly("abeam", "Glide past the runway numbers", -300, -halfwayPattern, 480, radius: 550),
                fly("turn", "Turn in toward the runway", -1_500, -600, 300, radius: 550),
                MissionObjective(id: "land", title: "Land without power", kind: .land(aimAlong: 450, zoneHalfLength: 500, maxSinkRate: 3.2), points: 200),
            ], par: 300, limit: 600, difficulty: 3)
        m.engineFailureAt = 6
        return m
    }()

    // MARK: Go somewhere

    static let airspaceRoute: MissionDefinition = {
        var m = lesson(
            "airspace-route", "Around and Under", .navigation,
            "You have no permission to enter the airspace ahead. Fly around the first area, then under the shelf of the second.",
            spawn: MissionSpawn(along: -17_000, up: 900, speed: .fixed(47.4)),
            objectives: [
                fly("around", "Go around the Class C airspace", -9_500, -5_000, 900, radius: 500),
                MissionObjective(id: "below", title: "Descend 500 ft to go under the shelf", kind: change(to: 747.6, at: 90)),
                fly("under", "Fly under the Class B shelf", 500, -5_000, 747.6, radius: 600),
            ], par: 480, limit: 1_000)
        m.airspace = [
            MissionAirspace(name: "Class C airspace", along: -9_500, right: 500, radius: 3_500, floor: 0, ceiling: 1_250),
            MissionAirspace(name: "Class B shelf", along: -2_000, right: -5_000, radius: 3_000, floor: 850, ceiling: 3_000),
        ]
        return m
    }()

    /// Real places near Monterey, from the published airport positions.
    private static let marina = (along: 2_600.0, right: -12_500.0)
    private static let salinas = (along: 16_300.0, right: -16_000.0)

    static let crossCountry = lesson(
        "cross-country", "Short Cross-Country", .navigation,
        "Monterey to Marina to Salinas and home, by heading, time and what you see out of the window.",
        spawn: onRunway, wind: MissionWind(fromRelativeDegrees: 45, knots: 8),
        objectives: [
            MissionObjective(id: "takeoff", title: "Take off", kind: .takeoff(minHeightAGL: 150)),
            fly("marina", "First checkpoint: Marina airport", marina.along, marina.right, 750, radius: 900),
            fly("salinas", "Second checkpoint: Salinas airport", salinas.along, salinas.right, 900, radius: 900),
            fly("home", "Back toward Monterey", 4_500, -5_000, 600, radius: 900),
            fly("downwind", "Enter downwind at 1,000 ft", 1_000, -halfwayPattern, 305, radius: 600),
            fly("base", "Turn base", -1_300, -halfwayPattern, 230),
            fly("final", "Join final", -2_300, 0, 125, radius: 400),
            landing,
        ], par: 1_500, limit: 3_000, areaRadius: 38_000, difficulty: 3)

    static let diversion = lesson(
        "diversion", "Divert", .navigation,
        "You are on the way to Salinas when the weather ahead turns bad. Change your plan and go to Marina instead.",
        spawn: MissionSpawn(along: -2_000, right: -6_000, up: 900, headingOffset: -0.5, speed: .fixed(47.4)),
        objectives: [
            fly("on-course", "Head for Salinas", 2_500, -7_800, 900, radius: 700),
            fly("divert", "Bad weather ahead: divert to Marina", marina.along, marina.right, 600, radius: 800),
            MissionObjective(id: "circle", title: "Circle left over Marina, 20° bank",
                             kind: turn(-360, bank: 20, onto: -80, up: 600, knots: 90), points: 100),
        ], par: 420, limit: 900)

    static let nightPattern: MissionDefinition = {
        var m = lesson(
            "night-pattern", "Night Pattern", .landing,
            "Set the lights, take off into the dark, fly the pattern and land by the runway lights.",
            spawn: onRunway,
            objectives: [
                MissionObjective(id: "lights", title: "Lights on for a night takeoff", kind: .checklist([.beacon, .navLights, .strobes, .landingLight])),
                MissionObjective(id: "takeoff", title: "Take off", kind: .takeoff(minHeightAGL: 60)),
            ] + pattern + [landing], par: 600, limit: 1_300, difficulty: 3)
        m.night = true
        return m
    }()

    // MARK: Prove it

    /// A sample of the test standards' tasks in one flight. The real checkride has many more, and an oral exam first.
    static let privateCheckride: MissionDefinition = {
        var m = lesson(
            "private-checkride", "Private Pilot Checkride", .training,
            "Take off, climb, a steep turn, slow flight, a stall, a diversion, and a landing. The examiner names each task and says no more.",
            spawn: onRunway, wind: MissionWind(fromRelativeDegrees: 30, knots: 6),
            objectives: [
                MissionObjective(id: "takeoff", title: "Take off", kind: .takeoff(minHeightAGL: 120)),
                MissionObjective(id: "climb", title: "Turn left and climb to 3,100 ft at 74 knots", kind: change(to: 900, at: 74, seconds: 10, heading: -90)),
                MissionObjective(id: "steep", title: "Turn right 360°, 45° bank, 95 knots",
                                 kind: turn(360, bank: 45, onto: -90, up: 900, knots: 95, height: closeHeight), points: 150),
                MissionObjective(id: "slow", title: "Slow flight at 60 knots",
                                 kind: .holdLevel(hold(up: 900, knots: 60, seconds: 15, heading: -90, headingTolerance: 15, height: closeHeight, speed: 7)), points: 150),
                MissionObjective(id: "stall", title: "Power-off stall and recovery",
                                 kind: .stall(practiceStall(powerOn: false)), points: 150),
                fly("divert", "Divert: fly back to the airport", 1_400, -halfwayPattern - 200, 320, radius: 600),
                fly("base", "Turn base", -1_300, -halfwayPattern, 230),
                fly("final", "Join final", -2_300, 0, 125, radius: 400),
                MissionObjective(id: "land", title: "Land in the touchdown zone", kind: .land(aimAlong: 300, zoneHalfLength: 200, maxSinkRate: 2.8), points: 300),
            ], par: 1_000, limit: 2_000, difficulty: 4)
        m.quiet = true
        return m
    }()
}

// SKYFORGE — Apache-2.0
// Mission state machine: objectives run in order against a stream of flight samples; the runtime
// scores them and decides success or failure. Pure and deterministic, so it replays from a log.
import Foundation
import SFMath
import SFSystems

public struct FlightSample: Sendable, Equatable {
    public var time: Double
    public var positionNED: SIMD3<Double>
    public var velocityNED: SIMD3<Double>
    public var heightAGL: Double            // wheels above the ground
    public var onGround: Bool
    public var crashed: Bool
    public var crashReason: String?
    /// Body rates p, q, r (rad/s). Only the roll and pitch rates are used, by aileron-roll objectives.
    public var bodyRates: SIMD3<Double>
    /// Where the nose points (rad, true). Nil uses the ground track, which is the same in still air.
    public var heading: Double?
    /// Bank angle (rad, right wing down is positive). Only level turn objectives use it.
    public var bank: Double?
    /// Indicated airspeed (m/s), with the aircraft's own instrument error. Nil uses the speed over the ground frame, which is close in still air at low altitude.
    public var indicatedAirspeed: Double?
    /// The wing is past its stalling angle.
    public var stalled: Bool
    /// Switches and engines. Only checklist objectives use them.
    public var systems: AircraftSystems?

    public init(time: Double, positionNED: SIMD3<Double>, velocityNED: SIMD3<Double>, heightAGL: Double,
                onGround: Bool, crashed: Bool = false, crashReason: String? = nil,
                bodyRates: SIMD3<Double> = .zero, heading: Double? = nil, bank: Double? = nil, indicatedAirspeed: Double? = nil,
                stalled: Bool = false, systems: AircraftSystems? = nil) {
        self.time = time; self.positionNED = positionNED; self.velocityNED = velocityNED
        self.heightAGL = heightAGL; self.onGround = onGround; self.crashed = crashed; self.crashReason = crashReason
        self.bodyRates = bodyRates; self.heading = heading; self.bank = bank; self.indicatedAirspeed = indicatedAirspeed
        self.stalled = stalled; self.systems = systems
    }

    public var groundSpeed: Double { (velocityNED.x * velocityNED.x + velocityNED.y * velocityNED.y).squareRoot() }
    /// Descent rate (m/s, positive when descending).
    public var sinkRate: Double { velocityNED.z }
}

public enum MissionStatus: Sendable, Equatable {
    case inProgress
    case succeeded
    case failed(String)
}

public enum MissionEvent: Sendable, Equatable {
    case objectiveCompleted(id: String)
    case succeeded
    case failed(reason: String)
}

public struct MissionRuntime: Sendable {
    public let mission: MissionDefinition
    public let frame: RunwayFrame
    public let aircraftID: String
    public private(set) var status: MissionStatus = .inProgress
    public private(set) var objectiveIndex = 0
    /// 0...1 progress of the current objective for the HUD.
    public private(set) var progress = 0.0
    /// Live advice for the current objective, such as "Climb 240 ft". Not every kind of objective gives any.
    public private(set) var coaching: String?
    public private(set) var elapsed = 0.0
    public private(set) var result: MissionResult?
    /// Points earned per completed objective id.
    public private(set) var earned: [String: Int] = [:]
    /// Hostile aircraft destroyed so far (reported by the session; copied into the result).
    public private(set) var kills = 0
    /// Latest combat tally handed to `update`; copied into the result at finish.
    public private(set) var combat = CombatTally()
    /// Tower compliance errors handed to `update` (wrong readbacks, flights without a clearance, vectors and holds
    /// not flown). Each one costs `towerErrorPoints` on a success.
    public private(set) var towerErrors = 0
    /// Points lost per tower compliance error on a successful flight.
    public static let towerErrorPoints = 25

    // Per-objective accumulators, reset when an objective starts.
    private var started = false
    private var startTime = 0.0
    private var objectiveStart = 0.0
    private var hold = 0.0
    private var routeIndex = 0
    // Loop tracking: unwrapped angle of the velocity vector in the vertical plane through the start heading.
    private var loopRef: SIMD2<Double>?
    private var loopPrev: Double?
    private var loopAngle = 0.0
    private var gatePrev: SIMD3<Double>?
    private var rollAngle = 0.0
    private var rollCross = 0.0
    private static let rollPitchLimit = Double.pi / 6
    /// Degrees turned so far on a level turn (right positive), and the last heading error it was counted from.
    private var turned = 0.0
    private var turnPrev: Double?
    private var glideOutTime = 0.0
    private var belowTime = 0.0
    private var outOfBandTime = 0.0
    /// Height above the runway, or place along it, where the current objective began.
    private var startUp = 0.0
    private var startAlong = 0.0
    /// Practice stall: the height it stalled at, and the least height since.
    private var stallHeight: Double?
    private var lowestSinceStall = 0.0
    private var goingAround = false
    /// Runway used on the last short takeoff, to the height it asked for (m).
    public private(set) var shortTakeoffRun: Double?
    /// Clearances read back so far, handed to `update`.
    private var towerClearances: Set<TowerClearance> = []
    private var errorSum = 0.0
    private var errorSamples = 0
    private var lostTime = 0.0
    /// Fuel taken on the current refuel objective, kg.
    private var transferred = 0.0
    /// Radar lock reported for the current update step only.
    private var currentLockID: String?
    private var initialDistance = 0.0
    // Landing
    private var touchedDown = false
    private var touchdownQuality = 1.0
    private var bounces = 0
    private var lastOnGround = false
    private var lastSink = 0.0
    /// Continuous time off the ground; short wheel flicker during the rollout is not a bounce.
    private var airTime = 0.0
    private static let bounceTime = 0.5

    public init(mission: MissionDefinition, frame: RunwayFrame, aircraftID: String) {
        self.mission = mission; self.frame = frame; self.aircraftID = aircraftID
        if let problem = mission.validationProblems.first { status = .failed("Invalid mission: \(problem)") }
    }

    public var currentObjective: MissionObjective? {
        status == .inProgress && objectiveIndex < mission.objectives.count ? mission.objectives[objectiveIndex] : nil
    }

    public var isFinished: Bool { status != .inProgress }

    public mutating func noteKill() { kills += 1 }

    // MARK: Update

    /// Advances the mission by one sample. `overstressSeconds` is the envelope monitor's running total.
    @discardableResult
    public mutating func update(sample: FlightSample, targets: [AITarget], overstressSeconds: Double = 0,
                                combat: CombatTally = CombatTally(), radarLockedID: String? = nil,
                                towerErrors: Int = 0, towerClearances: Set<TowerClearance> = []) -> [MissionEvent] {
        self.combat = combat
        self.towerErrors = towerErrors
        self.towerClearances = towerClearances
        currentLockID = radarLockedID
        guard status == .inProgress else { return [] }
        if !started {
            started = true; startTime = sample.time; objectiveStart = sample.time
            lastOnGround = sample.onGround
            beginObjective(sample: sample, targets: targets)
        }
        let dt = max(0, sample.time - (startTime + elapsed))
        elapsed = sample.time - startTime
        var events: [MissionEvent] = []

        if let reason = missionFailure(sample: sample, targets: targets) {
            return finish(.failed(reason), events: &events, overstress: overstressSeconds)
        }
        guard let obj = currentObjective else { return events }
        if let limit = obj.timeLimit, sample.time - objectiveStart > limit {
            return finish(.failed("Out of time: \(obj.title)"), events: &events, overstress: overstressSeconds)
        }

        switch evaluate(obj, sample: sample, targets: targets, dt: dt) {
        case .running:
            if mission.quiet && !obj.kind.adviceIsDirections { coaching = nil }
            if let warning = airspaceWarning(sample: sample) { coaching = warning }
        case .failed(let reason):
            return finish(.failed(reason), events: &events, overstress: overstressSeconds)
        case .completed(let quality):
            let pts = Int((Double(obj.points) * max(0, min(1, quality))).rounded())
            earned[obj.id] = pts
            events.append(.objectiveCompleted(id: obj.id))
            objectiveIndex += 1
            if objectiveIndex >= mission.objectives.count {
                return finish(.succeeded, events: &events, overstress: overstressSeconds)
            }
            objectiveStart = sample.time
            beginObjective(sample: sample, targets: targets)
        }
        lastOnGround = sample.onGround
        if sample.onGround { airTime = 0 } else { airTime += dt; lastSink = sample.sinkRate }
        return events
    }

    private mutating func beginObjective(sample: FlightSample, targets: [AITarget]) {
        coaching = nil
        hold = 0; routeIndex = 0; belowTime = 0; outOfBandTime = 0
        loopRef = nil; loopPrev = nil; loopAngle = 0; glideOutTime = 0
        turned = 0; turnPrev = nil; gatePrev = nil; rollAngle = 0; rollCross = 0
        errorSum = 0; errorSamples = 0; lostTime = 0; progress = 0; transferred = 0
        touchedDown = false; touchdownQuality = 1; bounces = 0
        let start = frame.local(sample.positionNED)
        startUp = start.up; startAlong = start.along
        stallHeight = nil; goingAround = false
        if let obj = currentObjective, case .taxi(let wp, _) = obj.kind {
            initialDistance = Self.distance(sample.positionNED, wp.ned(frame))
        }
        if let obj = currentObjective, case .flyTo(let wp) = obj.kind {
            initialDistance = Self.distance(sample.positionNED, wp.ned(frame))
        }
        if let obj = currentObjective, case .gate(let wp, _) = obj.kind {
            initialDistance = Self.distance(sample.positionNED, wp.ned(frame))
        }
        // A landing objective that starts with the wheels already down counts the contact as made.
        if let obj = currentObjective, obj.kind.isLanding, sample.onGround { touchedDown = true; progress = 0.6 }
    }

    // MARK: Failure and finish

    private func missionFailure(sample: FlightSample, targets: [AITarget]) -> String? {
        if sample.crashed { return sample.crashReason ?? "Aircraft destroyed" }
        if let limit = mission.timeLimit, elapsed > limit { return "Out of time" }
        if let r = mission.areaRadius {
            let local = frame.local(sample.positionNED)
            if (local.along * local.along + local.right * local.right).squareRoot() > r { return "Left the mission area" }
        }
        for a in mission.airspace {
            let p = frame.local(sample.positionNED)
            if (a.floor...a.ceiling).contains(p.up) && hypot(p.along - a.along, p.right - a.right) < a.radius {
                return "Entered the \(a.name) without permission"
            }
        }
        if targets.contains(where: { $0.destroyed && $0.role != .hostile }) { return "A friendly or neutral aircraft was destroyed" }
        return nil
    }

    /// A word before the aircraft flies into airspace it has to stay out of.
    private func airspaceWarning(sample s: FlightSample) -> String? {
        let p = frame.local(s.positionNED), ahead = frame.local(s.positionNED + s.velocityNED * 40)
        for a in mission.airspace where p.up > a.floor - 60 && p.up < a.ceiling + 60 {
            let now = hypot(p.along - a.along, p.right - a.right), soon = hypot(ahead.along - a.along, ahead.right - a.right)
            guard soon < now, now < a.radius + 2_500 else { continue }
            // The closest the present course comes within 40 seconds.
            let dx = ahead.along - p.along, dy = ahead.right - p.right, len = max(1e-6, dx * dx + dy * dy)
            let t = max(0, min(1, ((a.along - p.along) * dx + (a.right - p.right) * dy) / len))
            if hypot(p.along + t * dx - a.along, p.right + t * dy - a.right) < a.radius + 150 {
                let cross = dx * (a.right - p.right) - dy * (a.along - p.along)
                return "\(a.name.prefix(1).uppercased() + a.name.dropFirst()) ahead. Turn \(cross > 0 ? "left" : "right") to stay out."
            }
        }
        return nil
    }

    private mutating func finish(_ s: MissionStatus, events: inout [MissionEvent], overstress: Double) -> [MissionEvent] {
        status = s
        coaching = nil
        let success = s == .succeeded
        var reason: String?
        if case .failed(let r) = s { reason = r }
        let base = earned.values.reduce(0, +)
        var breakdown = earned
        var score = base
        if success {
            let par = max(1, mission.parTime)
            let t = max(0, min(1, (par * 1.5 - elapsed) / (par * 0.5)))
            let bonus = Int((Double(mission.maxBasePoints) * 0.2 * t).rounded())
            breakdown["time bonus"] = bonus
            let penalty = min(base, Int((overstress * 15).rounded()))
            if penalty > 0 { breakdown["overstress penalty"] = -penalty }
            let towerPenalty = min(max(0, base - penalty), towerErrors * Self.towerErrorPoints)
            if towerPenalty > 0 { breakdown["tower penalty"] = -towerPenalty }
            score = max(0, base + bonus - penalty - towerPenalty)
        }
        let maxScore = Double(mission.maxBasePoints) * 1.2
        let frac = maxScore > 0 ? Double(score) / maxScore : 0
        let medal: MissionMedal = !success ? .none : frac >= 0.9 ? .gold : frac >= 0.75 ? .silver : frac >= 0.5 ? .bronze : .none
        result = MissionResult(missionID: mission.id, aircraftID: aircraftID, success: success, failureReason: reason,
                               score: score, medal: medal, elapsed: elapsed, objectivesCompleted: earned.count,
                               kills: kills, breakdown: breakdown, combat: combat)
        events.append(success ? .succeeded : .failed(reason: reason ?? "Failed"))
        return events
    }

    // MARK: Objectives

    private enum Evaluation { case running, completed(quality: Double), failed(String) }

    /// Unit normal of a gate plane: the direction of travel, `headingDeg` from the runway heading, in NED.
    static func gateNormal(_ headingDeg: Double, frame: RunwayFrame) -> SIMD3<Double> {
        let h = headingDeg * .pi / 180
        let dir = frame.ned(along: cos(h), right: sin(h), up: 0) - frame.ned(along: 0, right: 0, up: 0)
        let len = planeDot(dir, dir).squareRoot()
        return len > 0 ? dir / len : SIMD3(1, 0, 0)
    }

    static func planeDot(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double { (a * b).sum() }

    static func distance(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double {
        let d = a - b
        return (d.x * d.x + d.y * d.y + d.z * d.z).squareRoot()
    }

    private mutating func evaluate(_ obj: MissionObjective, sample s: FlightSample, targets: [AITarget], dt: Double) -> Evaluation {
        switch obj.kind {
        case .takeoff(let minHeight):
            progress = s.onGround ? 0 : max(0, min(1, s.heightAGL / max(1, minHeight)))
            if !s.onGround && s.heightAGL >= minHeight { return .completed(quality: 1) }
            return .running

        case .reachAltitude(let up, let tolerance, let holdTime):
            let h = frame.local(s.positionNED).up
            if abs(h - up) <= tolerance { hold += dt } else { hold = 0 }
            progress = max(0, min(1, hold / max(0.1, holdTime)))
            return hold >= holdTime ? .completed(quality: 1) : .running

        case .flyTo(let wp):
            let d = Self.distance(s.positionNED, wp.ned(frame))
            progress = initialDistance > 1 ? max(0, min(1, 1 - d / initialDistance)) : 0
            coaching = NavigationCheck(to: wp, sample: s, frame: frame).advice
            return d <= wp.radius ? .completed(quality: 1) : .running

        case .dropRun(let wp, let maxAGL, let minSpeed, let maxSpeed):
            let d = Self.distance(s.positionNED, wp.ned(frame))
            let speed = Self.distance(s.velocityNED, .zero)
            if d <= wp.radius && !s.onGround && s.heightAGL <= maxAGL && speed >= minSpeed && speed <= maxSpeed {
                return .completed(quality: 1)
            }
            progress = initialDistance > 1 ? max(0, min(1, 1 - d / initialDistance)) : 0
            return .running
        case .ifrApproach(let gate, let slopeDeg, let tol, let grace):
            let l = frame.local(s.positionNED)
            if l.along < -gate { progress = 0; return .running }
            if l.along >= 0 { return .completed(quality: 1) }
            let glideHeight = -l.along * tan(slopeDeg * .pi / 180)
            let deviation = max(abs(l.right), abs(l.up - glideHeight))
            if deviation > tol {
                glideOutTime += dt
                if glideOutTime > grace { return .failed("Off the glidepath") }
            } else {
                glideOutTime = 0
            }
            progress = max(0, min(1, (l.along + gate) / gate))
            return .running
        case .gate(let wp, let headingDeg):
            let center = wp.ned(frame)
            let normal = Self.gateNormal(headingDeg, frame: frame)
            let p = s.positionNED
            let prev = gatePrev ?? p
            gatePrev = p
            let d0 = Self.planeDot(prev - center, normal)
            let d1 = Self.planeDot(p - center, normal)
            progress = initialDistance > 1 ? max(0, min(1, 1 - Self.distance(p, center) / initialDistance)) : 0
            // Only a crossing from behind the plane to in front of it counts.
            guard d0 < 0, d1 >= 0 else { return .running }
            let f = d0 / (d0 - d1)
            let hit = prev + (p - prev) * f
            let off = hit - center
            let inPlane = off - normal * Self.planeDot(off, normal)
            return Self.planeDot(inPlane, inPlane).squareRoot() <= wp.radius ? .completed(quality: 1) : .failed("Missed the gate")

        case .aileronRoll(let minAGL, let minSpeed):
            if !s.onGround && s.heightAGL < minAGL { return .failed("Too low for the roll") }
            if Self.distance(s.velocityNED, .zero) < minSpeed { return .failed("Lost too much speed in the roll") }
            let p = s.bodyRates.x, q = s.bodyRates.y
            if abs(p) < 0.05 { rollAngle = 0; rollCross = 0; progress = 0; return .running }
            if rollAngle * p < 0 { rollAngle = 0; rollCross = 0 }   // reversed roll: start again
            rollAngle += p * dt
            rollCross += q * dt
            if abs(rollCross) > Self.rollPitchLimit { rollAngle = 0; rollCross = 0 }
            progress = max(0, min(1, abs(rollAngle) / (2 * .pi)))
            return abs(rollAngle) >= 2 * .pi * 0.9 ? .completed(quality: 1) : .running

        case .loop(let minAGL, let minSpeed):
            if !s.onGround && s.heightAGL < minAGL { return .failed("Too low for the loop") }
            if Self.distance(s.velocityNED, .zero) < minSpeed { return .failed("Lost too much speed in the loop") }
            let vh = SIMD2(s.velocityNED.x, s.velocityNED.y)
            let horiz = (vh.x * vh.x + vh.y * vh.y).squareRoot()
            if loopRef == nil {
                guard horiz > 1 else { progress = 0; return .running }
                loopRef = vh / horiz
            }
            guard let ref = loopRef else { return .running }
            let along = vh.x * ref.x + vh.y * ref.y
            let up = -s.velocityNED.z
            let angle = atan2(up, along)
            if let prev = loopPrev {
                var d = angle - prev
                while d > .pi { d -= 2 * .pi }
                while d < -.pi { d += 2 * .pi }
                loopAngle += d
            }
            loopPrev = angle
            progress = max(0, min(1, abs(loopAngle) / (2 * .pi)))
            return abs(loopAngle) >= 2 * .pi * 0.95 ? .completed(quality: 1) : .running
        case .pickup(let wp, let maxSpeed, let holdTime):
            let d = Self.distance(s.positionNED, wp.ned(frame))
            let speed = Self.distance(s.velocityNED, .zero)
            let stopped = (s.onGround || s.heightAGL < 5) && speed <= maxSpeed && d <= wp.radius
            if stopped { hold += dt } else { hold = 0 }
            progress = max(0, min(1, hold / max(0.1, holdTime)))
            return hold >= holdTime ? .completed(quality: 1) : .running

        case .lowLevelRoute(let points, let minAGL, let maxAGL):
            guard routeIndex < points.count else { return .completed(quality: bandQuality()) }
            if !s.onGround {
                if s.heightAGL < minAGL { belowTime += dt } else { belowTime = max(0, belowTime - dt) }
                if s.heightAGL > maxAGL { outOfBandTime += dt }
            }
            if belowTime > 3 { return .failed("Terrain clearance lost") }
            let wp = points[routeIndex]
            let local = frame.local(s.positionNED), target = frame.local(wp.ned(frame))
            let horizontal = ((local.along - target.along) * (local.along - target.along)
                              + (local.right - target.right) * (local.right - target.right)).squareRoot()
            coaching = NavigationCheck(to: wp, sample: s, frame: frame).advice
            if horizontal <= wp.radius { routeIndex += 1 }
            progress = Double(routeIndex) / Double(max(1, points.count))
            return routeIndex >= points.count ? .completed(quality: bandQuality()) : .running

        case .land(let aim, let zone, let maxSink):
            return evaluateLanding(sample: s, aim: aim, zone: zone, maxSink: maxSink)

        case .spotSurvivor(let survivorID, let within, let maxAGL, let holdTime):
            guard let survivor = mission.survivors.first(where: { $0.id == survivorID }) else {
                return .failed("Survivor not found")
            }
            let p = survivor.ned(frame)
            // Horizontal distance only: a spotter overhead counts whatever the height, up to the ceiling.
            let horizontal = Self.distance(SIMD3(s.positionNED.x, s.positionNED.y, 0), SIMD3(p.x, p.y, 0))
            let inView = !s.onGround && s.heightAGL <= maxAGL && horizontal <= within
            if inView { hold += dt } else { hold = 0 }
            progress = max(0, min(1, hold / max(0.1, holdTime)))
            return hold >= holdTime ? .completed(quality: 1) : .running
        case .holdLevel(let limits):
            let state = LevelFlightCheck(limits: limits, sample: s, frame: frame)
            coaching = state.advice
            // Outside the limits the timer runs back at twice the rate, so a short wobble does not lose everything.
            hold = state.isInside ? hold + dt : max(0, hold - 2 * dt)
            progress = max(0, min(1, hold / limits.hold))
            return hold >= limits.hold ? .completed(quality: 1) : .running

        case .levelTurn(let turn):
            // Count the turn step by step from the heading it starts on, so it knows which way round the nose went.
            let state = LevelFlightCheck(limits: turn.rollOut, sample: s, frame: frame)
            let error = state.headingError
            turned += turnPrev.map { LevelFlightCheck.signed(error - $0) } ?? LevelFlightCheck.signed(error + turn.degrees)
            turnPrev = error
            let check = LevelTurnCheck(turn: turn, level: state, turned: turned, bank: s.bank ?? 0)
            coaching = check.advice
            if !check.isLevel { outOfBandTime += dt }
            hold = check.isRolledOut ? hold + dt : max(0, hold - 2 * dt)
            // The first half of the bar is the turn, the second is holding the new heading.
            progress = hold > 0 ? 0.5 + 0.5 * min(1, hold / turn.rollOut.hold) : 0.5 * max(0, min(1, turned / turn.degrees))
            return hold >= turn.rollOut.hold ? .completed(quality: bandQuality()) : .running

        case .changeAltitude(let change):
            let check = AltitudeChangeCheck(change, sample: s, frame: frame)
            coaching = check.advice
            // Ten seconds to settle at the new power and speed before it counts.
            if !check.isThere && !check.isOnSpeed && s.time - objectiveStart > 10 { outOfBandTime += dt }
            hold = check.isHeld ? hold + dt : max(0, hold - 2 * dt)
            let whole = max(1, abs(change.levelOff.up - startUp))
            progress = hold > 0 ? 0.5 + 0.5 * min(1, hold / change.levelOff.hold) : 0.5 * max(0, min(1, 1 - check.heightToGo / whole))
            return hold >= change.levelOff.hold ? .completed(quality: bandQuality()) : .running

        case .checklist(let items):
            guard let systems = s.systems else { return .running }
            let open = items.filter { !$0.isDone(systems) }
            coaching = open.first?.instruction
            progress = Double(items.count - open.count) / Double(max(1, items.count))
            // Held for a moment, so an engine or an rpm that only passes through does not count.
            hold = open.isEmpty ? hold + dt : 0
            return hold >= 1.5 ? .completed(quality: 1) : .running

        case .taxi(let wp, let maxSpeed):
            if !s.onGround && s.heightAGL > 3 { return .failed("Took off instead of taxiing") }
            let p = frame.local(s.positionNED)
            if abs(p.right) > frame.halfWidth + 15 { return .failed("Left the runway") }
            if s.groundSpeed > maxSpeed * 1.2 { outOfBandTime += dt }
            coaching = NavigationCheck(to: wp, sample: s, frame: frame).taxiAdvice(speed: s.groundSpeed, limit: maxSpeed)
            let d = hypot(p.along - wp.along, p.right - wp.right)
            progress = initialDistance > 1 ? max(0, min(1, 1 - d / initialDistance)) : 0
            return d <= wp.radius && s.groundSpeed <= maxSpeed ? .completed(quality: bandQuality()) : .running

        case .holdAirspeed(let wanted, let tolerance, let holdTime):
            let error = (s.indicatedAirspeed ?? Self.distance(s.velocityNED, .zero)) - wanted
            let knots = Int((wanted * Conv.msToKnots).rounded())
            coaching = error < -tolerance ? "Too slow. Lower the nose to get \(knots) knots."
                : error > tolerance ? "Too fast. Raise the nose to get \(knots) knots." : "\(knots) knots is right. Hold that nose position."
            hold = abs(error) <= tolerance ? hold + dt : max(0, hold - 2 * dt)
            progress = max(0, min(1, hold / holdTime))
            return hold >= holdTime ? .completed(quality: 1) : .running

        case .stall(let practice):
            return evaluateStall(practice, sample: s, dt: dt)

        case .goAround(let below, let target):
            let up = frame.local(s.positionNED).up
            if goingAround {
                coaching = "Go around! Full power, wings level, then raise the flaps one step at a time as you climb."
                progress = 0.5 + 0.5 * max(0, min(1, up / target))
                return up >= target ? .completed(quality: touchdownQuality) : .running
            }
            if s.onGround { return .failed("Touched down before the go-around") }
            goingAround = s.heightAGL <= below
            coaching = LandingAdvice.text(sample: s, local: frame.local(s.positionNED), aim: 300)
            progress = 0.5 * max(0, min(1, 1 - (s.heightAGL - below) / 100))
            return .running

        case .shortTakeoff(let distance, let height):
            let used = frame.local(s.positionNED).along - startAlong
            progress = s.onGround ? 0 : max(0, min(1, s.heightAGL / height))
            coaching = s.onGround ? "Full power. Lift the nose at the speed in the briefing."
                : "Hold your climb speed until you are over the obstacle."
            guard !s.onGround, s.heightAGL >= height else { return .running }
            shortTakeoffRun = used
            // Longer than asked still counts as a takeoff, for fewer points.
            return .completed(quality: used <= distance ? 1 : max(0.5, 1 - (used - distance) / distance))

        case .shortLanding(let aim, let zone, let maxSink, let stopBy):
            let evaluation = evaluateLanding(sample: s, aim: aim, zone: zone, maxSink: maxSink)
            if case .completed(let quality) = evaluation {
                let over = frame.local(s.positionNED).along - stopBy
                return .completed(quality: over <= 0 ? quality : quality * max(0.5, 1 - over / 300))
            }
            return evaluation

        case .towerClearance(let wanted):
            coaching = wanted == .takeoff ? "Wait here with the brakes on. Tap the right readback when the tower clears you."
                : "Keep flying toward the runway. Tap the right readback when the tower clears you to land."
            if wanted == .takeoff && !s.onGround { return .failed("Took off without a clearance") }
            return towerClearances.contains(wanted) ? .completed(quality: 1) : .running

        case .refuel(let tankerID, let method, let kilograms):
            guard let tanker = targets.first(where: { $0.id == tankerID }), !tanker.destroyed else {
                return .failed("Lost the tanker")
            }
            if Refueling.contact(method: method, tanker: tanker, receiverPosition: s.positionNED,
                                 receiverVelocity: s.velocityNED) == .connected {
                transferred += Refueling.transferRate(method) * dt
            }
            progress = max(0, min(1, transferred / max(1e-6, kilograms)))
            return transferred >= kilograms ? .completed(quality: 1) : .running

        case .identify(let id, let within, let holdTime):
            guard let t = targets.first(where: { $0.id == id }) else { return .failed("Target lost") }
            if t.destroyed { return .failed("Target destroyed before it was identified") }
            if Self.distance(s.positionNED, t.position) <= within { hold += dt } else { hold = 0 }
            progress = max(0, min(1, hold / max(0.1, holdTime)))
            return hold >= holdTime ? .completed(quality: 1) : .running

        case .destroy(let ids):
            let dead = ids.filter { id in targets.first(where: { $0.id == id })?.destroyed == true }.count
            progress = ids.isEmpty ? 1 : Double(dead) / Double(ids.count)
            return dead == ids.count ? .completed(quality: 1) : .running

        case .survive(let seconds):
            // `dt` is only valid after the first sample, and the crash path has already ended the mission.
            hold += dt
            progress = max(0, min(1, hold / max(0.1, seconds)))
            return hold >= seconds ? .completed(quality: 1) : .running

        case .radarLock(let id, let holdTime):
            guard let t = targets.first(where: { $0.id == id }) else { return .failed("Target lost") }
            if t.destroyed { return .failed("Target destroyed before it was locked") }
            if currentLockID == id { hold += dt } else { hold = 0 }
            progress = max(0, min(1, hold / max(0.1, holdTime)))
            return hold >= holdTime ? .completed(quality: 1) : .running

        case .formation(let leaderID, let slot, let spacing, let tolerance, let holdTime):
            guard let leader = targets.first(where: { $0.id == leaderID }), !leader.destroyed else { return .failed("Lost the formation leader") }
            let err = FormationGeometry.error(ownship: s.positionNED, leader: leader, slot: slot, spacing: spacing)
            if err <= tolerance { hold += dt } else { hold = max(0, hold - 2 * dt) }
            if err > 1_500 { lostTime += dt } else { lostTime = 0 }
            if lostTime > 20 { return .failed("Lost the formation") }
            errorSum += min(err, 2 * tolerance); errorSamples += 1
            progress = max(0, min(1, hold / max(0.1, holdTime)))
            if hold >= holdTime {
                let avg = errorSamples > 0 ? errorSum / Double(errorSamples) : 0
                return .completed(quality: 1 - 0.4 * min(1, avg / max(1e-6, 2 * tolerance)))
            }
            return .running
        }
    }

    private func bandQuality() -> Double {
        // Time above the ceiling, or off the height or speed in a turn, costs up to 40 % of the objective.
        1 - min(0.4, outOfBandTime * 0.02)
    }

    private mutating func evaluateStall(_ practice: StallPractice, sample s: FlightSample, dt: Double) -> Evaluation {
        if s.heightAGL < practice.minAGL { return .failed("Too low for stall practice") }
        let up = frame.local(s.positionNED).up
        let speed = s.indicatedAirspeed ?? Self.distance(s.velocityNED, .zero)
        guard let top = stallHeight else {
            coaching = practice.powerOn ? "Full power. Raise the nose slowly and keep it coming up until the wing stalls."
                : "Power to idle. Keep raising the nose to hold your height until the wing stalls."
            if s.stalled && speed > practice.entryAirspeed {
                coaching = "That was too fast and too sharp. Ease the nose down, slow down, and raise it more gently."
            }
            // A stall that lasts, not a single buffet.
            hold = s.stalled && speed <= practice.entryAirspeed ? hold + dt : 0
            if hold >= 0.5 { stallHeight = up; lowestSinceStall = up; progress = 0.5 }
            return .running
        }
        lowestSinceStall = min(lowestSinceStall, up)
        if s.stalled || speed < practice.recoveredAirspeed {
            coaching = "Stall! Lower the nose, full power, then level the wings."
        } else {
            coaching = "Flying again. Raise the nose gently and climb away."
            progress = 0.8
            if s.sinkRate < -0.5 {
                let lost = top - lowestSinceStall
                return .completed(quality: lost <= practice.heightLoss ? 1 : max(0.6, 1 - 0.4 * (lost - practice.heightLoss) / practice.heightLoss))
            }
        }
        return .running
    }

    private mutating func evaluateLanding(sample s: FlightSample, aim: Double, zone: Double, maxSink: Double) -> Evaluation {
        let local = frame.local(s.positionNED)
        coaching = LandingAdvice.text(sample: s, local: local, aim: aim)
        if s.onGround && !lastOnGround && !touchedDown && (airTime >= Self.bounceTime || bounces == 0) {
            // First contact: judge the sink rate recorded in the last airborne sample.
            let sink = max(0, lastSink)
            if local.along < 0 || local.along > frame.length || abs(local.right) > frame.halfWidth + 5 {
                return .failed("Landed off the runway")
            }
            if sink > maxSink { return .failed("Hard landing") }
            touchedDown = true
            let sinkQ = sink <= 1.0 ? 1.0 : 1.0 - 0.4 * min(1, (sink - 1.0) / max(0.1, maxSink - 1.0))
            let off = abs(local.along - aim)
            let zoneQ = off <= zone * 0.5 ? 1.0 : (off <= zone ? 0.9 : 0.75)
            touchdownQuality = max(0.3, sinkQ * zoneQ - 0.1 * Double(bounces))
            progress = 0.6
            return .running
        }
        if touchedDown && !s.onGround {
            // Airborne again: a bounce only once it has stayed off the ground for half a second.
            if airTime >= Self.bounceTime { touchedDown = false; bounces += 1; progress = 0 }
            return .running
        }
        if touchedDown {
            if abs(local.right) > frame.halfWidth + 15 { return .failed("Left the runway") }
            if local.along > frame.length + 150 { return .failed("Ran off the end of the runway") }
            progress = 0.6 + 0.4 * max(0, min(1, 1 - s.groundSpeed / 30))
            if s.groundSpeed < 2 { return .completed(quality: touchdownQuality) }
        }
        return .running
    }
}

extension ObjectiveKind {
    /// Advice that says where to go rather than how to fly. A checkride keeps it.
    var adviceIsDirections: Bool {
        switch self {
        case .flyTo, .taxi, .towerClearance, .changeAltitude: true
        default: false
        }
    }

    var isLanding: Bool {
        switch self {
        case .land, .shortLanding: true
        default: false
        }
    }
}

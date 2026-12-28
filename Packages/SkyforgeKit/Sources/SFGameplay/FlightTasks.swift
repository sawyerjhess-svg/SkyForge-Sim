// SKYFORGE — Apache-2.0
// Judges climbs, stalls, taxiing, landings and flying to a point, and says in plain words what to do next.
import Foundation

/// A climb or descent toward the height to level off at.
struct AltitudeChangeCheck {
    private let change: AltitudeChange
    private let level: LevelFlightCheck
    private let speedError: Double
    private let climbRate: Double

    init(_ change: AltitudeChange, sample s: FlightSample, frame: RunwayFrame) {
        self.change = change
        level = LevelFlightCheck(limits: change.levelOff, sample: s, frame: frame)
        speedError = level.speedError + change.levelOff.airspeed - change.airspeed
        climbRate = -s.sinkRate
    }

    /// At the new height, where the level-off limits take over.
    var isThere: Bool { abs(level.altitudeError) <= change.levelOff.altitudeTolerance }
    var isHeld: Bool { level.isInside }
    var isOnSpeed: Bool { abs(speedError) <= change.airspeedTolerance }
    var heightToGo: Double { abs(level.altitudeError) }

    var advice: String {
        let climbing = level.altitudeError < 0, knots = Int((change.airspeed * Conv.msToKnots).rounded())
        // Lead the level-off by a tenth of the climb rate, as the Airplane Flying Handbook suggests: six seconds' worth.
        let toward = climbing ? climbRate : -climbRate
        if isThere { return level.advice }
        if toward > 0 && heightToGo < toward * 6 + change.levelOff.altitudeTolerance {
            return climbing ? "Level off now: lower the nose, then ease the power back." : "Level off now: raise the nose and add power."
        }
        if speedError < -change.airspeedTolerance { return "Too slow. Lower the nose to get \(knots) knots." }
        if speedError > change.airspeedTolerance {
            return climbing ? "Too fast. Raise the nose to get \(knots) knots." : "Too fast. Raise the nose a little or take off some power."
        }
        if abs(level.headingError) > change.levelOff.headingToleranceDeg { return level.headingAdvice }
        if toward < 0.5 { return climbing ? "Climb: more power, at \(knots) knots." : "Descend: less power, at \(knots) knots." }
        return "\(knots) knots is right. \(Self.feet(heightToGo)) ft to go."
    }

    static func feet(_ metres: Double) -> Int { metres.isFinite ? Int((metres * Conv.metresToFeet / 10).rounded()) * 10 : 0 }
}

/// Directions to a point: which heading to fly, how far, and whether to climb.
struct NavigationCheck {
    let headingError: Double
    private let headingDeg: Double
    private let distance: Double
    private let climb: Double
    private let radius: Double

    init(to w: MissionWaypoint, sample s: FlightSample, frame: RunwayFrame) {
        let d = w.ned(frame) - s.positionNED
        distance = (d.x * d.x + d.y * d.y).squareRoot()
        climb = -d.z
        radius = w.radius
        headingDeg = atan2(d.y, d.x) * 180 / .pi
        let heading = s.heading ?? atan2(s.velocityNED.y, s.velocityNED.x)
        headingError = LevelFlightCheck.signed(headingDeg - heading * 180 / .pi)
    }

    var advice: String {
        let miles = String(format: "%.1f", distance / 1_852)
        var text = "Fly heading \(LevelFlightCheck.headingText(headingDeg)), \(miles) miles to go."
        if abs(climb) > min(60, radius * 0.4) { text += " \(climb > 0 ? "Climb" : "Descend") \(AltitudeChangeCheck.feet(abs(climb))) ft on the way." }
        return text
    }

    /// The same for an aircraft on its wheels.
    func taxiAdvice(speed: Double, limit: Double) -> String {
        if speed > limit { return "Too fast. Power to idle, then brake gently." }
        let metres = Int((distance / 10).rounded()) * 10
        if abs(headingError) > 100 { return "Turn around. The marker is \(metres) m behind you." }
        if abs(headingError) > 15 { return "Turn \(headingError > 0 ? "right" : "left") with the rudder bar. \(metres) m to go." }
        return speed < 1 ? "Add a little power to get rolling. \(metres) m to go." : "Straight ahead at a walking pace. \(metres) m to go."
    }
}

/// Help on final approach and in the flare.
enum LandingAdvice {
    static func text(sample s: FlightSample, local: (along: Double, right: Double, up: Double), aim: Double) -> String? {
        if s.onGround { return s.groundSpeed > 2 ? "Stay on the center line and brake gently." : nil }
        // Only from the final approach: before that the pilot is still turning in.
        guard local.along < aim, local.along > -6_000, abs(local.right) < 800 else {
            return local.along >= aim && s.heightAGL > 15 ? "The runway is running out. Full power and go around if you are still high." : nil
        }
        if s.heightAGL < 6 { return "Power to idle. Raise the nose a little and let it settle." }
        let toGo = aim - local.along, path = toGo * tan(3 * Double.pi / 180), high = local.up - path
        if abs(local.right) > max(15, toGo * 0.05) { return "Drift \(local.right > 0 ? "left" : "right") to line up with the runway." }
        let slack = max(10, path * 0.3)
        if high > slack { return "You are high. Take off some power." }
        if high < -slack { return "You are low. Add power and stop descending for a moment." }
        return "On the path. Keep the runway numbers still in the window."
    }
}

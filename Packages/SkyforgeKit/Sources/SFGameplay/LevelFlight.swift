// SKYFORGE — Apache-2.0
// Judges one moment of straight and level flight, or of a level turn, against its limits, and says in plain words what to
// fix.
import Foundation

struct LevelFlightCheck {
    /// Metres above (+) or below (-) the height to hold.
    let altitudeError: Double
    /// Degrees right (+) or left (-) of the heading to hold.
    let headingError: Double
    /// Metres per second fast (+) or slow (-).
    let speedError: Double
    private let limits: LevelHold
    private let targetAltitudeMSL: Double
    private let targetHeadingDeg: Double

    init(limits: LevelHold, sample s: FlightSample, frame: RunwayFrame) {
        self.limits = limits
        altitudeError = frame.local(s.positionNED).up - limits.up
        targetAltitudeMSL = frame.elevation + limits.up
        targetHeadingDeg = Self.wrap(frame.heading * 180 / .pi + limits.headingOffsetDeg)
        let heading = s.heading ?? atan2(s.velocityNED.y, s.velocityNED.x)
        headingError = Self.signed(heading * 180 / .pi - targetHeadingDeg)
        let v = s.velocityNED
        speedError = (s.indicatedAirspeed ?? (v * v).sum().squareRoot()) - limits.airspeed
    }

    var isInside: Bool {
        abs(altitudeError) <= limits.altitudeTolerance && abs(headingError) <= limits.headingToleranceDeg
            && abs(speedError) <= limits.airspeedTolerance
    }

    /// The one thing to fix first. Low speed comes before height, because pulling up while slow can stall the wing.
    var advice: String {
        if speedError < -limits.airspeedTolerance { return "Too slow. Add power and lower the nose a little." }
        if abs(altitudeError) > limits.altitudeTolerance { return altitudeAdvice }
        if abs(headingError) > limits.headingToleranceDeg { return headingAdvice }
        if speedError > limits.airspeedTolerance { return "Too fast. Ease the power back." }
        return "Hold it there: \(altitudeText), heading \(headingText)."
    }

    var headingAdvice: String {
        "Turn \(headingError < 0 ? "right" : "left") \(Int(abs(headingError).rounded()))° to \(headingText)."
    }

    fileprivate var altitudeAdvice: String {
        let feet = Self.roundedToTen(abs(altitudeError) * Conv.metresToFeet)
        return "\(altitudeError < 0 ? "Climb" : "Descend") \(feet) ft to \(altitudeText)."
    }

    private var altitudeText: String { "\(Self.roundedToTen(targetAltitudeMSL * Conv.metresToFeet)) ft" }

    private var headingText: String { headingText(offsetDeg: 0) }

    /// The target heading plus `offsetDeg`. Three digits, and 360 rather than 000, as pilots say it.
    fileprivate func headingText(offsetDeg: Double) -> String {
        Self.headingText(targetHeadingDeg + offsetDeg)
    }

    static func headingText(_ degrees: Double) -> String {
        let h = Int(wrap(degrees).rounded()) % 360
        return String(format: "%03d°", h == 0 ? 360 : h)
    }

    private static func roundedToTen(_ v: Double) -> Int { v.isFinite ? Int((v / 10).rounded()) * 10 : 0 }

    private static func wrap(_ degrees: Double) -> Double {
        let r = degrees.truncatingRemainder(dividingBy: 360)
        return r < 0 ? r + 360 : r
    }

    /// The same angle between -180 and 180 degrees.
    static func signed(_ degrees: Double) -> Double {
        let w = wrap(degrees)
        return w > 180 ? w - 360 : w
    }
}

struct LevelTurnCheck {
    private let turn: LevelTurn
    private let level: LevelFlightCheck
    /// Degrees still to turn, positive to the right. Past the heading it changes sign.
    private let remaining: Double
    /// Degrees, positive to the right.
    private let bank: Double
    /// Bank further than this from the one asked for gets a word from the instructor.
    static let bankTolerance = 10.0
    /// Bank that still counts as wings level.
    static let levelBank = 7.0

    init(turn: LevelTurn, level: LevelFlightCheck, turned: Double, bank: Double) {
        self.turn = turn; self.level = level
        remaining = turn.degrees - turned
        self.bank = bank * 180 / .pi
    }

    /// Height and speed are inside the limits.
    var isLevel: Bool {
        abs(level.altitudeError) <= turn.rollOut.altitudeTolerance && abs(level.speedError) <= turn.rollOut.airspeedTolerance
    }

    private var isOnHeading: Bool { abs(remaining) <= turn.rollOut.headingToleranceDeg }

    /// On the new heading with the wings level, at the right height and speed.
    var isRolledOut: Bool { isLevel && isOnHeading && abs(bank) <= Self.levelBank }

    /// The one thing to fix or do next. Height gets a word at half its limit, because a turn loses it quickly.
    var advice: String {
        if level.speedError < -turn.rollOut.airspeedTolerance { return level.advice }
        if abs(level.altitudeError) > turn.rollOut.altitudeTolerance / 2 { return level.altitudeAdvice }
        let heading = level.headingText(offsetDeg: 0), wanted = Int(turn.bankDeg.rounded())
        // Lead the roll-out by half the bank, as the Airplane Flying Handbook suggests.
        let rollingOut = bank * remaining > 0 && abs(remaining) <= abs(bank) / 2
        if (isOnHeading || rollingOut) && abs(bank) > Self.levelBank { return "Level the wings now, on heading \(heading)." }
        if isOnHeading || level.speedError > turn.rollOut.airspeedTolerance { return level.advice }
        let right = remaining > 0, toward = right ? bank : -bank
        if toward < turn.bankDeg - Self.bankTolerance { return "Bank \(right ? "right" : "left") to \(wanted)° and turn to \(heading)." }
        if toward > turn.bankDeg + Self.bankTolerance { return "Too steep. Ease the bank back to \(wanted)°." }
        let lead = right ? -turn.bankDeg / 2 : turn.bankDeg / 2
        return "Hold \(wanted)° of bank. Start levelling the wings at \(level.headingText(offsetDeg: lead))."
    }
}

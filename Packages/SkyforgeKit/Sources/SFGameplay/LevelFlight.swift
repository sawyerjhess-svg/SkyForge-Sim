// SKYFORGE — Apache-2.0
// Judges one moment of straight and level flight against its limits, and says in plain words what to fix.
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
        speedError = (s.calibratedAirspeed ?? (v * v).sum().squareRoot()) - limits.airspeed
    }

    var isInside: Bool {
        abs(altitudeError) <= limits.altitudeTolerance && abs(headingError) <= limits.headingToleranceDeg
            && abs(speedError) <= limits.airspeedTolerance
    }

    /// The one thing to fix first. Low speed comes before height, because pulling up while slow can stall the wing.
    var advice: String {
        if speedError < -limits.airspeedTolerance { return "Too slow. Add power and lower the nose a little." }
        if abs(altitudeError) > limits.altitudeTolerance {
            let feet = Self.roundedToTen(abs(altitudeError) * Conv.metresToFeet)
            return "\(altitudeError < 0 ? "Climb" : "Descend") \(feet) ft to \(altitudeText)."
        }
        if abs(headingError) > limits.headingToleranceDeg {
            return "Turn \(headingError < 0 ? "right" : "left") \(Int(abs(headingError).rounded()))° to \(headingText)."
        }
        if speedError > limits.airspeedTolerance { return "Too fast. Ease the power back." }
        return "Hold it there: \(altitudeText), heading \(headingText)."
    }

    private var altitudeText: String { "\(Self.roundedToTen(targetAltitudeMSL * Conv.metresToFeet)) ft" }

    /// Three digits, and 360 rather than 000, as pilots say it.
    private var headingText: String {
        let h = Int(targetHeadingDeg.rounded()) % 360
        return String(format: "%03d°", h == 0 ? 360 : h)
    }

    private static func roundedToTen(_ v: Double) -> Int { v.isFinite ? Int((v / 10).rounded()) * 10 : 0 }

    private static func wrap(_ degrees: Double) -> Double {
        let r = degrees.truncatingRemainder(dividingBy: 360)
        return r < 0 ? r + 360 : r
    }

    private static func signed(_ degrees: Double) -> Double {
        let w = wrap(degrees)
        return w > 180 ? w - 360 : w
    }
}

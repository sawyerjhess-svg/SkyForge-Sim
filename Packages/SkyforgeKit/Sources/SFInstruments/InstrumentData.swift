// SKYFORGE — Apache-2.0
// What the instruments show, and the pitot-static / gyro models that produce it from the
// flight model's truth (§12). Indications lag and err the way the real systems do.
import Foundation
import SFMath
import SFAtmosphere
import SFFlightModel

/// Values as indicated in the cockpit (not truth).
public struct InstrumentData: Sendable, Equatable {
    public var indicatedAirspeedKt: Double = 0
    public var trueAirspeedKt: Double = 0
    public var indicatedAltitudeFt: Double = 0
    public var verticalSpeedFpm: Double = 0
    public var pitchDeg: Double = 0
    public var rollDeg: Double = 0
    public var headingDeg: Double = 0          // magnetic = true for now (no variation model yet)
    public var turnRateDegPerSec: Double = 0   // + right
    public var slipBall: Double = 0            // −1 … +1 tube half-width, + ball right
    public var rpm: Double = 0
    public var kollsmanInHg: Double = 29.92
    public var flapsFraction: Double = 0
    public var groundSpeedKt: Double = 0
    public init() {}

    /// Flap angle at full travel for this aircraft.
    public var maxFlapsDeg: Double = 30
    /// Throttle in effect, 0 … 1.
    public var power: Double = 0
    /// Elevator trim, -1 (nose down) … 1 (nose up).
    public var trim: Double = 0
    /// Landing gear position, 0 (up) … 1 (down). Nil for fixed gear.
    public var gear: Double?
    /// Propeller red line, or nil for a jet, whose engine display shows power.
    public var maxRPM: Double? = 2_700
    public var speeds: VSpeeds = .sf1Trainer
    /// False while the avionics are off or have no power: the displays are dark.
    public var displayPowered = true

    /// One entry per engine, right-hand engine first, for aircraft with an engine model (`TwinPowerplant`). Empty otherwise.
    public var engines: [EngineReading] = []
    /// Usable fuel per tank (US gallons), left first. Empty when the aircraft does not report it.
    public var tanks: [Double] = []
    public var volts: Double = 0
    public var amps: Double = 0
    public var suction: Double = 0
    /// Load on the airframe as a G-meter shows it: 1 at rest and in level flight.
    public var loadFactor: Double = 1
    /// Lit annunciators, such as "GEAR WARN".
    public var annunciators: [String] = []

    /// Flap angle as the displays show it.
    public var flapsDegrees: Double { flapsFraction * maxFlapsDeg }
}

/// What the engine gauges show for one engine.
public struct EngineReading: Sendable, Equatable {
    public var rpm = 0.0
    public var manifoldInHg = 29.92
    public var fuelFlowGPH = 0.0
    public var exhaustF = 59.0, cylinderF = 59.0, oilF = 59.0
    public var oilPSI = 0.0
    public var fuelPSI = 0.0
    public init() {}
}

/// Speed limits drawn on the ASI arcs and the PFD speed tape (KIAS).
public struct VSpeeds: Sendable, Equatable {
    public var vso: Double, vs1: Double, vfe: Double, vno: Double, vne: Double, vx: Double, vy: Double, vr: Double
    /// Twins: air minimum control speed (red radial) and best climb on one engine (blue radial).
    public var vmc: Double?, vyse: Double?
    public init(vso: Double, vs1: Double, vfe: Double, vno: Double, vne: Double, vx: Double, vy: Double, vr: Double) {
        self.vso = vso; self.vs1 = vs1; self.vfe = vfe; self.vno = vno; self.vne = vne; self.vx = vx; self.vy = vy; self.vr = vr
    }
    /// Piper Seminole, as published (`Seminole`).
    public static let seminole: VSpeeds = {
        var v = VSpeeds(vso: Seminole.vso, vs1: Seminole.vs1, vfe: Seminole.vfe, vno: Seminole.vno, vne: Seminole.vne,
                        vx: Seminole.vx, vy: Seminole.vy, vr: Seminole.vr)
        v.vmc = Seminole.vmc; v.vyse = Seminole.vyse
        return v
    }()
    /// SF.260E, as published (`SF260`).
    public static let sf260 = VSpeeds(vso: SF260.vso, vs1: SF260.vs1, vfe: SF260.vfe, vno: SF260.vno, vne: SF260.vne, vx: SF260.vx, vy: SF260.vy, vr: SF260.vr)
    /// SF-1 Trainer. Vso/Vs1 follow `FlightModel.designStallSpeed` at sea level (tested);
    /// the structural limits are SKYFORGE design values for this original aircraft.
    public static let sf1Trainer = VSpeeds(vso: 43, vs1: 49, vfe: 95, vno: 125, vne: 158, vx: 60, vy: 72, vr: 55)
}

/// Pitot-static system + gyros with first-order lags.
public struct InstrumentSystem: Sendable {
    public var data = InstrumentData()
    public var kollsmanInHg: Double = 29.92
    /// Blocked static port freezes altimeter and VSI; blocked pitot (with drain) reads zero.
    public var staticBlocked = false
    public var pitotBlocked = false
    /// The aircraft's own airspeed error; nil reads calibrated airspeed.
    public var airspeedCalibration: AirspeedCalibration?

    private var vsiState: Double = 0
    private var asiState: Double = 0
    private var lastHeading: Double?
    private var turnState: Double = 0
    private var ballState: Double = 0
    private var frozenStatic: Double?
    private var lastAltitudeFt: Double?

    public static let vsiLag = 1.8          // s, diaphragm + calibrated leak
    public static let asiLag = 0.15
    public static let turnLag = 0.8
    public static let ballLag = 0.35

    public init() {}

    public static func inHgToPa(_ v: Double) -> Double { v * 3_386.389 }

    /// `mass` is the aircraft's, in kg, as the flight model used it for `outputs`; the ball needs it to find apparent gravity.
    public mutating func update(state s: AircraftState, outputs o: FlightOutputs, environment env: FlightEnvironment,
                                inputs: ControlInputs, rpm: Double, dt: Double,
                                mass: Double) {
        let alt = s.altitude
        let atm = ISA.state(geometricAltitude: env.originHeight + alt, temperatureOffset: env.temperatureOffset)
        // Static pressure source (blockage freezes it).
        var pStatic = atm.pressure
        if staticBlocked { pStatic = frozenStatic ?? pStatic; frozenStatic = pStatic } else { frozenStatic = nil }
        let indAltM = ISA.indicatedAltitude(staticPressure: pStatic, qnh: Self.inHgToPa(kollsmanInHg))
            + ISA.pressureAltitude(pressure: ISA.seaLevelPressure)
        let indAltFt = indAltM / Units.feetToMetres

        // ASI: impact pressure through the pitot; CAS from the flight model is the clean reading.
        let cleanKt = pitotBlocked ? 0 : o.calibratedAirspeed / Units.knotsToMps
        let casKt = airspeedCalibration?.indicated(calibratedKt: cleanKt, flaps: inputs.flaps) ?? cleanKt
        let k = dt > 0 ? 1 - exp(-dt / Self.asiLag) : 1
        asiState += (casKt - asiState) * k
        // VSI: rate of indicated altitude through a lag.
        var rate = 0.0
        if let last = lastAltitudeFt, dt > 0 { rate = (indAltFt - last) / dt * 60 }
        lastAltitudeFt = indAltFt
        vsiState += (rate - vsiState) * (dt > 0 ? 1 - exp(-dt / Self.vsiLag) : 1)

        let e = s.attitude.euler
        var hdg = e.yaw * 180 / .pi
        if hdg < 0 { hdg += 360 }
        var turn = 0.0
        if let lh = lastHeading, dt > 0 {
            var d = hdg - lh
            if d > 180 { d -= 360 }; if d < -180 { d += 360 }
            turn = d / dt
        }
        lastHeading = hdg
        turnState += (turn - turnState) * (dt > 0 ? 1 - exp(-dt / Self.turnLag) : 1)
        // Inclinometer: the ball sits along apparent gravity (minus specific force) in the
        // body y-z plane; the tube spans ±16° of that angle.
        let gravityBody = s.attitude.conjugate.rotate(SIMD3(0, 0, mass * ISA.g0))
        let f = (o.forceBody - gravityBody) / mass
        let ballAngle = atan2(-f.y, max(0.05, -f.z)) * 180 / .pi
        let ballTarget = max(-1, min(1, ballAngle / 16))
        ballState += (ballTarget - ballState) * (dt > 0 ? 1 - exp(-dt / Self.ballLag) : 1)

        let vNED = s.velocityNED
        data.indicatedAirspeedKt = max(0, asiState)
        data.trueAirspeedKt = o.trueAirspeed / Units.knotsToMps
        data.loadFactor += (-f.z / ISA.g0 - data.loadFactor) * (dt > 0 ? 1 - exp(-dt / 0.08) : 1)
        data.indicatedAltitudeFt = indAltFt
        data.verticalSpeedFpm = vsiState
        data.pitchDeg = e.pitch * 180 / .pi
        data.rollDeg = e.roll * 180 / .pi
        data.headingDeg = hdg
        data.turnRateDegPerSec = turnState
        data.slipBall = ballState
        data.rpm = rpm
        data.kollsmanInHg = kollsmanInHg
        data.flapsFraction = inputs.flaps
        data.power = inputs.throttle
        if data.gear != nil { data.gear = inputs.gear }
        data.groundSpeedKt = (vNED.x * vNED.x + vNED.y * vNED.y).squareRoot() / Units.knotsToMps
    }
}

/// Fixed-pitch propeller speed: absorbed power P = Cp(J) ρ n³ D⁵ with a linear Cp(J) fit,
/// solved by fixed-point iteration. Idle is modelled as 6 % of rated power.
public enum PropellerRPM {
    public static func rpm(throttle: Double, trueAirspeed v: Double, density rho: Double,
                           config c: AircraftConfig = .sf1Trainer) -> Double {
        let sigma = rho / ISA.seaLevelDensity
        let power = c.maxPower * max(c.idlePowerFraction, min(1, throttle)) * pow(sigma, 1.1)
        let d5 = pow(c.propDiameter, 5)
        var n = 40.0  // rev/s
        for _ in 0..<12 {
            let j = max(0, v) / (n * c.propDiameter)
            let cp = max(0.012, 0.065 - 0.03 * j)
            n = pow(power / (rho * cp * d5), 1.0 / 3.0)
        }
        return min(c.maxRPM * 1.08, n * 60)
    }
}

/// The real flight model flown by a small bank/pitch hold into a climbing turn that reverses
/// every 40 s. Drives the committed instrument previews, the tests and the in-app demo, so the
/// instruments always show simulated flight.
public struct InstrumentScenario: Sendable {
    public let model = FlightModel(config: .sf1Trainer)
    public let environment = FlightEnvironment()
    public private(set) var state: AircraftState
    public private(set) var inputs: ControlInputs
    public private(set) var system = InstrumentSystem()
    public var bankDeg: Double
    public var targetPitchDeg = 4.0
    public var reverseEvery: Double?
    private let trimElevator: Double

    public init(bankDeg: Double = 20, kollsmanInHg: Double = 29.92, reverseEvery: Double? = nil) {
        let trim = model.trimLevel(trueAirspeed: 95 * Units.knotsToMps, altitude: 2_500 * Units.feetToMetres, environment: environment)
        state = trim.state
        inputs = trim.inputs
        inputs.throttle = min(1, trim.inputs.throttle + 0.25)
        trimElevator = trim.inputs.elevator
        self.bankDeg = bankDeg
        self.reverseEvery = reverseEvery
        system.kollsmanInHg = kollsmanInHg
    }

    public var data: InstrumentData { system.data }

    public mutating func step(dt: Double = 1.0 / 120) {
        if let period = reverseEvery, period > 0 {
            let phase = Int(state.time / period)
            bankDeg = abs(bankDeg) * (phase % 2 == 0 ? 1 : -1)
        }
        let e = state.attitude.euler
        let roll = e.roll * 180 / .pi, pitch = e.pitch * 180 / .pi
        inputs.aileron = max(-1, min(1, 0.03 * (bankDeg - roll) - 0.15 * state.bodyRates.x))
        inputs.elevator = max(-1, min(1, trimElevator + 0.04 * (targetPitchDeg - pitch) - 0.3 * state.bodyRates.y))
        let out = model.outputs(state, inputs: inputs, environment: environment)
        let rho = ISA.state(geometricAltitude: state.altitude).density
        system.update(state: state, outputs: out, environment: environment, inputs: inputs,
                      rpm: PropellerRPM.rpm(throttle: inputs.throttle, trueAirspeed: out.trueAirspeed, density: rho), dt: dt, mass: model.config.mass)
        state = model.step(state, inputs: inputs, environment: environment, dt: dt)
    }

    public static func climbingTurn(seconds: Double = 25, bankDeg: Double = 20, kollsmanInHg: Double = 29.92) -> InstrumentData {
        var s = InstrumentScenario(bankDeg: bankDeg, kollsmanInHg: kollsmanInHg)
        for _ in 0..<Int(seconds * 120) { s.step() }
        return s.data
    }
}

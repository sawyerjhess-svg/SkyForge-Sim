// SKYFORGE — Apache-2.0
// One piston engine with a constant-speed propeller, full-feathering on light twins. The crankshaft speed is a
// real state: engine torque, propeller torque, friction and the starter act on it, so windmilling, a dead engine's
// drag, feathering and an air start come out of the same equations instead of being switched on.
//
// * Propeller: blade elements with a lagged induced velocity (momentum theory), textbook section data.
// * Governor: oil pressure drives the blades to fine pitch; without it, a spring and gas charge drive them to
//   feather. Centrifugal latches hold the blades out of feather once the propeller has slowed below `latchRPM`.
// * Engine: mean effective pressures from manifold pressure and mixture, less friction and pumping.
//
// The systems model decides whether the engine can fire (fuel, magnetos) and whether the starter turns; this file
// only does the mechanics. All values are engineering estimates fitted to published figures (see `Seminole`).
import Foundation
import SFMath
import SFAtmosphere

/// Pilot levers and system states for one engine.
public struct EngineControls: Sendable, Equatable, Codable {
    public var throttle: Double          // 0 closed … 1 open
    /// Propeller lever, 0 (feather detent) … 1 (high RPM). Below `ConstantSpeedEngine.featherDetent` it feathers.
    public var propeller: Double
    public var mixture: Double           // 0 idle cut-off … 1 full rich
    /// Fuel reaches the carburettor and at least one magneto is on.
    public var canFire: Bool
    /// Magnetos firing, 0 … 2. One magneto alone costs a little power.
    public var magnetos: Int
    public var starter: Bool
    /// Carburettor heat: hot unfiltered air, less power and a richer mixture.
    public var carburettorHeat: Bool
    public var cowlFlap: Double          // 0 closed … 1 open
    public init(throttle: Double = 0, propeller: Double = 1, mixture: Double = 1, canFire: Bool = true, magnetos: Int = 2,
                starter: Bool = false, carburettorHeat: Bool = false, cowlFlap: Double = 1) {
        self.throttle = throttle; self.propeller = propeller; self.mixture = mixture; self.canFire = canFire
        self.magnetos = magnetos; self.starter = starter; self.carburettorHeat = carburettorHeat; self.cowlFlap = cowlFlap
    }
    var sanitized: EngineControls {
        func c(_ x: Double) -> Double { x.isFinite ? min(1, max(0, x)) : 0 }
        var e = self
        e.throttle = c(throttle); e.propeller = c(propeller); e.mixture = c(mixture); e.cowlFlap = c(cowlFlap)
        e.magnetos = min(2, max(0, magnetos))
        return e
    }
}

/// Force and moment one engine puts on the airframe. `ControlInputs.engines` carries one per engine.
public struct EngineForce: Sendable, Equatable, Codable {
    public var thrust: Double            // N, negative when the propeller drags
    public var shaftTorque: Double       // N m absorbed by the propeller
    /// +1: clockwise seen from the cockpit. -1: counter-clockwise.
    public var rotation: Double
    /// Mean extra dynamic pressure behind the disc (Pa), for lift on the blown part of the wing.
    public var slipstreamPressure: Double
    public init(thrust: Double = 0, shaftTorque: Double = 0, rotation: Double = 1, slipstreamPressure: Double = 0) {
        self.thrust = thrust; self.shaftTorque = shaftTorque; self.rotation = rotation; self.slipstreamPressure = slipstreamPressure
    }
    var isFinite: Bool { thrust.isFinite && shaftTorque.isFinite && rotation.isFinite && slipstreamPressure.isFinite }
}

/// Air the engine and propeller work in.
public struct EngineAir: Sendable {
    public var density: Double, pressure: Double, temperature: Double   // kg/m3, Pa, K
    public var axialSpeed: Double                                       // m/s along the shaft
    public init(density: Double, pressure: Double, temperature: Double, axialSpeed: Double) {
        self.density = density; self.pressure = pressure; self.temperature = temperature; self.axialSpeed = axialSpeed
    }
    public init(altitude: Double, axialSpeed: Double, temperatureOffset: Double = 0) {
        let a = ISA.state(geometricAltitude: altitude, temperatureOffset: temperatureOffset)
        self.init(density: a.density, pressure: a.pressure, temperature: a.temperature, axialSpeed: axialSpeed)
    }
}

public struct ConstantSpeedEngine: Sendable, Equatable {
    public struct Spec: Sendable, Equatable {
        public var displacement = 5.916e-3            // m3 (361 cu in)
        public var ratedRPM = 2_700.0
        public var idleRPM = 700.0
        // Propeller
        public var blades = 2
        public var radius = 0.94                      // m (74 in diameter)
        public var chord = 0.125                      // m, mean
        /// Radius (m) at which the pitch settings are quoted (the 30-inch station).
        public var referenceRadius = 0.762
        public var finePitch = 12.4                   // deg
        public var featherPitch = 80.0                // deg
        /// Coarsest pitch the governor uses in normal running (deg).
        public var coarsePitch = 38.0
        public var governorMinRPM = 1_500.0
        public var latchRPM = 950.0
        public var featherRate = 6.0                  // deg/s, spring and gas charge
        public var unfeatherRate = 6.5                // deg/s, accumulator
        public var governorRate = 14.0                // deg/s, most the governor can move the blades
        public var inertia = 1.75                     // kg m2, propeller and crankshaft
        /// Thrust left after the nacelle blocks part of the slipstream.
        public var installation = 0.90
        /// Drag area (m2) of the cowl flap when fully open.
        public var cowlFlapDragArea = 0.045
        public var rotation = 1.0                     // +1 clockwise from the cockpit
        /// False: no feather position. Without oil pressure the blades go to fine pitch instead.
        public var feathers = true
        /// Fuel injection meters by weight, so the mixture stays the same as the air thins. False = float carburettor.
        public var injected = false
        /// Power at the rated speed (W), for temperatures, and a factor on the cylinder pressure.
        public var ratedPower = 134_000.0
        public var outputScale = 1.0
        /// How far the idle stop holds the throttle open, 0 … 1.
        public var idleStop = 0.0
        public init() {}
    }

    /// Lever position below which the propeller is commanded to feather.
    public static let featherDetent = 0.08

    public let spec: Spec
    public private(set) var rpm: Double
    /// Blade angle at the reference station (deg).
    public private(set) var bladePitch: Double
    public private(set) var manifoldPressure: Double          // Pa
    public private(set) var thrust = 0.0                      // N
    public private(set) var propTorque = 0.0                  // N m
    public private(set) var shaftPower = 0.0                  // W delivered by the engine (negative: motored)
    public private(set) var fuelFlow = 0.0                    // kg/s
    public private(set) var firing = false
    public private(set) var cylinderHeadTemp: Double          // K
    public private(set) var exhaustTemp: Double               // K
    public private(set) var oilTemp: Double                   // K
    public private(set) var oilPressure = 0.0                 // Pa
    /// Nitrogen-oil accumulator charge for unfeathering, 0 … 1.
    public private(set) var accumulator = 1.0
    /// Crank angle (rad), wrapped: spins the drawn propeller.
    public private(set) var angle = 0.0
    private var coolingDrag = 0.0                             // N
    private var cranked = 0.0                                 // s turning with fuel and spark before it fires
    private var induced = 0.0                                 // m/s
    private let stations: [(r: Double, twist: Double)]

    public init(spec: Spec = Spec(), temperature: Double = 288.15, pressure: Double = 101_325) {
        self.spec = spec
        rpm = 0
        bladePitch = spec.finePitch
        manifoldPressure = pressure
        cylinderHeadTemp = temperature; exhaustTemp = temperature; oilTemp = temperature
        // Twist of a constant geometric pitch of 1.75 m about the reference station.
        let lead = 1.75 / (2 * Double.pi)
        let ref = atan2(lead, spec.referenceRadius)
        let n = 7
        stations = (0..<n).map { i in
            let r = spec.radius * (0.25 + 0.75 * (Double(i) + 0.5) / Double(n))
            return (r, atan2(lead, r) - ref)
        }
    }

    public var isFeathered: Bool { spec.feathers && bladePitch > spec.featherPitch - 2 }
    public var isTurning: Bool { rpm > 1 }
    /// True while the centrifugal latches stop the blades going to feather: slow, and still near fine pitch.
    public var isLatched: Bool { rpm < spec.latchRPM && bladePitch < spec.finePitch + 3.5 }

    /// RPM the governor holds at a lever position.
    public func governedRPM(lever: Double) -> Double {
        let f = min(1, max(0, (lever - Self.featherDetent) / (1 - Self.featherDetent)))
        return spec.governorMinRPM + (spec.ratedRPM - spec.governorMinRPM) * f
    }

    // MARK: Propeller

    /// Thrust (N), torque (N m) of the propeller at a crank speed (rad/s) and pitch (deg).
    func propeller(omega: Double, pitch: Double, air: EngineAir, induced vi: Double) -> (thrust: Double, torque: Double) {
        let base = pitch * .pi / 180
        let dr = spec.radius * 0.75 / Double(stations.count)
        let va = air.axialSpeed + vi
        var t = 0.0, q = 0.0
        for s in stations {
            let vt = omega * s.r
            let w2 = va * va + vt * vt
            guard w2 > 1e-6 else { continue }
            let phi = atan2(va, vt)
            let alpha = base + s.twist - phi
            // Cambered section (lift at zero angle), linear lift, blending to a flat plate past the stall.
            let a = alpha + 0.045
            let x = abs(a) / 0.245
            let k = 1 / (1 + pow(x, 8))
            let sa = sin(alpha), ca = cos(alpha)
            let cl = k * 5.6 * a + (1 - k) * 1.15 * 2 * sa * ca
            let cd = k * (0.0095 + 0.065 * a * a) + (1 - k) * (0.02 + 1.35 * sa * sa)
            // Lift falls off toward the tip.
            let tip = min(1, 0.35 + 7 * (1 - s.r / spec.radius))
            let f = 0.5 * air.density * w2 * spec.chord * dr * Double(spec.blades)
            let cp = cos(phi), sp = sin(phi)
            t += f * (cl * tip * cp - cd * sp)
            q += f * (cl * tip * sp + cd * cp) * s.r
        }
        return (t, q)
    }

    // MARK: Engine

    /// Manifold pressure (Pa): atmospheric with the crank stopped, set by the throttle plate when it turns.
    func manifold(throttle: Double, rpm n: Double, pressure p: Double) -> Double {
        let restriction = 0.333 * pow(75, pow(1 - throttle, 1.35))
        let x = n / spec.ratedRPM * restriction
        return p * (0.22 + 0.78 / (1 + x * x).squareRoot())
    }

    /// Power factor of the mixture and the fuel-air equivalence ratio.
    func mixtureState(lever: Double, density: Double, hotAir: Bool) -> (factor: Double, ratio: Double) {
        guard lever > 0.05 else { return (0, 0) }
        // A float carburettor meters by volume, so the mixture goes rich as the air thins.
        let rich = 1.32 * (spec.injected ? 1 : (ISA.seaLevelDensity / max(density, 0.1)).squareRoot()) * (hotAir ? 1.06 : 1)
        let phi = rich * lever
        let d = phi - 1.15
        let f = d < 0 ? 1 - 1.9 * d * d - 6 * d * d * d * d : 1 - 0.75 * d * d
        guard phi > 0.58, phi < 2.1 else { return (0, phi) }
        return (max(0, f), phi)
    }

    /// Steps the engine and propeller by `dt` seconds.
    public mutating func step(_ raw: EngineControls, air: EngineAir, dt: Double) {
        guard dt.isFinite, dt > 0, air.density.isFinite, air.axialSpeed.isFinite, air.pressure.isFinite, air.temperature.isFinite else { return }
        // Slow frames are split so the crank never overshoots.
        let n = max(1, Int((dt / (1.0 / 100)).rounded(.up)))
        if n > 1 {
            for _ in 0..<min(n, 200) { advance(raw.sanitized, air: air, dt: dt / Double(n)) }
        } else { advance(raw.sanitized, air: air, dt: dt) }
    }

    private mutating func advance(_ c: EngineControls, air: EngineAir, dt: Double) {
        let twoPi = 2 * Double.pi
        var omega = rpm * twoPi / 60

        // Governor, feathering and the latches.
        let wantsFeather = spec.feathers && c.propeller < Self.featherDetent
        oilPressure = (rpm > 30 ? min(1, rpm / 1_400) : 0) * 550_000 * (1 - 0.22 * min(1, max(0, (oilTemp - 330) / 50)))
        let hasOil = oilPressure > 90_000
        if !hasOil && !spec.feathers {
            bladePitch = max(spec.finePitch, bladePitch - spec.unfeatherRate * dt)
        } else if wantsFeather || (!hasOil && rpm >= spec.latchRPM) {
            if !isLatched { bladePitch = min(spec.featherPitch, bladePitch + spec.featherRate * dt) }
        } else if bladePitch > spec.coarsePitch {
            // Out of feather: engine oil if it turns fast enough, otherwise the accumulator's one charge.
            if hasOil || accumulator > 0 {
                let move = spec.unfeatherRate * dt
                bladePitch -= move
                if !hasOil { accumulator = max(0, accumulator - move / (spec.featherPitch - spec.finePitch) * 0.95) }
            }
        } else if hasOil {
            let err = rpm - governedRPM(lever: c.propeller)
            let rate = max(-spec.governorRate, min(spec.governorRate, err * 0.10))
            bladePitch = min(spec.coarsePitch, max(spec.finePitch, bladePitch + rate * dt))
        }
        if hasOil && !wantsFeather { accumulator = min(1, accumulator + dt / 20) }

        // Engine torque.
        manifoldPressure = manifold(throttle: max(spec.idleStop, c.throttle), rpm: rpm, pressure: air.pressure)
        let intakeTemp = air.temperature + (c.carburettorHeat ? 45 : 0)
        let mix = mixtureState(lever: c.mixture, density: air.density, hotAir: c.carburettorHeat)
        let burnable = c.canFire && c.magnetos > 0 && mix.factor > 0.02 && rpm > 60
        // It catches after a few blades, and at once if it was already running.
        cranked = burnable ? min(1, cranked + dt) : 0
        firing = burnable && (firing || cranked > 0.7)
        let rev = rpm / 60
        let mapK = manifoldPressure / 1_000, ambK = air.pressure / 1_000
        var imep = 0.0
        if firing {
            let residual = 1 - 0.43 * exp(-(mapK - 35) / 12)
            imep = 0.01325 * max(0, mapK - 0.08 * ambK) * max(0, residual) * (288.15 / intakeTemp).squareRoot() * mix.factor
            if c.magnetos == 1 { imep *= 0.955 }
            if spec.outputScale != 1 { imep *= spec.outputScale }
        }
        let turning = min(1, rpm / 40)
        let pumping = max(0, ambK - mapK) / 1_000
        let friction = (0.070 + 0.080 * pow(rpm / 2_700, 2)) + pumping
        let toTorque = 1e6 * spec.displacement / (4 * Double.pi)
        var engineTorque = (imep - friction * turning) * toTorque
        if c.starter { engineTorque += 330 * max(0, 1 - rpm / 260) }
        shaftPower = engineTorque * omega

        let airFlow = 0.88 * manifoldPressure / (287.05 * (intakeTemp + 12)) * spec.displacement * rev / 2
        fuelFlow = c.canFire || c.mixture > 0.05 ? airFlow * mix.ratio / 14.7 : 0
        if !c.canFire { fuelFlow = 0 }

        // Propeller, with the induced velocity lagging behind the thrust.
        let (t, q) = propeller(omega: omega, pitch: bladePitch, air: air, induced: induced)
        let area = Double.pi * spec.radius * spec.radius
        let vIn = max(2, abs(air.axialSpeed + induced))
        let target = max(-0.45 * max(0, air.axialSpeed), min(60, t / (2 * air.density * area * vIn)))
        induced += (target - induced) * (1 - exp(-dt / 0.06))
        thrust = t * (t > 0 ? spec.installation : 1)
        propTorque = q
        coolingDrag = 0.5 * air.density * pow(max(0, air.axialSpeed), 2) * spec.cowlFlapDragArea * c.cowlFlap

        // Crankshaft. Static friction (compression) holds a stopped engine until the air can turn it.
        var net = engineTorque - q
        if rpm < 1 && !c.starter {
            let breakaway = 42.0
            if abs(net) < breakaway { omega = 0; net = 0 } else { net -= breakaway * (net > 0 ? 1 : -1) }
        } else if !firing && !c.starter {
            net -= 30 * max(0, 1 - rpm / 500)          // compression bounce as it winds down
        }
        omega = max(0, omega + net / spec.inertia * dt)
        if !firing && !c.starter && omega < 1.5 && net <= 0 { omega = 0 }
        rpm = min(omega * 60 / twoPi, 4_000)
        angle += omega * dt * spec.rotation
        if abs(angle) > 1e4 { angle.formTruncatingRemainder(dividingBy: twoPi) }

        // Temperatures: heat with power, cooling with airflow through the cowl.
        let powerFraction = firing ? max(0, shaftPower) / spec.ratedPower : 0
        let wind = 0.35 + 0.65 * min(1.6, (max(0, air.axialSpeed) + 0.6 * max(0, induced)) / 60)
        let cooling = wind * (0.72 + 0.28 * c.cowlFlap)
        let leanHeat = mix.ratio > 0 ? max(0, 1 - pow((mix.ratio - 1.02) / 0.6, 2)) : 0
        let chtTarget = air.temperature + (firing ? 70 + powerFraction * (92 + 26 * leanHeat) : 0) / max(0.3, cooling)
        cylinderHeadTemp += (chtTarget - cylinderHeadTemp) * (1 - exp(-dt / (firing ? 95 : 260)))
        let egtTarget = firing ? 610 + 300 * powerFraction.squareRoot() + 170 * leanHeat : air.temperature
        exhaustTemp += (egtTarget - exhaustTemp) * (1 - exp(-dt / (firing ? 3.5 : 25)))
        let oilTarget = firing ? air.temperature + 45 + 32 * powerFraction / max(0.4, wind) : air.temperature
        oilTemp += (oilTarget - oilTemp) * (1 - exp(-dt / (firing ? 210 : 700)))

        if !(rpm.isFinite && bladePitch.isFinite && induced.isFinite && thrust.isFinite && cylinderHeadTemp.isFinite) {
            self = ConstantSpeedEngine(spec: spec)
        }
    }

    /// The force on the airframe from the last step.
    public var force: EngineForce {
        let area = Double.pi * spec.radius * spec.radius
        return EngineForce(thrust: thrust - coolingDrag, shaftTorque: propTorque, rotation: spec.rotation, slipstreamPressure: max(0, thrust / area))
    }

    /// An engine already warm and settled at a throttle, for flights that start with engines running.
    public static func running(spec: Spec = Spec(), controls: EngineControls, air: EngineAir) -> ConstantSpeedEngine {
        var e = ConstantSpeedEngine(spec: spec, temperature: air.temperature, pressure: air.pressure)
        e.rpm = air.axialSpeed > 20 ? 2_300 : 1_000
        e.bladePitch = air.axialSpeed > 20 ? 18 : spec.finePitch
        e.cylinderHeadTemp = air.temperature + 130; e.oilTemp = air.temperature + 62; e.exhaustTemp = 900
        e.firing = true; e.cranked = 1
        for _ in 0..<1_500 { e.advance(controls.sanitized, air: air, dt: 0.01) }
        return e
    }

    /// Cylinder pressure units for gauges.
    public var manifoldInHg: Double { manifoldPressure / 3_386.389 }
    public var fuelFlowGPH: Double { fuelFlow * 3_600 / 2.7216 }           // avgas, 6.0 lb/US gal
    public var chtFahrenheit: Double { (cylinderHeadTemp - 273.15) * 1.8 + 32 }
    public var egtFahrenheit: Double { (exhaustTemp - 273.15) * 1.8 + 32 }
    public var oilFahrenheit: Double { (oilTemp - 273.15) * 1.8 + 32 }
    public var oilPSI: Double { oilPressure / 6_894.757 }

    public static func == (a: ConstantSpeedEngine, b: ConstantSpeedEngine) -> Bool {
        a.spec == b.spec && a.rpm == b.rpm && a.bladePitch == b.bladePitch && a.induced == b.induced
            && a.cylinderHeadTemp == b.cylinderHeadTemp && a.oilTemp == b.oilTemp && a.angle == b.angle && a.accumulator == b.accumulator
    }
}

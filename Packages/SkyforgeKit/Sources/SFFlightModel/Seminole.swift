// SKYFORGE — Apache-2.0
// Piper PA-44-180 Seminole: a four-seat, T-tailed training twin with counter-rotating propellers.
//
// Published figures and where they came from:
//   [E] EASA type certificate data sheet EASA.A.232 issue 3 (span, area, weights, CG range, limits, propellers, fuel)
//   [P] Piper Seminole specification sheet, 2023 (162 KTAS cruise, 2,200 ft takeoff and 1,490 ft landing over 50 ft)
//   [H] PA-44-180 information manual, as hosted by Andrews University and Pacific Union College (procedures,
//       instrument markings, feathering, climb penalties)
//   [G] GlobalAir and Wikipedia aircraft data (1,340 ft/min climb, 212 ft/min on one engine, 168 kt maximum, stall)
//   [M] Middle Georgia State University Seminole systems packet (gear, propeller and warning system details)
// Aerodynamic derivatives, inertias, gear springs and positions along the airframe are engineering estimates, chosen
// so that the model meets the figures above. This is not a Piper product and Piper has not checked it.
// It must not be used for real-world flight planning.
import Foundation
import SFMath

/// Numbers a pilot, an instrument or a lesson needs about the aircraft.
public enum Seminole {
    public static let id = "org.skyforge.pa44"

    // Speeds in KIAS [E], [H].
    public static let vso = 55.0, vs1 = 57.0, vmc = 56.0, vr = 75.0, vxse = 82.0, vsse = 82.0, vx = 82.0, vy = 88.0, vyse = 88.0
    public static let vfe = 111.0, vloRetract = 109.0, vloExtend = 140.0, vle = 140.0, vno = 169.0, vne = 202.0
    public static let maneuvering = (heavy: 135.0, light: 112.0)

    // Weights (kg) [E].
    public static let maxTakeoffMass = 1_724.0, maxRampMass = 1_731.0
    public static let fuelPerTankGallons = (total: 55.0, usable: 54.0)

    /// Flap notches (deg) [M] as a fraction of the 40 degree travel.
    public static let flapNotches = [0.0, 10.0, 25.0, 40.0]
    /// The airspeed indicator reads low near the stall: an estimate that puts the model's stall, 58 KCAS with full flaps,
    /// close to the published 55 KIAS. The error is gone by 95 kt.
    public static let airspeedCalibration = AirspeedCalibration(flapsUp: [SIMD2(60, 56), SIMD2(95, 95)], flapsFull: [SIMD2(60, 56), SIMD2(95, 95)])
    /// Seconds for the hydraulic gear to travel (estimate).
    public static let gearTravelTime = 6.5
    /// The gear warning sounds below this manifold pressure with the gear up [M].
    public static let gearWarningManifoldInHg = 14.0
    public static let emergencyGearSpeed = 100.0

    /// Engine and propeller for one side. The right-hand engine is the counter-rotating LO-360 [E].
    public static func engine(right: Bool) -> ConstantSpeedEngine.Spec {
        var s = ConstantSpeedEngine.Spec()
        s.rotation = right ? -1 : 1
        return s
    }

    public static let engines = [engine(right: true), engine(right: false)]

    /// Lateral distance (m) of each engine from the centreline (estimate from the three-view).
    public static let engineOffset = 1.68

    public static let config: AircraftConfig = {
        var a = AeroCoefficients()
        a.cL0 = 0.26; a.cLAlpha = 5.0; a.cLQ = 4.2; a.cLElevator = 0.62; a.cLFlap = 0.62
        a.cLMaxClean = 1.60; a.cLMaxFlaps = 1.80
        a.cD0 = 0.0277; a.cDGear = 0.017; a.cDFlap = 0.062; a.oswald = 0.53
        a.cDBeta = 0.35; a.cDRudder = 0.12
        a.cYBeta = -0.45; a.cYRudder = 0.20
        // The all-moving T-tail sits above the propeller wash.
        a.cm0 = 0.035; a.cmAlpha = -1.05; a.cmQ = -14.5; a.cmAlphaDot = -5.0; a.cmElevator = -2.35; a.cmFlap = -0.06
        a.clBeta = -0.095; a.clP = -0.48; a.clR = 0.10; a.clAileron = 0.165; a.clRudder = 0.012
        a.cnBeta = 0.085; a.cnP = -0.03; a.cnR = -0.13; a.cnAileron = -0.006; a.cnRudder = -0.071

        var p = PropulsionConfig(kind: .piston, engineCount: 2, engineSpanOffset: engineOffset)
        p.powerPerEngine = 134_226           // 180 hp [E]
        p.staticThrustPerWatt = 0.0215; p.propEfficiency = 0.80
        p.maxRPM = 2_700; p.propTorqueRoll = 1; p.pFactorArm = 0.30
        p.windmillDragArea = 0.42
        p.blownWingArea = 1.35

        var c = AircraftConfig(
            id: id, name: "Piper Seminole",
            mass: maxTakeoffMass, inertia: SIMD3(4_300, 3_300, 7_000), ixz: 0,
            wingArea: 17.08, wingSpan: 11.75, chord: 1.52,
            aero: a,
            maxPower: 268_452, propDiameter: 1.88, maxRPM: 2_700,
            staticThrustPerWatt: 0.0215,
            stallAlpha: 15 * .pi / 180,
            elevatorMax: 14 * .pi / 180, aileronMax: 20 * .pi / 180, rudderMax: 32 * .pi / 180,
            flapMax: 40 * .pi / 180,
            gear: [
                GearLeg(position: SIMD3(2.12, 0, 1.12), stiffness: 42_000, damping: 5_600, steerable: true, braked: false,
                        steerAngleMax: 30 * .pi / 180),
                GearLeg(position: SIMD3(-0.44, -1.605, 1.12), stiffness: 82_000, damping: 7_800, steerable: false, braked: true),
                GearLeg(position: SIMD3(-0.44, 1.605, 1.12), stiffness: 82_000, damping: 7_800, steerable: false, braked: true),
            ],
            propulsion: p,
            stall: StallBehavior(autorotation: 1.2, wingDropGain: 0.10, noseDrop: 0.12, spinYawReversal: 0.9),
            retractableGear: true)
        c.flapDetents = flapNotches.map { $0 / 40 }
        c.airspeedCalibration = airspeedCalibration
        return c
    }()
}

/// The engines and propellers of an aircraft. On a twin index 0 is the right-hand engine, 1 the left, as in
/// `PropulsionConfig`; a single has only index 0. Without `specs` it is the Seminole's pair.
public struct TwinPowerplant: Sendable, Equatable {
    public static let right = 0, left = 1
    public private(set) var engines: [ConstantSpeedEngine]

    public init(engines: [ConstantSpeedEngine]) { self.engines = engines }

    /// Cold and stopped.
    public static func cold(specs: [ConstantSpeedEngine.Spec] = Seminole.engines, temperature: Double = 288.15, pressure: Double = 101_325) -> TwinPowerplant {
        TwinPowerplant(engines: specs.map { ConstantSpeedEngine(spec: $0, temperature: temperature, pressure: pressure) })
    }

    /// Warm and settled at the same lever settings.
    public static func running(specs: [ConstantSpeedEngine.Spec] = Seminole.engines, _ c: EngineControls, air: EngineAir) -> TwinPowerplant {
        TwinPowerplant(engines: specs.map { .running(spec: $0, controls: c, air: air) })
    }

    /// Settled with the throttles found that give `thrust` newtons in all, for a flight that starts in the air.
    public static func holding(specs: [ConstantSpeedEngine.Spec] = Seminole.engines, thrust: Double, controls: EngineControls, air: EngineAir) -> (plant: TwinPowerplant, throttle: Double) {
        var lo = 0.0, hi = 1.0
        var c = controls
        for _ in 0..<12 {
            c.throttle = (lo + hi) / 2
            if ConstantSpeedEngine.running(spec: specs[specs.count - 1], controls: c, air: air).thrust * Double(specs.count) < thrust { lo = c.throttle } else { hi = c.throttle }
        }
        c.throttle = (lo + hi) / 2
        return (running(specs: specs, c, air: air), c.throttle)
    }

    public mutating func step(_ controls: [EngineControls], air: EngineAir, dt: Double) {
        for i in engines.indices where i < controls.count { engines[i].step(controls[i], air: air, dt: dt) }
    }

    public var forces: [EngineForce] { engines.map(\.force) }
    public var totalThrust: Double { engines.reduce(0) { $0 + $1.thrust } }
}

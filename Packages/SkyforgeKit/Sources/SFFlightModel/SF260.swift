// SKYFORGE — Apache-2.0
// SIAI-Marchetti SF.260E: a side-by-side military trainer with retractable gear, 260 hp and full aerobatic limits. The
// Italian Air Force flies it as the T-260B (SF.260EA) with the 70th Wing at Latina.
//
// Published figures and where they came from:
//   [T] EASA type certificate data sheet EASA.A.586, F260E section (engine, propeller, speeds, weights, fuel, load
//       factors, control travel)
//   [F] SF-260 fact sheet of Tactical Air Support (length, span, height, wing area, empty weight, cruise, ceiling)
//   [L] Plane & Pilot, "SIAI-Marchetti SF.260" (climb, takeoff and landing distances, cruise, landing stall)
//   [A] AOPA Pilot, July 2000 (best climb speed, clean stall, approach speed, handling)
// Aerodynamic derivatives, inertias, gear springs, gear and flap travel times and positions along the airframe are
// engineering estimates, chosen so that the model meets the figures above. This is not a Leonardo product and Leonardo
// has not checked it. It must not be used for real-world flight planning.
import Foundation
import SFMath

/// Numbers a pilot, an instrument or a lesson needs about the aircraft.
public enum SF260 {
    public static let id = "org.skyforge.sf260"

    // Speeds in KIAS [T], [L], [A]. Rotation and best angle are estimates.
    public static let vso = 57.0, vs1 = 64.0, vr = 65.0, vx = 90.0, vy = 120.0
    public static let vfe = 110.0, vlo = 125.0, vle = 125.0, va = 182.0, vno = 187.0, vne = 236.0
    public static let approach = 85.0

    // Weights (kg) [T], [F].
    public static let maxTakeoffMass = 1_200.0, aerobaticMass = 1_100.0, emptyMass = 765.0
    /// Usable fuel a side: a wing tank and a tip tank together [T]. The real selector takes them one at a time.
    public static let fuelPerSideGallons = 30.1

    /// Flap positions (deg): up, takeoff, landing. Full travel is 50 [T]; the takeoff stop is an estimate.
    public static let flapStops = [0.0, 20.0, 50.0]
    /// Seconds for the electric gear and flaps to travel (estimates).
    public static let gearTravelTime = 5.0, flapTravelTime = 4.0
    /// The gear warning sounds below this manifold pressure with the gear up (estimate).
    public static let gearWarningManifoldInHg = 14.0
    /// The low fuel light comes on below this total (estimate).
    public static let lowFuelGallons = 8.0

    /// Lycoming AEIO-540-D4A5: six cylinders, fuel injected, 260 hp at 2,700 rpm, and a Hartzell HC-C2YK propeller of
    /// 1.93 m [T]. It has no counterweights and no feather stop, so without oil pressure the blades go to fine pitch.
    public static let engine: ConstantSpeedEngine.Spec = {
        var s = ConstantSpeedEngine.Spec()
        s.displacement = 8.874e-3
        s.outputScale = 0.965
        s.ratedPower = 193_900
        s.injected = true
        s.idleStop = 0.03
        s.feathers = false
        s.radius = 0.965; s.chord = 0.150
        s.finePitch = 15.5; s.coarsePitch = 32; s.featherPitch = 32
        s.inertia = 2.0
        s.installation = 0.99
        s.cowlFlapDragArea = 0.03
        return s
    }()

    public static let config: AircraftConfig = {
        var a = AeroCoefficients()
        a.cL0 = 0.20; a.cLAlpha = 4.75; a.cLQ = 4.0; a.cLElevator = 0.40; a.cLFlap = 0.66
        a.cLMaxClean = 1.58; a.cLMaxFlaps = 2.02
        a.cD0 = 0.0278; a.cDGear = 0.020; a.cDFlap = 0.080; a.oswald = 0.76
        a.cDBeta = 0.35; a.cDRudder = 0.10
        a.cYBeta = -0.50; a.cYRudder = 0.18
        a.cm0 = 0.015; a.cmAlpha = -0.72; a.cmQ = -12.0; a.cmAlphaDot = -4.0; a.cmElevator = -1.10; a.cmFlap = -0.05
        // Quick, light ailerons and little dihedral effect: it stays where it is put.
        a.clBeta = -0.050; a.clP = -0.44; a.clR = 0.09; a.clAileron = 0.185; a.clRudder = 0.008
        a.cnBeta = 0.090; a.cnP = -0.03; a.cnR = -0.13; a.cnAileron = -0.004; a.cnRudder = -0.075

        var p = PropulsionConfig(kind: .piston, engineCount: 1)
        p.powerPerEngine = 193_900
        p.staticThrustPerWatt = 0.0165; p.propEfficiency = 0.82
        p.maxRPM = 2_700; p.pFactorArm = 0.25
        p.propTorqueRoll = 0.1                          // the rigging of the wings takes out part of the torque
        p.windmillDragArea = 0.40
        p.blownWingArea = 1.2

        var c = AircraftConfig(
            id: id, name: "SF.260E",
            mass: aerobaticMass, inertia: SIMD3(1_250, 1_650, 2_700), ixz: 0,
            wingArea: 10.1, wingSpan: 8.35, chord: 1.325,
            aero: a,
            maxPower: 193_900, propDiameter: 1.93, maxRPM: 2_700,
            staticThrustPerWatt: 0.0165,
            stallAlpha: 16 * .pi / 180,
            elevatorMax: 20 * .pi / 180, aileronMax: 18.5 * .pi / 180, rudderMax: 30 * .pi / 180,
            flapMax: 50 * .pi / 180,
            gear: [
                GearLeg(position: SIMD3(1.46, 0, 1.02), stiffness: 34_000, damping: 3_600, steerable: true, braked: false,
                        steerAngleMax: 25 * .pi / 180),
                GearLeg(position: SIMD3(-0.22, -1.135, 1.02), stiffness: 74_000, damping: 6_200, steerable: false, braked: true),
                GearLeg(position: SIMD3(-0.22, 1.135, 1.02), stiffness: 74_000, damping: 6_200, steerable: false, braked: true),
            ],
            propulsion: p,
            stall: StallBehavior(autorotation: 1.35, wingDropGain: 0.14, noseDrop: 0.10, spinYawReversal: 1.0),
            retractableGear: true)
        c.flapDetents = flapStops.map { $0 / 50 }
        c.flapTravelTime = flapTravelTime
        return c
    }()
}

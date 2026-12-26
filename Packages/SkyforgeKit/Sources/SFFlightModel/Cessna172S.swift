// SKYFORGE — Apache-2.0
// Cessna 172S: 180 hp, fixed-pitch propeller, fixed gear. Weights, areas, speeds and control travel are the published
// figures; the aerodynamic coefficients are estimates tuned until the model meets them (`Cessna172STests`).
// Sources: the 172S pilot's handbook (performance and limitations pages), EASA type certificate data sheet IM.A.051 and
// the manufacturer's product card. Not affiliated with or endorsed by the manufacturer.
import Foundation
import SFMath

extension AircraftConfig {
    public static let c172s: AircraftConfig = {
        var a = AeroCoefficients()
        a.cL0 = 0.31; a.cLAlpha = 5.14
        // 53 KCAS flaps up and 48 KCAS flaps full at 2,550 lb (48 and 40 on the indicator).
        a.cLMaxClean = 1.541; a.cLMaxFlaps = 1.878
        a.cLFlap = 0.62
        a.cD0 = 0.0303; a.cDFlap = 0.052; a.oswald = 0.84
        // The derivatives are per radian of `aileronMax`; the mean of 20° up and 15° down does the work.
        a.clAileron = 0.178 * 17.5 / 20
        a.cmElevator = -1.28
        var p = PropulsionConfig(kind: .piston, engineCount: 1)
        p.powerPerEngine = 134_226                    // 180 hp
        p.staticThrustPerWatt = 0.0215; p.propEfficiency = 0.80
        p.maxRPM = 2_700
        p.propTorqueRoll = 0.2; p.pFactorArm = 0.12     // the rigging of the wings takes out part of the torque
        p.windmillDragArea = 0.36
        var c = AircraftConfig(
            id: "org.skyforge.c172s", name: "Cessna 172S",
            mass: 1_156.7, inertia: SIMD3(1_330, 1_890, 2_760), ixz: 0,     // 2,550 lb
            wingArea: 16.17, wingSpan: 11.0, chord: 1.49,                   // 174 sq ft
            aero: a,
            maxPower: 134_226, propDiameter: 1.93, maxRPM: 2_700,
            staticThrustPerWatt: 0.0215,
            stallAlpha: 16 * .pi / 180,
            elevatorMax: 28 * .pi / 180, aileronMax: 20 * .pi / 180, rudderMax: 17.73 * .pi / 180,
            flapMax: 30 * .pi / 180,
            gear: [
                GearLeg(position: SIMD3(1.27, 0, 1.25), stiffness: 50_000, damping: 5_200, steerable: true, braked: false),
                GearLeg(position: SIMD3(-0.39, -1.27, 1.25), stiffness: 80_000, damping: 7_000, steerable: false, braked: true),
                GearLeg(position: SIMD3(-0.39, 1.27, 1.25), stiffness: 80_000, damping: 7_000, steerable: false, braked: true),
            ],
            propulsion: p,
            stall: StallBehavior(autorotation: 1.25, wingDropGain: 0.10, noseDrop: 0.11, spinYawReversal: 1.0))
        c.aileronDownRatio = 15.0 / 20; c.elevatorDownRatio = 23.0 / 28
        c.flapDetents = [0, 1.0 / 3, 2.0 / 3, 1]      // up, 10°, 20°, full (30°)
        c.flapTravelTime = 6.5
        c.idlePowerFraction = 0.031                   // about 750 rpm, enough for the alternator
        c.airspeedCalibration = AirspeedCalibration(
            flapsUp: [SIMD2(53, 48), SIMD2(88, 90), SIMD2(95, 98), SIMD2(102, 105), SIMD2(107, 110), SIMD2(126, 129), SIMD2(160, 163)],
            flapsFull: [SIMD2(48, 40), SIMD2(85, 85)])
        return c
    }()
}

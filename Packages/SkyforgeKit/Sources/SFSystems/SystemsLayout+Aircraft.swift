// SKYFORGE — Apache-2.0
// The systems fitted to each flight-model aircraft.
import Foundation
import SFFlightModel

extension AircraftSystemsLayout {
    public init(config c: AircraftConfig) {
        self.init()
        let p = c.propulsion
        engineKind = p?.kind == .turbojet ? .turbine : .piston
        engineCount = max(1, min(8, p?.engineCount ?? 1))
        ratedPowerKW = (p.map { $0.powerPerEngine * Double(engineCount) } ?? c.maxPower) / 1_000
        maxRPM = c.maxRPM
        propDiameter = c.propDiameter
        retractableGear = c.retractableGear
        speedbrake = c.aero.cDSpeedbrake > 0
        if engineKind == .turbine {
            fuelPositions = []
            gravityFeed = false
            tankCapacity = 100
            batteryAmpHours = 44
            pressurized = true
        } else {
            tankCapacity = 0.22 * ratedPowerKW       // about 4.4 hours at full power
        }
        switch c.id {
        case "org.skyforge.sf1":
            carburettor = true
        case AircraftConfig.c172s.id:                // 28 V, four fuel positions less "off", which is a separate valve
            tankCapacity = 26.5                      // 53 usable, both tanks
            systemVolts = 28
            vacuumPumps = true
        case "org.skyforge.sfa":                     // low wing: the pump must lift the fuel
            fuelPositions = [.off, .left, .right]
            gravityFeed = false
        case "org.skyforge.sfc":
            fuelPositions = [.off, .left, .right]
            gravityFeed = false
            propellerLever = true
            cowlFlaps = true
        case "org.skyforge.sfb":
            propellerLever = true
            cowlFlaps = true
        case "org.skyforge.sf3":
            fuelPositions = [.off, .on, .crossfeed]
            gravityFeed = false
            propellerLever = true
            feathering = true
            cowlFlaps = true
            batteryAmpHours = 35
        case Seminole.id:
            fuelPositions = [.off, .on, .crossfeed]
            gravityFeed = false
            carburettor = true
            propellerLever = true
            feathering = true
            cowlFlaps = true
            manualFlaps = true
            vacuumPumps = true
            combustionHeater = true
            externalPowerplant = true                // `TwinPowerplant`
            systemVolts = 14
            batteryAmpHours = 35
            tankCapacity = Seminole.fuelPerTankGallons.usable
        case SF260.id:                               // low wing, fuel injection, electric gyros, gear and flaps
            fuelPositions = [.off, .left, .right, .both]
            gravityFeed = false
            propellerLever = true
            cowlFlaps = true
            externalPowerplant = true                // `TwinPowerplant` with one engine
            systemVolts = 28
            batteryAmpHours = 24
            tankCapacity = SF260.fuelPerSideGallons
        case "org.skyforge.sfn":
            apu = true
            wingAntiIce = true
        case "org.skyforge.sfe":
            wingAntiIce = true
        default: break
        }
    }
}

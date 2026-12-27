// SKYFORGE — Apache-2.0
// One line of a checklist, checked against the aircraft's systems. The words match the systems tab.
import SFSystems

public enum CheckItem: String, Sendable, Codable, CaseIterable {
    case battery, beacon, fuelBoth, mixtureRich, magnetosBoth, engineRunning, alternator, avionics
    case parkingBrakeSet, parkingBrakeOff
    case runUpPower, magnetoRight, magnetoLeft, idlePower
    case navLights, strobes, landingLight, taxiLight

    /// What to do, as the instructor says it.
    public var instruction: String {
        switch self {
        case .battery: "Turn the battery on."
        case .beacon: "Turn the beacon on."
        case .fuelBoth: "Set the fuel selector to Both."
        case .mixtureRich: "Push the mixture to full rich."
        case .magnetosBoth: "Set the magnetos to Both."
        case .engineRunning: "Look around, then hold the starter until the engine runs."
        case .alternator: "Turn the alternator on."
        case .avionics: "Turn the avionics on."
        case .parkingBrakeSet: "Set the parking brake."
        case .parkingBrakeOff: "Release the parking brake."
        case .runUpPower: "Hold 1,800 rpm with the throttle."
        case .magnetoRight: "Switch the magnetos to Right and watch the rpm drop."
        case .magnetoLeft: "Switch the magnetos to Left and watch the rpm drop."
        case .idlePower: "Bring the throttle back to idle."
        case .navLights: "Turn the navigation lights on."
        case .strobes: "Turn the strobes on."
        case .landingLight: "Turn the landing light on."
        case .taxiLight: "Turn the taxi light on."
        }
    }

    public func isDone(_ s: AircraftSystems) -> Bool {
        guard let engine = s.engines.first else { return false }
        switch self {
        case .battery: return s.battery
        case .beacon: return s.beacon
        case .fuelBoth: return engine.fuel == .both
        case .mixtureRich: return engine.mixture > 0.95
        case .magnetosBoth: return engine.magnetos == .both
        case .engineRunning: return engine.running && engine.upToSpeed
        case .alternator: return engine.generator
        case .avionics: return s.avionics
        case .parkingBrakeSet: return s.parkingBrake
        case .parkingBrakeOff: return !s.parkingBrake
        case .runUpPower: return engine.running && (1_650...1_950).contains(engine.rpm)
        case .magnetoRight: return engine.running && engine.magnetos == .right
        case .magnetoLeft: return engine.running && engine.magnetos == .left
        case .idlePower: return engine.running && engine.rpm < 1_100
        case .navLights: return s.navLights
        case .strobes: return s.strobes
        case .landingLight: return s.landingLight
        case .taxiLight: return s.taxiLight
        }
    }
}

// SKYFORGE — Apache-2.0
// What an aircraft with working systems sounds like: engines that crank, catch, idle rough and stop one by one, and
// the pumps, motors, gyros, horns and switches around them. Pure values; `ProceduralSynth` makes the samples.
// Every sound is synthesized here, so there are no recordings and no licences to track.
import Foundation
import SFFlightModel
import SFSystems

/// One engine as the synth hears it.
public struct EngineSound: Sendable, Equatable {
    public var rpm = 0.0
    /// 0 … 1 power: brightens and loudens the exhaust.
    public var load = 0.0
    public var gain = 0.0
    /// 0 = not burning (only compression and gears are heard) … 1 = firing evenly.
    public var firing = 1.0
    /// 0 … 1 starter motor.
    public var starter = 0.0
    /// 0 … 1 uneven firing: one magneto, a lean or iced engine, a cold start.
    public var roughness = 0.0
    public init(rpm: Double = 0, load: Double = 0, gain: Double = 0, firing: Double = 1, starter: Double = 0, roughness: Double = 0) {
        self.rpm = rpm; self.load = load; self.gain = gain; self.firing = firing; self.starter = starter; self.roughness = roughness
    }
    var sanitized: EngineSound {
        func f(_ x: Double, _ hi: Double) -> Double { x.isFinite ? min(max(x, 0), hi) : 0 }
        return EngineSound(rpm: f(rpm, 20_000), load: f(load, 1), gain: f(gain, 1), firing: f(firing, 1), starter: f(starter, 1), roughness: f(roughness, 1))
    }
}

/// Short mechanical sounds of things the pilot touches.
public enum ControlSound: String, Sendable, Equatable, CaseIterable {
    case toggle, rocker, knob, key, lever, breaker, magneto, latch
    /// Trim wheel detent.
    case trimTick
}

extension ControlSound {
    /// The sound of a control in the systems tab or the cockpit, or nil for one that slides quietly.
    public init?(for id: SystemControlID) {
        switch id {
        case .battery, .generator, .avionics, .fuelPump, .beacon, .navLights, .strobes, .taxiLight, .landingLight, .pitotHeat, .apu, .hydraulicPump, .bleedAir,
             .cabinPressure, .wingAntiIce: self = .rocker
        case .magnetos: self = .magneto
        case .starter: self = .key
        case .fuelSelector: self = .latch
        case .breaker: self = .breaker
        case .gear, .emergencyGear, .fuelLever, .parkingBrake, .intakeHeat: self = .lever
        case .alternateStatic, .cabinHeater: self = .knob
        case .mixture, .propeller, .cowlFlaps, .throttleShare, .speedbrake: return nil
        }
    }
}

/// Continuous sounds from the systems, 0 … 1 each.
public struct SystemSounds: Sendable, Equatable {
    public var fuelPump = 0.0
    /// Avionics cooling fan.
    public var avionics = 0.0
    public var gyros = 0.0
    public var flapMotor = 0.0
    public var gearMotor = 0.0
    public var brakes = 0.0
    public var gearHorn = false
    public init() {}
    var sanitized: SystemSounds {
        func f(_ x: Double) -> Double { x.isFinite ? min(max(x, 0), 1) : 0 }
        var s = self
        s.fuelPump = f(fuelPump); s.avionics = f(avionics); s.gyros = f(gyros)
        s.flapMotor = f(flapMotor); s.gearMotor = f(gearMotor); s.brakes = f(brakes)
        return s
    }
}

/// How the stall warning sounds: an electric horn, or the reed in the wing of many light Cessnas, which rises in pitch
/// and volume as the stall gets closer.
public enum StallHornKind: Sendable, Equatable { case electric, reed }

/// The aircraft's state for the sound model, once per frame.
public struct AircraftSoundState: Sendable, Equatable {
    public var engines: [EngineSound]
    public var systems = SystemSounds()
    public var stallHorn = StallHornKind.electric
    public init(engines: [EngineSound]) { self.engines = engines }

    /// From the systems model. `throttle` is the throttle lever; `gearMoving` and `flapsMoving` come from the flight.
    public init(_ s: AircraftSystems, throttle: Double, stallHorn: StallHornKind = .electric, flapsMoving: Bool = false,
                gearMoving: Bool = false, gearHorn: Bool = false) {
        engines = s.engines.map { e in
            let load = min(1, max(0, throttle * e.throttleShare))
            var rough = 0.0
            if e.magnetos == .left || e.magnetos == .right { rough += 0.35 }
            if e.running && e.mixture < 0.5 { rough += 0.4 }
            rough += 0.6 * e.intakeIce
            if e.running && !e.upToSpeed { rough += 0.5 }
            return EngineSound(rpm: e.rpm, load: load, gain: 0.55 + 0.35 * load, firing: e.running ? 1 : 0,
                               starter: e.starter && !e.running && s.isPowered ? 1 : 0, roughness: min(1, rough))
        }
        self.stallHorn = stallHorn
        let on = s.isPowered
        systems.fuelPump = on && s.engines.contains { $0.fuelPump } ? 1 : 0
        systems.avionics = s.avionicsPowered ? 1 : 0
        systems.gyros = on ? 0.5 : 0
        systems.flapMotor = flapsMoving && on ? 1 : 0
        systems.gearMotor = gearMoving ? 1 : 0
        systems.gearHorn = gearHorn && on
    }
}

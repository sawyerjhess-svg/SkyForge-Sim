// SKYFORGE — Apache-2.0
// Joins the Seminole's engine model to a flight: levers and switches in from the systems, thrust out to the flight
// model, readings back to the systems and the gauges, and the landing gear warning.
import Foundation
import SFMath
import SFAtmosphere
import SFFlightModel
import SFSystems
import SFInstruments

extension QuickFlightSession {
    /// Lever and switch positions of engine `i` as the engine model takes them.
    func engineControls(_ i: Int, throttle: Double, conditions c: SystemsConditions) -> EngineControls {
        let e = systems.engines[i]
        let sparks = e.magnetos == .both ? 2 : (e.magnetos == .off ? 0 : 1)
        // Carburettor ice chokes the intake like a partly closed throttle.
        return EngineControls(throttle: throttle * e.throttleShare * (1 - 0.7 * e.intakeIce), propeller: e.propeller, mixture: e.mixture,
                              canFire: systems.canFire(i, c) && !engineFailed(i), magnetos: sparks, starter: systems.starterTurning(i),
                              carburettorHeat: e.intakeHeat, cowlFlap: e.cowlFlaps)
    }

    /// The engines at the start of a flight: stopped, idling on the runway, or making the thrust that holds the trim.
    mutating func startPowerplant(cold: Bool) {
        let air = ISA.state(geometricAltitude: state.altitude + environment.originHeight, temperatureOffset: environment.temperatureOffset)
        if cold {
            setPowerplant(.cold(temperature: air.temperature, pressure: air.pressure))
            return
        }
        let v = state.velocityBody
        let speed = (v.x * v.x + v.y * v.y + v.z * v.z).squareRoot()
        for i in systems.engines.indices { systems.set(.cowlFlaps(i), to: speed > 60 ? 0 : 1) }
        let engineAir = EngineAir(density: air.density, pressure: air.pressure, temperature: air.temperature, axialSpeed: max(0, v.x))
        let levers = EngineControls(throttle: inputs.throttle, cowlFlap: speed > 60 ? 0 : 1)
        if speed > 20 {
            // The trim found a throttle for the simple engine model. Find the one that gives the same thrust here.
            var simple = inputs
            simple.engines = []
            let needed = model.outputs(state, inputs: simple, environment: environment).thrust
            let held = TwinPowerplant.holding(thrust: needed, controls: levers, air: engineAir)
            var i = inputs
            i.throttle = held.throttle
            replaceInputs(i)
            setPowerplant(held.plant)
        } else {
            setPowerplant(.running(levers, air: engineAir))
        }
    }

    mutating func stepPowerplant(throttle: Double, conditions c: SystemsConditions, air: EngineAir) {
        guard var plant = powerplant else { return }
        plant.step(plant.engines.indices.map { engineControls($0, throttle: throttle, conditions: c) }, air: air, dt: Self.dt)
        for (i, e) in plant.engines.enumerated() {
            systems.report(engine: i, rpm: e.rpm, running: e.firing, oilPressurePSI: e.oilPSI, oilTemperatureF: e.oilFahrenheit,
                           headTemperatureF: e.chtFahrenheit, fuelFlowGPH: e.fuelFlowGPH, manifoldInHg: e.manifoldInHg, exhaustF: e.egtFahrenheit)
        }
        setPowerplant(plant)
    }

    /// Gear warning [M]: not down and locked with either engine below 14 inches or flaps at 25 degrees or more, or the
    /// lever up on the ground.
    public var gearWarning: Bool {
        guard aircraft.retractableGear, let plant = powerplant, systems.isPowered else { return false }
        if lastOutputs?.weightOnWheels == true { return systems.gearLever == .up }
        if gearActuator.isDownAndLocked { return false }
        let low = zip(plant.engines, systems.engines).contains { $0.manifoldInHg < Seminole.gearWarningManifoldInHg && $1.running }
        return low || inputs.flaps * 40 > 24
    }

    /// Engine, fuel and electrical readings for the gauges.
    func powerplantReadings() -> (engines: [EngineReading], annunciators: [String])? {
        guard let plant = powerplant else { return nil }
        let engines = plant.engines.enumerated().map { i, e in
            var r = EngineReading()
            r.rpm = e.rpm; r.manifoldInHg = e.manifoldInHg; r.fuelFlowGPH = e.fuelFlowGPH
            r.exhaustF = e.egtFahrenheit; r.cylinderF = e.chtFahrenheit; r.oilF = e.oilFahrenheit; r.oilPSI = e.oilPSI
            let s = systems.engines[i]
            let supplied = s.fuel != .off
            r.fuelPSI = !supplied ? 0 : (s.fuelPump && systems.isPowered(.fuelPumps) ? 5.8 : (e.rpm > 300 ? 4.6 : 0))
            return r
        }
        var lit: [String] = []
        guard systems.isPowered else { return (engines, []) }
        if gearWarning { lit.append("GEAR WARN") }
        if engines.contains(where: { $0.oilPSI < 25 }) { lit.append("OIL PRESS") }
        if systems.engines.contains(where: { !($0.running && $0.generator && $0.rpm > 700) }) { lit.append("ALT") }
        if systems.suction < 3.5 { lit.append("VAC") }
        if volts < 0.91 * systems.layout.systemVolts { lit.append("LOW BUS") }
        return (engines, lit)
    }

    private var volts: Double { systems.volts }
}

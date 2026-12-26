// SKYFORGE — Apache-2.0
import Testing
@testable import SFQuickFlight
import SFSystems
import SFFlightModel
import SFInstruments
import SFInput

@Suite struct ColdStartTests {
    static let world = QuickFlightWorld()

    private func fly(_ s: inout QuickFlightSession, _ seconds: Double, throttle: Double = 0) {
        for _ in 0..<Int(seconds * 60) { s.update(realDt: 1.0 / 60, device: .init(analog: [TouchControls.throttle: throttle])) }
    }

    @Test func throttleDoesNothingWithTheEngineOff() {
        var s = QuickFlightSession(world: Self.world, coldAndDark: true)
        s.systems.set(.parkingBrake, to: 0)
        fly(&s, 10, throttle: 1)
        #expect(s.data.groundSpeedKt < 0.5 && s.data.rpm == 0 && s.lastOutputs?.thrust == 0)
        s.update(realDt: 1.0 / 60, device: .init(pressed: [TouchControls.flapsDown]))
        #expect(s.inputs.flaps == 0)            // electric flaps with no power
    }

    @Test func startsFromEverythingOffAndTakesOff() {
        var s = QuickFlightSession(world: Self.world, coldAndDark: true)
        s.systems.set(.battery, to: 1); s.systems.set(.beacon, to: 1); s.systems.set(.fuelSelector(0), to: 3)
        s.systems.set(.fuelPump(0), to: 1); s.systems.set(.mixture(0), to: 1); s.systems.set(.magnetos(0), to: 3)
        fly(&s, 1)
        s.systems.set(.starter(0), to: 1)
        fly(&s, 5)
        #expect(s.systems.engines[0].running && (850...1_000).contains(s.data.rpm), "rpm \(s.data.rpm)")
        s.systems.set(.generator(0), to: 1); s.systems.set(.avionics, to: 1)
        fly(&s, 10, throttle: 1)
        #expect(s.data.groundSpeedKt < 1)       // full power against the parking brake
        s.systems.set(.parkingBrake, to: 0)
        #expect(s.systems.nextStep == nil)
        var top = 0.0
        for _ in 0..<(60 * 60) {
            let pull = s.data.indicatedAirspeedKt > 55 ? (s.data.pitchDeg < 8 ? 0.35 : 0.05) : 0
            var stick = TouchStick(centerX: 0, centerY: 0, radius: 1)
            stick.touch(atX: 0, y: pull)
            s.update(realDt: 1.0 / 60, device: TouchControls.deviceState(stick: stick, throttle: TouchThrottle(minY: 0, maxY: 1, value: 1)))
            top = max(top, s.heightAboveGround)
        }
        #expect(!s.crashed && top > 80, "max AGL \(top)")
    }

    @Test func displaysAreDarkUntilTheAvionicsAreOn() {
        var s = QuickFlightSession(world: Self.world, coldAndDark: true)
        fly(&s, 0.1)
        #expect(!s.data.displayPowered && CockpitPanel.draw(.flightDisplay, s.data).commands.count == 1)
        s.systems.set(.battery, to: 1); s.systems.set(.avionics, to: 1)
        fly(&s, 0.1)
        #expect(s.data.displayPowered && CockpitPanel.draw(.flightDisplay, s.data).commands.count > 50)
    }

    @Test func onlyRunwayStartsBeginCold() {
        let s = QuickFlightSession(world: Self.world, start: .final, coldAndDark: true)
        #expect(s.systems.engines[0].running)
    }

    @Test func mixtureCutOffInFlightMakesAGlider() {
        func sink(_ cut: Bool) -> Double {
            var s = QuickFlightSession(world: Self.world, start: .final)
            if cut { s.systems.set(.mixture(0), to: 0) }
            let start = s.state.velocityBody.x
            for _ in 0..<(5 * 120) { s.step() }
            #expect(cut == ((s.lastOutputs?.thrust ?? 1) == 0))
            return start - s.state.velocityBody.x
        }
        #expect(sink(true) > sink(false) + 1)
    }

    @Test func inputsReadBackDoNotKeepAnEngineFailed() {
        var s = QuickFlightSession(world: Self.world)
        s.systems.set(.magnetos(0), to: 0)
        for _ in 0..<120 { s.step() }
        s.setInputs(s.inputs)
        s.systems.set(.magnetos(0), to: 3); s.systems.set(.starter(0), to: 1)
        for _ in 0..<(5 * 120) { s.step() }
        #expect(s.systems.engines[0].running && s.inputs.engineFailureMask == 0)
        var failed = s.inputs
        failed.engineFailureMask = 1
        s.setInputs(failed)
        s.step()
        #expect(s.inputs.engineFailureMask == 1)       // a failure set from outside stays
    }

    @Test func featheringCutsTheDragOfAStoppedEngine() {
        let model = FlightModel(config: .sf3Twin)
        var trim = model.trimLevel(trueAirspeed: 60, altitude: 1_000)
        trim.inputs.engineFailureMask = 2
        let windmilling = model.outputs(trim.state, inputs: trim.inputs, environment: FlightEnvironment()).forceBody.x
        trim.inputs.engineFeatherMask = 2
        #expect(model.outputs(trim.state, inputs: trim.inputs, environment: FlightEnvironment()).forceBody.x > windmilling + 500)
    }

    @Test func gearLeverRaisesTheGear() {
        var s = QuickFlightSession(world: Self.world, start: .final, aircraft: .sf2Cruiser, approachSpeed: 45)
        s.systems.set(.gear, to: 2)
        for _ in 0..<(7 * 120) { s.step() }
        #expect(s.inputs.gear == 1)
        s.systems.set(.gear, to: 1)
        for _ in 0..<(7 * 120) { s.step() }
        #expect(s.inputs.gear == 0)
    }
}

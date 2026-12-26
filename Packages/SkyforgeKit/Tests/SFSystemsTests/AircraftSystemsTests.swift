// SKYFORGE — Apache-2.0
import Testing
@testable import SFSystems
import SFFlightModel

@Suite struct AircraftSystemsTests {
    static let trainer = AircraftSystemsLayout(config: .sf1Trainer)
    static let idle = SystemsConditions(throttle: 0, steadyRPM: 920)
    static let cruise = SystemsConditions(throttle: 0.7, steadyRPM: 2_300, trueAirspeed: 50)

    private func run(_ s: inout AircraftSystems, _ seconds: Double, _ c: SystemsConditions = idle) {
        for _ in 0..<Int(seconds * 60) { s.update(c, dt: 1.0 / 60) }
    }

    /// Follows the panel's own instructions, as a pilot would, until it has none left.
    private func followSteps(_ s: inout AircraftSystems, limit: Double = 300) -> [String] {
        var steps: [String] = [], time = 0.0
        while let next = s.nextStep, time < limit {
            if steps.last != next.text { steps.append(next.text) }
            switch next.control {
            case .fuelSelector(let i):
                let best = s.layout.fuelPositions.firstIndex(of: .both) ?? 1
                s.set(.fuelSelector(i), to: Double(best))
            case .magnetos: s.set(next.control, to: 3)
            case .parkingBrake: s.set(next.control, to: 0)
            default: s.set(next.control, to: 1)
            }
            run(&s, 0.5)
            time += 0.5
        }
        return steps
    }

    @Test func coldAircraftIsDead() {
        var s = AircraftSystems(coldAndDark: Self.trainer)
        run(&s, 30)
        #expect(!s.isPowered && !s.avionicsPowered && !s.flapsAvailable && s.volts == 0)
        #expect(s.engines[0].rpm == 0 && s.failureMask == 1 && s.engines[0].oilPressure < 1)
        #expect(s.parkingBrake)
    }

    @Test func readyAircraftKeepsFullPowerAndHasNothingToReport() {
        for config in AircraftConfig.catalog {
            var s = AircraftSystems(ready: AircraftSystemsLayout(config: config))
            run(&s, 60, Self.cruise)
            #expect(s.failureMask == 0 && s.enginePower == SIMD8(repeating: 1), "\(config.name)")
            #expect(s.nextStep == nil && s.cautions.isEmpty, "\(config.name): \(s.cautions)")
            #expect(s.generatorOnline && s.avionicsPowered && s.flapsAvailable)
        }
    }

    /// Aircraft whose engines run in this model. The Seminole's are driven from outside, so its cold start is tested as a
    /// whole flight in SeminoleFlightTests.
    static let selfContained = AircraftConfig.catalog.filter { !AircraftSystemsLayout(config: $0).externalPowerplant }

    @Test func everyAircraftStartsFromColdByFollowingItsSteps() {
        for config in Self.selfContained {
            var s = AircraftSystems(coldAndDark: AircraftSystemsLayout(config: config))
            let steps = followSteps(&s)
            #expect(s.nextStep == nil, "\(config.name) stuck at \(s.nextStep?.text ?? "")")
            #expect(s.failureMask == 0 && s.generatorOnline && s.avionicsPowered && !s.parkingBrake, "\(config.name): \(steps)")
            #expect(s.volts == 28)
        }
    }

    @Test func starterNeedsPowerFuelMixtureAndSpark() {
        func start(_ break_: (inout AircraftSystems) -> Void) -> AircraftSystems {
            var s = AircraftSystems(coldAndDark: Self.trainer)
            s.set(.battery, to: 1); s.set(.fuelSelector(0), to: 3); s.set(.fuelPump(0), to: 1)
            s.set(.mixture(0), to: 1); s.set(.magnetos(0), to: 3)
            break_(&s)
            run(&s, 1)
            s.set(.starter(0), to: 1)
            run(&s, 6)
            return s
        }
        #expect(start { _ in }.engines[0].running)
        #expect(start { $0.set(.battery, to: 0) }.engines[0].rpm == 0)
        #expect(!start { $0.set(.fuelSelector(0), to: 0) }.engines[0].running)
        #expect(!start { $0.set(.mixture(0), to: 0) }.engines[0].running)
        let noSpark = start { $0.set(.magnetos(0), to: 0) }.engines[0]
        #expect(!noSpark.running && noSpark.rpm > 150)       // it turns over but does not fire
    }

    @Test func magnetoCheckDropsRPMAndOffStopsTheEngine() {
        var s = AircraftSystems(ready: Self.trainer)
        let runup = SystemsConditions(throttle: 0.4, steadyRPM: 1_800)
        run(&s, 5, runup)
        s.set(.magnetos(0), to: 2)
        run(&s, 5, runup)
        #expect((50...150).contains(1_800 - s.engines[0].rpm), "drop \(1_800 - s.engines[0].rpm)")
        s.set(.magnetos(0), to: 0)
        run(&s, 5, runup)
        #expect(!s.engines[0].running && s.engines[0].rpm < 20)
    }

    @Test func selectorOffStarvesTheEngineAfterSeconds() {
        var s = AircraftSystems(ready: Self.trainer)
        s.set(.fuelSelector(0), to: 0)
        run(&s, 5)
        #expect(s.engines[0].running && s.cautions.contains("No fuel supply"))
        run(&s, 6)
        #expect(!s.engines[0].running)
    }

    @Test func windmillingEngineRestartsInFlightWithoutTheStarter() {
        var s = AircraftSystems(ready: Self.trainer)
        s.set(.mixture(0), to: 0)
        run(&s, 5, Self.cruise)
        #expect(!s.engines[0].running && s.engines[0].rpm > 500)
        s.set(.mixture(0), to: 1)
        run(&s, 5, Self.cruise)
        #expect(s.engines[0].running && s.failureMask == 0)
    }

    @Test func leaningIsNeededLessInThinAir() {
        var low = AircraftSystems(ready: Self.trainer), high = low
        low.set(.mixture(0), to: 0.5); high.set(.mixture(0), to: 0.5)
        run(&low, 2, Self.cruise)
        var thin = Self.cruise
        thin.densityRatio = 0.7
        run(&high, 2, thin)
        #expect(low.enginePower[0] < 0.3 && high.enginePower[0] == 1)
    }

    @Test func batteryMasterTakesTheAlternatorAndTheEngineKeepsRunning() {
        var s = AircraftSystems(ready: Self.trainer)
        run(&s, 1)
        s.set(.battery, to: 0)
        run(&s, 5)
        #expect(!s.engines[0].generator && !s.isPowered && s.volts == 0)
        #expect(s.engines[0].running)
        s.set(.generator(0), to: 1)
        #expect(!s.engines[0].generator)       // the alternator cannot come on without the battery
    }

    @Test func batteryRunsDownWithoutTheAlternator() {
        var s = AircraftSystems(ready: Self.trainer)
        s.set(.generator(0), to: 0)
        run(&s, 60)
        #expect(s.volts < 25.5 && s.amps < -10 && s.cautions.contains("Running on battery"))
        run(&s, 3 * 3_600)
        #expect(!s.isPowered && s.engines[0].running)
    }

    @Test func fuelBurnsFromTheSelectedTank() {
        var s = AircraftSystems(ready: Self.trainer)
        s.set(.fuelSelector(0), to: 1)
        run(&s, 1_800, Self.cruise)
        #expect(s.tanks[0] < s.layout.tankCapacity - 3 && s.tanks[1] == s.layout.tankCapacity)
        #expect((6...11).contains(s.fuelFlow))
    }

    @Test func iceBlocksThePitotUnlessHeated() {
        var cold = AircraftSystems(ready: Self.trainer), heated = cold
        heated.set(.pitotHeat, to: 1)
        let icing = SystemsConditions(throttle: 0.7, steadyRPM: 2_300, trueAirspeed: 50, temperatureC: -5, liquidWater: 0.25)
        run(&cold, 240, icing); run(&heated, 240, icing)
        #expect(cold.pitotBlocked && cold.staticBlocked && !heated.pitotBlocked)
        cold.set(.alternateStatic, to: 1)
        #expect(!cold.staticBlocked)
        cold.set(.pitotHeat, to: 1)
        run(&cold, 25, icing)
        #expect(!cold.pitotBlocked)
    }

    @Test func carburettorIceCostsPowerAndHeatClearsIt() {
        var s = AircraftSystems(ready: Self.trainer)
        let damp = SystemsConditions(throttle: 0.2, steadyRPM: 1_500, trueAirspeed: 40, temperatureC: 10, liquidWater: 0.2)
        run(&s, 100, damp)
        #expect(s.engines[0].intakeIce > 0.4 && s.enginePower[0] < 0.75)
        s.set(.intakeHeat(0), to: 1)
        run(&s, 25, damp)
        #expect(s.engines[0].intakeIce == 0)
        s.set(.intakeHeat(0), to: 0)
        run(&s, 1, damp)
        #expect(s.enginePower[0] > 0.95)
    }

    @Test func twinEnginesAreIndependent() {
        var s = AircraftSystems(ready: AircraftSystemsLayout(config: .sf3Twin))
        s.set(.mixture(1), to: 0)
        run(&s, 3, Self.cruise)
        #expect(s.failureMask == 2 && s.featherMask == 0 && s.engines[1].rpm > 300)
        #expect(s.generatorOnline && s.cautions.first == "Left engine stopped")
        s.set(.propeller(1), to: 0)
        run(&s, 10, Self.cruise)
        #expect(s.featherMask == 2 && s.engines[1].rpm < 5)
        // Crossfeed: the right engine burns the left tank's fuel.
        s.set(.fuelSelector(0), to: 2)
        let left = s.tanks[0], right = s.tanks[1]
        run(&s, 60, Self.cruise)
        #expect(s.tanks[0] < left && s.tanks[1] == right)
        s.set(.throttleShare(0), to: 0.5)
        run(&s, 1, Self.cruise)
        #expect(s.enginePower[0] == 0.5)
    }

    @Test func airlinerNeedsItsAPUToStart() {
        var s = AircraftSystems(coldAndDark: AircraftSystemsLayout(config: .sfNarrowbody))
        s.set(.battery, to: 1); s.set(.fuelPump(1), to: 1); s.set(.starter(1), to: 1)
        run(&s, 20)
        #expect(s.engines[1].rpm == 0)
        s.set(.apu, to: 1); s.set(.bleedAir, to: 1)
        run(&s, 45)
        #expect(s.engines[1].rpm > 20 && !s.engines[1].running)     // turning, and waiting for the fuel lever
        s.set(.fuelLever(1), to: 1)
        run(&s, 40)
        #expect(s.engines[1].upToSpeed && !s.engines[1].starter && s.failureMask == 1)
    }

    @Test func gearLeverAndEmergencyRelease() {
        var s = AircraftSystems(ready: AircraftSystemsLayout(config: .sf2Cruiser))
        #expect(s.gearCommandDown(onGround: false) == nil)
        s.set(.gear, to: 1)
        #expect(s.gearCommandDown(onGround: false) == false && s.gearCommandDown(onGround: true) == true)
        s.set(.battery, to: 0)
        #expect(!s.gearCanMove && s.cautions.contains("Landing gear has no power"))
        s.set(.emergencyGear, to: 1)
        #expect(s.gearCanMove && s.gearCommandDown(onGround: false) == true)
    }

    @Test func cabinHoldsPressureUntilItIsSwitchedOff() {
        var s = AircraftSystems(ready: AircraftSystemsLayout(config: .sfExecutive))
        var c = Self.cruise
        c.altitudeFt = 35_000
        s.settle(altitudeFt: 35_000)
        run(&s, 60, c)
        #expect(s.cabinAltitudeFt < 8_000)
        s.set(.cabinPressure, to: 0)
        run(&s, 300, c)
        #expect(s.cautions.contains("Cabin altitude high"))
    }

    @Test func panelShowsOnlyFittedSystemsAndEveryControlMoves() {
        func ids(_ c: AircraftConfig) -> [SystemControlID] { AircraftSystems(ready: .init(config: c)).panel.flatMap(\.controls).map(\.id) }
        #expect(!ids(.sf1Trainer).contains(.gear) && ids(.sf1Trainer).contains(.intakeHeat(0)) && !ids(.sf1Trainer).contains(.apu))
        #expect(ids(.sf2Cruiser).contains(.gear) && ids(.sf2Cruiser).contains(.propeller(0)) && !ids(.sf2Cruiser).contains(.intakeHeat(0)))
        #expect(ids(.sf9Fighter).contains(.speedbrake) && !ids(.sf9Fighter).contains(.magnetos(0)))
        for config in AircraftConfig.catalog {
            var s = AircraftSystems(ready: .init(config: config))
            let controls = s.panel.flatMap(\.controls)
            #expect(Set(controls.map(\.id)).count == controls.count)
            for control in controls {
                if case .hold = control.kind { continue }             // a running engine ignores its starter
                if case .starter = control.id { continue }
                let before = s.value(control.id)
                s.set(control.id, to: before == 0 ? 1 : 0)
                #expect(s.value(control.id) != before, "\(config.name) \(control.title)")
                s.set(control.id, to: before)
            }
        }
    }

    @Test func pulledBreakerTakesOnlyItsOwnCircuit() {
        var s = AircraftSystems(ready: Self.trainer)
        s.set(.breaker(.avionics), to: 0)
        #expect(!s.avionicsPowered && s.flapsAvailable && s.cautions == ["Circuit breaker out"])
        s.set(.breaker(.avionics), to: 1)
        s.set(.breaker(.alternatorField), to: 0)
        run(&s, 2)
        #expect(s.avionicsPowered && !s.generatorOnline && s.amps < 0)
        s.set(.battery, to: 0)
        #expect(!s.isPowered(.flaps))
    }

    @Test func outsideEngineModelDrivesTheRest() {
        var layout = AircraftSystemsLayout(config: .sf3Twin)
        layout.externalPowerplant = true
        layout.vacuumPumps = true
        layout.combustionHeater = true
        layout.systemVolts = 14
        var s = AircraftSystems(coldAndDark: layout)
        for (id, v) in [(SystemControlID.battery, 1.0), (.fuelSelector(1), 1), (.fuelPump(1), 1), (.mixture(1), 1), (.magnetos(1), 3), (.starter(1), 1)] {
            s.set(id, to: v)
        }
        run(&s, 2)
        #expect(s.starterTurning(1) && !s.starterTurning(0) && s.canFire(1, Self.idle) && !s.canFire(0, Self.idle))
        #expect(!s.engines[1].running)               // the systems do not start it themselves
        for _ in 0..<600 {
            s.report(engine: 1, rpm: 2_300, running: true, oilPressurePSI: 70, oilTemperatureF: 170, headTemperatureF: 340, fuelFlowGPH: 9)
            s.update(Self.idle, dt: 1.0 / 60)
        }
        s.set(.generator(1), to: 1)
        run(&s, 1)
        #expect(s.failureMask == 1 && s.volts == 14 && s.suction > 4.5 && s.fuelFlow == 9 && !s.engines[1].starter)
        #expect(s.engines[1].rpm == 2_300 && s.engines[1].oilPressure == 70 && s.tanks[0] < layout.tankCapacity)
        #expect(s.panel.contains { $0.title == "Cabin" })
    }

    @Test func badNumbersAreIgnored() {
        var s = AircraftSystems(ready: Self.trainer)
        s.set(.mixture(0), to: .nan); s.set(.battery, to: .infinity); s.set(.starter(5), to: 1); s.set(.fuelSelector(0), to: 1e300)
        let bad = SystemsConditions(throttle: .nan, steadyRPM: .infinity, trueAirspeed: .nan, densityRatio: 0, temperatureC: .nan, altitudeFt: .nan, liquidWater: .nan)
        s.update(bad, dt: .nan); s.update(bad, dt: 1); s.update(bad, dt: -1)
        #expect(s.engines[0].rpm.isFinite && s.volts.isFinite && s.engines[0].mixture == 1)
    }

    @Test func startShareRisesFromSilenceToIdleThenEnds() {
        for config in Self.selfContained {
            let layout = AircraftSystemsLayout(config: config)
            var s = AircraftSystems(coldAndDark: layout)
            #expect(s.engineStartShare == 0 && AircraftSystems(ready: layout).engineStartShare == nil)
            var turning = false, time = 0.0
            while let next = s.nextStep, time < 300 {
                #expect(s.panel.contains { $0.controls.contains { $0.id == next.control } }, "\(config.name): \(next.text)")
                if let share = s.engineStartShare, share > 0, share < 1 { turning = true }
                _ = followSteps(&s, limit: 0.5)
                time += 0.5
            }
            #expect(turning && s.engineStartShare == nil, "\(config.name)")
        }
    }
}

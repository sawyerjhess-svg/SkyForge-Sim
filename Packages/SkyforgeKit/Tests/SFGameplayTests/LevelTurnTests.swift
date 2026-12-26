import Testing
import Foundation
import SFMath
import SFFlightModel
import SFQuickFlight
@testable import SFGameplay

private func rollOut(_ heading: Double) -> LevelHold {
    LevelHold(up: 900, altitudeTolerance: 61, headingOffsetDeg: heading, headingToleranceDeg: 10, airspeed: 46, airspeedTolerance: 5, hold: 4)
}

@Suite struct LevelTurnTests {
    private func advice(turned: Double, bankDeg: Double, up: Double = 900, speed: Double = 46,
                        turn: LevelTurn = LevelTurn(degrees: 90, bankDeg: 20, rollOut: rollOut(90))) -> String {
        var s = airborne(up: up, t: 0)
        let start = turn.rollOut.headingOffsetDeg - turn.degrees
        s.heading = (start + turned) * .pi / 180
        s.indicatedAirspeed = speed
        let level = LevelFlightCheck(limits: turn.rollOut, sample: s, frame: testFrame)
        return LevelTurnCheck(turn: turn, level: level, turned: turned, bank: bankDeg * .pi / 180).advice
    }

    @Test func adviceFollowsTheTurnFromRollInToRollOut() {
        #expect(advice(turned: 0, bankDeg: 0) == "Bank right to 20° and turn to 090°.")
        #expect(advice(turned: 30, bankDeg: 21) == "Hold 20° of bank. Start levelling the wings at 080°.")
        #expect(advice(turned: 30, bankDeg: 35) == "Too steep. Ease the bank back to 20°.")
        #expect(advice(turned: 81, bankDeg: 20) == "Level the wings now, on heading 090°.")
        #expect(advice(turned: 90, bankDeg: 1) == "Hold it there: 2990 ft, heading 090°.")
        #expect(advice(turned: 105, bankDeg: 0) == "Bank left to 20° and turn to 090°.")
        #expect(advice(turned: 40, bankDeg: 20, up: 860) == "Climb 130 ft to 2990 ft.")
        #expect(advice(turned: 40, bankDeg: 20, speed: 35).hasPrefix("Too slow."))
        let left = LevelTurn(degrees: -180, bankDeg: 30, rollOut: rollOut(0))
        #expect(advice(turned: 0, bankDeg: 0, turn: left) == "Bank left to 30° and turn to 360°.")
        #expect(advice(turned: -100, bankDeg: -30, turn: left) == "Hold 30° of bank. Start levelling the wings at 015°.")
    }

    /// Flies a heading history through the mission and returns the runtime.
    private func run(_ turn: LevelTurn, rate: Double, seconds: Double, thenLevel: Double, up: Double = 900) -> MissionRuntime {
        var rt = MissionRuntime(mission: oneObjectiveMission(.levelTurn(turn)), frame: testFrame, aircraftID: "x")
        var heading = turn.rollOut.headingOffsetDeg - turn.degrees
        for i in 0..<Int((seconds + thenLevel) * 10) {
            let turning = Double(i) < seconds * 10
            var s = airborne(up: up, t: Double(i) / 10)
            s.heading = heading * .pi / 180
            s.indicatedAirspeed = 46
            s.bank = turning ? (rate > 0 ? 0.35 : -0.35) : 0
            rt.update(sample: s, targets: [])
            if turning { heading += rate / 10 }
        }
        return rt
    }

    @Test func aTurnCountsOnlyTheRightWayRound() {
        let right = LevelTurn(degrees: 90, bankDeg: 20, rollOut: rollOut(90))
        #expect(run(right, rate: 5, seconds: 18, thenLevel: 6).status == .succeeded)
        // The long way round ends on the same heading but is not the turn that was asked for.
        let wrongWay = run(right, rate: -5, seconds: 54, thenLevel: 6)
        #expect(wrongWay.status == .inProgress && wrongWay.progress == 0)
        // Half a circle, and a full one, which starts and ends on the same heading.
        #expect(run(LevelTurn(degrees: -180, bankDeg: 30, rollOut: rollOut(0)), rate: -5, seconds: 36, thenLevel: 6).status == .succeeded)
        let circle = LevelTurn(degrees: 360, bankDeg: 30, rollOut: rollOut(0))
        #expect(run(circle, rate: 5, seconds: 10, thenLevel: 6).status == .inProgress)
        #expect(run(circle, rate: 5, seconds: 72, thenLevel: 6).status == .succeeded)
    }

    @Test func theNewHeadingIsHeldWithTheWingsLevelAndAtTheRightHeight() {
        let right = LevelTurn(degrees: 90, bankDeg: 20, rollOut: rollOut(90))
        #expect(run(right, rate: 5, seconds: 18, thenLevel: 0).status == .inProgress)
        #expect(run(right, rate: 5, seconds: 18, thenLevel: 30, up: 800).status == .inProgress)
    }

    @Test func impossibleTurnsAreRejected() {
        for turn in [LevelTurn(degrees: 5, bankDeg: 20, rollOut: rollOut(5)), LevelTurn(degrees: 90, bankDeg: 80, rollOut: rollOut(90))] {
            #expect(!oneObjectiveMission(.levelTurn(turn)).validationProblems.isEmpty)
        }
    }

    // MARK: The real flight

    /// Follows the written flight steps in the lesson aircraft, doing what the instructor's line says, with the power from
    /// the steps and no rudder. `rollIn` and `steady` are the ball's position, positive toward the inside of the turn.
    private func flyLesson() -> (flight: LessonFlight, lowest: Double, highest: Double, slowest: Double, fastest: Double,
                                 rollIn: [Double], steady: [Double]) {
        let mission = MissionCatalog.levelTurns
        var f = LessonFlight(world: QuickFlightWorld(), mission: mission)
        // The needle takes a few seconds to come up from zero when a flight opens in the air.
        while f.session.time < 4 { f.step(course: 0, up: 900, throttle: 0.58) }
        var lowest = Double.infinity, highest = 0.0, slowest = Double.infinity, fastest = 0.0
        var rollIn: [Double] = [], steady: [Double] = [], turnStart = 0.0
        while !f.isFinished && f.session.time < 600 {
            var course = 0.0, bank: Double?, throttle = 0.58
            if case .levelTurn(let turn)? = f.director.runtime?.currentObjective?.kind {
                course = turn.rollOut.headingOffsetDeg * .pi / 180
                let words = f.director.runtime?.coaching ?? ""
                if words.hasPrefix("Bank") || words.contains("° of bank") {
                    bank = turn.degrees > 0 ? turn.bankDeg : -turn.bankDeg
                    throttle = turn.bankDeg == 20 ? 0.61 : 0.65
                    let inside = f.session.data.slipBall * (turn.degrees > 0 ? 1 : -1), t = f.session.time - turnStart
                    if t < 2 { rollIn.append(inside) } else if t > 6 { steady.append(inside) }
                } else { turnStart = f.session.time }
            }
            f.step(course: course, up: 900, throttle: throttle, bank: bank)
            lowest = min(lowest, f.local.up); highest = max(highest, f.local.up)
            slowest = min(slowest, f.knots); fastest = max(fastest, f.knots)
        }
        return (f, lowest, highest, slowest, fastest, rollIn, steady)
    }

    @Test func followingTheWrittenStepsPassesTheLesson() throws {
        let f = flyLesson()
        let result = try #require(f.flight.result)
        #expect(result.success, "\(result.failureReason ?? "")")
        #expect(result.medal == .gold && result.elapsed < 240, "\(result.medal) in \(result.elapsed) s")
        // The power in the steps holds the height and speed all the way round.
        #expect(f.lowest > 885 && f.highest < 915 && f.slowest > 86 && f.fastest < 94,
                "\(f.lowest) to \(f.highest) m, \(f.slowest) to \(f.fastest) kt")
        // The steps say the ball slides to the inside while rolling in, then settles near the middle.
        #expect(f.rollIn.max()! > 0.05 && f.rollIn.max()! < 0.4, "\(f.rollIn.max()!)")
        #expect(f.steady.allSatisfy { abs($0) < 0.06 }, "\(f.steady.min()!) to \(f.steady.max()!)")
    }
}

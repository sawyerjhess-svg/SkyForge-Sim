import Testing
import Foundation
import SFMath
import SFFlightModel
import SFQuickFlight
@testable import SFGameplay

private let limits = LevelHold(up: 900, altitudeTolerance: 61, headingToleranceDeg: 20, airspeed: 46, airspeedTolerance: 5, hold: 10)

@Suite struct GroundSchoolTests {
    @Test func everyGroundLessonIsSoundAndUsed() {
        #expect(Set(GroundSchool.lessons.map(\.id)).count == GroundSchool.lessons.count)
        for lesson in GroundSchool.lessons {
            #expect(!lesson.sections.isEmpty && !lesson.references.isEmpty && !lesson.flightSteps.isEmpty, "\(lesson.id)")
            #expect((1...lesson.quiz.count).contains(lesson.passMark), "\(lesson.id)")
            #expect(Set(lesson.quiz.map(\.id)).count == lesson.quiz.count, "\(lesson.id)")
            for q in lesson.quiz {
                #expect(q.choices.indices.contains(q.answer) && Set(q.choices).count == q.choices.count, "\(q.id)")
                #expect(!q.explanation.isEmpty, "\(q.id)")
            }
            for s in lesson.sections { #expect(!s.source.isEmpty, "\(s.id) cites nothing") }
            for r in lesson.references { #expect(r.url.hasPrefix("https://"), "\(r.title)") }
            #expect(FlightSchoolCurriculum.lessons.contains { $0.groundLessonID == lesson.id }, "\(lesson.id) is not in the course")
        }
        for lesson in FlightSchoolCurriculum.lessons where lesson.groundLessonID != nil {
            #expect(lesson.groundLesson != nil, "\(lesson.id) names a missing ground lesson")
        }
    }

    @Test func quizCountsOnlyTheFirstAnswerAndNeedsOneToMoveOn() {
        let lesson = GroundLesson.fourForces
        var quiz = QuizAttempt(lesson: lesson)
        quiz.next()
        #expect(quiz.index == 0)
        let right = lesson.quiz[0].answer
        quiz.choose((right + 1) % lesson.quiz[0].choices.count)
        quiz.choose(right)
        #expect(quiz.correct == 0)
        quiz.next()
        for q in lesson.quiz.dropFirst() { quiz.choose(q.answer); quiz.next() }
        #expect(quiz.isFinished && quiz.correct == lesson.quiz.count - 1 && quiz.passed)
    }

    @Test func aQuizLeftPartWayPicksUpAtTheNextQuestion() throws {
        let lesson = GroundLesson.fourForces
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ground-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = FlightSchoolStore(url: url)
        var quiz = QuizAttempt(lesson: lesson)
        for q in lesson.quiz.prefix(2) { quiz.choose(q.answer); try store.saveQuiz(quiz); quiz.next() }
        // Closed and opened again, on another day.
        quiz = store.load().quizAttempt(lesson)
        #expect(quiz.index == 2 && quiz.correct == 2 && quiz.currentAnswer == nil)
        for q in lesson.quiz.dropFirst(2) { quiz.choose(q.answer); try store.saveQuiz(quiz); quiz.next() }
        #expect(quiz.passed)
        let saved = store.load()
        #expect(saved.hasPassedQuiz(lesson) && saved.quizAnswers.isEmpty && saved.quizAttempt(lesson).index == 0)
        #expect(QuizAttempt(lesson: lesson, answers: [0, 99]).answers.isEmpty)
    }

    @Test func theFlightOpensOnlyAfterTheQuiz() throws {
        var progress = FlightSchoolProgress()
        progress.completedLessonIDs = ["fs-discovery"]
        let lesson = try #require(FlightSchoolCurriculum.lesson(id: "fs-straight-level"))
        let ground = try #require(lesson.groundLesson)
        #expect(progress.isUnlocked(lesson) && !progress.isReadyToFly(lesson))
        progress.recordQuiz(ground, correct: ground.passMark - 1)
        #expect(!progress.isReadyToFly(lesson))
        progress.recordQuiz(ground, correct: 99)
        progress.recordQuiz(ground, correct: 0)
        #expect(progress.isReadyToFly(lesson) && progress.bestQuizScores[ground.id] == ground.quiz.count)
    }

    @Test func aPilotWhoWasAlreadyPastTheNewLessonKeepsFlownLessonsOpen() throws {
        let json = #"{"completedLessonIDs":["fs-discovery","fs-circuit"],"bestQuizScores":{"bogus":3}}"#
        let progress = try JSONDecoder().decode(FlightSchoolProgress.self, from: Data(json.utf8))
        #expect(progress.bestQuizScores.isEmpty)
        #expect(progress.isUnlocked(FlightSchoolCurriculum.lesson(id: "fs-circuit")!))
        #expect(progress.nextLesson?.id == "fs-straight-level")
        #expect(!progress.isUnlocked(FlightSchoolCurriculum.lesson(id: "fs-crosswind")!))
    }

    // MARK: Judging level flight

    private func advice(up: Double = 900, headingDeg: Double = 0, speed: Double = 46) -> String {
        var s = airborne(up: up, t: 0)
        s.heading = headingDeg * .pi / 180
        s.calibratedAirspeed = speed
        return LevelFlightCheck(limits: limits, sample: s, frame: testFrame).advice
    }

    @Test func adviceNamesTheOneThingToFix() {
        #expect(advice() == "Hold it there: 2990 ft, heading 360°.")
        #expect(advice(up: 800) == "Climb 330 ft to 2990 ft.")
        #expect(advice(up: 1_000) == "Descend 330 ft to 2990 ft.")
        #expect(advice(headingDeg: -30) == "Turn right 30° to 360°.")
        #expect(advice(headingDeg: 330) == "Turn right 30° to 360°.")
        #expect(advice(headingDeg: 30) == "Turn left 30° to 360°.")
        #expect(advice(speed: 60) == "Too fast. Ease the power back.")
        #expect(advice(up: 700, speed: 35).hasPrefix("Too slow."))
    }

    @Test func holdTimerRunsBackOutsideTheLimits() {
        var rt = MissionRuntime(mission: oneObjectiveMission(.holdLevel(limits)), frame: testFrame, aircraftID: "x")
        var t = 0.0
        func fly(_ seconds: Int, up: Double) {
            for _ in 0..<(seconds * 10) {
                rt.update(sample: airborne(up: up, velocity: SIMD3(46, 0, 0), t: t), targets: [])
                t += 0.1
            }
        }
        fly(6, up: 900)
        #expect(abs(rt.progress - 0.6) < 0.03)
        fly(2, up: 700)
        #expect(abs(rt.progress - 0.2) < 0.03 && rt.coaching?.hasPrefix("Climb") == true)
        fly(9, up: 900)
        #expect(rt.status == .succeeded && rt.coaching == nil)
    }

    // MARK: The real flight

    /// The default airport's real heights. Imagery and trees are tiny because the flight does not need them.
    private static func defaultAirport() async throws -> RealWorldRegion {
        let p = RealWorldDetail.phone
        let detail = RealWorldDetail(nearHalf: p.nearHalf, nearStep: p.nearStep, midHalf: p.midHalf, midStep: p.midStep,
                                     farHalf: p.farHalf, farStep: p.farStep, imageryNearSize: 64, imageryFarSize: 64,
                                     treeRadius: 100, maxTrees: 10)
        let ident = Showcase.defaultAirport.ident
        return try await RealWorldRegion.load(airport: ident, detail: detail,
                                              transport: Showcase.transport(for: ident, fallback: nil), cache: nil)
    }

    /// Follows the written flight steps over the real terrain at the default airport. `idleSeconds` leaves the power at
    /// idle first, as the on-screen lever does until the pilot moves it.
    private func flyLesson(idleSeconds: Double) async throws -> (session: GameplaySession, minHeight: Double) {
        let region = try await Self.defaultAirport()
        var s = GameplaySession(world: region, aircraft: AircraftCatalog.sf1Trainer, mission: MissionCatalog.straightAndLevel)
        let target = s.frame.elevation + 900
        var minHeight = Double.infinity
        while !s.isFinished && s.time < 600 {
            let e = s.state.attitude.euler
            let knots = s.trueAirspeed * 0.955 / 0.514_444     // calibrated airspeed near 3,000 ft
            var dh = s.frame.heading - e.yaw
            dh = atan2(sin(dh), cos(dh))
            let bank = max(-0.3, min(0.3, dh))
            let pitch = max(-0.1, min(0.17, 0.05 + (target - s.state.altitude) * 0.003 + s.state.velocityNED.z * 0.02))
            var u = ControlInputs()
            u.aileron = max(-1, min(1, (bank - e.roll) * 2 - s.state.bodyRates.x * 0.3))
            u.elevator = max(-1, min(1, (pitch - e.pitch) * 3 - s.state.bodyRates.y * 0.5 + 0.05))
            // The power settings from the lesson's flight steps.
            switch s.runtime?.objectiveIndex ?? 0 {
            case 1: u.throttle = knots > 74 ? 0.45 : 0.52
            case 2: u.throttle = knots < 86 ? 0.80 : 0.65
            default: u.throttle = s.time < idleSeconds ? 0 : 0.65
            }
            s.step(PilotControls(flight: u))
            minHeight = min(minHeight, s.heightAGL)
        }
        return (s, minHeight)
    }

    @Test func followingTheWrittenStepsPassesTheLesson() async throws {
        let (s, minHeight) = try await flyLesson(idleSeconds: 0)
        let result = try #require(s.missionResult)
        #expect(result.success, "\(result.failureReason ?? "")")
        print("lesson flight took \(Int(result.elapsed)) s, \(result.medal)")
        #expect(result.elapsed < 210, "took \(result.elapsed) s")
        #expect(minHeight > 500)
    }

    @Test func aLateStartOnThePowerStillPasses() async throws {
        let (s, _) = try await flyLesson(idleSeconds: 8)
        #expect(s.missionResult?.success == true, "\(s.missionResult?.failureReason ?? "unfinished at \(s.time) s")")
    }

    /// The whole time limit, flown straight ahead at the lesson's height, must stay well clear of the hills.
    @Test func theStraightAheadPathClearsTheTerrain() async throws {
        let region = try await Self.defaultAirport()
        let m = MissionCatalog.straightAndLevel
        let f = RunwayFrame(world: region)
        let reach = m.spawn.along + (m.timeLimit ?? 0) * 100 * 0.514_444
        for along in stride(from: m.spawn.along, through: reach, by: 100) {
            for right in stride(from: -2_000.0, through: 2_000, by: 200) {
                let n = f.ned(along: along, right: right, up: 0)
                #expect(m.spawn.up - (region.height(n.y, n.x) - f.elevation) > 300, "along \(along), right \(right)")
            }
        }
    }
}

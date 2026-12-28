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
            #expect(!lesson.sections.isEmpty && !lesson.references.isEmpty, "\(lesson.id)")
            #expect((1...lesson.quiz.count).contains(lesson.passMark), "\(lesson.id)")
            let questions = lesson.quiz + lesson.examQuestions
            #expect(Set(questions.map(\.id)).count == questions.count, "\(lesson.id)")
            #expect(lesson.quiz.count == 5 && lesson.examQuestions.count >= 2, "\(lesson.id)")
            for q in questions {
                #expect(q.choices.count == 3 && q.choices.indices.contains(q.answer) && Set(q.choices).count == q.choices.count, "\(q.id)")
                #expect(!q.explanation.isEmpty, "\(q.id)")
            }
            for s in lesson.sections { #expect(!s.source.isEmpty, "\(s.id) cites nothing") }
            #expect(Set(lesson.sections.map(\.id)).count == lesson.sections.count, "\(lesson.id)")
            for r in lesson.references { #expect(r.url.hasPrefix("https://"), "\(r.title)") }
            #expect(FlightSchoolCurriculum.lessons.contains { $0.groundLessonID == lesson.id }, "\(lesson.id) is not in the course")
        }
        for lesson in FlightSchoolCurriculum.lessons where lesson.groundLessonID != nil {
            #expect(lesson.groundLesson != nil, "\(lesson.id) names a missing ground lesson")
            #expect(lesson.groundLesson?.flightSteps.isEmpty == (lesson.missionID == nil), "\(lesson.id) describes its flight only when it has one")
        }
    }

    /// A pilot who always picks the same place must not do better than chance, and no question is asked twice.
    @Test func theAnswersAreSpreadOut() {
        let all = GroundSchool.lessons.flatMap { $0.quiz + $0.examQuestions }
        for place in 0..<3 {
            let share = Double(all.filter { $0.answer == place }.count) / Double(all.count)
            #expect((0.28...0.39).contains(share), "place \(place) is right \(share) of the time")
        }
        #expect(Set(all.map(\.prompt)).count == all.count)
        for lesson in GroundSchool.lessons { #expect(Set(lesson.quiz.map(\.answer)).count == 3, "\(lesson.id)") }
    }

    @Test func tablesAndDrawingsAreSound() {
        for lesson in GroundSchool.lessons {
            for section in lesson.sections {
                if let t = section.table {
                    #expect((2...3).contains(t.columns.count) && !t.rows.isEmpty && t.rows.allSatisfy { $0.count == t.columns.count }, "\(lesson.id) \(section.id)")
                }
                guard let d = section.drawing else { continue }
                #expect(!d.label.isEmpty && !d.caption.isEmpty && !d.marks.isEmpty, "\(lesson.id) \(section.id)")
                for m in d.marks {
                    #expect(m.points.allSatisfy { (0...GroundDrawing.width).contains($0.x) && (0...d.height).contains($0.y) }, "\(section.id) \(m)")
                }
            }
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
        s.indicatedAirspeed = speed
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
    static func defaultAirport() async throws -> RealWorldRegion {
        let p = RealWorldDetail.phone
        let detail = RealWorldDetail(nearHalf: p.nearHalf, nearStep: p.nearStep, midHalf: p.midHalf, midStep: p.midStep,
                                     farHalf: p.farHalf, farStep: p.farStep, imageryNearSize: 64, imageryFarSize: 64,
                                     treeRadius: 100, maxTrees: 10)
        let ident = Showcase.defaultAirport.ident
        return try await RealWorldRegion.load(airport: ident, detail: detail,
                                              transport: Showcase.transport(for: ident, fallback: nil), cache: nil)
    }

    /// Follows the written flight steps over the real terrain at the default airport, in the lesson aircraft.
    /// `idleSeconds` leaves the power at idle first, as the on-screen lever does until the pilot moves it.
    private func flyLesson(idleSeconds: Double) async throws -> (flight: LessonFlight, minHeight: Double) {
        var f = LessonFlight(world: try await Self.defaultAirport(), mission: MissionCatalog.straightAndLevel)
        // The needle takes a few seconds to come up from zero when a flight opens in the air.
        while idleSeconds == 0 && f.session.time < 4 { f.step(course: 0, up: 900, throttle: 0.58) }
        if idleSeconds == 0 { #expect(abs(f.knots - 90) < 2, "starts at \(f.knots) knots") }
        var minHeight = Double.infinity
        while !f.isFinished && f.session.time < 600 {
            let throttle: Double
            switch f.director.runtime?.objectiveIndex ?? 0 {
            case 1: throttle = f.knots > 74 ? 0.35 : 0.49
            case 2: throttle = f.knots < 86 ? 0.75 : 0.58
            default: throttle = f.session.time < idleSeconds ? 0 : 0.58
            }
            f.step(course: 0, up: 900, throttle: throttle)
            minHeight = min(minHeight, f.session.heightAboveGround)
        }
        return (f, minHeight)
    }

    @Test func followingTheWrittenStepsPassesTheLesson() async throws {
        let (f, minHeight) = try await flyLesson(idleSeconds: 0)
        let result = try #require(f.result)
        #expect(result.success, "\(result.failureReason ?? "")")
        print("lesson flight took \(Int(result.elapsed)) s, \(result.medal)")
        #expect(result.elapsed < 210, "took \(result.elapsed) s")
        #expect(minHeight > 500)
    }

    @Test func aLateStartOnThePowerStillPasses() async throws {
        let (f, _) = try await flyLesson(idleSeconds: 8)
        #expect(f.result?.success == true, "\(f.result?.failureReason ?? "unfinished at \(f.session.time) s")")
    }

    /// The power and trim the lesson names must hold level flight at the speeds it names, on the 172's own gauge.
    @Test func thePowerAndTrimInTheStepsHoldTheirSpeeds() throws {
        let config = FlightSchoolCurriculum.aircraft.config
        let calibration = try #require(config.airspeedCalibration)
        for (knots, power, trim) in [(90.0, 0.58, 0.08), (70, 0.49, 0.25)] {
            var slow = 25.0, fast = 80.0
            for _ in 0..<40 {
                let v = (slow + fast) / 2
                let level = FlightModel(config: config).trimLevel(trueAirspeed: v, altitude: 947)
                let o = FlightModel(config: config).outputs(level.state, inputs: level.inputs, environment: FlightEnvironment())
                if calibration.indicated(calibratedKt: o.calibratedAirspeed * Conv.msToKnots, flaps: 0) < knots { slow = v } else { fast = v }
            }
            let inputs = FlightModel(config: config).trimLevel(trueAirspeed: slow, altitude: 947).inputs
            #expect(abs(inputs.throttle - power) < 0.015, "\(knots) kt needs \(inputs.throttle)")
            #expect(abs(inputs.elevator / 0.5 - trim) < 0.015, "\(knots) kt needs \(inputs.elevator / 0.5) trim")
        }
    }

    /// The turning flight stays near its start. Drifting several kilometres any way from there must still clear the hills.
    @Test func theLevelTurnsAreaClearsTheTerrain() async throws {
        let region = try await Self.defaultAirport()
        let m = MissionCatalog.levelTurns, f = RunwayFrame(world: region)
        for along in stride(from: m.spawn.along - 5_000, through: m.spawn.along + 8_000, by: 100) {
            for right in stride(from: -5_000.0, through: 6_000, by: 200) {
                let n = f.ned(along: along, right: right, up: 0)
                #expect(m.spawn.up - (region.height(n.y, n.x) - f.elevation) > 300, "along \(along), right \(right)")
            }
        }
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

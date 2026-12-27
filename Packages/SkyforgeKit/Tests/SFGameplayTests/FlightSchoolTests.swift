import Testing
import Foundation
@testable import SFGameplay

private func passingResult(_ m: MissionDefinition) -> MissionResult {
    MissionResult(missionID: m.id, aircraftID: "test", success: true, failureReason: nil, score: m.maxBasePoints,
                  medal: .gold, elapsed: 100, objectivesCompleted: m.objectives.count, breakdown: [:])
}

private func failingResult(_ m: MissionDefinition, reason: String? = "Hard landing") -> MissionResult {
    MissionResult(missionID: m.id, aircraftID: "test", success: false, failureReason: reason, score: 0,
                  medal: .none, elapsed: 50, objectivesCompleted: 0, breakdown: [:])
}

/// Does what a lesson asks for: its quiz, its flight, or the written test.
private func pass(_ lesson: FlightLesson, _ progress: inout FlightSchoolProgress) {
    if let ground = lesson.groundLesson { progress.recordQuiz(ground, correct: ground.quiz.count) }
    if let mission = lesson.mission { progress.record(lesson: lesson, result: passingResult(mission)) }
    if lesson.kind == .writtenTest {
        var test = WrittenTest(seed: 1)
        for i in test.items.indices { test.go(to: i); test.choose(test.current!.answer) }
        progress.finishWrittenTest(test)
    }
}

@Suite struct FlightSchoolTests {
    /// The 26 steps of the Private Pilot course, then the instrument rating.
    @Test func theCourseIsInOrder() {
        let course = FlightSchoolCurriculum.lessons
        let order = CourseUnit.allCases
        let units = course.map { order.firstIndex(of: $0.unit)! }
        #expect(units == units.sorted() && Set(units).count == order.count)
        #expect(course.filter { $0.licence == .privatePilot }.count == 26)
        #expect(course.compactMap(\.groundLessonID) == GroundSchool.lessons.map(\.id))
        #expect(Set(course.filter { $0.licence == .privatePilot }.compactMap(\.missionID)).count == 20, "each flight is used once")
    }

    @Test func aQuizOnlyLessonIsDoneWhenItsQuizIsPassed() throws {
        var progress = FlightSchoolProgress()
        let rules = try #require(FlightSchoolCurriculum.lesson(id: "fs-pilot-rules"))
        let ground = try #require(rules.groundLesson)
        progress.recordQuiz(ground, correct: ground.quiz.count)
        #expect(!progress.isCompleted(rules), "still locked")
        for lesson in FlightSchoolCurriculum.lessons.prefix(while: { $0.id != rules.id }) { pass(lesson, &progress) }
        #expect(progress.nextLesson?.id == rules.id)
        progress.recordQuiz(ground, correct: 0)
        #expect(progress.isCompleted(rules), "an earlier pass counts")
    }

    @Test func theDiscoveryFlightNeedsNoQuiz() {
        let first = FlightSchoolCurriculum.lessons[0]
        #expect(first.groundLesson != nil && FlightSchoolProgress().isReadyToFly(first))
    }

    @Test func everyLessonFliesASoundExistingMission() {
        for lesson in FlightSchoolCurriculum.lessons {
            guard lesson.missionID != nil else {
                #expect(lesson.groundLessonID != nil || lesson.kind == .writtenTest, "\(lesson.id) has nothing to do")
                continue
            }
            #expect(lesson.mission?.validationProblems.isEmpty == true, "\(lesson.id) names a missing or unsound mission")
        }
    }

    @Test func lessonIDsAreUnique() {
        let ids = FlightSchoolCurriculum.lessons.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test func onlyTheFirstLessonIsOpenAtStart() {
        let progress = FlightSchoolProgress()
        let course = FlightSchoolCurriculum.lessons
        #expect(progress.isUnlocked(course[0]))
        #expect(!progress.isUnlocked(course[1]))
        #expect(progress.nextLesson?.id == course[0].id)
    }

    @Test func lockedLessonCannotBeRecorded() {
        var progress = FlightSchoolProgress()
        let lesson = FlightSchoolCurriculum.lessons[1]
        let mission = lesson.mission!
        #expect(progress.record(lesson: lesson, result: passingResult(mission)) == nil)
        #expect(progress.completedLessonIDs.isEmpty)
    }

    @Test func checkrideFailsWithPlainReasons() {
        let lesson = FlightSchoolCurriculum.lessons.first { $0.id == "fs-ppl-checkride" }!
        let mission = lesson.mission!
        let weak = MissionResult(missionID: mission.id, aircraftID: "test", success: true, failureReason: nil, score: 50,
                                 medal: .bronze, elapsed: 100, objectivesCompleted: 1, breakdown: [:])
        let verdict = lesson.verdict(for: weak, mission: mission)
        #expect(!verdict.passed)
        #expect(verdict.reasons.count == 2)
        #expect(verdict.debrief.hasPrefix("Not yet."))
    }

    @Test func ordinaryLessonPassesOnSuccessAlone() {
        let lesson = FlightSchoolCurriculum.lessons[0]
        let mission = lesson.mission!
        #expect(lesson.verdict(for: passingResult(mission), mission: mission).passed)
        let failed = lesson.verdict(for: failingResult(mission), mission: mission)
        #expect(!failed.passed && failed.reasons == ["The flight ended early: Hard landing."])
    }

    @Test func passingTheWholeCourseGrantsBothLicences() {
        var progress = FlightSchoolProgress()
        for lesson in FlightSchoolCurriculum.lessons {
            pass(lesson, &progress)
            #expect(progress.isCompleted(lesson), "\(lesson.id) should pass")
        }
        #expect(progress.holds(.privatePilot))
        #expect(progress.holds(.instrumentRating))
        #expect(progress.nextLesson == nil)
    }

    @Test func failedCheckrideGrantsNothingAndCountsAttempt() {
        var progress = FlightSchoolProgress()
        let course = FlightSchoolCurriculum.lessons
        let checkride = course.first { $0.id == "fs-ppl-checkride" }!
        for lesson in course.prefix(while: { $0.id != checkride.id }) {
            pass(lesson, &progress)
        }
        let mission = checkride.mission!
        let verdict = progress.record(lesson: checkride, result: failingResult(mission))
        #expect(verdict?.passed == false)
        #expect(!progress.holds(.privatePilot))
        #expect(!progress.isCompleted(checkride))
        #expect(progress.checkrideAttempts[checkride.id] == 1)
    }

    @Test func loadDropsUnknownAndDuplicateLessons() throws {
        let json = #"{"completedLessonIDs":["fs-discovery","fs-discovery","bogus"],"licences":["privatePilot","privatePilot"],"checkrideAttempts":{"bogus":4,"fs-ppl-checkride":-2}}"#
        let progress = try JSONDecoder().decode(FlightSchoolProgress.self, from: Data(json.utf8))
        #expect(progress.completedLessonIDs == ["fs-discovery"])
        #expect(progress.licences == [.privatePilot])
        #expect(progress.checkrideAttempts == ["fs-ppl-checkride": 0])
    }

    @Test func progressRoundTrips() throws {
        var progress = FlightSchoolProgress()
        let lesson = FlightSchoolCurriculum.lessons[0]
        progress.record(lesson: lesson, result: passingResult(lesson.mission!))
        let data = try JSONEncoder().encode(progress)
        let back = try JSONDecoder().decode(FlightSchoolProgress.self, from: data)
        #expect(back == progress)
    }
}

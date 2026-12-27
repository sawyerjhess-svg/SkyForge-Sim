import Testing
import Foundation
@testable import SFGameplay

@Suite struct WrittenTestTests {
    private func answered(_ right: Int, seed: UInt64 = 7) -> WrittenTest {
        var test = WrittenTest(seed: seed)
        for i in test.items.indices {
            test.go(to: i)
            let answer = test.current!.answer
            test.choose(i < right ? answer : (answer + 1) % 3)
        }
        return test
    }

    @Test func itHasSixtyDifferentQuestionsFromEveryLesson() {
        for seed: UInt64 in 0..<20 {
            let test = WrittenTest(seed: seed)
            #expect(test.items.count == 60 && test.isSound)
            #expect(Set(test.items.map { "\($0.lessonID)/\($0.questionID)" }).count == 60)
            #expect(Set(test.items.map(\.lessonID)).count == GroundSchool.lessons.count)
        }
        #expect(WrittenTest(seed: 3) == WrittenTest(seed: 3) && WrittenTest(seed: 3) != WrittenTest(seed: 4))
    }

    @Test func seventyPercentPasses() {
        #expect(answered(42).result.passed && answered(42).result.percent == 70)
        #expect(!answered(41).result.passed)
        #expect(!WrittenTest(seed: 1).result.passed && WrittenTest(seed: 1).result.correct == 0)
    }

    @Test func theReviewNamesTheWeakestLessonFirst() {
        let test = answered(40), result = test.result
        #expect(result.review.map(\.wrong).reduce(0, +) == 20 && test.missed.count == 20)
        #expect(result.review.map(\.wrong) == result.review.map(\.wrong).sorted(by: >))
    }

    @Test func answersCanChangeUntilTheTimeIsUp() {
        var test = WrittenTest(seed: 2)
        test.choose(0); test.choose(2); test.choose(9)
        #expect(test.answers[0] == 2 && test.answered == 1 && test.firstOpen == 1)
        test.go(to: 99)
        #expect(test.index == 59)
        test.addTime(-5); test.addTime(.nan); test.addTime(1_000_000)
        test.choose(1)
        #expect(test.timeLeft == 0 && test.answers[59] == nil)
    }

    @Test func aTestLeftPartWayIsKeptAndItsScoreRecorded() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("written-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = FlightSchoolStore(url: url)
        var test = WrittenTest(seed: 5)
        test.choose(1); test.go(to: 1); test.addTime(90)
        try store.saveWrittenTest(test)
        #expect(store.load().writtenTest == test)
        #expect(try store.finishWrittenTest(answered(60)).passed)
        let saved = store.load()
        #expect(saved.writtenTest == nil && saved.writtenTestScores == [100])
        #expect(saved.completedLessonIDs.isEmpty, "a pass counts only once the lessons before it are done")
    }

    @Test func aTestWhoseQuestionsAreGoneIsDropped() throws {
        var progress = FlightSchoolProgress()
        progress.writtenTest = WrittenTest(seed: 5)
        let json = String(decoding: try JSONEncoder().encode(progress), as: UTF8.self).replacingOccurrences(of: "gs-weather\"", with: "gs-gone\"")
        #expect(try JSONDecoder().decode(FlightSchoolProgress.self, from: Data(json.utf8)).writtenTest == nil)
    }
}

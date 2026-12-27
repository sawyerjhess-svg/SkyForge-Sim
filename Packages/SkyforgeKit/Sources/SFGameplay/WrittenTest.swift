// SKYFORGE — Apache-2.0
// The practice written test. It follows the FAA's Private Pilot Airplane test: 60 questions, two hours, 70% to pass, and
// no feedback until the end. The questions are this app's own. The clock counts only time spent on the test, so it can be
// left and picked up later.
import Foundation

/// Where one question lives: the ground lesson and the question's id in its quiz or its extra questions.
public struct WrittenTestItem: Sendable, Codable, Equatable {
    public var lessonID: String
    public var questionID: String

    public var question: QuizQuestion? {
        guard let lesson = GroundSchool.lesson(id: lessonID) else { return nil }
        return (lesson.examQuestions + lesson.quiz).first { $0.id == questionID }
    }
}

public struct WrittenTestResult: Sendable, Equatable {
    public var correct: Int
    public var total: Int
    /// Lessons with a wrong answer, the weakest first, with how many were wrong.
    public var review: [(lessonID: String, wrong: Int)]

    public var percent: Int { total > 0 ? correct * 100 / total : 0 }
    public var passed: Bool { total > 0 && percent >= WrittenTest.passPercent }

    public static func == (a: Self, b: Self) -> Bool {
        a.correct == b.correct && a.total == b.total && a.review.map(\.lessonID) == b.review.map(\.lessonID)
            && a.review.map(\.wrong) == b.review.map(\.wrong)
    }
}

public struct WrittenTest: Sendable, Codable, Equatable {
    public static let questionCount = 60
    public static let passPercent = 70
    /// Two hours, in seconds.
    public static let timeAllowed = 7_200.0

    public private(set) var items: [WrittenTestItem]
    /// Chosen answer per question, nil while it is open.
    public private(set) var answers: [Int?]
    /// Question on screen.
    public private(set) var index = 0
    public private(set) var timeUsed = 0.0

    /// A new test. The same seed gives the same questions.
    public init(seed: UInt64) {
        var random = SplitMix(state: seed)
        // Every lesson gives its share: one question from each in turn, unseen ones first, until there are enough.
        var piles = GroundSchool.lessons.map { lesson in
            (lesson.examQuestions.shuffled(using: &random) + lesson.quiz.shuffled(using: &random))
                .map { WrittenTestItem(lessonID: lesson.id, questionID: $0.id) }
        }
        var picked: [WrittenTestItem] = []
        while picked.count < Self.questionCount, piles.contains(where: { !$0.isEmpty }) {
            for i in piles.indices.shuffled(using: &random) where !piles[i].isEmpty && picked.count < Self.questionCount {
                picked.append(piles[i].removeFirst())
            }
        }
        items = picked.shuffled(using: &random)
        answers = Array(repeating: nil, count: items.count)
    }

    public var isSound: Bool {
        !items.isEmpty && answers.count == items.count && items.indices.contains(index) && timeUsed.isFinite
            && zip(items, answers).allSatisfy { item, answer in
                item.question.map { q in answer.map(q.choices.indices.contains) ?? true } ?? false
            }
    }

    public var current: QuizQuestion? { items.indices.contains(index) ? items[index].question : nil }
    public var answered: Int { answers.filter { $0 != nil }.count }
    public var timeLeft: Double { max(0, Self.timeAllowed - timeUsed) }

    /// Answers the question on screen. It can be changed until the test is handed in.
    public mutating func choose(_ choice: Int) {
        guard let q = current, q.choices.indices.contains(choice), timeLeft > 0 else { return }
        answers[index] = choice
    }

    public mutating func go(to i: Int) { index = min(items.count - 1, max(0, i)) }

    /// The first question without an answer, or nil when all have one.
    public var firstOpen: Int? { answers.firstIndex { $0 == nil } }

    public mutating func addTime(_ seconds: Double) {
        if seconds.isFinite, seconds > 0 { timeUsed = min(Self.timeAllowed, timeUsed + seconds) }
    }

    /// Questions answered wrong or left open, for looking over afterwards.
    public var missed: [(item: WrittenTestItem, answer: Int?)] {
        zip(items, answers).filter { $0.question?.answer != $1 }.map { (item: $0, answer: $1) }
    }

    public var result: WrittenTestResult {
        let wrong = Dictionary(missed.map { ($0.item.lessonID, 1) }, uniquingKeysWith: +)
        let order = GroundSchool.lessons.map(\.id)
        let review = order.filter { wrong[$0] != nil }.map { (lessonID: $0, wrong: wrong[$0]!) }
        return WrittenTestResult(correct: items.count - missed.count, total: items.count,
                                 review: review.enumerated().sorted { ($1.element.wrong, $0.offset) < ($0.element.wrong, $1.offset) }.map(\.element))
    }
}

/// A small repeatable random source, so a test can be made again from its seed.
private struct SplitMix: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

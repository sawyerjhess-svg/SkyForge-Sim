// SKYFORGE — Apache-2.0
// Ground school: short reading and a quiz that go before a flight school lesson. Plain values, so the screens only
// draw them and tests can check them. To add a lesson: write it in its own file like `GroundLesson+FourForces.swift`,
// add it to `GroundSchool.lessons`, and name it in a `FlightLesson.groundLessonID`.
import Foundation

/// A drawing the screens know how to make.
public enum GroundFigure: String, Sendable, Codable, CaseIterable {
    /// Lift, weight, thrust and drag on an aircraft in level flight.
    case fourForces
    /// The same height flown fast (nose low) and slow (nose high).
    case speedAndAngle
    /// Lift in a bank, split into the part that holds the airplane up and the part that turns it.
    case turnForces
    /// Load factor and stall speed at 0, 30, 45 and 60 degrees of bank.
    case bankAndLoad
}

public struct GroundSection: Sendable, Codable, Equatable, Identifiable {
    public var id: String
    public var heading: String
    public var paragraphs: [String]
    /// Short facts to remember, shown as a list.
    public var points: [String]
    public var figure: GroundFigure?
    public var drawing: GroundDrawing?
    public var table: GroundTable?
    /// Where the teaching comes from, such as "Pilot's Handbook, pages 5-1 and 5-2".
    public var source: String

    public init(id: String, heading: String, paragraphs: [String], points: [String] = [], figure: GroundFigure? = nil,
                drawing: GroundDrawing? = nil, table: GroundTable? = nil, source: String) {
        self.id = id; self.heading = heading; self.paragraphs = paragraphs
        self.points = points; self.figure = figure; self.drawing = drawing; self.table = table; self.source = source
    }
}

public struct QuizQuestion: Sendable, Codable, Equatable, Identifiable {
    public var id: String
    public var prompt: String
    public var choices: [String]
    /// Index of the right answer in `choices`.
    public var answer: Int
    /// Shown after answering, right or wrong.
    public var explanation: String

    public init(id: String, prompt: String, choices: [String], answer: Int, explanation: String) {
        self.id = id; self.prompt = prompt; self.choices = choices; self.answer = answer; self.explanation = explanation
    }
}

/// What the matching flight asks for, in the order the pilot does it.
public struct FlightStep: Sendable, Codable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var detail: String

    public init(id: String, title: String, detail: String) {
        self.id = id; self.title = title; self.detail = detail
    }
}

public struct GroundReference: Sendable, Codable, Equatable, Identifiable {
    public var id: String { url }
    public var title: String
    public var url: String

    public init(title: String, url: String) { self.title = title; self.url = url }
}

public struct GroundLesson: Sendable, Codable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var summary: String
    /// Reading time in minutes.
    public var minutes: Int
    public var sections: [GroundSection]
    public var quiz: [QuizQuestion]
    /// Right answers needed to open the flight.
    public var passMark: Int
    /// Empty for a lesson that is reading and a quiz only.
    public var flightSteps: [FlightStep]
    public var references: [GroundReference]
    /// More questions on the same subject, kept for the practice written test so it is not only a repeat of the quizzes.
    public var examQuestions: [QuizQuestion]

    public init(id: String, title: String, summary: String, minutes: Int, sections: [GroundSection], quiz: [QuizQuestion],
                passMark: Int, flightSteps: [FlightStep] = [], references: [GroundReference], examQuestions: [QuizQuestion] = []) {
        self.id = id; self.title = title; self.summary = summary; self.minutes = minutes; self.sections = sections
        self.quiz = quiz; self.passMark = passMark; self.flightSteps = flightSteps; self.references = references
        self.examQuestions = examQuestions
    }
}

public enum GroundSchool {
    /// In course order.
    public static let lessons: [GroundLesson] = [
        .discovery, .fourForces, .levelTurns, .climbsAndDescents, .engineAndSystems, .flightInstruments, .slowFlightAndStalls, .steepTurns,
        .airports, .radioAndTower, .trafficPattern, .crosswinds, .performance, .weightAndBalance, .emergencies,
        .pilotRules, .flightRules, .airspaceAndCharts, .weather, .weatherReports,
        .tripPlanning, .navigationAids, .nightFlying, .decisions,
    ]

    public static func lesson(id: String) -> GroundLesson? { lessons.first { $0.id == id } }
}

/// One try at a lesson's quiz. Each question takes one answer, then shows whether it was right.
public struct QuizAttempt: Sendable, Equatable {
    public let lesson: GroundLesson
    /// Chosen answer per question answered so far, in question order.
    public private(set) var answers: [Int] = []
    public private(set) var index = 0

    /// `answers` picks up a quiz left part way, at the first question not answered. Answers that no longer fit the quiz
    /// start it again.
    public init(lesson: GroundLesson, answers: [Int] = []) {
        self.lesson = lesson
        let fits = answers.count < lesson.quiz.count
            && zip(answers, lesson.quiz).allSatisfy { $1.choices.indices.contains($0) }
        if fits { self.answers = answers; index = answers.count }
    }

    /// The question on screen, or nil when the quiz is finished.
    public var current: QuizQuestion? { index < lesson.quiz.count ? lesson.quiz[index] : nil }
    /// The answer given to the question on screen, or nil while it is still open.
    public var currentAnswer: Int? { index < answers.count ? answers[index] : nil }
    public var isFinished: Bool { current == nil }
    public var correct: Int { zip(answers, lesson.quiz).filter { $0 == $1.answer }.count }
    public var passed: Bool { isFinished && correct >= lesson.passMark }

    /// Answers the question on screen. The first answer counts; later ones are ignored.
    public mutating func choose(_ choice: Int) {
        guard let q = current, currentAnswer == nil, q.choices.indices.contains(choice) else { return }
        answers.append(choice)
    }

    /// Moves on once the question on screen is answered.
    public mutating func next() {
        if currentAnswer != nil { index += 1 }
    }
}

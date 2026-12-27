// SKYFORGE — Apache-2.0
// Flight school: a linear course of lessons that ends in licences. A lesson flies an existing mission
// definition, or is reading and a quiz only. A checkride flies one too, but must meet stricter criteria, and passing it grants the
// licence. Pure and deterministic, so the instructor's verdict can be tested without the simulator.
import Foundation

public enum Licence: String, Sendable, Codable, CaseIterable {
    case privatePilot, instrumentRating

    public var displayName: String {
        switch self {
        case .privatePilot: return "Private Pilot Licence"
        case .instrumentRating: return "Instrument Rating"
        }
    }
}

public enum LessonKind: String, Sendable, Codable {
    case lesson, checkride
    /// The practice written test. See `WrittenTest`.
    case writtenTest
}

/// Parts of the course, in order. The list shows one heading for each.
public enum CourseUnit: String, Sendable, Codable, CaseIterable {
    case control, landing, rules, travel, prove, instrument

    public var title: String {
        switch self {
        case .control: "Learn to control the airplane"
        case .landing: "Take off, land and handle trouble"
        case .rules: "Rules and weather"
        case .travel: "Go somewhere"
        case .prove: "Prove it"
        case .instrument: "Instrument rating"
        }
    }
}

/// Pass standard for a checkride, applied on top of the mission's own success test.
public struct CheckrideCriteria: Sendable, Codable, Equatable {
    /// Lowest score as a fraction of the mission's base points.
    public var minScoreFraction: Double
    /// Every objective must be completed, not just most of them.
    public var requireAllObjectives: Bool
    /// Lowest medal that passes.
    public var minimumMedal: MissionMedal

    public init(minScoreFraction: Double, requireAllObjectives: Bool = true, minimumMedal: MissionMedal = .none) {
        self.minScoreFraction = minScoreFraction
        self.requireAllObjectives = requireAllObjectives
        self.minimumMedal = minimumMedal
    }

    /// Instructor's verdict on a flown mission. Every failed standard adds one reason.
    public func evaluate(_ result: MissionResult, mission: MissionDefinition) -> CheckrideVerdict {
        var reasons: [String] = FlightSchoolCurriculum.failureReasons(result)
        let base = max(1, mission.maxBasePoints)
        let fraction = Double(max(0, result.score)) / Double(base)
        if fraction < minScoreFraction {
            reasons.append("Score \(Int(fraction * 100))% is below the \(Int(minScoreFraction * 100))% standard.")
        }
        if requireAllObjectives && result.objectivesCompleted < mission.objectives.count {
            reasons.append("Only \(result.objectivesCompleted) of \(mission.objectives.count) objectives were completed.")
        }
        if result.medal < minimumMedal {
            reasons.append("The \(minimumMedal.displayName) medal standard was not met.")
        }
        return CheckrideVerdict(passed: reasons.isEmpty, reasons: reasons)
    }
}

/// The instructor's verdict on one flight, with the reasons in plain words.
public struct CheckrideVerdict: Sendable, Codable, Equatable {
    public var passed: Bool
    public var reasons: [String]

    public init(passed: Bool, reasons: [String]) {
        self.passed = passed
        self.reasons = reasons
    }

    /// One line the instructor says after the flight.
    public var debrief: String {
        passed ? "Well flown. That one counts." : "Not yet. " + reasons.joined(separator: " ")
    }
}

public struct FlightLesson: Sendable, Codable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var kind: LessonKind
    public var unit: CourseUnit
    /// Mission flown for this lesson. Must exist in `MissionCatalog`. Nil when the lesson has no flight: then passing its
    /// quiz, or the written test, completes it.
    public var missionID: String?
    /// Licence this lesson counts toward.
    public var licence: Licence
    /// What the instructor says before the flight, one line each.
    public var instructorBriefing: [String]
    /// Pass standard for a checkride. Nil for an ordinary lesson, which passes when the mission succeeds.
    public var criteria: CheckrideCriteria?
    /// Reading and quiz to finish before the flight. Must exist in `GroundSchool`. Nil when the lesson is flying only.
    public var groundLessonID: String?
    /// False when the flight may come before the quiz, as on the Discovery Flight.
    public var quizComesFirst: Bool

    public init(id: String, title: String, unit: CourseUnit, kind: LessonKind = .lesson, missionID: String? = nil, licence: Licence = .privatePilot,
                instructorBriefing: [String], criteria: CheckrideCriteria? = nil, groundLessonID: String? = nil, quizComesFirst: Bool = true) {
        self.id = id
        self.title = title
        self.unit = unit
        self.kind = kind
        self.missionID = missionID
        self.licence = licence
        self.instructorBriefing = instructorBriefing
        self.criteria = criteria
        self.groundLessonID = groundLessonID
        self.quizComesFirst = quizComesFirst
    }

    /// The flight, or nil when there is none.
    public var mission: MissionDefinition? { missionID.flatMap(MissionCatalog.mission(id:)) }
    public var groundLesson: GroundLesson? { groundLessonID.flatMap(GroundSchool.lesson(id:)) }

    /// Verdict for a flown mission. Ordinary lessons pass on mission success alone.
    public func verdict(for result: MissionResult, mission: MissionDefinition) -> CheckrideVerdict {
        if let criteria {
            return criteria.evaluate(result, mission: mission)
        }
        let reasons = FlightSchoolCurriculum.failureReasons(result)
        return CheckrideVerdict(passed: result.success && reasons.isEmpty, reasons: reasons)
    }
}

public enum FlightSchoolCurriculum {
    /// The aircraft every lesson, checkride and the first-flight tutorial is flown in.
    public static let aircraft: PlaneSpec = AircraftCatalog.c172s

    /// Ordered course. A lesson unlocks when every lesson before it is complete.
    public static let lessons: [FlightLesson] = [
        FlightLesson(
            id: "fs-discovery", title: "Discovery Flight", unit: .control, missionID: "first-flight",
            instructorBriefing: ["Welcome aboard the Cessna 172. We take off, climb to 1,500 feet and fly to the marker.",
                                 "Lift the nose at 55 knots, then keep the wings level and climb at about 74."],
            groundLessonID: "gs-discovery", quizComesFirst: false),
        ground("fs-straight-level", "Four Forces, Straight and Level", .control, "straight-and-level", "gs-four-forces",
               "Hold one height and one heading while you change speed."),
        ground("fs-level-turns", "Level Turns", .control, "level-turns", "gs-level-turns",
               "Roll in, hold the bank and the height, and roll out on the heading."),
        ground("fs-climbs-descents", "Climbs and Descents", .control, "climbs-and-descents", "gs-climbs-descents",
               "Pick the nose position for the speed, and start levelling off early."),
        ground("fs-engine", "Engine and Systems", .control, "engine-start", "gs-engine",
               "Open the systems tab and work from top to bottom. Nothing here is a race."),
        ground("fs-instruments", "Flight Instruments", .control, "instrument-basics", "gs-instruments",
               "Keep your eyes moving. No instrument tells the whole story."),
        ground("fs-stalls", "Slow Flight and Stalls", .control, "slow-flight-stalls", "gs-stalls",
               "When it stalls, lower the nose first. Everything else comes after."),
        ground("fs-steep-turns", "Steep Turns and Ground Reference", .control, "steep-turns-rectangle", "gs-steep-turns",
               "In the steep turn, look at the horizon more than the panel."),
        ground("fs-airports", "Airports", .landing, "taxi-practice", "gs-airports", "Taxi no faster than a brisk walk."),
        ground("fs-radio", "Radio and Tower", .landing, "tower-flight", "gs-radio",
               "Listen for your call sign, then read back what matters."),
        ground("fs-circuit", "Traffic Pattern and Landing", .landing, "pattern-landing", "gs-pattern",
               "On final, aim for the three-degree path, not the runway edge."),
        ground("fs-crosswind", "Crosswinds and Go-Arounds", .landing, "crosswind-go-around", "gs-crosswinds",
               "If it does not look right, go around. Nobody ever regretted one."),
        ground("fs-performance", "Performance", .landing, "short-field", "gs-performance", "Pretend there are trees at both ends of the runway."),
        ground("fs-weight", "Weight and Balance", .landing, "light-load", "gs-weight", "Notice how soon it flies and how fast it climbs."),
        ground("fs-emergencies", "Emergencies", .landing, "engine-failure", "gs-emergencies", "Fly the airplane first. Best glide, best field, then checklist."),
        ground("fs-pilot-rules", "Pilot Rules", .rules, nil, "gs-pilot-rules"),
        ground("fs-flight-rules", "Flight Rules", .rules, nil, "gs-flight-rules"),
        ground("fs-airspace", "Airspace and Charts", .rules, "airspace-route", "gs-airspace", "No permission today, so stay outside the lines."),
        ground("fs-weather", "Weather", .rules, nil, "gs-weather"),
        ground("fs-weather-reports", "Weather Reports", .rules, nil, "gs-weather-reports"),
        ground("fs-trip", "Planning a Trip", .travel, "cross-country", "gs-trip", "Heading, time, and a landmark for every leg."),
        ground("fs-navigation", "Navigation Aids and Diversions", .travel, "diversion", "gs-navigation", "Turn toward the new airport first, then work out the details."),
        ground("fs-night", "Night Flying", .travel, "night-pattern", "gs-night", "Trust the instruments on the climb-out. There is no horizon."),
        ground("fs-decisions", "Human Factors and Decisions", .travel, nil, "gs-decisions"),
        FlightLesson(
            id: "fs-written-test", title: "Practice Written Test", unit: .prove, kind: .writtenTest,
            instructorBriefing: ["Sixty questions, two hours, and 70% to pass, like the real one."]),
        FlightLesson(
            id: "fs-ppl-checkride", title: "Private Pilot Checkride", unit: .prove, kind: .checkride, missionID: "private-checkride",
            instructorBriefing: ["This is your checkride. I will name each task and say no more.",
                                 "Finish every task with at least 80% of the points and you pass."],
            criteria: CheckrideCriteria(minScoreFraction: 0.8, requireAllObjectives: true)),
        FlightLesson(
            id: "fs-instrument-approach", title: "Instrument Approach", unit: .instrument, missionID: "ifr-approach",
            licence: .instrumentRating,
            instructorBriefing: ["Fly the glideslope by instruments only. Stay on the centreline.",
                                 "Three seconds out of band is the limit."]),
        FlightLesson(
            id: "fs-ir-checkride", title: "Instrument Rating Checkride", unit: .instrument, kind: .checkride, missionID: "ifr-approach",
            licence: .instrumentRating,
            instructorBriefing: ["Instrument checkride. Hold the approach from start to touchdown."],
            criteria: CheckrideCriteria(minScoreFraction: 0.85, requireAllObjectives: true, minimumMedal: .silver)),
    ]

    /// A lesson with reading and a quiz, and a flight after them when it has one.
    private static func ground(_ id: String, _ title: String, _ unit: CourseUnit, _ mission: String?, _ groundLesson: String,
                               _ tip: String? = nil) -> FlightLesson {
        FlightLesson(id: id, title: title, unit: unit, missionID: mission,
                     instructorBriefing: [mission == nil ? "Read the lesson and pass the quiz." : "Read the lesson and pass the quiz, then fly it."]
                        + (tip.map { [$0] } ?? []),
                     groundLessonID: groundLesson)
    }

    public static func lesson(id: String) -> FlightLesson? { lessons.first { $0.id == id } }

    /// Plain-words reasons a flight did not succeed. Empty when it did.
    static func failureReasons(_ result: MissionResult) -> [String] {
        if result.success { return [] }
        if let why = result.failureReason, !why.isEmpty { return ["The flight ended early: \(why)."] }
        return ["The flight did not meet the mission goals."]
    }
}

/// A pilot's place in the course. Stored as small versioned JSON; unknown lessons are dropped on load.
public struct FlightSchoolProgress: Sendable, Codable, Equatable {
    public static let currentVersion = 1
    public var version = FlightSchoolProgress.currentVersion
    /// Passed lessons and checkrides, in the order they were passed.
    public var completedLessonIDs: [String] = []
    /// Licences granted by passed checkrides, in the order they were granted.
    public var licences: [Licence] = []
    /// Checkride attempts per checkride lesson id.
    public var checkrideAttempts: [String: Int] = [:]
    /// Most quiz answers right in one try, per ground lesson id.
    public var bestQuizScores: [String: Int] = [:]
    /// Answers so far in a quiz left part way, per ground lesson id, so the pilot can stop at any time and pick it up later.
    public var quizAnswers: [String: [Int]] = [:]
    /// The practice written test in progress, or nil.
    public var writtenTest: WrittenTest?
    /// Percent scored on each finished practice written test, oldest first.
    public var writtenTestScores: [Int] = []

    public init() {}

    enum CodingKeys: String, CodingKey { case version, completedLessonIDs, licences, checkrideAttempts, bestQuizScores, quizAnswers, writtenTest, writtenTestScores }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? Self.currentVersion
        completedLessonIDs = try c.decodeIfPresent([String].self, forKey: .completedLessonIDs) ?? []
        licences = try c.decodeIfPresent([Licence].self, forKey: .licences) ?? []
        checkrideAttempts = try c.decodeIfPresent([String: Int].self, forKey: .checkrideAttempts) ?? [:]
        bestQuizScores = try c.decodeIfPresent([String: Int].self, forKey: .bestQuizScores) ?? [:]
        quizAnswers = try c.decodeIfPresent([String: [Int]].self, forKey: .quizAnswers) ?? [:]
        writtenTest = (try? c.decodeIfPresent(WrittenTest.self, forKey: .writtenTest)) ?? nil
        writtenTestScores = try c.decodeIfPresent([Int].self, forKey: .writtenTestScores) ?? []
        sanitize()
    }

    /// Keeps only known lessons, each once, and clamps attempt counts.
    mutating func sanitize() {
        let known = Set(FlightSchoolCurriculum.lessons.map(\.id))
        var seen = Set<String>()
        completedLessonIDs = completedLessonIDs.filter { known.contains($0) && seen.insert($0).inserted }
        var uniqueLicences: [Licence] = []
        for l in licences where !uniqueLicences.contains(l) { uniqueLicences.append(l) }
        licences = uniqueLicences
        checkrideAttempts = checkrideAttempts.filter { known.contains($0.key) }
            .mapValues { min(MissionRecord.limit, max(0, $0)) }
        var scores: [String: Int] = [:]
        for lesson in GroundSchool.lessons {
            if let score = bestQuizScores[lesson.id] { scores[lesson.id] = min(lesson.quiz.count, max(0, score)) }
        }
        bestQuizScores = scores
        quizAnswers = quizAnswers.filter { GroundSchool.lesson(id: $0.key) != nil }
        // A test whose questions have changed since cannot be marked fairly.
        if writtenTest?.isSound == false { writtenTest = nil }
        writtenTestScores = writtenTestScores.suffix(20).map { min(100, max(0, $0)) }
    }

    public func isCompleted(_ lesson: FlightLesson) -> Bool { completedLessonIDs.contains(lesson.id) }

    public func holds(_ licence: Licence) -> Bool { licences.contains(licence) }

    /// A lesson is open when every lesson before it in the course is complete. A passed lesson stays open, so adding a
    /// lesson to the course never locks one the pilot has already flown.
    public func isUnlocked(_ lesson: FlightLesson) -> Bool {
        let course = FlightSchoolCurriculum.lessons
        guard let index = course.firstIndex(where: { $0.id == lesson.id }) else { return false }
        return isCompleted(lesson) || course[..<index].allSatisfy { isCompleted($0) }
    }

    public func hasPassedQuiz(_ lesson: GroundLesson) -> Bool {
        (bestQuizScores[lesson.id] ?? 0) >= lesson.passMark
    }

    /// The flight opens when the lesson is unlocked and its quiz, if it has one, is passed.
    public func isReadyToFly(_ lesson: FlightLesson) -> Bool {
        lesson.missionID != nil && isUnlocked(lesson) && (!lesson.quizComesFirst || (lesson.groundLesson.map(hasPassedQuiz) ?? true))
    }

    /// The quiz as the pilot left it, or a new one.
    public func quizAttempt(_ lesson: GroundLesson) -> QuizAttempt {
        QuizAttempt(lesson: lesson, answers: quizAnswers[lesson.id] ?? [])
    }

    /// Keeps a quiz's place after each answer. A finished one is recorded and its answers dropped.
    public mutating func saveQuiz(_ attempt: QuizAttempt) {
        if attempt.answers.count >= attempt.lesson.quiz.count {
            quizAnswers[attempt.lesson.id] = nil
            recordQuiz(attempt.lesson, correct: attempt.correct)
        } else {
            quizAnswers[attempt.lesson.id] = attempt.answers.isEmpty ? nil : attempt.answers
        }
    }

    /// Records a finished quiz and keeps the best score.
    public mutating func recordQuiz(_ lesson: GroundLesson, correct: Int) {
        let score = min(lesson.quiz.count, max(0, correct))
        bestQuizScores[lesson.id] = max(bestQuizScores[lesson.id] ?? 0, score)
        completeQuizOnlyLessons()
    }

    /// A lesson without a flight is complete once its quiz is passed and it is open.
    private mutating func completeQuizOnlyLessons() {
        for lesson in FlightSchoolCurriculum.lessons where lesson.missionID == nil && !isCompleted(lesson) && isUnlocked(lesson) {
            if let ground = lesson.groundLesson, hasPassedQuiz(ground) { completedLessonIDs.append(lesson.id) }
        }
    }

    /// Marks the written test and clears it, so the next one starts fresh. A pass completes its lesson if that is open.
    @discardableResult
    public mutating func finishWrittenTest(_ test: WrittenTest) -> WrittenTestResult {
        let result = test.result
        writtenTest = nil
        writtenTestScores = (writtenTestScores + [result.percent]).suffix(20)
        for lesson in FlightSchoolCurriculum.lessons where lesson.kind == .writtenTest && result.passed && isUnlocked(lesson) && !isCompleted(lesson) {
            completedLessonIDs.append(lesson.id)
        }
        return result
    }

    /// The first lesson not yet passed, or nil when the course is finished.
    public var nextLesson: FlightLesson? {
        FlightSchoolCurriculum.lessons.first { !isCompleted($0) }
    }

    /// Records a flown lesson. Returns nil when the lesson is locked, its quiz is not passed or its
    /// mission is unknown.
    /// A passed checkride grants its licence. A failed one changes nothing but the attempt count.
    @discardableResult
    public mutating func record(lesson: FlightLesson, result: MissionResult) -> CheckrideVerdict? {
        guard isReadyToFly(lesson), let mission = lesson.mission else { return nil }
        let verdict = lesson.verdict(for: result, mission: mission)
        if lesson.kind == .checkride {
            checkrideAttempts[lesson.id] = min(MissionRecord.limit, (checkrideAttempts[lesson.id] ?? 0) + 1)
        }
        if verdict.passed {
            if !isCompleted(lesson) { completedLessonIDs.append(lesson.id) }
            if lesson.kind == .checkride && !holds(lesson.licence) { licences.append(lesson.licence) }
        }
        return verdict
    }
}

/// Saves the pilot's place in the flight school to Application Support. A missing or unreadable file
/// gives a fresh course, so a bad file never stops the pilot flying.
public struct FlightSchoolStore: Sendable {
    public let url: URL
    public init(url: URL) { self.url = url }

    public static var defaultURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Skyforge", isDirectory: true).appendingPathComponent("flightschool.json")
    }

    /// Largest save file read (bytes); anything bigger is ignored.
    public static let maxFileSize = 1_000_000

    public func load() -> FlightSchoolProgress {
        guard let data = try? Data(contentsOf: url), data.count <= Self.maxFileSize,
              let progress = try? JSONDecoder().decode(FlightSchoolProgress.self, from: data) else {
            return FlightSchoolProgress()
        }
        return progress
    }

    public func save(_ progress: FlightSchoolProgress) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(progress).write(to: url, options: .atomic)
    }

    /// Saves a quiz's place, and its score once every question is answered. Returns the updated course.
    @discardableResult
    public func saveQuiz(_ attempt: QuizAttempt) throws -> FlightSchoolProgress {
        var progress = load()
        progress.saveQuiz(attempt)
        try save(progress)
        return progress
    }

    /// Keeps the written test's place.
    public func saveWrittenTest(_ test: WrittenTest?) throws {
        var progress = load()
        progress.writtenTest = test
        try save(progress)
    }

    @discardableResult
    public func finishWrittenTest(_ test: WrittenTest) throws -> WrittenTestResult {
        var progress = load()
        let result = progress.finishWrittenTest(test)
        try save(progress)
        return result
    }

    /// Records a flown lesson and saves it. Returns the instructor's verdict, or nil when the lesson is locked.
    @discardableResult
    public func recordLesson(_ lesson: FlightLesson, result: MissionResult) throws -> CheckrideVerdict? {
        var progress = load()
        guard let verdict = progress.record(lesson: lesson, result: result) else { return nil }
        try save(progress)
        return verdict
    }
}

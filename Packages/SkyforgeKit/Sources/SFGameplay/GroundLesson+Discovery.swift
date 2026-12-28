// SKYFORGE — Apache-2.0
// Private Pilot step 1. See GroundReferences.swift for the sources.

public extension GroundLesson {
    static let discovery = GroundLesson(
        id: "gs-discovery",
        title: "Discovery Flight",
        summary: "What the controls do, what the course covers, and what it takes to become a private pilot.",
        minutes: 5,
        sections: [
            GroundSection(
                id: "controls", heading: "Three controls, three movements",
                paragraphs: [
                    "An airplane moves in three ways. It rolls when one wing goes down. It pitches when the nose goes up or down. It yaws when the nose swings left or right.",
                    "Each has its own control. The ailerons on the wings roll it. The elevator on the tail pitches it. The rudder yaws it. On a phone, tilt left and right to roll, tilt the top edge to pitch, and use the rudder bar under the throttle to yaw.",
                ],
                points: ["Ailerons roll, elevator pitches, rudder yaws."],
                drawing: .threeAxes,
                source: "Pilot's Handbook, pages 6-2 to 6-8"),
            GroundSection(
                id: "helpers", heading: "Flaps, trim and throttle",
                paragraphs: [
                    "Flaps come down from the back of the wings. They add lift and a lot of drag, so you can fly slower and come down more steeply without speeding up.",
                    "Trim holds the elevator where you need it, so you do not have to. Set the nose where you want it, then trim until it stays there by itself.",
                    "The throttle sets the engine's power. In most of your flying, power decides whether you climb or descend, and the nose position decides your speed.",
                ],
                points: ["Trim away any pressure you are holding."],
                source: "Pilot's Handbook, pages 6-8 to 6-11"),
            GroundSection(
                id: "certificate", heading: "The road to a private pilot certificate",
                paragraphs: [
                    "You learn with an instructor, first together and then alone. Before you fly alone you need a student pilot certificate and a medical certificate, and you must be at least 16.",
                    "For the private pilot certificate you must be at least 17, able to use English, and pass two tests: a written one and a flying one called the checkride. You need at least 40 hours of flight time, including 20 with an instructor and 10 alone. Most people take more.",
                    "Hours in this app do not count toward those 40. What you learn here does carry over.",
                ],
                table: GroundTable(["For the certificate", "At least"], [
                    ["Age", "17"], ["Flight time", "40 hours"], ["With an instructor", "20 hours"], ["Alone (solo)", "10 hours"], ["Written test", "70%"]]),
                source: "14 CFR 61.83, 61.87, 61.103 and 61.109"),
            GroundSection(
                id: "course", heading: "How this course works",
                paragraphs: [
                    "Each lesson has a short reading and a quiz, and most have a flight. Pass the quiz and the flight opens. Pass the flight and the next lesson opens.",
                    "There is no schedule. Do one lesson or five, stop whenever you like, and pick up where you left off.",
                ],
                source: "This course"),
        ],
        quiz: [
            QuizQuestion(
                id: "roll", prompt: "Which control rolls an airplane left or right?",
                choices: ["The rudder", "The ailerons", "The elevator"], answer: 1,
                explanation: "One aileron goes up and the other goes down, so one wing makes more lift than the other and the airplane rolls."),
            QuizQuestion(
                id: "flaps", prompt: "One purpose of flaps is to let the pilot",
                choices: ["make a steeper approach without increasing airspeed", "reduce the drag of the wing", "roll into turns more quickly"], answer: 0,
                explanation: "Flaps add both lift and drag. The extra drag makes the path steeper while the speed stays the same."),
            QuizQuestion(
                id: "age", prompt: "What is the minimum age for a private pilot certificate with an airplane rating?",
                choices: ["16", "18", "17"], answer: 2,
                explanation: "You can fly solo at 16, but the certificate itself takes 17."),
            QuizQuestion(
                id: "hours", prompt: "The rules ask for at least how much flight time for a private pilot certificate in a single-engine airplane?",
                choices: ["40 hours", "30 hours", "60 hours"], answer: 0,
                explanation: "Forty hours, with at least 20 from an instructor and 10 solo. Training at some approved schools can take less."),
            QuizQuestion(
                id: "power", prompt: "You are flying level and want to climb while keeping your speed. You should",
                choices: ["raise the nose only", "add power and raise the nose", "lower the flaps"], answer: 1,
                explanation: "Climbing takes extra power. If you only raise the nose, the airplane slows down."),
        ],
        passMark: 4,
        flightSteps: [
            FlightStep(id: "takeoff", title: "Take off",
                       detail: "You start on the runway. Hold the device comfortably and tap Calibrate. Slide the throttle all the way up and keep straight with the rudder bar. At 55 knots, tilt the nose up gently."),
            FlightStep(id: "climb", title: "Climb to 1,500 feet",
                       detail: "Keep the wings level and hold about 74 knots. That is 1,500 feet above the field, so the altimeter shows about 1,650."),
            FlightStep(id: "marker", title: "Fly to the marker",
                       detail: "The line under the objective tells you which heading to fly and how far it is. Turn gently, and enjoy the view."),
        ],
        references: [.handbook("chapters 1 and 6"), .pilotRules],
        examQuestions: [
            QuizQuestion(
                id: "x-yaw", prompt: "The purpose of the rudder is to control",
                choices: ["pitch", "yaw", "roll"], answer: 1,
                explanation: "The rudder swings the nose left and right, which is yaw."),
            QuizQuestion(
                id: "x-trim", prompt: "Trim tabs are used to",
                choices: ["relieve the pilot of holding constant pressure on the controls", "make the airplane roll faster", "shorten the takeoff run"], answer: 0,
                explanation: "Trim holds the control surface in place so your hands do not have to."),
        ])
}

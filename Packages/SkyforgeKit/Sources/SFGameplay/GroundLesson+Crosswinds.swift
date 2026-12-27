// SKYFORGE — Apache-2.0
// Private Pilot step 12. See GroundReferences.swift for the sources.

public extension GroundLesson {
    static let crosswinds = GroundLesson(
        id: "gs-crosswinds",
        title: "Crosswinds and Go-Arounds",
        summary: "Landing when the wind comes from the side, how much is too much, and the art of giving up early.",
        minutes: 5,
        sections: [
            GroundSection(
                id: "component", heading: "How much of it is crosswind?",
                paragraphs: [
                    "Only part of a slanting wind pushes you sideways. At 30 degrees off the runway, half of it does. At 45 degrees, about seven tenths. At 60 degrees or more, treat it as all of it.",
                    "The 172S handbook lists 15 knots as the strongest crosswind shown in testing. As a new pilot, set yourself a lower limit, such as 5 to 8 knots.",
                ],
                table: GroundTable(["Angle to runway", "Crosswind part", "Of a 20 knot wind"], [["30°", "Half", "10 knots"], ["45°", "7 tenths", "14 knots"], ["60°", "Nearly all", "17 knots"], ["90°", "All", "20 knots"]]),
                source: "Pilot's Handbook, pages 11-25 and 11-26; Cessna 172S handbook"),
            GroundSection(
                id: "methods", heading: "Crab in, wing low to land",
                paragraphs: [
                    "On the way down, point the nose into the wind just enough to track straight along the center line. That is the crab.",
                    "You must not touch down sideways, because it strains the wheels and can swing you off the runway. Just before landing, use the rudder to point the nose straight down the runway, and lower the wing on the wind side to stop the drift. The wheel on that side touches first.",
                ],
                points: ["Rudder keeps the nose straight. The low wing stops the drift."],
                drawing: .crab,
                source: "Airplane Flying Handbook, chapter 9"),
            GroundSection(
                id: "roll", heading: "Keep flying after touchdown",
                paragraphs: [
                    "The wind is still there on the ground. Turn the ailerons more and more into the wind as you slow down. Taking off is the same story backward: start with full aileron into the wind and take it off as you speed up.",
                ],
                points: ["Full aileron into the wind by the end of the roll."],
                source: "Airplane Flying Handbook, chapters 6 and 9"),
            GroundSection(
                id: "go-around", heading: "Go around",
                paragraphs: [
                    "If the approach is not steady by 500 feet, or anything looks wrong, go around. It is a normal maneuver, not a failure.",
                    "Full power first. Stop the descent and level the wings. Take the flaps up to 20 degrees at once, then the rest one step at a time as you climb and speed up. All of them at once could make you sink. The nose will want to rise strongly, because the trim is set for a slow approach, so hold it down.",
                ],
                points: ["Power, pitch, flaps one step at a time."],
                source: "Airplane Flying Handbook, chapter 9; FAA-S-ACS-6C, task IV.N"),
        ],
        quiz: [
            QuizQuestion(
                id: "component-30", prompt: "Runway 18, wind from 210 degrees at 20 knots. The crosswind part is about",
                choices: ["5 knots", "20 knots", "10 knots"], answer: 2,
                explanation: "The wind is 30 degrees off the runway, so about half of it is crosswind."),
            QuizQuestion(
                id: "first-wheel", prompt: "In a crosswind landing with the wind from the right, which wheel should touch first?",
                choices: ["The right main wheel", "The left main wheel", "The nose wheel"], answer: 0,
                explanation: "The right wing is low, into the wind, so the right wheel gets there first."),
            QuizQuestion(
                id: "first-step", prompt: "What is the first thing to do in a go-around?",
                choices: ["Raise all the flaps", "Apply full power", "Turn away from the runway"], answer: 1,
                explanation: "Power stops the descent. Flaps come up in steps after that."),
            QuizQuestion(
                id: "sideways", prompt: "Why must the crab be taken out before touchdown?",
                choices: ["To avoid touching down sideways and straining the landing gear", "To lower the stall speed", "To use less of the runway"], answer: 0,
                explanation: "The airplane should be moving the way its wheels are pointing."),
            QuizQuestion(
                id: "all-flaps", prompt: "In a go-around, raising full flaps to zero all at once could",
                choices: ["overspeed the engine", "make no difference", "make the airplane sink"], answer: 2,
                explanation: "You lose the extra lift in a moment, while slow and close to the ground."),
        ],
        passMark: 4,
        flightSteps: [
            FlightStep(id: "approach", title: "Come down in the crosswind",
                       detail: "You start on final with a 10 knot wind from the right. Point the nose a little right to stay on the center line. Fly 65 knots with about 44% power."),
            FlightStep(id: "go-around", title: "Go around",
                       detail: "Below about 80 feet the instructor calls it. Full power, wings level, nose up to the climb position, and raise the flaps one step at a time."),
            FlightStep(id: "again", title: "Fly the pattern and come back",
                       detail: "Left turns at 1,000 feet above the field. The wind now pushes you away from the runway side on some legs, so trust the headings you are given."),
            FlightStep(id: "land", title: "Land in the crosswind",
                       detail: "Close to the ground, straighten the nose with the rudder bar and tilt a little to the right to stop the drift. Close the throttle and flare."),
        ],
        references: [.flying("chapters 6, 8 and 9"), .handbook("chapter 11"), .standards("tasks IV.A, IV.B and IV.N")],
        examQuestions: [
            QuizQuestion(
                id: "x-45", prompt: "What is the crosswind part of a 30 knot wind that is 45 degrees off the runway?",
                choices: ["About 15 knots", "About 21 knots", "About 30 knots"], answer: 1,
                explanation: "Seven tenths of 30 is 21."),
            QuizQuestion(
                id: "x-takeoff-aileron", prompt: "At the start of a takeoff roll with a crosswind from the left, the ailerons should be",
                choices: ["neutral", "fully to the right", "fully to the left"], answer: 2,
                explanation: "Aileron into the wind keeps the wind from lifting the left wing. Take it off gradually as they start to work."),
            QuizQuestion(
                id: "x-stable", prompt: "At 300 feet on final you are fast, high and not lined up. You should",
                choices: ["go around", "close the throttle and dive for the runway", "make steep turns to line up"], answer: 0,
                explanation: "An approach that is not steady by 500 feet rarely gets better. Go around."),
        ])
}

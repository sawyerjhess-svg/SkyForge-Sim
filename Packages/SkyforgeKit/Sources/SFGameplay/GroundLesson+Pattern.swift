// SKYFORGE — Apache-2.0
// Private Pilot step 11. See GroundReferences.swift for the sources.

public extension GroundLesson {
    static let trafficPattern = GroundLesson(
        id: "gs-pattern",
        title: "Traffic Pattern and Landing",
        summary: "The rectangle every airport uses, a steady final approach, and how to flare.",
        minutes: 6,
        sections: [
            GroundSection(
                id: "legs", heading: "The rectangle",
                paragraphs: [
                    "You take off and land into the wind, because it lowers your speed over the ground. Around the runway, airplanes fly a rectangle called the traffic pattern, usually 1,000 feet above the ground. The turns are to the left unless the airport says otherwise.",
                    "Downwind runs alongside the runway, opposite to the way you land. Then come base and final.",
                ],
                points: ["Left turns, unless the chart or a sign says right."],
                drawing: .trafficPattern,
                source: "Pilot's Handbook, pages 14-20 and 14-21; Airplane Flying Handbook, chapter 8"),
            GroundSection(
                id: "enter", heading: "Joining and leaving",
                paragraphs: [
                    "At an airport without a tower, join at pattern height on a 45 degree line to the middle of the downwind leg. To leave, fly straight out, or turn 45 degrees toward the pattern side after you reach pattern height.",
                    "Look at the wind sock. It fills from the open end and points where the wind is going. Land toward the open end.",
                ],
                points: ["Join at 45 degrees, halfway along downwind."],
                source: "Pilot's Handbook, pages 14-20 to 14-22"),
            GroundSection(
                id: "stable", heading: "A steady approach",
                paragraphs: [
                    "Level with the runway numbers on downwind, bring the power back, slow into the white arc, and lower the first flaps. Add more on base and on final. Do the turns gently: no more than 30 degrees of bank.",
                    "On final, pick a point on the runway. If it stays still in the window, that is where you are going. If it moves up, you are getting low. If it moves down, you are getting high. A 3 degree path at 65 knots is about 350 feet a minute.",
                ],
                points: ["Your aiming point stays still in the window."],
                table: GroundTable(["Leg", "Flaps", "Speed"], [["Downwind", "10°", "80 to 90 knots"], ["Base", "20°", "70 to 75 knots"], ["Final", "20° or 30°", "61 to 70 knots"]]),
                source: "Airplane Flying Handbook, chapters 8 and 9; Cessna 172S handbook"),
            GroundSection(
                id: "flare", heading: "The flare",
                paragraphs: [
                    "About 10 to 20 feet up, close the throttle and raise the nose slowly so the airplane sinks more and more gently. Look far down the runway, not at the ground beside you. Hold it off until the main wheels touch first, then let the nose wheel down softly.",
                    "If you raise the nose too fast you go up again, which is ballooning. Hold still for a moment, or go around if you are high.",
                ],
                points: ["Main wheels first. Eyes at the far end."],
                source: "Airplane Flying Handbook, chapter 9"),
        ],
        quiz: [
            QuizQuestion(
                id: "turns", prompt: "At an airport without a tower and without any markings about traffic direction, turns in the pattern are made",
                choices: ["to the right", "to the left", "in whichever direction is shorter"], answer: 1,
                explanation: "Left is the standard. A chart shows RP, or markings on the field show it, when a runway uses right turns."),
            QuizQuestion(
                id: "entry", prompt: "The recommended way to enter the pattern at an airport without a tower is",
                choices: ["45 degrees to the downwind leg, at its midpoint, at pattern height", "straight in to final from any direction", "descending into the downwind leg from above"], answer: 0,
                explanation: "Coming in level and at 45 degrees lets you see, and be seen by, everyone in the pattern."),
            QuizQuestion(
                id: "aim-point", prompt: "On final, your aiming point is slowly moving up in the windshield. You will",
                choices: ["land beyond it", "land exactly on it", "land short of it"], answer: 2,
                explanation: "A point that rises in the window is one you will not reach. Add power."),
            QuizQuestion(
                id: "headwind", prompt: "Pilots land into the wind mainly because it",
                choices: ["lowers the speed over the ground at touchdown", "lowers the stall speed", "makes the airplane lighter"], answer: 0,
                explanation: "Same airspeed, less groundspeed, so a shorter roll. The wind does not change the stall speed."),
            QuizQuestion(
                id: "wind-sock", prompt: "A wind sock's small end points to the east. The best runway to land on is",
                choices: ["runway 9", "runway 27", "runway 18"], answer: 1,
                explanation: "The small end points where the wind goes, so the wind is from the west. Land toward the west, on 27."),
        ],
        passMark: 4,
        flightSteps: [
            FlightStep(id: "join", title: "Fly the rectangle at 1,000 feet",
                       detail: "You start in the air past the runway. Turn left through crosswind and downwind at 90 knots, about 58% power. The altimeter shows about 1,150."),
            FlightStep(id: "slow", title: "Slow down and add flaps",
                       detail: "After the runway numbers go past, bring the power back to about 35%, lower flaps to 10 degrees, and slow to 75 knots. Turn base."),
            FlightStep(id: "final", title: "Line up on final",
                       detail: "Flaps to 20 degrees, 65 knots, about 44% power. Use small changes. Power fixes the height, and the nose fixes the speed."),
            FlightStep(id: "land", title: "Flare and stop",
                       detail: "At about 20 feet, close the throttle and raise the nose slowly. After the wheels touch, stay in the middle and brake gently."),
        ],
        references: [.handbook("chapter 14"), .flying("chapters 8 and 9"), .standards("tasks III.B, IV.A and IV.B")],
        examQuestions: [
            QuizQuestion(
                id: "x-altitude", prompt: "Unless something else is published, traffic pattern altitude for a small airplane is usually about",
                choices: ["500 feet above the ground", "1,000 feet above the ground", "1,500 feet above the ground"], answer: 1,
                explanation: "A thousand feet above the airport is typical. Bigger and faster airplanes fly 1,500."),
            QuizQuestion(
                id: "x-rp", prompt: "On a chart, \"RP 27\" next to an airport means",
                choices: ["right turns in the pattern for runway 27", "runway 27 is recommended", "a restricted path to runway 27"], answer: 0,
                explanation: "RP stands for right pattern."),
            QuizQuestion(
                id: "x-balloon", prompt: "During the flare the airplane climbs back up to 20 feet and slows. The best action is to",
                choices: ["push the nose down firmly", "raise the flaps", "add full power and go around"], answer: 2,
                explanation: "High and slow over the runway is a poor place to try to save a landing. Go around and try again."),
        ])
}

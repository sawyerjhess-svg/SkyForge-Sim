// SKYFORGE — Apache-2.0
// Private Pilot step 8. See GroundReferences.swift for the sources.

public extension GroundLesson {
    static let steepTurns = GroundLesson(
        id: "gs-steep-turns",
        title: "Steep Turns and Ground Reference",
        summary: "Circles at 45 degrees of bank, and how to draw a straight line over the ground while the wind pushes you.",
        minutes: 5,
        sections: [
            GroundSection(
                id: "steep", heading: "What a steep turn asks for",
                paragraphs: [
                    "At 45 degrees of bank the wings carry 1.4 times your weight. You need clearly more nose-up, and more power, or you lose speed and height quickly. The stall speed goes up by about a fifth.",
                    "Past about 30 degrees, add back pressure a little at a time as the bank grows. If the nose drops, do not just pull harder. Take off some bank first, then bring the nose up.",
                ],
                points: ["Nose dropping in a steep turn? Reduce the bank first."],
                source: "Airplane Flying Handbook, chapter 10; Pilot's Handbook, pages 5-34 to 5-36"),
            GroundSection(
                id: "standard", heading: "How good is good enough",
                paragraphs: [
                    "For the checkride, stay within 100 feet of your height, 10 knots of your speed and 5 degrees of your bank, and roll out within 10 degrees of the heading you started on. Fly it at or below Va, which is 105 knots in a fully loaded 172S.",
                    "Before any steep turn, look around for other airplanes with two gentle turns.",
                ],
                table: GroundTable(["Steep turn", "Limit"], [["Height", "100 ft"], ["Speed", "10 knots"], ["Bank", "45°, 5° either way"], ["Roll out", "Within 10°"]]),
                source: "FAA-S-ACS-6C, task V.A"),
            GroundSection(
                id: "drift", heading: "Wind moves the whole sky",
                paragraphs: [
                    "An airplane flies in a block of air, and the wind moves the block. With wind from the right, you drift left unless you point the nose a little to the right. That is a crab. The airplane still flies straight, with the wings level. It only looks sideways from the ground.",
                    "The speed through the air stays the same. The speed over the ground does not: slower into the wind, faster with it.",
                ],
                points: ["Crab with level wings to fly a straight line over the ground."],
                source: "Pilot's Handbook, pages 16-8 to 16-11; Airplane Flying Handbook, chapter 7"),
            GroundSection(
                id: "bank-wind", heading: "Turning in the wind",
                paragraphs: [
                    "To draw a round corner over the ground, use more bank when you are fast over the ground and less when you are slow. So the steepest bank comes with the wind behind you, and the shallowest with the wind ahead.",
                    "The rectangular course uses this all the way round, and so does every traffic pattern. Fly it 600 to 1,000 feet above the ground.",
                ],
                points: ["Fastest over the ground, steepest bank."],
                source: "Airplane Flying Handbook, chapter 7; FAA-S-ACS-6C, task V.B"),
        ],
        quiz: [
            QuizQuestion(
                id: "load-45", prompt: "In a level turn at 45 degrees of bank, the load factor is about",
                choices: ["1.4", "2.0", "1.0"], answer: 0,
                explanation: "1.4 at 45 degrees and 2.0 at 60 degrees."),
            QuizQuestion(
                id: "nose-drop", prompt: "The nose drops and the speed builds in a steep turn. What should you do first?",
                choices: ["Pull back harder", "Add full power", "Reduce the bank"], answer: 2,
                explanation: "Pulling while steeply banked only tightens the turn and adds load. With less bank, the lift can hold you up again."),
            QuizQuestion(
                id: "crab-side", prompt: "To track straight along a road with the wind from the left, you should",
                choices: ["point the nose a little to the left", "point the nose a little to the right", "hold the left wing low all the way"], answer: 0,
                explanation: "Point into the wind just enough to cancel the drift, and keep the wings level."),
            QuizQuestion(
                id: "steepest", prompt: "When turning around a point in wind, where is the bank steepest?",
                choices: ["With the wind straight ahead", "With the wind straight behind", "It is the same all the way round"], answer: 1,
                explanation: "Downwind you cover the ground fastest, so you need the most bank to keep the same distance from the point."),
            QuizQuestion(
                id: "altitude", prompt: "On the checkride, ground reference maneuvers are flown at",
                choices: ["1,500 to 2,000 feet above the ground", "300 to 500 feet above the ground", "600 to 1,000 feet above the ground"], answer: 2,
                explanation: "Low enough to see the drift, high enough to be safe and legal."),
        ],
        passMark: 4,
        flightSteps: [
            FlightStep(id: "settle", title: "Settle at 95 knots",
                       detail: "Set about 62% power and +4% trim. There is a 10 knot wind from the right, so your track drifts left while the nose points straight."),
            FlightStep(id: "circles", title: "Turn 360 degrees right, then left",
                       detail: "Roll to 45 degrees of bank. As you pass 30, raise the nose and add power to about 79%. Keep looking at the horizon: hold it at the same place in the window. Start rolling out 20 degrees before your heading, and take off the extra power."),
            FlightStep(id: "down", title: "Come down to 1,000 feet",
                       detail: "Descend toward the airport at about 25% power. That is 1,000 feet above the field, so the altimeter shows about 1,150."),
            FlightStep(id: "rectangle", title: "Fly the rectangle",
                       detail: "Follow the headings around four corners, turning left. Notice that the heading you need is not quite the direction you travel. That is your crab."),
        ],
        references: [.flying("chapters 7 and 10"), .handbook("chapters 5 and 16"), .standards("tasks V.A and V.B")],
        examQuestions: [
            QuizQuestion(
                id: "x-stall-60", prompt: "A stall speed of 50 knots with the wings level becomes about what in a level 60 degree turn?",
                choices: ["60 knots", "71 knots", "100 knots"], answer: 1,
                explanation: "The load factor is 2, and stall speed grows with its square root: 50 times 1.41 is 71."),
            QuizQuestion(
                id: "x-groundspeed", prompt: "Flying a rectangle with a steady wind, your groundspeed is lowest",
                choices: ["flying into the wind", "flying with the wind", "on both crosswind sides"], answer: 0,
                explanation: "The headwind is taken straight off your airspeed."),
            QuizQuestion(
                id: "x-overbank", prompt: "In a steep turn an airplane tends to bank further by itself because",
                choices: ["the inside wing makes more lift", "the rudder pushes it over", "the outside wing travels faster and makes more lift"], answer: 2,
                explanation: "The outside wing covers a longer path in the same time. That is the overbanking tendency, and you hold it off with aileron."),
        ])
}

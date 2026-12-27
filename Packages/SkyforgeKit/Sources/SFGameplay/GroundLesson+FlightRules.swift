// SKYFORGE — Apache-2.0
// Private Pilot step 17, a lesson with no flight. See GroundReferences.swift for the sources. A proposed drone rule
// (part 108) may change who has the right of way over unmanned aircraft; it was not final in December 2026.

public extension GroundLesson {
    static let flightRules = GroundLesson(
        id: "gs-flight-rules",
        title: "Flight Rules",
        summary: "How low, how close, how much fuel, who goes first, and when you must not fly at all.",
        minutes: 7,
        sections: [
            GroundSection(
                id: "command", heading: "You are in command",
                paragraphs: [
                    "The pilot in command is directly responsible for the airplane and has the final word on it. Before each flight you must learn everything available about it. For a flight away from the airport that means weather, fuel, other places to land and known delays, and for every flight, runway lengths and takeoff and landing distances.",
                ],
                points: ["Learn everything available before every flight."],
                source: "14 CFR 91.3 and 91.103"),
            GroundSection(
                id: "body", heading: "Alcohol, belts and dropping things",
                paragraphs: [
                    "No flying within 8 hours of any alcoholic drink, with 0.04 percent or more in your blood, or while still affected. Many pilots wait 24 hours.",
                    "Wear your seat belt all the time and your shoulder harness for takeoff and landing. Passengers wear theirs for taxi, takeoff and landing, and you must brief them on it. You may drop something from an airplane, if you make sure nobody gets hurt.",
                ],
                points: ["8 hours, bottle to throttle, and under 0.04."],
                source: "14 CFR 91.15, 91.17, 91.105 and 91.107"),
            GroundSection(
                id: "heights", heading: "How low you may fly",
                paragraphs: [
                    "Everywhere, stay high enough to land without hurting anyone if the engine quits. Over a town or a crowd, stay 1,000 feet above the highest thing within 2,000 feet to each side. Elsewhere, stay 500 feet above the ground. Over open water or empty country, stay 500 feet away from any person, boat, car or building.",
                ],
                table: GroundTable(["Over", "Keep at least"], [["Towns and crowds", "1,000 ft above, 2,000 ft around"], ["Other areas", "500 ft above the ground"], ["Water, empty land", "500 ft from people and things"]]),
                source: "14 CFR 91.119"),
            GroundSection(
                id: "right-of-way", heading: "Who goes first",
                paragraphs: [
                    "An aircraft in distress always goes first. When two of the same kind meet at an angle, the one on the right goes first. Meeting head-on, both turn right. When you overtake, pass on the right, and the slower one keeps its way.",
                    "Less nimble aircraft go before more nimble ones: balloons, then gliders, then airships, then airplanes. Anything towing or refuelling another goes before other powered aircraft. On approach, the one landing goes first, and the lower of two, but it may not cut in.",
                ],
                points: ["The one on the right has the right of way.", "Overtake on the right."],
                source: "14 CFR 91.113"),
            GroundSection(
                id: "look", heading: "See and avoid",
                paragraphs: [
                    "In good weather, not hitting anyone is always the pilots' job, even when a controller is talking to you. Look at one small piece of sky, about 10 degrees wide, for at least a second, then move to the next. Eyes that sweep along see very little.",
                    "An airplane that does not move in your window but slowly grows is on a collision course. Look behind the window posts too, and make small turns in long climbs and descents to see below the nose.",
                ],
                points: ["Not moving in the window? It may be coming at you."],
                source: "Pilot's Handbook, pages 14-28 to 14-31; 14 CFR 91.113"),
            GroundSection(
                id: "speed-fuel", heading: "Speed, cruising height and fuel",
                paragraphs: [
                    "Below 10,000 feet, no more than 250 knots. Near the main airport in Class C or D, below 2,500 feet and within 4 miles, 200 knots, and also 200 under Class B. That will not trouble a 172.",
                    "In level cruise more than 3,000 feet above the ground, your height depends on your magnetic course. East, 0 to 179 degrees: odd thousands plus 500, like 5,500. West, 180 to 359: even thousands plus 500, like 6,500.",
                    "Carry enough fuel to reach your first planned landing, and then 30 more minutes by day or 45 at night, at normal cruise.",
                ],
                points: ["East is odd, west is even, plus 500.", "Spare fuel: 30 minutes by day, 45 by night."],
                source: "14 CFR 91.117, 91.151 and 91.159"),
            GroundSection(
                id: "accidents", heading: "Aerobatics and accidents",
                paragraphs: [
                    "Aerobatics are banned over towns and crowds, near airways and airports, below 1,500 feet above the ground, and in less than 3 miles of visibility. With passengers, more than 60 degrees of bank or 30 of pitch needs parachutes.",
                    "After an accident, tell the NTSB at once and send a report within 10 days. Some things must be reported at once even without one, such as a fire in flight or a control that failed.",
                ],
                source: "14 CFR 91.303 and 91.307; 49 CFR 830.5 and 830.15"),
        ],
        quiz: [
            QuizQuestion(
                id: "alcohol", prompt: "How long after drinking alcohol must a pilot wait, at the very least, before flying?",
                choices: ["8 hours", "12 hours", "24 hours"], answer: 0,
                explanation: "Eight hours, and also below 0.04 percent and free of any effects."),
            QuizQuestion(
                id: "converging", prompt: "Two airplanes are converging at about the same height, not head-on. Which one has the right of way?",
                choices: ["The faster one", "The one on the left", "The one on the right"], answer: 2,
                explanation: "Give way to the airplane on your right, and pass well clear of it."),
            QuizQuestion(
                id: "town", prompt: "Over a crowded area, an airplane must be at least",
                choices: ["500 feet above the ground", "1,000 feet above the highest obstacle within 2,000 feet", "2,000 feet above the highest obstacle within 1,000 feet"], answer: 1,
                explanation: "A thousand up, two thousand across."),
            QuizQuestion(
                id: "cruise-height", prompt: "Which cruising altitude fits a visual flight on a magnetic course of 135 degrees?",
                choices: ["5,500 feet", "6,500 feet", "5,000 feet"], answer: 0,
                explanation: "East is odd plus 500: 3,500, 5,500, 7,500."),
            QuizQuestion(
                id: "fuel-day", prompt: "For a daytime visual flight, you need fuel to the first planned landing plus",
                choices: ["20 minutes", "45 minutes", "30 minutes"], answer: 2,
                explanation: "Thirty minutes by day and 45 at night, at normal cruise. More is wiser."),
        ],
        passMark: 4,
        references: [.flightRules, GroundReference(title: "49 CFR part 830, reporting accidents", url: "https://www.ecfr.gov/current/title-49/subtitle-B/chapter-VIII/part-830"), .standards("tasks I.A, I.D and I.H")],
        examQuestions: [
            QuizQuestion(
                id: "x-overtake", prompt: "You are overtaking a slower airplane. You should pass",
                choices: ["on its left", "on its right", "below it"], answer: 1,
                explanation: "The one being overtaken has the right of way. Pass well clear on the right."),
            QuizQuestion(
                id: "x-collision", prompt: "How can you tell that another airplane is on a collision course with you?",
                choices: ["Its nose points straight at you", "It seems to stay in the same place in your window", "It moves quickly across your window"], answer: 1,
                explanation: "If it neither moves left, right, up nor down and only grows, your paths will meet."),
            QuizQuestion(
                id: "x-balloon", prompt: "Which of these aircraft has the right of way over the others?",
                choices: ["A balloon", "A glider", "An airplane"], answer: 0,
                explanation: "A balloon can hardly steer, so everything else gives way to it."),
            QuizQuestion(
                id: "x-head-on", prompt: "Two airplanes approach each other head-on. What should they do?",
                choices: ["The slower one turns left", "Both turn left", "Both turn right"], answer: 2,
                explanation: "Each pilot turns to the right, whatever the size or speed of the airplanes."),
            QuizQuestion(
                id: "x-aerobatics", prompt: "The lowest height allowed for aerobatic flight is",
                choices: ["1,000 feet above the ground", "1,500 feet above the ground", "3,000 feet above the ground"], answer: 1,
                explanation: "1,500 feet above the surface, with at least 3 miles of visibility."),
            QuizQuestion(
                id: "x-distances", prompt: "Before every flight, a pilot must know the",
                choices: ["runway lengths and takeoff and landing distances", "names of the passengers' doctors", "tower controllers' schedule"], answer: 0,
                explanation: "Rule 91.103 asks for them on every flight, even a local one."),
        ])
}

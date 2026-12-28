// SKYFORGE — Apache-2.0
// Private Pilot step 14. See GroundReferences.swift for the sources.

public extension GroundLesson {
    static let weightAndBalance = GroundLesson(
        id: "gs-weight",
        title: "Weight and Balance",
        summary: "How much you can carry, where to put it, and the simple sums that keep the airplane controllable.",
        minutes: 6,
        sections: [
            GroundSection(
                id: "heavy", heading: "What extra weight does",
                paragraphs: [
                    "A heavier airplane needs more speed to lift off, a longer runway, and climbs more slowly. It stalls at a higher speed, cruises slower and lands longer. Past the maximum weight, the structure itself is at risk.",
                    "Our 172 may weigh 2,550 pounds in total. Filled to the top with fuel it has room for about three adults, not four with bags. You nearly always choose between fuel and people.",
                ],
                points: ["Full seats and full tanks rarely go together."],
                source: "Pilot's Handbook, pages 10-1 and 10-2; Cessna 172S handbook"),
            GroundSection(
                id: "words", heading: "Arm, moment, center of gravity",
                paragraphs: [
                    "The arm is how far a thing sits from a fixed line called the datum. Multiply weight by arm and you get its moment, its turning force. Add up all the moments, divide by the total weight, and you have the center of gravity: the point where the airplane would balance.",
                ],
                points: ["Total moment ÷ total weight = center of gravity."],
                drawing: .balance,
                source: "Pilot's Handbook, pages 10-4 to 10-9"),
            GroundSection(
                id: "example", heading: "An example",
                paragraphs: [
                    "Gasoline weighs 6 pounds a gallon, so 30 gallons is 180 pounds. The numbers here are made up to keep the sums easy. Real ones come from the airplane's own papers.",
                    "The total is 2,130 pounds and 88,860 pound-inches. Divide, and the center of gravity is at 41.7 inches. Then check that both the weight and the center of gravity are inside the limits, for takeoff and also for landing, when the fuel has burned off.",
                ],
                table: GroundTable(["Item", "Pounds × arm", "Moment"], [
                    ["Empty airplane", "1,650 × 40", "66,000"], ["Pilot, front seat", "170 × 37", "6,290"], ["Fuel, 30 gal", "180 × 48", "8,640"],
                    ["Bags", "130 × 61", "7,930"], ["Total", "2,130", "88,860"]]),
                source: "Pilot's Handbook, pages 10-7 to 10-9"),
            GroundSection(
                id: "where", heading: "Too far forward, too far back",
                paragraphs: [
                    "With the weight too far forward, the nose is heavy. It is hard to raise for the flare, the stall speed is higher, and cruise is slower, because the tail has to push down more.",
                    "With the weight too far back, the airplane is light and twitchy in pitch, and it may be impossible to recover from a stall or a spin. This is the more dangerous of the two. It cruises a little faster, which is no reason to do it.",
                ],
                points: ["Too far back is the dangerous one."],
                source: "Pilot's Handbook, pages 10-2 to 10-4"),
        ],
        quiz: [
            QuizQuestion(
                id: "cg", prompt: "The center of gravity is found by",
                choices: ["dividing total moment by total weight", "dividing total weight by total moment", "multiplying total weight by total arm"], answer: 0,
                explanation: "Moments added together, divided by the weight, give the balance point's distance from the datum."),
            QuizQuestion(
                id: "aft", prompt: "An airplane loaded with its center of gravity too far back will be",
                choices: ["hard to raise the nose in", "slower in cruise", "hard to recover from a stall"], answer: 2,
                explanation: "The tail loses its leverage, so it may not be able to lower the nose."),
            QuizQuestion(
                id: "fuel-weight", prompt: "The airplane is 90 pounds over its maximum weight. How much gasoline must be drained?",
                choices: ["15 gallons", "9 gallons", "90 gallons"], answer: 0,
                explanation: "Gasoline weighs 6 pounds a gallon, and 90 divided by 6 is 15."),
            QuizQuestion(
                id: "sum", prompt: "Empty airplane: 1,500 pounds at an arm of 40 inches. Pilot: 200 pounds at 37 inches. The center of gravity is at about",
                choices: ["38.5 inches", "39.6 inches", "40.4 inches"], answer: 1,
                explanation: "60,000 plus 7,400 is 67,400. Divided by 1,700 pounds, that is 39.6 inches."),
            QuizQuestion(
                id: "forward", prompt: "Compared with a rearward one, a forward center of gravity gives",
                choices: ["a lower stall speed and faster cruise", "less stability in pitch", "a higher stall speed and slower cruise"], answer: 2,
                explanation: "The tail pushes down harder to hold the nose up, and the wing has to carry that extra load."),
        ],
        passMark: 4,
        flightSteps: [
            FlightStep(id: "takeoff", title: "Take off light",
                       detail: "Every other lesson flies at the full 2,550 pounds. Today it is 2,000: just you and half fuel. Use one step of flaps, lift the nose at 47 knots, and see how soon it flies. You should clear 50 feet in about 1,400 feet of runway, against 2,200 fully loaded."),
            FlightStep(id: "climb", title: "Turn left and climb to 2,150 feet",
                       detail: "Raise the flaps, hold 74 knots at full power, and look at the vertical speed. Light, it climbs at about 950 feet a minute. Full, it was under 700. Trim is about +8%."),
            FlightStep(id: "land", title: "Come back and land",
                       detail: "It takes less power to fly light, so expect to be a little high. Fly final at 60 knots, not 65, or it floats."),
        ],
        references: [.handbook("chapter 10"), GroundReference(title: "Weight and Balance Handbook, FAA-H-8083-1B", url: "https://www.faa.gov/regulations_policies/handbooks_manuals/aviation"), .standards("task I.F")],
        examQuestions: [
            QuizQuestion(
                id: "x-usable", prompt: "How much does 40 gallons of gasoline weigh?",
                choices: ["200 pounds", "300 pounds", "240 pounds"], answer: 2,
                explanation: "Six pounds a gallon: 40 times 6 is 240."),
            QuizQuestion(
                id: "x-moment", prompt: "A 50 pound bag is placed at an arm of 95 inches. Its moment is",
                choices: ["145 pound-inches", "4,750 pound-inches", "1.9 pound-inches"], answer: 1,
                explanation: "Moment is weight times arm: 50 times 95."),
            QuizQuestion(
                id: "x-shift", prompt: "Moving baggage from the back of the airplane to the front seat moves the center of gravity",
                choices: ["forward", "rearward", "nowhere, because the weight is the same"], answer: 0,
                explanation: "The total weight is the same, but the moment gets smaller, so the balance point moves forward."),
        ])
}

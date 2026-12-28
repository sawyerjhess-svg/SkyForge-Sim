// SKYFORGE — Apache-2.0
// Private Pilot step 16, a lesson with no flight. See GroundReferences.swift for the sources.

public extension GroundLesson {
    static let pilotRules = GroundLesson(
        id: "gs-pilot-rules",
        title: "Pilot Rules",
        summary: "The papers you carry, how long your medical lasts, and what a private pilot may and may not do.",
        minutes: 6,
        sections: [
            GroundSection(
                id: "carry", heading: "What you carry",
                paragraphs: [
                    "On every flight as pilot in command, have three things with you: your pilot certificate, a government photo ID, and your medical certificate or the papers that replace it. Show them if the FAA, the NTSB or the police ask.",
                    "If you move house, tell the FAA within 30 days, or you may not fly after that until you do.",
                ],
                points: ["Pilot certificate, photo ID, medical."],
                source: "14 CFR 61.3 and 61.60"),
            GroundSection(
                id: "medical", heading: "How long a medical lasts",
                paragraphs: [
                    "Private flying needs a third class medical. How long it lasts depends on your age on the day of the exam, and it always runs to the end of the last month.",
                    "Airline and other professional flying needs a higher class. Flight schools often ask for a first class medical before you start, to be sure you can get one.",
                    "BasicMed is another way. After you have once held an FAA medical, your own doctor's check and an online course can replace it for smaller airplanes: up to 12,500 pounds and six passengers, no higher than 18,000 feet and no faster than 250 knots.",
                ],
                table: GroundTable(["Age at the exam", "Third class lasts"], [["Under 40", "60 months"], ["40 or older", "24 months"]]),
                source: "14 CFR 61.23 and 61.113"),
            GroundSection(
                id: "current", heading: "Staying current",
                paragraphs: [
                    "The certificate itself never expires, but two things keep you allowed to use it. Every 24 months you need a flight review with an instructor: at least an hour of ground and an hour of flying.",
                    "And to take passengers, you need three takeoffs and three landings in the last 90 days, in the same category and class of airplane. To take them at night, those three must be at night, to a full stop. Night here means from an hour after sunset to an hour before sunrise.",
                ],
                points: ["Flight review: every 24 months.", "Passengers: three takeoffs and landings in 90 days."],
                source: "14 CFR 61.56 and 61.57"),
            GroundSection(
                id: "privileges", heading: "What a private pilot may do",
                paragraphs: [
                    "You may carry passengers, but not for pay. You may split fuel, oil, airport fees and rental with them, and you must pay at least your equal share.",
                    "Some airplanes need an extra sign-off from an instructor first: complex ones, with retractable gear, flaps and an adjustable propeller; high-performance ones, with an engine of more than 200 horsepower; and tailwheel ones.",
                ],
                points: ["Pay at least your equal share.", "More than 200 horsepower needs an endorsement."],
                source: "14 CFR 61.31 and 61.113"),
            GroundSection(
                id: "airplane", heading: "The airplane's papers and inspections",
                paragraphs: [
                    "Aboard must be the airworthiness certificate, the registration, the operating limitations and the weight and balance papers. Pilots remember ARROW, with an R for a radio licence that you only need abroad.",
                    "The airplane needs an annual inspection every 12 months, and another one every 100 hours if it is rented with an instructor or carries people for pay. The transponder and the ELT are inspected every 24 and 12 months.",
                    "The owner or operator is responsible for keeping the airplane airworthy. The pilot decides before each flight if it is safe to go.",
                ],
                points: ["Annual: 12 months, to the end of the month."],
                source: "Pilot's Handbook, pages 9-6 to 9-10; 14 CFR 91.7, 91.203, 91.207, 91.409 and 91.413"),
        ],
        quiz: [
            QuizQuestion(
                id: "medical-age", prompt: "A 28-year-old passes a third class medical exam on October 12. For private flying, it lasts until the end of",
                choices: ["October, 24 months later", "October, 60 months later", "October 12, 60 months later"], answer: 1,
                explanation: "Under 40 it lasts 60 months, and it always runs to the end of the month."),
            QuizQuestion(
                id: "share", prompt: "A private pilot and three passengers share the cost of a flight. The pilot must pay at least",
                choices: ["one quarter of the allowed costs", "half of the allowed costs", "nothing"], answer: 0,
                explanation: "An equal share: four people, so a quarter of the fuel, oil, airport fees and rental."),
            QuizQuestion(
                id: "ninety-days", prompt: "To carry passengers by day, a pilot must have made, in the last 90 days,",
                choices: ["one takeoff and landing", "three hours of flight", "three takeoffs and three landings"], answer: 2,
                explanation: "Three of each, in the same category and class, and in the same type if a type rating is needed."),
            QuizQuestion(
                id: "review", prompt: "How often does a pilot need a flight review?",
                choices: ["Every 12 months", "Every 24 months", "Every 60 months"], answer: 1,
                explanation: "By the end of the 24th month after the last one."),
            QuizQuestion(
                id: "airworthy", prompt: "Who is mainly responsible for keeping an airplane in airworthy condition?",
                choices: ["The owner or operator", "The mechanic", "The pilot's instructor"], answer: 0,
                explanation: "The owner or operator arranges the inspections and repairs. The pilot in command checks before each flight."),
        ],
        passMark: 4,
        references: [.pilotRules, .flightRules, .handbook("chapter 9"), .standards("tasks I.A and I.B")],
        examQuestions: [
            QuizQuestion(
                id: "x-documents", prompt: "When flying as pilot in command, which papers must you have with you?",
                choices: ["Pilot certificate, photo ID and medical", "Logbook and pilot certificate", "Flight review and medical"], answer: 0,
                explanation: "Your logbook may stay at home, unless you are a student pilot flying solo cross-country."),
            QuizQuestion(
                id: "x-address", prompt: "A pilot moves to a new permanent address. Without telling the FAA, the pilot may fly for",
                choices: ["10 days", "30 days", "90 days"], answer: 1,
                explanation: "After 30 days you may not use your certificate until the FAA knows your new address."),
            QuizQuestion(
                id: "x-high-performance", prompt: "A high-performance airplane has",
                choices: ["retractable landing gear and flaps", "a top speed above 200 knots", "an engine of more than 200 horsepower"], answer: 2,
                explanation: "Over 200 horsepower in one engine. Our 172S has 180, so no extra sign-off is needed."),
            QuizQuestion(
                id: "x-annual", prompt: "An airplane had its annual inspection on July 12 this year. The next one is due no later than",
                choices: ["July 1 next year", "July 13 next year", "July 31 next year"], answer: 2,
                explanation: "Twelve calendar months, so it runs to the end of July."),
            QuizQuestion(
                id: "x-night-current", prompt: "To carry passengers at night, your three landings in the last 90 days must have been",
                choices: ["made at night, to a full stop", "made at any time of day", "made at night, touch and go allowed"], answer: 0,
                explanation: "Between an hour after sunset and an hour before sunrise, each to a full stop."),
        ])
}

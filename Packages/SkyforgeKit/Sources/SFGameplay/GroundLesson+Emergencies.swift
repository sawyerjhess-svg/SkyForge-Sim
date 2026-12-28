// SKYFORGE — Apache-2.0
// Private Pilot step 15. See GroundReferences.swift for the sources.

public extension GroundLesson {
    static let emergencies = GroundLesson(
        id: "gs-emergencies",
        title: "Emergencies",
        summary: "What to do when the engine quits, when something burns, and when you just need help.",
        minutes: 6,
        sections: [
            GroundSection(
                id: "first", heading: "Fly the airplane first",
                paragraphs: [
                    "Whatever goes wrong, the order never changes: fly the airplane, then decide where to go, then talk. Pilots say aviate, navigate, communicate. Most bad outcomes start with someone who forgot the first one.",
                ],
                points: ["Aviate, navigate, communicate."],
                source: "Airplane Flying Handbook, chapter 18"),
            GroundSection(
                id: "engine", heading: "When the engine quits: A, B, C, D",
                paragraphs: [
                    "A is for airspeed: get best glide, 68 knots in our 172, and trim. B is for best field: pick one early, close by, and into the wind if you can. C is for checklist: fuel on Both, mixture rich, try the magnetos and the starter. D is for declare: 121.5 or the frequency you are on, and code 7700.",
                    "From best glide speed, a 172 goes about 1.5 nautical miles for every 1,000 feet of height. A wind changes that a lot.",
                    "If it does not start again, shut off the fuel and the electricity before you touch down, unlatch the doors, and land as slowly as you can under control.",
                ],
                points: ["68 knots. Field. Checklist. Call."],
                source: "Airplane Flying Handbook, chapter 18; Cessna 172S handbook"),
            GroundSection(
                id: "takeoff", heading: "Just after takeoff",
                paragraphs: [
                    "If the engine quits low after takeoff, lower the nose at once and land more or less straight ahead. Turning back to the runway takes much more height than it seems, and pilots who try it low often stall in the turn.",
                    "Say your plan out loud before every takeoff: below this height, I land ahead.",
                ],
                points: ["Low and no engine: land ahead."],
                source: "Airplane Flying Handbook, chapter 18"),
            GroundSection(
                id: "fire", heading: "Fire and smoke",
                paragraphs: [
                    "An engine fire in flight: mixture off, fuel off, cabin heat off, and glide down quickly. An electrical fire smells sharp: battery and alternator off, then land soon. If the engine catches fire during the start, keep cranking to pull the flames in.",
                ],
                source: "Airplane Flying Handbook, chapter 18; Cessna 172S handbook"),
            GroundSection(
                id: "help", heading: "Asking for help",
                paragraphs: [
                    "In an emergency you may break any flying rule as far as you need to. If the FAA asks, you send a written report. You do not need to be sure it is an emergency before you call it one.",
                    "The emergency locator transmitter, the ELT, calls for rescue after a crash. You may test it only in the first five minutes of any hour, and for no more than three sweeps. Its battery is replaced after one hour of use, or when half of its life is gone.",
                ],
                points: ["Say \"Mayday\". It costs nothing."],
                source: "14 CFR 91.3 and 91.207; Aeronautical Information Manual, chapter 6"),
        ],
        quiz: [
            QuizQuestion(
                id: "first-item", prompt: "The engine fails at 3,000 feet. The first thing to do is",
                choices: ["call for help on 121.5", "get the airplane to best glide speed", "try to restart the engine"], answer: 1,
                explanation: "Flying comes first. Best glide gives you the most time and distance for everything else."),
            QuizQuestion(
                id: "after-takeoff", prompt: "The engine fails 300 feet above the ground just after takeoff. You should",
                choices: ["turn back to the runway", "raise the nose to stay up longer", "lower the nose and land roughly straight ahead"], answer: 2,
                explanation: "There is not enough height to turn around. Keep flying speed and choose the best spot ahead."),
            QuizQuestion(
                id: "deviate", prompt: "When may a pilot break a flight rule?",
                choices: ["In an emergency, as far as needed to deal with it", "When no other traffic is near", "Only after getting permission by radio"], answer: 0,
                explanation: "The pilot in command has the final say, and may break a rule as far as the emergency requires."),
            QuizQuestion(
                id: "glide-distance", prompt: "A 172 glides about 1.5 nautical miles per 1,000 feet. With no wind, from 4,000 feet above the ground it can glide about",
                choices: ["3 miles", "6 miles", "10 miles"], answer: 1,
                explanation: "Four times 1.5 is 6. Pick a field much closer than that, to leave height for a pattern."),
            QuizQuestion(
                id: "elt", prompt: "When may an emergency locator transmitter be tested?",
                choices: ["During the first 5 minutes after the hour", "At any time", "Only in flight"], answer: 0,
                explanation: "Rescue services expect short tests then. At any other time it counts as a real alarm."),
        ],
        passMark: 4,
        flightSteps: [
            FlightStep(id: "quits", title: "The engine quits",
                       detail: "You start at about 3,150 feet beside the runway, flying the opposite way to landing. After a few seconds the engine stops for good. Raise the nose, slow to 68 knots, trim to about +22%, and hold it."),
            FlightStep(id: "position", title: "Glide past the runway numbers",
                       detail: "The runway is on your left. Follow the heading you are given. You come down at about 600 feet a minute."),
            FlightStep(id: "turn", title: "Turn in",
                       detail: "Turn left toward the runway while you still feel a little too high. High is good. You can lose height later, but you cannot get it back."),
            FlightStep(id: "land", title: "Land without power",
                       detail: "When you are sure you will reach the runway, use the flaps to come down more steeply. Keep 65 knots until the flare."),
        ],
        references: [.flying("chapter 18"), .flightRules, .informationManual, .standards("tasks IX.A to IX.D")],
        examQuestions: [
            QuizQuestion(
                id: "x-elt-battery", prompt: "ELT batteries must be replaced or recharged after",
                choices: ["one hour of use in total", "every 100 hours of flight", "each annual inspection"], answer: 0,
                explanation: "After one hour of use in total, or when half of their useful life is gone."),
            QuizQuestion(
                id: "x-start-fire", prompt: "The engine catches fire while you are starting it. The first action is usually to",
                choices: ["open the cowling", "pour water on it", "keep cranking to draw the flames into the engine"], answer: 2,
                explanation: "Cranking pulls the fire inside, where it does less harm. Then shut off the fuel and get out."),
            QuizQuestion(
                id: "x-report", prompt: "A pilot who breaks a rule in an emergency must send a written report to the FAA",
                choices: ["within 24 hours in every case", "if the FAA asks for one", "never"], answer: 1,
                explanation: "Rule 91.3 asks for a report only on request."),
        ])
}

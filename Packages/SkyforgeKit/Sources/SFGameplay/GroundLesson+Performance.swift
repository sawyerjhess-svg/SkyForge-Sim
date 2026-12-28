// SKYFORGE — Apache-2.0
// Private Pilot step 13. See GroundReferences.swift for the sources. The takeoff distance in the flight steps is what the
// simulated 172 needs; `CourseFlightTests` prints it.

public extension GroundLesson {
    static let performance = GroundLesson(
        id: "gs-performance",
        title: "Performance",
        summary: "Why hot days and high airports need longer runways, and how to use the shortest strip you can.",
        minutes: 6,
        sections: [
            GroundSection(
                id: "density", heading: "The airplane feels density altitude",
                paragraphs: [
                    "Thin air hurts three ways at once: the engine makes less power, the propeller pulls less, and the wing makes less lift. Air gets thinner with height, with heat, and a little with humidity.",
                    "Density altitude puts that into one number. On a hot day at a mile-high airport, the airplane may behave as if it were at 9,000 feet. The takeoff roll grows and the climb shrinks.",
                ],
                points: ["Hot, high and humid: the airplane performs worse."],
                source: "Pilot's Handbook, pages 11-3 to 11-5"),
            GroundSection(
                id: "work-out", heading: "Working it out",
                paragraphs: [
                    "First, pressure altitude: set 29.92 and read the altimeter, or add 1,000 feet for each inch the setting is below 29.92. Then add 120 feet for every degree Celsius above standard. Standard is 15 degrees at sea level, and 2 degrees cooler for each 1,000 feet.",
                    "An example: pressure altitude 5,000 feet, 30 degrees. Standard there is 5 degrees, so it is 25 too warm. 25 times 120 is 3,000. Density altitude is about 8,000 feet.",
                ],
                points: ["120 feet for each degree Celsius above standard."],
                source: "Pilot's Handbook, pages 11-3, 11-4 and 11-20"),
            GroundSection(
                id: "charts", heading: "Using the handbook's charts",
                paragraphs: [
                    "The airplane's handbook has tables for takeoff, climb, cruise and landing distance. Find the row for your altitude and the column for your temperature. If you fall between two values, take a value between them.",
                    "The numbers come from a new airplane and a test pilot. Add a margin of your own: many pilots add half again.",
                    "Wind matters a lot. A headwind shortens both takeoff and landing. A tailwind of only a tenth of your liftoff speed makes the takeoff roll about a fifth longer. Grass, slope and a wet runway add more.",
                ],
                points: ["Handbook number plus half again."],
                source: "Pilot's Handbook, pages 11-12 to 11-27"),
            GroundSection(
                id: "short", heading: "Short-field technique",
                paragraphs: [
                    "To take off, use 10 degrees of flaps and every foot of runway. Hold the brakes, go to full power, then let go. Lift off a little earlier than usual, at about 51 knots, and climb at 56 with the flaps still down until you are over the obstacle.",
                    "To land, use full flaps and a slower, steady approach at 61 knots. Cross the threshold with no extra speed. After touchdown, put the nose wheel down, raise the flaps and brake firmly.",
                    "On a soft field such as long grass, do the opposite with the weight: keep it off the wheels. Hold the nose up, do not stop, and let the airplane lift off early and speed up just above the ground.",
                ],
                source: "Airplane Flying Handbook, chapters 6 and 9; Cessna 172S handbook"),
            GroundSection(
                id: "ground-effect", heading: "Ground effect",
                paragraphs: [
                    "Within about a wingspan of the ground, the wing makes less drag. The airplane can lift off before it is ready to climb, and it floats on landing if you come in too fast. If you take off too early on a hot day, you may fly off the runway and then sink back.",
                ],
                points: ["Lifting off is not the same as being able to climb."],
                source: "Pilot's Handbook, chapter 5; Airplane Flying Handbook, chapter 6"),
        ],
        quiz: [
            QuizQuestion(
                id: "high-da", prompt: "What effect does a high density altitude have on an airplane?",
                choices: ["It makes the engine more powerful", "It makes takeoff and climb performance worse", "It lowers the takeoff speed shown on the airspeed indicator"], answer: 1,
                explanation: "Thin air gives less power, less thrust and less lift. The indicated takeoff speed stays the same, but you need more runway to reach it."),
            QuizQuestion(
                id: "compute", prompt: "Pressure altitude is 3,000 feet and the temperature is 29°C. Standard there is 9°C. Density altitude is about",
                choices: ["3,600 feet", "5,400 feet", "7,000 feet"], answer: 1,
                explanation: "20 degrees above standard times 120 feet is 2,400. Add 3,000 to get 5,400."),
            QuizQuestion(
                id: "da-definition", prompt: "Density altitude is",
                choices: ["pressure altitude corrected for temperature", "the height above the ground", "the altimeter reading with the local setting"], answer: 0,
                explanation: "Start with pressure altitude and correct it for temperatures above or below standard."),
            QuizQuestion(
                id: "floating", prompt: "Floating down the runway because of ground effect is most likely after an approach that is",
                choices: ["too slow", "too steep", "too fast"], answer: 2,
                explanation: "Drag is lower close to the ground, so extra speed takes a long time to go away."),
            QuizQuestion(
                id: "humidity", prompt: "Which weather makes the takeoff distance longest?",
                choices: ["Cold and dry", "Hot and humid", "Cold and humid"], answer: 1,
                explanation: "Heat and moisture both make the air thinner."),
        ],
        passMark: 4,
        flightSteps: [
            FlightStep(id: "takeoff", title: "Short-field takeoff",
                       detail: "Lower one step of flaps. Hold the brake, go to full power, then let go. Lift the nose at 51 knots and climb steeply at about 56 to 60 knots until you are over 50 feet. Our simulated 172, fully loaded, takes about 2,200 feet for this, more than the real one. You have 2,500."),
            FlightStep(id: "pattern", title: "Flaps up and around the pattern",
                       detail: "Once clear, let it speed up to 74, raise the flaps, and fly left turns at 1,000 feet above the field."),
            FlightStep(id: "landing", title: "Short-field landing",
                       detail: "Full flaps, 61 knots, no faster. Aim just past the runway numbers, close the throttle in the flare, and brake firmly once the nose wheel is down. Try to stop within 2,600 feet of the start of the runway."),
        ],
        references: [.handbook("chapter 11"), .flying("chapters 6 and 9"), .standards("tasks I.F, IV.C, IV.D, IV.E and IV.F")],
        examQuestions: [
            QuizQuestion(
                id: "x-pressure", prompt: "The altimeter setting is 28.92 at an airport 1,000 feet above sea level. The pressure altitude is about",
                choices: ["0 feet", "1,000 feet", "2,000 feet"], answer: 2,
                explanation: "The setting is one inch below 29.92, which adds about 1,000 feet to the airport's elevation."),
            QuizQuestion(
                id: "x-standard", prompt: "Standard temperature and pressure at sea level are",
                choices: ["15°C and 29.92 inches of mercury", "59°C and 1013.2 inches of mercury", "0°C and 29.92 inches of mercury"], answer: 0,
                explanation: "15 degrees Celsius is 59 degrees Fahrenheit, and 29.92 inches is 1013.2 millibars."),
            QuizQuestion(
                id: "x-soft", prompt: "During a soft-field takeoff, the airplane is lifted off early and then",
                choices: ["climbed steeply at once", "held just above the ground until it gains speed", "landed again to test the surface"], answer: 1,
                explanation: "Ground effect lets it fly slowly just above the surface, where it can speed up without the drag of the grass."),
        ])
}

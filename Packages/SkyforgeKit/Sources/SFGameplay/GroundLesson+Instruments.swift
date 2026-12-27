// SKYFORGE — Apache-2.0
// Private Pilot step 6. See GroundReferences.swift for the sources.

public extension GroundLesson {
    static let flightInstruments = GroundLesson(
        id: "gs-instruments",
        title: "Flight Instruments",
        summary: "Where each instrument gets its reading, how it can lie to you, and how to fly by the panel alone.",
        minutes: 7,
        sections: [
            GroundSection(
                id: "pitot", heading: "Three instruments that feel the air",
                paragraphs: [
                    "The airspeed indicator, the altimeter and the vertical speed indicator work by air pressure. The static port on the side feels the still pressure around the airplane, and all three use it. The pitot tube under the wing feels the air rushing in, and only the airspeed indicator uses that.",
                    "If the pitot tube blocks with ice, only the airspeed goes wrong. If the static port blocks, the altimeter freezes, the vertical speed shows zero, and the airspeed misreads. Pitot heat and the alternate static source are the cures.",
                ],
                table: GroundTable(["Blocked", "What you see"], [
                    ["Pitot tube only", "Airspeed wrong or zero"], ["Static port", "Altitude frozen, vertical speed zero, airspeed wrong"]]),
                source: "Pilot's Handbook, pages 8-1 to 8-12"),
            GroundSection(
                id: "colors", heading: "The colors on the airspeed indicator",
                paragraphs: [
                    "The white arc is for flying with flaps. The green arc is normal flying. The yellow arc is for smooth air only. The red line is never to be crossed.",
                    "One important speed is not marked: Va, the maneuvering speed. At or below it, a full pull stalls the wing before it can break anything. Slow to Va when the air gets rough. Va is lower when the airplane is light.",
                ],
                table: GroundTable(["Marking", "Cessna 172S", "Means"], [
                    ["White, low end", "40 knots", "Stall, flaps down"], ["Green, low end", "48 knots", "Stall, flaps up"],
                    ["White, high end", "85 knots", "Most for full flaps"], ["Green, high end", "129 knots", "Most in rough air"], ["Red line", "163 knots", "Never exceed"]]),
                source: "Pilot's Handbook, pages 8-8 to 8-10; Cessna 172S handbook"),
            GroundSection(
                id: "altimeter", heading: "The altimeter needs the right pressure",
                paragraphs: [
                    "The altimeter measures pressure and shows it as height. Pressure changes with the weather, so you set the local value in the small window. One inch of mercury is about 1,000 feet.",
                    "Fly toward lower pressure or colder air without resetting it, and you are lower than it says. Pilots remember: from high to low, look out below.",
                    "True altitude is height above the sea. Absolute altitude is height above the ground. Pressure altitude is what you read with 29.92 set, and density altitude is that corrected for temperature.",
                ],
                points: ["One inch is 1,000 feet.", "From high to low, look out below."],
                source: "Pilot's Handbook, pages 8-3 to 8-7"),
            GroundSection(
                id: "gyros", heading: "Attitude, heading and turn",
                paragraphs: [
                    "The attitude indicator shows the nose and the wings against a drawn horizon. The heading indicator shows which way you point. In older airplanes, spinning gyros drive them and the heading has to be matched to the compass every 15 minutes. In glass cockpits like ours, solid-state sensors do the work.",
                    "In a standard-rate turn you turn 3 degrees a second, so a full circle takes two minutes. For the bank it needs, take a tenth of your speed and add 5: at 90 knots, about 14 degrees.",
                ],
                points: ["Standard rate: 3 degrees a second."],
                source: "Pilot's Handbook, pages 8-12 to 8-22"),
            GroundSection(
                id: "compass", heading: "The compass and its tricks",
                paragraphs: [
                    "The magnetic compass needs no power, but it only reads right in straight, steady flight. In the northern hemisphere, turning from north it first swings the wrong way and lags behind. Turning from south it runs ahead. On east or west, speeding up makes it swing to the north and slowing down to the south.",
                ],
                points: ["ANDS: Accelerate North, Decelerate South.", "UNOS: Undershoot North, Overshoot South."],
                source: "Pilot's Handbook, pages 8-23 to 8-27"),
            GroundSection(
                id: "scan", heading: "Flying with your eyes inside",
                paragraphs: [
                    "If you ever fly into cloud by mistake, your body will lie to you and the instruments will not. Keep your eyes moving: attitude, then height, attitude, then heading, attitude, then speed. Make small, slow corrections, and do not stare at one instrument.",
                    "A private pilot learns this only as a way out. Make a gentle standard-rate turn back to clear air, and ask for help on the radio.",
                ],
                source: "Pilot's Handbook, pages 17-6 to 17-9"),
        ],
        quiz: [
            QuizQuestion(
                id: "pitot-only", prompt: "If the pitot tube becomes blocked, which instrument is affected?",
                choices: ["The altimeter only", "The airspeed indicator only", "The altimeter, airspeed indicator and vertical speed indicator"], answer: 1,
                explanation: "Only the airspeed indicator uses pitot pressure. A blocked static port would affect all three."),
            QuizQuestion(
                id: "altimeter-setting", prompt: "If you change the altimeter setting from 29.15 to 29.85, the altimeter reading will",
                choices: ["rise by about 700 feet", "drop by about 700 feet", "rise by about 70 feet"], answer: 0,
                explanation: "The change is 0.70 inches, and one inch is about 1,000 feet. A higher setting gives a higher reading."),
            QuizQuestion(
                id: "yellow", prompt: "The yellow arc on the airspeed indicator is the range for",
                choices: ["flying with flaps extended", "normal flight in any conditions", "flight in smooth air only, and with caution"], answer: 2,
                explanation: "Yellow runs from the maximum structural cruising speed to the red line. Stay out of it in rough air."),
            QuizQuestion(
                id: "va-weight", prompt: "The maneuvering speed of an airplane",
                choices: ["is lower when the airplane is lighter", "is higher when the airplane is lighter", "does not change with weight"], answer: 0,
                explanation: "A light airplane is thrown around more easily, so it reaches its load limit sooner. Va goes down with weight."),
            QuizQuestion(
                id: "standard-rate", prompt: "How long does a 180 degree turn take at standard rate?",
                choices: ["30 seconds", "1 minute", "2 minutes"], answer: 1,
                explanation: "At 3 degrees a second, 180 degrees takes 60 seconds. A pilot who strays into cloud uses just this turn to get out."),
        ],
        passMark: 4,
        flightSteps: [
            FlightStep(id: "rule", title: "Look only at the instruments",
                       detail: "Use the cockpit view, tap the main display to make it bigger if you like, and pretend the window is grey. The only aim is to fly without looking outside."),
            FlightStep(id: "level", title: "Hold 90 knots, then turn right 180 degrees",
                       detail: "Set 58% power and +8% trim and hold for 20 seconds. Then bank right 15 degrees, which is about standard rate, with about 59% power. The turn takes a minute. Level the wings 7 degrees early."),
            FlightStep(id: "climb", title: "Climb 500 feet, then turn left 180 degrees",
                       detail: "Full power and 74 knots, about +17% trim. Level off, settle at 90 knots, and turn back the same way."),
            FlightStep(id: "descend", title: "Descend 500 feet",
                       detail: "About 25% power, and leave the trim at +8%. Start to level off 50 feet early."),
        ],
        references: [.handbook("chapters 8 and 17"), .standards("tasks VIII.A to VIII.D")],
        examQuestions: [
            QuizQuestion(
                id: "x-static", prompt: "Which instruments become unreliable if the static vents are clogged?",
                choices: ["Airspeed indicator only", "Altimeter, airspeed indicator and vertical speed indicator", "Altimeter and attitude indicator"], answer: 1,
                explanation: "All three pressure instruments use static pressure."),
            QuizQuestion(
                id: "x-colder", prompt: "You fly into much colder air and do not change your indicated altitude. Your true altitude is",
                choices: ["lower than indicated", "higher than indicated", "the same as indicated"], answer: 0,
                explanation: "Cold air is packed closer together, so the pressure levels sit lower and so do you. From hot to cold, look out below."),
            QuizQuestion(
                id: "x-compass", prompt: "In the northern hemisphere, a magnetic compass will normally show a turn toward the north if",
                choices: ["the airplane slows down while heading east", "a right turn is started from a north heading", "the airplane speeds up while heading east or west"], answer: 2,
                explanation: "ANDS: accelerate north, decelerate south. The error shows on east and west headings."),
        ])
}

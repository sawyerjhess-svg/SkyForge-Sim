// SKYFORGE — Apache-2.0
// Private Pilot step 9. See GroundReferences.swift for the sources.

public extension GroundLesson {
    static let airports = GroundLesson(
        id: "gs-airports",
        title: "Airports",
        summary: "Reading signs, markings and lights, taxiing in wind, and staying clear of the invisible wake of big airplanes.",
        minutes: 7,
        sections: [
            GroundSection(
                id: "numbers", heading: "Runway numbers",
                paragraphs: [
                    "A runway's number is its magnetic direction, rounded to the nearest ten, without the last zero. Runway 27 points west, about 270 degrees. The other end of the same strip is 9.",
                    "White arrows leading to a thick white bar mark a displaced threshold. You may taxi and take off on that part, but not land on it. Yellow chevrons mark pavement you must not use at all.",
                ],
                points: ["Runway 18 points to 180 degrees magnetic: south."],
                source: "Pilot's Handbook, pages 14-5 to 14-10"),
            GroundSection(
                id: "signs", heading: "Signs and the hold short line",
                paragraphs: [
                    "White on red means stop: a runway or another place you may not enter without permission. Yellow on black tells you where you are. Black on yellow shows the way to other places.",
                    "Before every runway there are four yellow lines, two solid and two dashed. If the solid ones are on your side, stop and get permission at an airport with a tower. If the dashed ones are on your side, you are leaving the runway: keep going until the whole airplane is past them.",
                ],
                points: ["Solid side: stop. Dashed side: cross."],
                drawing: .runwaySigns,
                source: "Pilot's Handbook, pages 14-6 to 14-15"),
            GroundSection(
                id: "lights", heading: "Lights",
                paragraphs: [
                    "At night, runway edges are white and taxiway edges are blue. Green lights mark the start of a runway and red ones the end. A beacon flashing white and green is a civil airport on land. When it runs in the daytime, the weather is often below visual minimums.",
                    "Next to many runways a row of four lights, a PAPI, shows your approach path. At small airports you can often switch the lights on yourself with clicks of the microphone button: seven, five or three clicks within five seconds for high, medium or low.",
                ],
                points: ["Red over white, you're all right. All red, you are too low."],
                drawing: .papi,
                source: "Pilot's Handbook, pages 14-16 to 14-19"),
            GroundSection(
                id: "taxi", heading: "Taxiing in the wind",
                paragraphs: [
                    "On the ground, wind can lift a wing or the tail. Hold the controls to stop it. With a headwind from one side, turn the ailerons toward the wind and keep the elevator level. With a tailwind from one side, turn them away from the wind and push the nose down.",
                    "Pilots say: climb into the wind, dive away from it. Taxi at a brisk walking pace, and test the brakes as soon as you roll.",
                ],
                points: ["Climb into the wind, dive away from it."],
                source: "Airplane Flying Handbook, chapter 2"),
            GroundSection(
                id: "wake", heading: "Wake turbulence",
                paragraphs: [
                    "Every wing leaves two spinning tubes of air behind it. Behind a big airplane they can roll a 172 upside down. They are strongest when the big airplane is heavy, clean and slow, with its flaps and wheels up. They sink, and on the ground they drift apart, so a light crosswind can hold one over the runway.",
                    "Landing behind a big jet, stay above its path and touch down beyond where it did. Taking off behind one, lift off before the spot where it did and climb above or upwind of its path.",
                ],
                points: ["Heavy, clean and slow makes the worst wake.", "Stay above it and upwind of it."],
                source: "Pilot's Handbook, pages 14-26 to 14-28"),
        ],
        quiz: [
            QuizQuestion(
                id: "runway-number", prompt: "The numbers 9 and 27 on a runway mean that it is lined up with about",
                choices: ["090 and 270 degrees true", "090 and 270 degrees magnetic", "009 and 027 degrees magnetic"], answer: 1,
                explanation: "Runway numbers are magnetic, to the nearest 10 degrees, with the last zero left off."),
            QuizQuestion(
                id: "hold-line", prompt: "You taxi up to four yellow lines, with the two solid ones closest to you. This means",
                choices: ["you are leaving the runway, so keep moving", "the taxiway is closed", "a runway is ahead, so stop unless you may enter it"], answer: 2,
                explanation: "The solid lines are on the holding side. The dashed lines face the runway."),
            QuizQuestion(
                id: "papi", prompt: "On final, you see four red PAPI lights. You are",
                choices: ["below the glidepath", "above the glidepath", "on the glidepath"], answer: 0,
                explanation: "All red is too low. Two red and two white is on the path. All white is too high."),
            QuizQuestion(
                id: "aileron-taxi", prompt: "How should the ailerons be held while taxiing with a strong headwind from the left?",
                choices: ["Left aileron up", "Left aileron down", "Neutral"], answer: 0,
                explanation: "Turn the controls into the wind. That raises the left aileron and stops the wind from lifting the left wing."),
            QuizQuestion(
                id: "wake-landing", prompt: "When landing behind a large jet, plan to touch down",
                choices: ["before the jet's touchdown point", "beyond the jet's touchdown point", "at the jet's touchdown point"], answer: 1,
                explanation: "The wake sinks behind the jet and stops once its wheels are down. Stay above its path and land past that spot."),
        ],
        passMark: 4,
        flightSteps: [
            FlightStep(id: "lights", title: "Taxi light on",
                       detail: "Open the systems tab and turn on the taxi light. This flight stays on the ground. You taxi on the runway itself, because the simulator has no taxiway map to follow yet."),
            FlightStep(id: "out", title: "Taxi to the first marker",
                       detail: "Add a little power until you roll, then take most of it off. Keep it under 15 knots over the ground and steer with the rudder bar. The wind comes from ahead on the right, so tilt a little to the right."),
            FlightStep(id: "around", title: "Turn around and taxi back",
                       detail: "Slow to a walk, use full rudder, and hold a touch of power through the turn. Now the wind is behind you on the left, so tilt right and push the nose down."),
            FlightStep(id: "stop", title: "Stop",
                       detail: "Throttle to idle, brake gently, and stay still for three seconds."),
        ],
        references: [.handbook("chapter 14"), .flying("chapter 2"), .standards("tasks II.D and III.B")],
        examQuestions: [
            QuizQuestion(
                id: "x-beacon", prompt: "An airport beacon that flashes white and green marks a",
                choices: ["civil land airport", "seaplane base", "heliport"], answer: 0,
                explanation: "White and green is a civil land airport. White and yellow is water, and green, yellow and white is a heliport."),
            QuizQuestion(
                id: "x-vortices", prompt: "Wingtip vortices are greatest when the airplane creating them is",
                choices: ["light, dirty and fast", "heavy, dirty and fast", "heavy, clean and slow"], answer: 2,
                explanation: "Heavy and slow needs a high angle of attack, and that makes strong vortices. Flaps weaken them a little."),
            QuizQuestion(
                id: "x-displaced", prompt: "The part of a runway before a displaced threshold may be used for",
                choices: ["landing only", "taxiing and takeoff, but not landing", "nothing at all"], answer: 1,
                explanation: "White arrows lead to the threshold bar. You may roll over that part, but touch down after the bar."),
        ])
}

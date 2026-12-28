// SKYFORGE — Apache-2.0
// Ground school lesson 1. Written for this app from the FAA handbooks listed at the end; page numbers refer to
// FAA-H-8083-25C, FAA-H-8083-3C and FAA-S-ACS-6C. The power, trim and speed numbers in the flight steps
// are for the Cessna 172 in this simulator; `GroundSchoolTests` flies them.

public extension GroundLesson {
    static let fourForces = GroundLesson(
        id: "gs-four-forces",
        title: "Four Forces, Straight and Level",
        summary: "What holds an airplane up, what moves it forward, and how to hold one height and one heading.",
        minutes: 6,
        sections: [
            GroundSection(
                id: "forces", heading: "Four forces act on every airplane",
                paragraphs: [
                    "Lift comes from air flowing over the wings and acts at a right angle to the flight path. Weight is everything on board plus the airplane itself, pulled straight down by gravity.",
                    "Thrust is the forward force from the engine and propeller. Drag is the air resisting the airplane, and it pulls backward.",
                ],
                points: ["Lift opposes weight.", "Thrust opposes drag."],
                figure: .fourForces,
                source: "Pilot's Handbook, pages 5-1 and 5-2"),
            GroundSection(
                id: "balance", heading: "Steady flight means the forces balance",
                paragraphs: [
                    "When you fly level at a steady speed, lift equals weight and thrust equals drag. Nothing is left over to speed you up, slow you down, or move you up or down.",
                    "It is easy to think that thrust must be greater than drag to keep moving. It does not. Extra thrust makes you speed up, and drag grows until the two match again at a higher speed.",
                    "A steady climb is balanced too. The forces only fall out of balance while your speed or direction is changing.",
                ],
                source: "Pilot's Handbook, page 5-2"),
            GroundSection(
                id: "angle", heading: "Slower flight needs a higher nose",
                paragraphs: [
                    "Picture a straight line through the wing from front to back. That is the chord line. The air coming toward the wing is the relative wind. The angle between them is the angle of attack, and lift depends on both your speed and this angle.",
                    "If you slow down and change nothing else, lift drops and you sink. To stay level, raise the nose a little as the speed falls. When you speed up, lower it again.",
                    "There is a limit. Past the critical angle of attack, the smooth airflow over the wing breaks up and lift falls quickly. That is a stall. It can happen at any speed, but a given wing always stalls at the same angle, whatever the airplane weighs.",
                ],
                points: ["Fast and level: nose lower.", "Slow and level: nose higher."],
                figure: .speedAndAngle,
                source: "Pilot's Handbook, pages 5-2, 5-3 and 5-25"),
            GroundSection(
                id: "drag", heading: "Two kinds of drag",
                paragraphs: [
                    "Parasite drag is the air pushing against the shape and skin of the airplane. It grows quickly as you go faster.",
                    "Induced drag is the price of making lift. It grows as you go slower, because the wing works at a higher angle.",
                    "Between the two is a speed where total drag is lowest. This is why flying slower does not always save as much power as you expect.",
                ],
                source: "Pilot's Handbook, pages 5-7 and 5-8"),
            GroundSection(
                id: "flying", heading: "How to fly straight and level",
                paragraphs: [
                    "Look outside. Pick a spot on the nose and keep it at the same distance from the horizon. That holds your height. Keep both wingtips the same distance from the horizon. That holds your heading.",
                    "Then glance at the instruments to check: altimeter, heading, airspeed. The FAA suggests about 90 percent of your attention outside and no more than 10 percent inside.",
                    "Make small corrections and wait to see what they do. Chasing the needles makes the airplane wander. In an airplane with trim, set the nose first, then trim until you no longer need to hold any pressure.",
                ],
                points: ["Set the nose, wait, then check.", "Small corrections beat big ones."],
                source: "Airplane Flying Handbook, pages 3-5 to 3-10"),
        ],
        // Three choices each, worded like the FAA private pilot knowledge test. These are original questions, not FAA ones.
        quiz: [
            QuizQuestion(
                id: "steady-forces", prompt: "What is the relationship of the four forces in straight-and-level flight at a constant airspeed?",
                choices: ["Lift is greater than weight, and thrust is greater than drag",
                          "Lift equals weight, and thrust equals drag",
                          "Lift equals weight, and thrust is greater than drag"],
                answer: 1,
                explanation: "Nothing is speeding up, slowing down, climbing or sinking, so the opposing forces are equal. If thrust were greater than drag, you would be speeding up."),
            QuizQuestion(
                id: "angle-of-attack", prompt: "Angle of attack is the acute angle between the wing's chord line and the",
                choices: ["relative wind", "horizon", "airplane's nose-to-tail line"],
                answer: 0,
                explanation: "It is measured against the oncoming air, not the horizon. The nose can be near the horizon while the angle of attack is high."),
            QuizQuestion(
                id: "slow-down", prompt: "To maintain altitude while airspeed decreases, a pilot must",
                choices: ["decrease the angle of attack", "keep the angle of attack constant", "increase the angle of attack"],
                answer: 2,
                explanation: "Less speed means less lift at the same angle. Raising the nose a little increases the angle of attack and keeps lift equal to weight."),
            QuizQuestion(
                id: "stall-angle", prompt: "As an airplane's weight increases, the angle of attack at which its wing stalls",
                choices: ["increases", "stays the same", "decreases"],
                answer: 1,
                explanation: "A given wing stalls at the same critical angle of attack. A heavier airplane reaches that angle at a higher speed."),
            QuizQuestion(
                id: "induced-drag", prompt: "As airspeed decreases in level flight, induced drag",
                choices: ["decreases", "stays the same", "increases"],
                answer: 2,
                explanation: "Induced drag comes from making lift. It grows as the wing works at a higher angle of attack. Parasite drag does the opposite and falls as you slow down."),
        ],
        passMark: 4,
        flightSteps: [
            FlightStep(
                id: "start", title: "Get settled",
                detail: "You start in the air, in the Cessna 172, already at the right height. The power lever may start at idle, so move it to about 58% straight away. On an iPhone or iPad, hold the device comfortably and tap Calibrate."),
            FlightStep(
                id: "cruise", title: "Hold 90 knots for 30 seconds",
                detail: "Tilt the device toward you to raise the nose and away from you to lower it. Tilt left or right to bank. On a Mac, use the W, A, S and D keys. Keep the wings level, then set about +8% trim (the ] and [ keys on a Mac) so the nose stays put without holding a tilt."),
            FlightStep(
                id: "slow", title: "Slow to 70 knots for 20 seconds",
                detail: "Ease the power to about 35%. As the speed falls, raise the nose a little at a time to stay at the same height. Near 70 knots, set about 49% power and trim up to about +25%."),
            FlightStep(
                id: "speed-up", title: "Return to 90 knots for 20 seconds",
                detail: "Move the power up to about 75%. As the speed builds, lower the nose a little at a time. Near 90 knots, set about 58% power and trim back down to about +8%."),
        ],
        references: [
            GroundReference(title: "Pilot's Handbook of Aeronautical Knowledge, FAA-H-8083-25C, chapter 5",
                            url: "https://www.faa.gov/regulationspolicies/handbooksmanuals/aviation/phak/chapter-5-aerodynamics-flight"),
            GroundReference(title: "Airplane Flying Handbook, FAA-H-8083-3C, chapter 3",
                            url: "https://www.faa.gov/regulations_policies/handbooks_manuals/aviation/airplane_handbook"),
            GroundReference(title: "Private Pilot for Airplane Category test standards, FAA-S-ACS-6C, task VIII.A",
                            url: "https://www.faa.gov/training_testing/testing/acs/private_airplane_acs_6.pdf"),
        ],
        examQuestions: [
            QuizQuestion(
                id: "x-stability", prompt: "An airplane said to be stable will",
                choices: ["return to its steady flight by itself after a bump", "be hard to stall", "never need trimming"],
                answer: 0,
                explanation: "Stability is the tendency to come back to where it was. A stable airplane can still stall, and still needs trim."),
            QuizQuestion(
                id: "x-relative-wind", prompt: "The angle of attack is the angle between the wing's chord line and the",
                choices: ["horizon", "relative wind", "longitudinal axis of the airplane"],
                answer: 1,
                explanation: "The chord line runs from the front edge of the wing to the back edge. The relative wind blows opposite to the way the airplane is moving."),
            QuizQuestion(
                id: "x-parasite", prompt: "When airspeed doubles, parasite drag becomes about",
                choices: ["twice as large", "half as large", "four times as large"],
                answer: 2,
                explanation: "Parasite drag grows with the square of the speed: two times two is four."),
        ])
}

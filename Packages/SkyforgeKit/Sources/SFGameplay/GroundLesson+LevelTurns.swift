// SKYFORGE — Apache-2.0
// Ground school lesson 2. Written for this app from the FAA handbooks listed at the end; page numbers refer to
// FAA-H-8083-25C and FAA-H-8083-3C. The power and speed numbers in the flight steps are for the Cessna 172 in this
// simulator; `LevelTurnTests` flies them.

public extension GroundLesson {
    static let levelTurns = GroundLesson(
        id: "gs-level-turns",
        title: "Level Turns",
        summary: "What makes an airplane turn, why it wants to sink in a turn, and how to roll out on the heading you want.",
        minutes: 6,
        sections: [
            GroundSection(
                id: "why", heading: "Lift turns the airplane",
                paragraphs: [
                    "A boat turns with its rudder. An airplane does not. To turn, you bank the wings, and the lift tilts with them.",
                    "Tilted lift does two jobs. Part of it still points up and holds the airplane in the air. The rest points sideways, and that sideways part pulls the airplane around the turn. It is called the horizontal component of lift.",
                ],
                points: ["The horizontal component of lift makes an airplane turn."],
                figure: .turnForces,
                source: "Pilot's Handbook, pages 5-22 and 5-23; Airplane Flying Handbook, page 3-12"),
            GroundSection(
                id: "sink", heading: "Why the nose wants to drop",
                paragraphs: [
                    "In a bank, some of the lift is busy turning you, so less of it holds you up. If you change nothing, you sink.",
                    "To stay level, raise the nose a little as you roll in. That increases the angle of attack, so the wing makes more lift. More lift also means more drag, so the airplane slows down unless you add some power.",
                    "When you roll out, take the extra nose-up and the extra power away again. If you forget, you climb.",
                ],
                points: ["Rolling in: nose up a little, power up a little.", "Rolling out: undo both."],
                source: "Pilot's Handbook, pages 5-22 and 5-23; Airplane Flying Handbook, pages 3-11, 3-12 and 3-16"),
            GroundSection(
                id: "coordination", heading: "What the rudder is for",
                paragraphs: [
                    "As you roll in, the rising wing makes more drag and pulls the nose the wrong way for a moment. This is adverse yaw. Rudder toward the turn, used together with the ailerons, keeps the nose going where you want it.",
                    "The ball under the attitude or turn instrument shows how well you are doing. On the Cessna 172's screen it is a small bar under the bank pointer. If it slides to the inside of the turn, you are slipping: too much bank for how fast you are turning. If it slides to the outside, you are skidding: turning too fast for the bank.",
                    "Pilots say \"step on the ball\". If it is off to the right, use a little right rudder.",
                ],
                points: ["Ball inside the turn: slip.", "Ball outside the turn: skid."],
                source: "Pilot's Handbook, pages 5-23 and 8-18; Airplane Flying Handbook, pages 3-12 and 3-13"),
            GroundSection(
                id: "bank", heading: "Shallow, medium and steep",
                paragraphs: [
                    "In a shallow bank, up to about 20 degrees, the airplane tries to level itself, so you hold a little aileron to stay in the turn. In a medium bank, about 20 to 45 degrees, it stays where you put it. In a steep bank, past about 45 degrees, it tries to roll further, and you have to hold it back.",
                    "At the same speed, more bank turns you faster and in a smaller circle. At the same bank, flying faster makes the circle bigger.",
                ],
                source: "Pilot's Handbook, page 5-23; Airplane Flying Handbook, pages 3-12 and 3-14"),
            GroundSection(
                id: "load", heading: "Steeper turns make you heavier",
                paragraphs: [
                    "In a level turn the wings carry more than the airplane's weight. How much more is called the load factor, and you feel it as being pressed into your seat. At 60 degrees of bank it is 2, so the wings carry twice the weight.",
                    "The wing has to work harder for this, so it reaches its stalling angle at a higher speed. Stall speed rises with the square root of the load factor. In our Cessna 172 it goes from 48 knots with the wings level to about 68 knots in a level turn at 60 degrees.",
                    "This is why pilots are careful with steep turns when flying slowly near the ground.",
                ],
                points: ["More bank, more load, higher stall speed."],
                figure: .bankAndLoad,
                source: "Pilot's Handbook, pages 5-25 and 5-33 to 5-36"),
            GroundSection(
                id: "roll-out", heading: "Stopping on the right heading",
                paragraphs: [
                    "The airplane keeps turning until the wings are level, so start to roll out early. A good rule is to lead by half your bank angle. In a 20 degree bank, start 10 degrees before the heading. In a 30 degree bank, start 15 degrees before it.",
                ],
                points: ["Lead the roll-out by half the bank angle."],
                source: "Airplane Flying Handbook, page 3-16"),
        ],
        // Three choices each, worded like the FAA private pilot knowledge test. These are original questions, not FAA ones.
        quiz: [
            QuizQuestion(
                id: "what-turns", prompt: "Which force makes an airplane turn?",
                choices: ["The force of the rudder", "The horizontal component of lift", "The vertical component of lift"],
                answer: 1,
                explanation: "Banking tilts the lift, and the sideways part of it pulls the airplane around the turn. The rudder only keeps the nose lined up with the turn."),
            QuizQuestion(
                id: "back-pressure", prompt: "Why must a pilot raise the nose slightly to hold altitude in a level turn?",
                choices: ["To replace the vertical lift lost by banking", "To stop the airplane from rolling further", "To correct for adverse yaw"],
                answer: 0,
                explanation: "Banking uses part of the lift to turn. A slightly higher angle of attack makes enough extra lift for the upward part to equal the weight again."),
            QuizQuestion(
                id: "ball", prompt: "In a right turn, the ball has moved to the right of center. The airplane is",
                choices: ["skidding, and needs left rudder", "slipping, and needs left rudder", "slipping, and needs right rudder"],
                answer: 2,
                explanation: "The right is the inside of a right turn, and a ball on the inside means a slip. Step on the ball: use right rudder, or a little less bank."),
            QuizQuestion(
                id: "sixty-degrees", prompt: "An airplane weighs 2,400 pounds. In a level turn at 60 degrees of bank, its wings must support about",
                choices: ["2,400 pounds", "3,600 pounds", "4,800 pounds"],
                answer: 2,
                explanation: "The load factor in a level 60 degree turn is 2, so the wings carry twice the weight: 2 times 2,400 is 4,800 pounds."),
            QuizQuestion(
                id: "turn-stall", prompt: "Compared with straight-and-level flight, an airplane in a steep level turn stalls at",
                choices: ["a lower airspeed", "a higher airspeed", "the same airspeed"],
                answer: 1,
                explanation: "The load factor is higher, so the wing reaches its critical angle of attack at a higher airspeed. The critical angle itself does not change."),
        ],
        passMark: 4,
        flightSteps: [
            FlightStep(
                id: "settle", title: "Get settled at 90 knots",
                detail: "You start in the air, in the Cessna 172, already at the right height. Move the power to about 58% straight away and set about +8% trim. On an iPhone or iPad, hold the device comfortably and tap Calibrate. Hold the height and heading for 10 seconds."),
            FlightStep(
                id: "gentle", title: "Turn right 90 degrees, then left 90 degrees",
                detail: "Look around for other airplanes, then tilt right until the bank pointer shows 20 degrees. On a Mac, use the A and D keys to bank. Raise the nose a little and set about 61% power. Start levelling the wings 10 degrees before the new heading and go back to 58%. Hold the heading for 8 seconds, then turn left the same way."),
            FlightStep(
                id: "medium", title: "Turn right 180 degrees, then left 180 degrees",
                detail: "Use 30 degrees of bank this time. You need more nose-up than before and about 65% power. Leave the trim alone, so the nose comes back down by itself when you roll out. Start levelling the wings 15 degrees before the new heading."),
            FlightStep(
                id: "ball", title: "Watch the ball",
                detail: "It slides a little to the inside as you roll in, because of adverse yaw, then settles near the middle. A light touch on the rudder bar toward the turn as you roll in keeps it closer. The flight does not mark you on this, so get the height right first."),
        ],
        references: [
            GroundReference(title: "Pilot's Handbook of Aeronautical Knowledge, FAA-H-8083-25C, chapters 5 and 8",
                            url: "https://www.faa.gov/regulations_policies/handbooks_manuals/aviation/phak"),
            GroundReference(title: "Airplane Flying Handbook, FAA-H-8083-3C, chapter 3",
                            url: "https://www.faa.gov/regulations_policies/handbooks_manuals/aviation/airplane_handbook"),
            GroundReference(title: "Private Pilot for Airplane Category test standards, FAA-S-ACS-6C, task VIII.D",
                            url: "https://www.faa.gov/training_testing/testing/acs/private_airplane_acs_6.pdf"),
        ],
        examQuestions: [
            QuizQuestion(
                id: "x-adverse-yaw", prompt: "Adverse yaw in a turn entry is caused by",
                choices: ["more drag on the rising wing", "too much engine power", "the weight of the fuel in the lower wing"],
                answer: 0,
                explanation: "The aileron on the rising wing hangs down, so that wing makes more lift and also more drag, and pulls the nose its way."),
            QuizQuestion(
                id: "x-lead", prompt: "You are in a 30 degree bank to the left and want to roll out on a heading of 270 degrees. Start to level the wings at about",
                choices: ["270 degrees", "285 degrees", "300 degrees"],
                answer: 1,
                explanation: "Lead by half the bank angle, 15 degrees. In a left turn the numbers go down, so start at 285."),
            QuizQuestion(
                id: "x-utility", prompt: "An airplane in the normal category is built to carry at least how many times its weight without lasting damage?",
                choices: ["2.0", "6.0", "3.8"],
                answer: 2,
                explanation: "3.8 times upward and 1.52 times downward. The utility category goes to 4.4 and the acrobatic one to 6.0."),
        ])
}

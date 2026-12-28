// SKYFORGE — Apache-2.0
// Private Pilot step 4. See GroundReferences.swift for the sources. The power and trim numbers are for the Cessna 172 in
// this simulator; `CourseFlightTests` flies the lesson.

public extension GroundLesson {
    static let climbsAndDescents = GroundLesson(
        id: "gs-climbs-descents",
        title: "Climbs and Descents",
        summary: "What makes an airplane climb, which speed to climb at, and how to stop at exactly the right height.",
        minutes: 6,
        sections: [
            GroundSection(
                id: "climb", heading: "Extra power makes you climb",
                paragraphs: [
                    "It is easy to think that more lift makes an airplane climb. In a steady climb, lift is actually a little less than weight. What lifts you is power left over after beating drag.",
                    "So to climb, you do two things: raise the nose to the climb position, and add full power. If you only raise the nose, you climb for a moment and then slow down.",
                ],
                points: ["A steady climb comes from extra thrust and power, not extra lift."],
                source: "Pilot's Handbook, pages 5-23 and 11-6 to 11-8"),
            GroundSection(
                id: "speeds", heading: "Two climb speeds to know",
                paragraphs: [
                    "Vy is the best rate of climb. It gives you the most height in the least time, and it is your normal climb speed. Vx is the best angle of climb. It gives you the most height in the shortest distance, which helps when trees stand at the end of the runway.",
                    "The higher you go, the thinner the air and the less extra power you have, so the airplane climbs more slowly. The height where it can no longer climb at all is its absolute ceiling, where Vx and Vy meet.",
                ],
                points: ["Vy: most height per minute. Vx: most height per mile."],
                table: GroundTable(["Cessna 172S", "Speed", "Use it"], [
                    ["Vx", "62 knots", "Over obstacles"], ["Vy", "74 knots", "Normal climbs"], ["Best glide", "68 knots", "No engine"]]),
                source: "Pilot's Handbook, pages 11-7 to 11-9; Cessna 172S handbook"),
            GroundSection(
                id: "left", heading: "The airplane wants to turn left",
                paragraphs: [
                    "With high power and a high nose, the airplane pulls to the left. The propeller's twisting force, the air spiralling back from it, and the harder bite of its down-going blade all push the same way. The last one is called P-factor.",
                    "Hold a little right rudder in the climb and keep the ball in the middle.",
                ],
                points: ["High power, high nose: right rudder."],
                source: "Pilot's Handbook, pages 5-30 to 5-32"),
            GroundSection(
                id: "descend", heading: "Coming down on purpose",
                paragraphs: [
                    "To descend at the same speed, take off some power and let the nose drop a little. Part of the weight now pulls you forward and makes up for the missing power.",
                    "With the power at idle you are gliding. The best glide speed takes you furthest over the ground. Flying faster or slower than that, even to stretch the glide, makes you land shorter.",
                ],
                points: ["Pitch for the speed, power for how fast you come down."],
                source: "Pilot's Handbook, page 5-24; Airplane Flying Handbook, chapter 3"),
            GroundSection(
                id: "level", heading: "Stopping at the right height",
                paragraphs: [
                    "An airplane is heavy and does not stop climbing at once. Start to level off early, by about a tenth of your climb or descent rate. Climbing at 600 feet a minute, start 60 feet below.",
                    "After a climb, lower the nose first, let the speed build, then bring the power back. After a descent, add the power and raise the nose together. Then trim.",
                ],
                points: ["Lead the level-off by 10% of your climb rate."],
                source: "Airplane Flying Handbook, chapter 3"),
        ],
        quiz: [
            QuizQuestion(
                id: "vy", prompt: "The speed that gives the greatest gain in altitude in the shortest time is",
                choices: ["Vx", "Vy", "Va"], answer: 1,
                explanation: "Vy is the best rate of climb: the most feet per minute. Vx is the best angle: the most feet per mile."),
            QuizQuestion(
                id: "climb-lift", prompt: "What makes it possible for an airplane to climb steadily?",
                choices: ["Lift that is greater than weight", "A higher angle of attack alone", "Thrust greater than is needed to overcome drag"], answer: 2,
                explanation: "The thrust left over after drag does the climbing. Lift is a little less than weight in a steady climb."),
            QuizQuestion(
                id: "p-factor", prompt: "The left-turning tendency caused by P-factor is strongest at",
                choices: ["high power and a high angle of attack", "low power and a low angle of attack", "high airspeed in a descent"], answer: 0,
                explanation: "With the nose high, the down-going propeller blade takes a bigger bite of air than the up-going one, and high power makes the difference bigger."),
            QuizQuestion(
                id: "lead", prompt: "You are descending at 500 feet per minute. About how far above your new altitude should you start to level off?",
                choices: ["50 feet", "200 feet", "500 feet"], answer: 0,
                explanation: "A tenth of the rate: 500 feet per minute gives a lead of 50 feet."),
            QuizQuestion(
                id: "glide", prompt: "With no engine, you see you may not reach a field while flying at best glide speed. Raising the nose will",
                choices: ["stretch the glide", "make no difference", "shorten the glide"], answer: 2,
                explanation: "Best glide speed already goes the furthest. Any slower and drag rises, so you come down sooner."),
        ],
        passMark: 4,
        flightSteps: [
            FlightStep(id: "settle", title: "Settle at 90 knots",
                       detail: "You start in the air. Set about 58% power and +8% trim, and hold the height and heading for 8 seconds."),
            FlightStep(id: "climb", title: "Climb 500 feet at 74 knots",
                       detail: "Raise the nose and add full power. About +17% trim holds 74 knots. Use a little right rudder. About 60 feet early, lower the nose. As you reach 90 knots, go back to 58% and +8%."),
            FlightStep(id: "descend", title: "Descend 500 feet at 90 knots",
                       detail: "Bring the power back to about 25% and leave the trim alone. The nose drops by itself. That gives a little under 500 feet a minute. Level off 50 feet early with 58%."),
            FlightStep(id: "glide", title: "Climb again, then glide down at 68 knots",
                       detail: "After the second climb, close the throttle. Raise the nose until you slow to 68 knots, trim to about +22%, and hold it there. You come down at about 600 feet a minute. Add power to level off."),
        ],
        references: [.handbook("chapters 5 and 11"), .flying("chapter 3"), .standards("tasks VIII.B and VIII.C")],
        examQuestions: [
            QuizQuestion(
                id: "x-vx", prompt: "After takeoff, which airspeed gives the greatest gain in altitude over a given distance?",
                choices: ["Vy", "Va", "Vx"], answer: 2,
                explanation: "Vx is the best angle of climb: the most height for the distance covered."),
            QuizQuestion(
                id: "x-torque", prompt: "In a single-engine airplane, left-turning tendency is greatest during",
                choices: ["a low-power descent", "a high-power, slow climb", "fast cruise flight"], answer: 1,
                explanation: "Torque, spiralling air and P-factor are all strongest at high power and low airspeed."),
            QuizQuestion(
                id: "x-altitude", prompt: "As altitude increases, an airplane's best rate of climb",
                choices: ["decreases", "increases", "stays the same"], answer: 0,
                explanation: "Thin air gives the engine, the propeller and the wing less to work with, so less extra power is left to climb with."),
        ])
}

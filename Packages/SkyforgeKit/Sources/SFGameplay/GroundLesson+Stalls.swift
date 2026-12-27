// SKYFORGE — Apache-2.0
// Private Pilot step 7. See GroundReferences.swift for the sources.

public extension GroundLesson {
    static let slowFlightAndStalls = GroundLesson(
        id: "gs-stalls",
        title: "Slow Flight and Stalls",
        summary: "Why a wing stalls, how the airplane warns you, and the recovery you should know by heart.",
        minutes: 6,
        sections: [
            GroundSection(
                id: "angle", heading: "A stall is about angle, not speed",
                paragraphs: [
                    "Air can only follow the top of the wing up to a certain angle, the critical angle of attack. Go past it and the air breaks away, lift drops, and the nose falls. That is a stall. The engine has nothing to do with it.",
                    "The critical angle is always the same for a wing. The speed it happens at is not. Weight, bank and a sharp pull all raise the stall speed. An airplane can stall at any speed, in any attitude, at any power.",
                ],
                points: ["Same angle every time. The speed changes."],
                drawing: .stall,
                source: "Pilot's Handbook, pages 5-25 to 5-27"),
            GroundSection(
                id: "slow", heading: "Slow flight",
                paragraphs: [
                    "Just above the stall, everything feels different. The controls are soft, the nose is high, and it takes more power to fly slower, because so much of the drag now comes from making lift.",
                    "This is called the region of reversed command, or the back side of the power curve. You meet it on every landing, so pilots practice it up high.",
                ],
                points: ["Close to the stall, flying slower needs more power, not less."],
                source: "Pilot's Handbook, pages 11-11 and 11-12; Airplane Flying Handbook, chapter 5"),
            GroundSection(
                id: "warning", heading: "The warnings",
                paragraphs: [
                    "The airplane tells you before it stalls. The controls go mushy, the stall horn sounds, the nose points unusually high, and you may feel a shake called buffet. Recover at the first warning in normal flying. In practice, you keep going to see the full stall.",
                ],
                source: "Pilot's Handbook, page 5-26; Airplane Flying Handbook, chapter 5"),
            GroundSection(
                id: "recovery", heading: "The recovery",
                paragraphs: [
                    "Lower the nose. That is the cure, because it brings the angle back down. Then add full power, level the wings, and climb away gently. If you pull up too soon, it stalls again.",
                    "A power-off stall is like one on the approach to land. A power-on stall is like one just after takeoff. Both happen near the ground in real life, which is why the recovery must be a habit.",
                ],
                points: ["Nose down. Full power. Wings level. Climb away."],
                source: "Airplane Flying Handbook, chapter 5"),
            GroundSection(
                id: "spin", heading: "Spins",
                paragraphs: [
                    "If an airplane stalls while it is yawing, one wing can stall more than the other, and it corkscrews down in a spin. Both wings are stalled. The most common trap is skidding the turn from base to final with too much rudder.",
                    "The usual recovery is PARE: Power to idle, Ailerons neutral, Rudder fully against the spin, Elevator forward. When it stops turning, center the rudder and ease out of the dive. Our lesson does not spin the airplane.",
                ],
                points: ["No yaw, no spin: keep the ball in the middle."],
                source: "Airplane Flying Handbook, chapter 5"),
        ],
        quiz: [
            QuizQuestion(
                id: "cause", prompt: "A wing stalls when",
                choices: ["the engine stops producing thrust", "the airspeed drops below the green arc", "it goes past its critical angle of attack"], answer: 2,
                explanation: "Only the angle matters. The wing stalls at the same angle at any speed, weight or power."),
            QuizQuestion(
                id: "first-action", prompt: "What is the first action to recover from a stall?",
                choices: ["Reduce the angle of attack by lowering the nose", "Add full power and hold the nose up", "Level the wings with the ailerons"], answer: 0,
                explanation: "Nothing else works until the air follows the wing again. Lower the nose, then power, then wings."),
            QuizQuestion(
                id: "spin", prompt: "During a spin to the left, which wing is stalled?",
                choices: ["Only the left wing", "Both wings", "Only the right wing"], answer: 1,
                explanation: "Both are stalled, the inside one more deeply. An airplane has to be stalled before it can spin."),
            QuizQuestion(
                id: "frost", prompt: "Stall speed will be higher than normal when the airplane",
                choices: ["is at a higher weight", "is flying with full flaps", "is at a lower weight"], answer: 0,
                explanation: "More weight needs more lift, so the wing reaches its critical angle at a higher speed. Flaps lower the stall speed."),
            QuizQuestion(
                id: "base-to-final", prompt: "Which mistake in the turn from base to final is most likely to lead to a spin?",
                choices: ["Flying the turn at 70 knots with 20 degrees of bank", "Pushing extra rudder toward the runway while pulling the nose up", "Starting the turn too early"], answer: 1,
                explanation: "Extra rudder skids the airplane and pulling back stalls it. Stall plus yaw makes a spin, and there is no height to recover."),
        ],
        passMark: 4,
        flightSteps: [
            FlightStep(id: "slow", title: "Slow flight at 60 knots",
                       detail: "You start at 4,100 feet, over the water. Bring the power back to about 35% and raise the nose as you slow down, to hold your height. At 60 knots, set about 48% power and +38% trim. Hold it for 20 seconds."),
            FlightStep(id: "power-off", title: "Power-off stall",
                       detail: "Close the throttle and keep raising the nose, about one knot a second, until it stalls. Then lower the nose just below the horizon, add full power, and climb away once you pass 60 knots."),
            FlightStep(id: "power-on", title: "Power-on stall",
                       detail: "Get level again at 80 to 90 knots. Then add full power and raise the nose slowly and steadily. It goes surprisingly high. When it stalls, lower the nose and climb away. A sharp pull at high speed does not count."),
            FlightStep(id: "height", title: "Keep your height",
                       detail: "A good recovery here loses about 100 feet. More than 200 costs you points."),
        ],
        references: [.handbook("chapters 5 and 11"), .flying("chapter 5"), .standards("tasks VII.A to VII.D")],
        examQuestions: [
            QuizQuestion(
                id: "x-angle", prompt: "The angle of attack at which an airplane wing stalls will",
                choices: ["increase if the center of gravity moves forward", "remain the same regardless of weight", "change with an increase in weight"], answer: 1,
                explanation: "The critical angle belongs to the wing's shape. Weight changes the speed, not the angle."),
            QuizQuestion(
                id: "x-spin-condition", prompt: "In what flight condition must an airplane be placed in order to spin?",
                choices: ["Stalled", "In a steep diving spiral", "Partly stalled with one wing low"], answer: 0,
                explanation: "Without a stall there is no spin. A fast spiral dive is something else: the wings are still flying."),
            QuizQuestion(
                id: "x-frost", prompt: "How does frost on the wings affect takeoff?",
                choices: ["It only adds a little weight", "It helps the air follow the wing", "It can stop the airplane from lifting off at its normal speed"], answer: 2,
                explanation: "Frost is rough and makes the air break away early, so the wing stalls at a smaller angle. Clean all of it off."),
        ])
}

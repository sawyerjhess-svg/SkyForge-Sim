// SKYFORGE — Apache-2.0
// Private Pilot step 10. See GroundReferences.swift for the sources.

public extension GroundLesson {
    static let radioAndTower = GroundLesson(
        id: "gs-radio",
        title: "Radio and Tower",
        summary: "Who to talk to, what to say, what to read back, and what to do when the radio dies.",
        minutes: 6,
        sections: [
            GroundSection(
                id: "say", heading: "Four things in every call",
                paragraphs: [
                    "Say who you are calling, who you are, where you are, and what you want. \"Monterey Tower, Skyhawk one two three alpha bravo, ten miles north, landing, with information Charlie.\"",
                    "Listen before you talk, and think before you press the button. If you are new, add \"student pilot\". Controllers slow down and help.",
                ],
                points: ["Who, who, where, what."],
                source: "Pilot's Handbook, pages 14-22 and 14-23; Aeronautical Information Manual, chapter 4"),
            GroundSection(
                id: "alphabet", heading: "Letters and numbers",
                paragraphs: [
                    "On a noisy radio, B, D and P sound the same, so every letter has a word. The runway, your heading and your call sign are said digit by digit: runway two seven, heading zero niner zero. Nine is \"niner\". Heights are said in thousands and hundreds: two thousand five hundred.",
                ],
                table: GroundTable(["Letters", "Said as"], [
                    ["A B C D E", "Alfa, Bravo, Charlie, Delta, Echo"], ["F G H I J", "Foxtrot, Golf, Hotel, India, Juliett"],
                    ["K L M N O", "Kilo, Lima, Mike, November, Oscar"], ["P Q R S T", "Papa, Quebec, Romeo, Sierra, Tango"],
                    ["U V W X Y Z", "Uniform, Victor, Whiskey, X-ray, Yankee, Zulu"]]),
                source: "Pilot's Handbook, pages 14-22 and 14-23; Aeronautical Information Manual, chapter 4"),
            GroundSection(
                id: "readback", heading: "Reading back",
                paragraphs: [
                    "Read back every clearance to take off, land, cross or hold short of a runway, with the runway number and your call sign. If you did not understand, say \"say again\". Never guess.",
                    "\"Line up and wait\" means go onto the runway and stop there. It is not a takeoff clearance. \"Cleared for the option\" means you may touch and go, stop and go, make a low pass, or land.",
                ],
                points: ["Hold short instructions are always read back."],
                source: "Pilot's Handbook, pages 14-33 to 14-35"),
            GroundSection(
                id: "tower", heading: "With a tower, and without",
                paragraphs: [
                    "At a towered airport, first listen to the recorded information, called ATIS: wind, runway in use, altimeter setting. Then call ground control to taxi, and tower for the runway.",
                    "At an airport without a tower, everybody talks on one shared frequency, the CTAF. Announce where you are and what you will do next: \"Marina traffic, Skyhawk three alpha bravo, left downwind, runway two niner, Marina.\" Start listening and talking about 10 miles out.",
                ],
                table: GroundTable(["Frequency", "Used for"], [["ATIS", "Recorded airport information"], ["Ground", "Taxiing"], ["Tower", "Runway, and the air near it"], ["CTAF", "Self-announcing, no tower"], ["121.5", "Emergencies"]]),
                source: "Pilot's Handbook, pages 14-2 to 14-5 and 14-22"),
            GroundSection(
                id: "transponder", heading: "Transponder codes",
                paragraphs: [
                    "The transponder answers radar with a four-digit code. Visual flights use 1200 unless a controller gives another. When asked to \"ident\", press the ident button once, and only then.",
                    "Three codes are for trouble. Take care not to pass through them by accident while changing codes.",
                ],
                table: GroundTable(["Code", "Means"], [["1200", "Visual flight"], ["7500", "Hijack"], ["7600", "Radio failure"], ["7700", "Emergency"]]),
                source: "Pilot's Handbook, page 14-25; Aeronautical Information Manual, chapter 4"),
            GroundSection(
                id: "light-gun", heading: "When the radio fails",
                paragraphs: [
                    "Set 7600, stay outside or above the pattern until you see how traffic flows, then join it and watch the tower. It talks to you with a colored light. Rock your wings to answer by day, and flash your lights at night.",
                ],
                table: GroundTable(["Light", "On the ground", "In the air"], [
                    ["Steady green", "Cleared for takeoff", "Cleared to land"], ["Flashing green", "Cleared to taxi", "Come back to land"],
                    ["Steady red", "Stop", "Give way, keep circling"], ["Flashing red", "Taxi clear of the runway", "Airport unsafe, do not land"],
                    ["Flashing white", "Go back to your start", "Not used"], ["Red and green", "Extreme caution", "Extreme caution"]]),
                source: "14 CFR 91.125; Pilot's Handbook, pages 14-23 and 14-24"),
        ],
        quiz: [
            QuizQuestion(
                id: "steady-green", prompt: "In flight, a steady green light from the tower means",
                choices: ["give way and keep circling", "you are cleared to land", "come back for landing"], answer: 1,
                explanation: "Steady green clears you to land in the air, and to take off on the ground. Flashing green in the air means come back to land."),
            QuizQuestion(
                id: "line-up", prompt: "The tower says \"line up and wait\". You should",
                choices: ["enter the runway, line up, and stop there", "take off as soon as you are lined up", "stop at the hold short line"], answer: 0,
                explanation: "You may go onto the runway but not take off. Wait for the words \"cleared for takeoff\"."),
            QuizQuestion(
                id: "ctaf", prompt: "Arriving at an airport without a tower, you should start announcing your position about",
                choices: ["when turning final", "3 miles out", "10 miles out"], answer: 2,
                explanation: "Ten miles gives others time to find you, and you time to build a picture of who is there."),
            QuizQuestion(
                id: "squawk", prompt: "Which code should you set if your radio fails?",
                choices: ["7600", "7700", "7500"], answer: 0,
                explanation: "7600 is a radio failure, 7700 an emergency and 7500 a hijack."),
            QuizQuestion(
                id: "atis", prompt: "ATIS is the continuous broadcast of recorded information about",
                choices: ["nearby aircraft on radar", "routine, non-control information at busy airports", "weather along your whole route"], answer: 1,
                explanation: "It has the wind, the visibility, the altimeter setting and the runway in use, so controllers do not have to repeat them."),
        ],
        passMark: 4,
        flightSteps: [
            FlightStep(id: "clearance", title: "Get your takeoff clearance",
                       detail: "You are lined up on the runway with the engine running. Hold the brake and wait. When the tower clears you, tap the readback that repeats it correctly. Your call sign here is N100."),
            FlightStep(id: "pattern", title: "Take off and fly the pattern",
                       detail: "Full power, nose up at 55 knots, 74 in the climb. Follow the headings around to the left at 1,000 feet above the field, about 1,150 on the altimeter."),
            FlightStep(id: "land", title: "Read back your landing clearance, then land",
                       detail: "There is other traffic, so the clearance may come early or late. Read each one back before you act on it. A wrong readback or a landing without a clearance costs points."),
        ],
        references: [.handbook("chapter 14"), .flightRules, .informationManual, .standards("task III.A")],
        examQuestions: [
            QuizQuestion(
                id: "x-flashing-red", prompt: "While you are taxiing, the tower shows you a flashing red light. You should",
                choices: ["stop where you are", "go back to your starting point", "taxi clear of the runway in use"], answer: 2,
                explanation: "Flashing red on the ground means get off the runway. Steady red means stop."),
            QuizQuestion(
                id: "x-altitude", prompt: "The correct way to say 4,500 feet on the radio is",
                choices: ["\"four thousand five hundred\"", "\"four point five\"", "\"forty-five hundred feet\""], answer: 0,
                explanation: "Say the thousands and then the hundreds."),
            QuizQuestion(
                id: "x-1200", prompt: "Unless ATC asks for something else, what transponder code should you use for a flight under visual rules?",
                choices: ["7700", "1200", "0000"], answer: 1,
                explanation: "1200 is the standard code for visual flight."),
            QuizQuestion(
                id: "x-lost-radio", prompt: "Your radio fails on the way to an airport with a tower in Class D airspace. If the weather is good, you should",
                choices: ["watch the traffic flow, enter the pattern, and look for light signals", "land at once without joining the pattern", "circle until the radio works"], answer: 0,
                explanation: "Join the flow and watch the tower for the light signals."),
        ])
}

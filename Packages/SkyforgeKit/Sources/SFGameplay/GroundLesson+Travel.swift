// SKYFORGE — Apache-2.0
// Private Pilot steps 21 to 24. See GroundReferences.swift for the sources. The trip table uses the cross-country
// mission's own legs and wind: its headings are true, because the simulator has no magnetic variation.

public extension GroundLesson {
    static let tripPlanning = GroundLesson(
        id: "gs-trip",
        title: "Planning a Trip",
        summary: "From a line on a chart to a heading, a time and a fuel figure, and how to find your way by looking outside.",
        minutes: 8,
        sections: [
            GroundSection(
                id: "find", heading: "Finding your way by eye",
                paragraphs: [
                    "Pilotage means flying from one landmark to the next: a river, a highway, an airport. Dead reckoning means working out heading, speed and time beforehand, then flying the numbers. Pilots use both, and each checks the other.",
                    "Pick landmarks you cannot mistake for another, about every 10 miles. A lake with a dam is good. A small road is not.",
                ],
                points: ["Hold the chart so that it points the way you fly."],
                source: "Pilot's Handbook, pages 16-12 to 16-17"),
            GroundSection(
                id: "plan", heading: "Course, wind, heading",
                paragraphs: [
                    "Draw the line and measure its angle from true north. That is your true course. Correct it for wind and you have the true heading.",
                    "A compass points to magnetic north, not true north. The difference is the variation, printed on the chart. Subtract east, add west: \"east is least, west is best\". The compass has a small error of its own, called deviation, shown on a card beside it.",
                ],
                points: ["Course, wind, variation, deviation.", "East is least, west is best."],
                drawing: .windTriangle,
                source: "Pilot's Handbook, pages 16-6 to 16-11 and 16-13"),
            GroundSection(
                id: "sums", heading: "Speed, time and fuel",
                paragraphs: [
                    "Measure miles along the side of the chart, where one minute of latitude is one nautical mile. Time is distance divided by the speed over the ground, times 60. Fuel is time in hours times what the engine burns: about 9 gallons an hour in our 172.",
                    "24 miles at 96 knots takes 15 minutes. At 9 gallons an hour that burns a little over 2 gallons. Add fuel for starting, taxiing and climbing, and the 30 minutes you must keep, or an hour if you are wise.",
                ],
                points: ["Minutes = miles ÷ speed × 60."],
                source: "Pilot's Handbook, pages 16-11 and 16-12"),
            GroundSection(
                id: "example", heading: "Today's trip",
                paragraphs: [
                    "Monterey to Marina to Salinas and home. The wind is from 158 degrees at 8 knots, and we fly at 90 knots. Each leg gets a heading and a time. The headings here are true, because the simulator has no variation. In a real airplane you would take off about 13 degrees.",
                    "Write down the time over each point. If a leg takes longer than planned, so will the rest, and you will need more fuel.",
                ],
                table: GroundTable(["Leg", "Heading", "Time"], [["Monterey to Marina, 7 miles", "039°", "4½ min"], ["Marina to Salinas, 7½ miles", "103°", "5 min"], ["Salinas to home, 8½ miles", "245°", "6 min"]]),
                source: "Pilot's Handbook, pages 16-17 to 16-21"),
            GroundSection(
                id: "flight-plan", heading: "File, open, close",
                paragraphs: [
                    "A VFR flight plan is optional, and it is only there so that someone looks for you. File it with Flight Service, open it when you take off, and close it when you land. No one closes it for you, not even the tower. If it is still open 30 minutes after you were due, they start to search.",
                    "On the way, ask a controller for flight following. They watch you on radar and point out other airplanes when they have time.",
                ],
                points: ["Close your flight plan."],
                source: "Pilot's Handbook, pages 16-21 and 16-22"),
            GroundSection(
                id: "lost", heading: "If you get lost",
                paragraphs: [
                    "Climb, communicate, confess, comply. Higher up you see further and radios reach further. Call someone, say that you are lost, and do what they say. Keep an eye on your fuel, and do not wander about.",
                ],
                points: ["Climb. Communicate. Confess. Comply."],
                source: "Pilot's Handbook, page 16-34"),
        ],
        quiz: [
            QuizQuestion(
                id: "time", prompt: "How long does it take to fly 30 nautical miles at a groundspeed of 90 knots?",
                choices: ["15 minutes", "20 minutes", "33 minutes"], answer: 1,
                explanation: "30 divided by 90 is a third of an hour, or 20 minutes."),
            QuizQuestion(
                id: "variation", prompt: "Your true heading is 100 degrees and the variation is 13 degrees east. The magnetic heading is",
                choices: ["087 degrees", "113 degrees", "100 degrees"], answer: 0,
                explanation: "East is least, so subtract: 100 minus 13 is 87."),
            QuizQuestion(
                id: "close", prompt: "Who closes your VFR flight plan after you land at an airport with a tower?",
                choices: ["The tower", "It closes by itself", "You do, with Flight Service"], answer: 2,
                explanation: "Towers do not close VFR flight plans. If you forget, a search begins 30 minutes after you were due."),
            QuizQuestion(
                id: "pilotage", prompt: "Pilotage is navigation by",
                choices: ["looking at landmarks", "radio signals", "working out headings and times"], answer: 0,
                explanation: "Working out headings and times is dead reckoning."),
            QuizQuestion(
                id: "fuel", prompt: "The engine burns 9 gallons an hour and the trip takes 1 hour 20 minutes. How much fuel does the trip itself use?",
                choices: ["9 gallons", "10.8 gallons", "12 gallons"], answer: 2,
                explanation: "One and a third hours times 9 is 12 gallons. Reserve and taxi fuel come on top."),
        ],
        passMark: 4,
        flightSteps: [
            FlightStep(id: "takeoff", title: "Take off and turn to 039 degrees",
                       detail: "Climb at 74 knots to about 2,600 feet on the altimeter. Look for the coast: Marina lies just behind the beach, north-east of you."),
            FlightStep(id: "marina", title: "Marina, then Salinas",
                       detail: "Level off at 90 knots, with 58% power and +8% trim. Over Marina, turn right to 103 degrees and climb to about 3,100 feet. Check the time you take against the plan."),
            FlightStep(id: "home", title: "Turn for home on 245 degrees",
                       detail: "Start down early: about 25% power and 90 knots. You want 2,100 feet on the way back, and then 1,150 in the pattern."),
            FlightStep(id: "land", title: "Join the pattern and land",
                       detail: "Left downwind, base and final, just like the pattern lesson. The whole trip takes about 25 minutes, so sit back."),
        ],
        references: [.handbook("chapter 16"), .informationManual, .standards("tasks I.D and VI.A")],
        examQuestions: [
            QuizQuestion(
                id: "x-latitude", prompt: "One minute of latitude is equal to",
                choices: ["one statute mile", "one nautical mile", "one kilometer"], answer: 1,
                explanation: "It holds anywhere on Earth. A minute of longitude gets shorter toward the poles."),
            QuizQuestion(
                id: "x-lost", prompt: "A pilot who is unsure of the position should first",
                choices: ["descend to read a road sign", "land in the nearest field", "climb, and call for help on the radio"], answer: 2,
                explanation: "Height lets you see further and be heard further away."),
            QuizQuestion(
                id: "x-groundspeed", prompt: "An airplane covers 6 nautical miles in 4 minutes. Its groundspeed is",
                choices: ["90 knots", "80 knots", "120 knots"], answer: 0,
                explanation: "Sixty minutes hold fifteen lots of 4 minutes, and 15 times 6 is 90."),
            QuizQuestion(
                id: "x-deviation", prompt: "Deviation in a magnetic compass is caused by",
                choices: ["the difference between true and magnetic north", "metal and electrical equipment in the airplane", "the turning of the Earth"], answer: 1,
                explanation: "The airplane itself disturbs the compass a little. The card beside it shows how much."),
        ])

    static let navigationAids = GroundLesson(
        id: "gs-navigation",
        title: "Navigation Aids and Diversions",
        summary: "Using a VOR and GPS, and changing your mind quickly when the weather does.",
        minutes: 6,
        sections: [
            GroundSection(
                id: "vor", heading: "VOR: lines from a station",
                paragraphs: [
                    "A VOR is a radio beacon on the ground. Think of a wheel with 360 spokes. Each spoke is a radial, named for the magnetic direction it runs away from the station. If you are on the 090 radial, you are east of it.",
                    "Tune the station, and listen to its Morse code to be sure it is the right one and working. No code means do not use it.",
                ],
                points: ["Radials point away from the station.", "No Morse code: do not trust it."],
                source: "Pilot's Handbook, pages 16-22 and 16-23"),
            GroundSection(
                id: "needle", heading: "Reading the needle",
                paragraphs: [
                    "Turn the course knob until the needle is in the middle. The flag then says TO or FROM: whether that course takes you to the station or away from it. Fly the course and keep the needle centered by turning toward it.",
                    "The instrument does not know which way your nose points. If you fly the opposite way to the course you set, the needle works backward. To fly to a station, center the needle with a TO flag.",
                    "Each dot is 2 degrees off course, and the full swing is 10.",
                ],
                points: ["Flying to it? Set the course with a TO flag.", "Turn toward the needle."],
                source: "Pilot's Handbook, pages 16-23 to 16-27"),
            GroundSection(
                id: "gps", heading: "GPS",
                paragraphs: [
                    "GPS measures its distance to satellites. It needs four for your position and height, and one more to check that none of them is wrong. That check is called RAIM.",
                    "It is very good, and so it is easy to stop looking outside. Keep the database up to date, know where you are without it, and carry a chart.",
                ],
                source: "Pilot's Handbook, pages 16-30 to 16-34"),
            GroundSection(
                id: "divert", heading: "Changing your plan",
                paragraphs: [
                    "Weather ahead, a sick passenger, a rough engine or less fuel than planned: all are good reasons to land somewhere else. Decide early, while it is still easy.",
                    "Turn toward the new airport first, using a rough heading. Note the time. Then work out the distance, the time and the fuel, and look up the runway and the frequencies. Your thumb is about 10 miles wide on a sectional chart, near enough.",
                ],
                points: ["Turn first, then do the sums."],
                source: "Pilot's Handbook, page 16-34; FAA-S-ACS-6C, task VI.C"),
        ],
        quiz: [
            QuizQuestion(
                id: "radial", prompt: "You are directly south of a VOR. Which radial are you on?",
                choices: ["360", "180", "090"], answer: 1,
                explanation: "Radials run outward from the station, so south of it is the 180 radial. Your heading does not matter."),
            QuizQuestion(
                id: "to", prompt: "The needle is centered with 270 set and a TO flag. To fly to the station, fly a course of",
                choices: ["270 degrees", "090 degrees", "180 degrees"], answer: 0,
                explanation: "TO means that the course you set leads to the station. You are east of it."),
            QuizQuestion(
                id: "satellites", prompt: "How many satellites does GPS need to work out position and altitude?",
                choices: ["Two", "Three", "Four"], answer: 2,
                explanation: "Four for position and altitude, and at least five to check itself."),
            QuizQuestion(
                id: "divert-first", prompt: "You decide to divert. What should you do first?",
                choices: ["Turn toward the new airport on a rough heading", "Work out the exact time and fuel", "Close your flight plan"], answer: 0,
                explanation: "Every minute you spend working things out on the old heading takes you further away."),
            QuizQuestion(
                id: "identify", prompt: "You tune a VOR and hear no Morse code. This means",
                choices: ["you are too high", "it is under repair or should not be trusted", "it works, but only for distance"], answer: 1,
                explanation: "The code is taken off while a station is being worked on, even if the needle still moves."),
        ],
        passMark: 4,
        flightSteps: [
            FlightStep(id: "course", title: "Head for Salinas",
                       detail: "You start in the air at about 3,100 feet. Hold 90 knots with 58% power and +8% trim, on the heading you are given."),
            FlightStep(id: "divert", title: "Divert to Marina",
                       detail: "When the objective changes, turn left at once to the new heading, about 025 degrees. Then start down to about 2,100 feet. It is less than two minutes away."),
            FlightStep(id: "circle", title: "Circle left over Marina",
                       detail: "At 2,100 feet, bank left 20 degrees with about 60% power and look down at the runway. You go around once to check the wind and the traffic, as you would in real life before landing."),
        ],
        references: [.handbook("chapter 16"), .standards("tasks VI.B, VI.C and VI.D")],
        examQuestions: [
            QuizQuestion(
                id: "x-from", prompt: "The needle is centered with 030 set and a FROM flag. The airplane is",
                choices: ["northeast of the station", "southwest of the station", "northwest of the station"], answer: 0,
                explanation: "You are on the 030 radial, which runs out to the northeast."),
            QuizQuestion(
                id: "x-dots", prompt: "On a VOR indicator, a needle moved all the way to one side shows that you are off course by",
                choices: ["2 degrees", "5 degrees", "10 degrees or more"], answer: 2,
                explanation: "Each dot is 2 degrees, and there are five to each side."),
            QuizQuestion(
                id: "x-raim", prompt: "In GPS, RAIM is used to",
                choices: ["make the map brighter", "check that the satellite signals can be trusted", "find the nearest airport"], answer: 1,
                explanation: "It compares signals from at least five satellites to find a bad one."),
        ])

    static let nightFlying = GroundLesson(
        id: "gs-night",
        title: "Night Flying",
        summary: "How your eyes change in the dark, the tricks they play, and what the airplane needs after sunset.",
        minutes: 6,
        sections: [
            GroundSection(
                id: "eyes", heading: "Your eyes at night",
                paragraphs: [
                    "The middle of your eye sees color and detail but needs light. The edges see in the dark. So at night, do not look straight at a dim light: look 5 to 10 degrees beside it, and you will see it better. Move your eyes slowly.",
                    "It takes about 30 minutes in the dark for your eyes to adapt, and one bright light can undo it. Keep the cockpit dim and use a weak red or white flashlight. Red light makes red lines on a chart hard to see.",
                ],
                points: ["Look beside it, not at it.", "30 minutes to adapt."],
                source: "Pilot's Handbook, pages 17-19 to 17-25"),
            GroundSection(
                id: "lights", heading: "Lights on airplanes",
                paragraphs: [
                    "Position lights must be on from sunset to sunrise: red on the left wing, green on the right, and white on the tail. They tell you which way another airplane is going. If you see a red light and a green one, it is coming straight at you.",
                    "A red light alone, on your right, means it is crossing from right to left. It has the right of way. A white light alone means you are behind it.",
                ],
                points: ["Red is on the left, green on the right."],
                table: GroundTable(["You see", "It is"], [["Red and green", "Coming toward you"], ["Red only", "Flying to your left"], ["Green only", "Flying to your right"], ["White only", "Going away"]]),
                source: "Airplane Flying Handbook, chapter 11; 14 CFR 91.209"),
            GroundSection(
                id: "three-nights", heading: "Three different nights",
                paragraphs: [
                    "The rules use the word night in three ways. Lights go on at sunset. Flight time counts as night from the end of evening twilight to the start of morning twilight. For carrying passengers, night runs from an hour after sunset to an hour before sunrise.",
                    "Night flight also needs more on board: position lights, a red or white beacon, spare fuses you can reach if the airplane uses them, and a landing light if someone pays for the flight. Spare fuel goes up to 45 minutes.",
                ],
                table: GroundTable(["For", "Night is"], [["Lights on", "Sunset to sunrise"], ["Logging time", "End to start of twilight"], ["Passengers", "1 hour after sunset to 1 hour before sunrise"]]),
                source: "14 CFR 1.1, 61.57, 91.151, 91.205 and 91.209"),
            GroundSection(
                id: "illusions", heading: "Tricks of the dark",
                paragraphs: [
                    "Coming in over water or dark land with no lights, you feel higher than you are and fly too low. This is the black hole. Use the PAPI lights and the altimeter, not your feeling.",
                    "A narrow runway, or one that slopes up, also makes you feel too high. A wide one makes you feel too low. If you stare at one light in the dark, it seems to move by itself.",
                    "After takeoff there may be no horizon at all. Fly by the instruments and keep climbing until you are safely up.",
                ],
                points: ["Black hole: you feel high and fly too low.", "Climb by the instruments, not by feel."],
                source: "Pilot's Handbook, pages 17-10 to 17-12 and 17-25 to 17-27"),
        ],
        quiz: [
            QuizQuestion(
                id: "off-center", prompt: "The best way to spot other aircraft at night is to",
                choices: ["stare straight at where you expect them", "move your eyes quickly over the whole sky", "look slightly to the side of where you are looking for them"], answer: 2,
                explanation: "The edges of the eye work better in dim light than the center."),
            QuizQuestion(
                id: "red-green", prompt: "At night you see a steady red light and a green light ahead at your height. The other airplane is",
                choices: ["coming toward you", "flying away from you", "crossing to the left"], answer: 0,
                explanation: "You can only see both wingtip lights from the front. Turn right to pass."),
            QuizQuestion(
                id: "adapt", prompt: "About how long do eyes need to adapt fully to the dark?",
                choices: ["5 minutes", "30 minutes", "2 hours"], answer: 1,
                explanation: "About half an hour, and a bright light starts the clock again."),
            QuizQuestion(
                id: "black-hole", prompt: "On a night approach over dark land without lights, pilots tend to",
                choices: ["fly too low", "fly too high", "fly too fast"], answer: 0,
                explanation: "With nothing to see below, the runway seems lower and you feel too high, so you go down too early."),
            QuizQuestion(
                id: "position-lights", prompt: "Position lights must be on",
                choices: ["from one hour after sunset", "only in controlled airspace", "from sunset to sunrise"], answer: 2,
                explanation: "Sunset to sunrise. The one-hour rule is about landings for carrying passengers."),
        ],
        passMark: 4,
        flightSteps: [
            FlightStep(id: "lights", title: "Turn on the lights",
                       detail: "It is dark, and you are lined up. Open the systems tab and switch on the beacon, the position lights, the strobes and the landing light."),
            FlightStep(id: "takeoff", title: "Take off into the dark",
                       detail: "Full power, nose up at 55 knots. Then look at the instruments: wings level, 74 knots, climbing. There is little to see ahead."),
            FlightStep(id: "pattern", title: "Fly the pattern",
                       detail: "Left turns at about 1,150 feet on the altimeter. The runway lights show you where you are."),
            FlightStep(id: "land", title: "Land by the lights",
                       detail: "Fly 65 knots on final and keep the runway's shape steady in the window. Start the flare when the lights at the far end begin to look level with you."),
        ],
        references: [.flying("chapter 11"), .handbook("chapter 17"), .flightRules, .standards("task XI.A")],
        examQuestions: [
            QuizQuestion(
                id: "x-crossing", prompt: "At night you see only a steady red light to your right, at your height. Who has the right of way?",
                choices: ["You do", "The other airplane", "Nobody, both must stop"], answer: 1,
                explanation: "Red is its left wing, so it is crossing from right to left, and it is on your right."),
            QuizQuestion(
                id: "x-narrow", prompt: "A runway narrower than you are used to can make you feel that you are",
                choices: ["higher than you really are", "lower than you really are", "faster than you really are"], answer: 0,
                explanation: "So you fly a lower approach than normal. Check the PAPI and the altimeter."),
            QuizQuestion(
                id: "x-night-fuel", prompt: "Spare fuel for a night flight under visual rules must last at least",
                choices: ["20 minutes", "30 minutes", "45 minutes"], answer: 2,
                explanation: "Forty-five minutes at normal cruise after the first planned landing point."),
        ])

    static let decisions = GroundLesson(
        id: "gs-decisions",
        title: "Human Factors and Decisions",
        summary: "How your body and your habits can let you down in the air, and simple tools to decide well.",
        minutes: 7,
        sections: [
            GroundSection(
                id: "oxygen", heading: "Too little oxygen, too much breathing",
                paragraphs: [
                    "Hypoxia is too little oxygen. The danger is that you feel fine, even happy, while your judgment goes. Blue nails, a headache and slow thinking are signs. Get oxygen or go lower. The rules ask pilots to use oxygen above 12,500 feet if it lasts more than 30 minutes, always above 14,000, and to offer it to passengers above 15,000.",
                    "Hyperventilation is breathing too fast, often from fear. You feel dizzy, with tingling fingers. Slow your breathing, talk out loud, or breathe into a paper bag.",
                    "A leaking heater can let in carbon monoxide, which has no smell. If you get a headache and feel sleepy, turn the heat off, open the vents, and land.",
                ],
                points: ["Hypoxia feels good. That is the danger."],
                source: "Pilot's Handbook, pages 17-3 to 17-5 and 17-12; 14 CFR 91.211"),
            GroundSection(
                id: "senses", heading: "When your body lies",
                paragraphs: [
                    "Without a horizon, your inner ear cannot tell a turn from level flight. Pilots who fly by eye into cloud often lose control within minutes. Trust the instruments, even when every feeling says otherwise.",
                    "After scuba diving, wait before you fly: 12 hours after a simple dive for flights up to 8,000 feet, and 24 hours after one with stops on the way up, or for any flight higher than that.",
                ],
                points: ["In cloud, believe the instruments."],
                source: "Pilot's Handbook, pages 17-6 to 17-9 and 17-18"),
            GroundSection(
                id: "attitudes", heading: "Five dangerous attitudes",
                paragraphs: [
                    "Most accidents come from decisions, not from broken parts. Five ways of thinking cause a lot of them, and each has a sentence to answer it with. Everybody has these thoughts. The skill is to notice them.",
                ],
                table: GroundTable(["Attitude", "Sounds like", "Answer"], [
                    ["Anti-authority", "Don't tell me", "Follow the rules. They are usually right."], ["Impulsivity", "Do it quickly", "Not so fast. Think first."],
                    ["Invulnerability", "It won't happen to me", "It could happen to me."], ["Macho", "I can do it", "Taking chances is foolish."], ["Resignation", "What's the use", "I'm not helpless. I can make a difference."]]),
                source: "Pilot's Handbook, pages 2-4 to 2-6"),
            GroundSection(
                id: "checks", heading: "Check yourself, then the flight",
                paragraphs: [
                    "Before you fly, ask IMSAFE about yourself: Illness, Medication, Stress, Alcohol, Fatigue, Emotion. Many ordinary cold and allergy medicines are not allowed for flying, because they make you slow.",
                    "Then PAVE for the flight: the Pilot, the Aircraft, the enVironment, and External pressures, such as people waiting for you. Write down your own limits for each on a calm day, and stick to them.",
                ],
                points: ["IMSAFE for you, PAVE for the flight."],
                source: "Pilot's Handbook, pages 2-7 to 2-9 and 17-12 to 17-17"),
            GroundSection(
                id: "pressure", heading: "The trap of getting there",
                paragraphs: [
                    "\"Get-there-itis\" is wanting to arrive so much that you stop seeing the danger. Together with bad weather it has killed many good pilots. Always have a second plan: a hotel, a rental car, another day.",
                    "When something changes in the air, use 3P: Perceive what is different, Process what it means for you, and Perform the best action. Then look again. Use all the help you have: controllers, passengers, checklists.",
                ],
                points: ["Perceive, process, perform.", "Staying on the ground is always an option."],
                source: "Pilot's Handbook, pages 2-13 to 2-18 and 2-20 to 2-24"),
        ],
        quiz: [
            QuizQuestion(
                id: "invulnerable", prompt: "What is the answer to the thought \"it won't happen to me\"?",
                choices: ["\"Not so fast. Think first.\"", "\"It could happen to me.\"", "\"Follow the rules.\""], answer: 1,
                explanation: "That thought is called invulnerability."),
            QuizQuestion(
                id: "hypoxia", prompt: "Hypoxia is",
                choices: ["too little oxygen in the body", "too much oxygen in the body", "gas bubbles in the joints"], answer: 0,
                explanation: "It dulls your judgment while you feel well, so you may not notice it."),
            QuizQuestion(
                id: "disoriented", prompt: "A pilot who feels disoriented in cloud should",
                choices: ["trust the feeling of the body", "look down at the floor for a moment", "rely on the flight instruments"], answer: 2,
                explanation: "The inner ear cannot tell up from down without something to see. The instruments can."),
            QuizQuestion(
                id: "first-step", prompt: "Good decision making in the air starts with",
                choices: ["noticing that something has changed", "asking a passenger what to do", "keeping to the original plan"], answer: 0,
                explanation: "Perceive comes first. You cannot deal with a change you have not seen."),
            QuizQuestion(
                id: "scuba", prompt: "After a scuba dive that needed stops on the way up, wait before flying at least",
                choices: ["4 hours", "12 hours", "24 hours"], answer: 2,
                explanation: "Gas dissolved in your body needs time to leave, or it can form bubbles when the pressure falls."),
        ],
        passMark: 4,
        references: [.handbook("chapters 2 and 17"), .flightRules, .standards("tasks I.H and the risk parts of every task")],
        examQuestions: [
            QuizQuestion(
                id: "x-hyperventilation", prompt: "A nervous passenger breathes fast and feels dizzy with tingling fingers. This is most likely",
                choices: ["hypoxia", "hyperventilation", "carbon monoxide poisoning"], answer: 1,
                explanation: "Ask them to slow their breathing or talk. If you are high up, think of hypoxia as well."),
            QuizQuestion(
                id: "x-oxygen", prompt: "Pilots must use oxygen for a flight of more than 30 minutes at cabin altitudes above",
                choices: ["10,000 feet", "14,000 feet", "12,500 feet"], answer: 2,
                explanation: "Above 12,500 up to 14,000 feet after 30 minutes, and always above 14,000."),
            QuizQuestion(
                id: "x-pressure", prompt: "In the PAVE checklist, the E stands for",
                choices: ["external pressures", "engine", "emergency"], answer: 0,
                explanation: "Pilot, aircraft, environment, external pressures."),
            QuizQuestion(
                id: "x-carbon-monoxide", prompt: "A common source of carbon monoxide in a small airplane is",
                choices: ["the battery", "a leaking exhaust around the cabin heater", "the avionics fan"], answer: 1,
                explanation: "Many small airplanes heat the cabin with air that passes around the exhaust."),
        ])
}

// SKYFORGE — Apache-2.0
// Private Pilot step 5. See GroundReferences.swift for the sources.

public extension GroundLesson {
    static let engineAndSystems = GroundLesson(
        id: "gs-engine",
        title: "Engine and Systems",
        summary: "What is under the cowling, how fuel and electricity get around, and how to start from completely off.",
        minutes: 7,
        sections: [
            GroundSection(
                id: "engine", heading: "How the engine works",
                paragraphs: [
                    "The 172's engine has four cylinders and works in four strokes: intake, compression, power, exhaust. It makes 180 horsepower and turns the propeller directly.",
                    "Two magnetos make the sparks. They are little generators driven by the engine, so the engine keeps running even if the battery dies. There are two for safety, and because two sparks burn the fuel better.",
                    "Air cools the engine, and oil does a lot of the cooling too. High power in a slow climb makes it hot. To cool it, lower the nose for more air, use less power, or make the mixture richer.",
                ],
                points: ["The magnetos do not need the battery."],
                source: "Pilot's Handbook, pages 7-2 to 7-4 and 7-15 to 7-17"),
            GroundSection(
                id: "mixture", heading: "Fuel and mixture",
                paragraphs: [
                    "The red lever sets the mixture of fuel and air. Air gets thinner as you climb, so the same fuel becomes too much. Pulling the lever back a little, called leaning, brings the mixture right again. Pulled all the way, it stops the engine, which is how you shut down.",
                    "If the fuel is a lower grade than the engine needs, or the mixture is too lean at high power, the fuel can explode instead of burning evenly. That is detonation, and it breaks engines.",
                    "Our 172 has fuel injection. Many older trainers have a carburetor, where ice can form even on a warm day, most easily between about 20 and 70 degrees Fahrenheit in damp air. The first sign with a fixed propeller is a drop in rpm, and the cure is carburetor heat.",
                ],
                points: ["Climb: lean a little. Shut down: pull the mixture all the way."],
                source: "Pilot's Handbook, pages 7-9 to 7-11 and 7-18 to 7-20"),
            GroundSection(
                id: "fuel", heading: "Checking the fuel",
                paragraphs: [
                    "Before the first flight of the day and after refuelling, drain a little fuel from each sump into a clear cup. Look for water, which sinks to the bottom, and for dirt, and check the color. The common grade, 100LL, is blue.",
                    "Fill the tanks after the last flight of the day. That leaves no room for damp air, which would leave water behind overnight. And look into the tanks yourself: fuel gauges are not very accurate.",
                ],
                source: "Pilot's Handbook, pages 7-25 to 7-29"),
            GroundSection(
                id: "electric", heading: "Battery and alternator",
                paragraphs: [
                    "The battery starts the engine. Once it runs, the alternator powers everything and charges the battery. If the ammeter shows the battery discharging in flight, the alternator has stopped. Turn off what you do not need and land soon, because the radios and lights now run on the battery alone.",
                    "The engine itself does not care. It has its magnetos.",
                ],
                source: "Pilot's Handbook, page 7-30"),
            GroundSection(
                id: "walk-around", heading: "The walk around",
                paragraphs: [
                    "Before you start, walk around the airplane with the checklist in your hand. Look for loose or bent parts, move the controls, check the tires, the propeller and the lights, and make sure that the pitot tube and the static port are clear. Measure the fuel and the oil yourself. Take off covers, ropes and the control lock.",
                    "The simulator cannot show this part, so remember it for the real airplane.",
                ],
                points: ["Always use the written checklist."],
                source: "Airplane Flying Handbook, chapter 2"),
            GroundSection(
                id: "start", heading: "The start and the run-up",
                paragraphs: [
                    "Always start with a checklist. Switch on the beacon so people know the propeller is about to turn, look all around, and call \"Clear!\" After the start, check the oil pressure first. If it does not rise within about 30 seconds, shut down.",
                    "Before takeoff comes the run-up. At 1,800 rpm, switch to one magneto and then the other. A small drop is normal, about 100 rpm, and the two drops should be close to each other. No drop at all is a bad sign: that magneto may not be switching off, and then the propeller can kick the engine into life when someone moves it by hand.",
                ],
                points: ["After start, oil pressure first.", "Magneto check: a small drop is good, none is not."],
                source: "Pilot's Handbook, pages 7-15 to 7-18; Airplane Flying Handbook, chapter 2"),
        ],
        quiz: [
            QuizQuestion(
                id: "magnetos", prompt: "If the battery and alternator both fail in flight, the engine of a typical training airplane will",
                choices: ["keep running, because the magnetos make their own electricity", "stop at once", "run only at idle"], answer: 0,
                explanation: "The magnetos are driven by the engine and do not need the airplane's electrical system."),
            QuizQuestion(
                id: "leaning", prompt: "The main reason to lean the mixture as you climb is to",
                choices: ["cool the engine", "make up for the thinner air", "stop carburetor ice"], answer: 1,
                explanation: "Thinner air weighs less, so the same amount of fuel would make the mixture too rich."),
            QuizQuestion(
                id: "carb-ice", prompt: "With a fixed-pitch propeller, the first sign of carburetor ice is most likely",
                choices: ["a rough engine", "a rise in oil temperature", "a loss of rpm"], answer: 2,
                explanation: "Ice narrows the carburetor's throat, less air gets in and the rpm falls. Roughness comes later."),
            QuizQuestion(
                id: "fill-tanks", prompt: "Filling the fuel tanks after the last flight of the day helps to",
                choices: ["keep moisture out of the tanks", "keep the tanks in shape", "warm the fuel for the next start"], answer: 0,
                explanation: "Full tanks have no room for damp air, so water cannot condense inside them as they cool."),
            QuizQuestion(
                id: "oil", prompt: "What should you check first after starting the engine?",
                choices: ["The fuel gauges", "The oil pressure", "The radios"], answer: 1,
                explanation: "An engine without oil pressure is damaged within moments. Shut it down if the pressure does not come up."),
        ],
        passMark: 4,
        flightSteps: [
            FlightStep(id: "power", title: "Wake it up",
                       detail: "You are on the runway with everything off and the systems tab open. Turn on the battery, then the beacon. The line under the objective always names the next switch."),
            FlightStep(id: "start", title: "Start the engine",
                       detail: "Fuel selector to Both, mixture to rich, magnetos to Both. Look around, then hold the starter until the engine runs by itself. Check the oil pressure. Then turn on the alternator and the avionics."),
            FlightStep(id: "run-up", title: "Do the run-up",
                       detail: "Leave the parking brake set and bring the throttle up to 1,800 rpm. Switch the magnetos to Right, back to Both, then to Left, and back to Both. Watch the rpm drop by 50 to 100 each time. Then close the throttle."),
            FlightStep(id: "taxi", title: "Taxi and stop",
                       detail: "Release the parking brake and add a little power to start rolling. Steer with the rudder bar and keep it under 20 knots. After the marker, close the throttle and brake to a stop."),
        ],
        references: [.handbook("chapter 7"), .flying("chapter 2"), .standards("tasks I.G, II.B, II.C, II.D and II.F")],
        examQuestions: [
            QuizQuestion(
                id: "x-detonation", prompt: "Detonation can occur when the pilot",
                choices: ["uses a higher grade of fuel than specified", "uses a lower grade of fuel than specified", "sets the mixture too rich"], answer: 1,
                explanation: "Fuel of too low a grade explodes under pressure instead of burning smoothly."),
            QuizQuestion(
                id: "x-cooling", prompt: "In a climb the engine temperatures go above the normal range. One way to cool the engine is to",
                choices: ["lower the nose and climb at a higher airspeed", "lean the mixture further", "raise the nose and climb more slowly"], answer: 0,
                explanation: "More airspeed means more cooling air. A richer mixture and less power help too."),
            QuizQuestion(
                id: "x-carb-heat", prompt: "Applying carburetor heat will",
                choices: ["lean the mixture", "increase engine power", "enrich the mixture"], answer: 2,
                explanation: "Warm air is thinner, so the same fuel meets less air. The mixture gets richer and the engine makes a little less power."),
        ])
}

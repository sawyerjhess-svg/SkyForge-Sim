// SKYFORGE — Apache-2.0
// Private Pilot step 18. See GroundReferences.swift for the sources.

public extension GroundLesson {
    static let airspaceAndCharts = GroundLesson(
        id: "gs-airspace",
        title: "Airspace and Charts",
        summary: "The invisible shapes around airports, what you need to enter each one, and how to read the chart.",
        minutes: 8,
        sections: [
            GroundSection(
                id: "classes", heading: "Six classes",
                paragraphs: [
                    "The sky is divided into classes with letters. The busier the airport, the more is asked of you. A starts at 18,000 feet and is for instrument flights only. G is uncontrolled and lies close to the ground.",
                    "B, C and D sit around airports with towers. B looks like an upside-down wedding cake over the biggest ones. E is nearly everything else that is controlled.",
                ],
                points: ["The bigger the airport, the bigger the cake."],
                drawing: .airspace,
                source: "Pilot's Handbook, pages 15-1 to 15-3"),
            GroundSection(
                id: "enter", heading: "What you need to go in",
                paragraphs: [
                    "For Class B you must hear the words \"cleared into Class Bravo\" with your call sign. For C and D it is enough that the controller answers you by your call sign. \"Aircraft calling, stand by\" does not count, but \"Skyhawk three alpha bravo, stand by\" does.",
                    "You also need a transponder and ADS-B Out in and above Class B and C, within 30 miles of the main Class B airports, and above 10,000 feet unless you are close to the ground.",
                ],
                table: GroundTable(["Class", "To enter", "On the chart"], [
                    ["A", "Instrument clearance", "Not shown"], ["B", "Clearance", "Solid blue"], ["C", "Two-way radio", "Solid magenta"],
                    ["D", "Two-way radio", "Dashed blue"], ["E", "Nothing", "Magenta, dashed at ground, shaded from 700 ft"], ["G", "Nothing", "Not shown"]]),
                source: "Pilot's Handbook, pages 15-2 and 15-8; 14 CFR 91.126 to 91.135, 91.215 and 91.225"),
            GroundSection(
                id: "weather", heading: "Clear enough to see",
                paragraphs: [
                    "Flying by eye needs a minimum view, and distance from clouds so nobody pops out in front of you. For most places it is 3 miles, and 500 feet below, 1,000 above and 2,000 beside any cloud. Pilots say 3-152, like a Cessna 152.",
                    "Above 10,000 feet airplanes are faster, so it is 5 miles, 1,000 above and below, and 1 mile to the side. At an airport with controlled airspace down to the ground, you also need a ceiling of 1,000 feet.",
                    "With less than that, you can ask the tower for a special VFR clearance: 1 mile and clear of clouds. At night it is only for pilots and airplanes ready for instrument flight.",
                ],
                table: GroundTable(["Airspace", "See", "From clouds"], [
                    ["B", "3 miles", "Clear of them"], ["C, D, E below 10,000 ft", "3 miles", "500 below, 1,000 above, 2,000 beside"],
                    ["E from 10,000 ft", "5 miles", "1,000 below, 1,000 above, 1 mile beside"], ["G low, day", "1 mile", "Clear of them"],
                    ["G low, night", "3 miles", "500 below, 1,000 above, 2,000 beside"]]),
                source: "14 CFR 91.155 and 91.157"),
            GroundSection(
                id: "special", heading: "Places to avoid or watch",
                paragraphs: [
                    "Prohibited areas are closed to you. Restricted areas hold dangers such as gunfire, and you need permission while they are active. In a military operations area, a MOA, you may fly, but keep a sharp lookout. In an alert area there is a lot of training.",
                    "Temporary flight restrictions, TFRs, appear around big events, fires and important people. Check for them before every flight.",
                ],
                points: ["Check for TFRs before every flight."],
                source: "Pilot's Handbook, pages 15-3 to 15-7"),
            GroundSection(
                id: "chart", heading: "Reading a sectional chart",
                paragraphs: [
                    "On a sectional chart, one inch is about 7 nautical miles. A blue airport has a tower and a magenta one does not. The big blue numbers, like a 4 with a small 5, tell the height that clears everything in that box: 4,500 feet above the sea.",
                    "Next to a tower or mast stand two numbers. The upper one is the height of its top above the sea. The one in brackets is its height above the ground.",
                    "Airspace heights are written like a fraction in hundreds of feet: 41 over 12 means from 1,200 to 4,100 feet.",
                ],
                points: ["Blue airport: tower. Magenta: no tower."],
                source: "Pilot's Handbook, pages 16-2 and 16-3; FAA Aeronautical Chart Users' Guide"),
        ],
        quiz: [
            QuizQuestion(
                id: "class-c", prompt: "Before entering Class C airspace, a pilot must",
                choices: ["receive the words \"cleared into Class Charlie\"", "establish two-way radio contact with ATC", "file a flight plan"], answer: 1,
                explanation: "Contact is made when the controller answers with your call sign. Only Class B needs a clearance."),
            QuizQuestion(
                id: "class-e-minimums", prompt: "In Class E airspace below 10,000 feet, visual flight needs a visibility of 3 miles and what distance above clouds?",
                choices: ["500 feet", "2,000 feet", "1,000 feet"], answer: 2,
                explanation: "500 below, 1,000 above, 2,000 beside."),
            QuizQuestion(
                id: "magenta", prompt: "An airport drawn in magenta on a sectional chart",
                choices: ["has no control tower", "is closed", "has a control tower"], answer: 0,
                explanation: "Blue airports have a tower, magenta ones do not."),
            QuizQuestion(
                id: "moa", prompt: "A visual flight inside an active military operations area",
                choices: ["is not allowed", "needs a clearance", "is allowed, with extra care"], answer: 2,
                explanation: "You may go in, but call the controlling agency and look out for fast jets."),
            QuizQuestion(
                id: "mef", prompt: "A large 12 with a small 5 beside it in a box on the chart means",
                choices: ["the highest terrain and obstacles are below 12,500 feet above the sea", "the airspace starts at 12,500 feet above the ground", "the magnetic variation is 12.5 degrees"], answer: 0,
                explanation: "It is the maximum elevation figure: flying at that height above sea level clears everything known in the box."),
        ],
        passMark: 4,
        flightSteps: [
            FlightStep(id: "plan", title: "Look at the shapes first",
                       detail: "Two made-up areas are in force for this flight, near the runway and out on the way. They are practice shapes, not the real airspace around Monterey. The objective line tells you how close you are."),
            FlightStep(id: "route", title: "Fly around the first",
                       detail: "You start in the air at 90 knots, with 58% power and +8% trim. Follow the heading to the first marker. Do not cut the corner."),
            FlightStep(id: "under", title: "Stay under the second",
                       detail: "It has a floor, like a layer of the wedding cake. Descend 500 feet at 90 knots, with about 25% power, before you reach it. Then hold that height until you are at the marker."),
            FlightStep(id: "inside", title: "Stay out",
                       detail: "If you enter either area, the flight ends and you start again. In real life it is a letter from the FAA."),
        ],
        references: [.handbook("chapters 15 and 16"), .flightRules, .standards("task I.E")],
        examQuestions: [
            QuizQuestion(
                id: "x-class-b", prompt: "To fly into Class B airspace, a private pilot needs",
                choices: ["only two-way radio contact", "a specific clearance from ATC", "an instrument rating"], answer: 1,
                explanation: "Wait for the words \"cleared into Class Bravo\"."),
            QuizQuestion(
                id: "x-class-g", prompt: "By day in Class G airspace, 1,000 feet above the ground, the least visibility for visual flight is",
                choices: ["1 mile", "3 miles", "5 miles"], answer: 0,
                explanation: "One mile and clear of clouds, up to 1,200 feet above the ground."),
            QuizQuestion(
                id: "x-class-a", prompt: "Class A airspace starts at",
                choices: ["10,000 feet above sea level", "14,500 feet above sea level", "18,000 feet above sea level"], answer: 2,
                explanation: "From 18,000 feet to flight level 600, on instrument flight plans only."),
            QuizQuestion(
                id: "x-special-vfr", prompt: "A private pilot without an instrument rating may get a special VFR clearance",
                choices: ["by day only", "at any time", "at night only"], answer: 0,
                explanation: "At night the pilot and the airplane must both be ready for instrument flight."),
            QuizQuestion(
                id: "x-dashed-blue", prompt: "A dashed blue line around an airport on a sectional chart shows",
                choices: ["Class B", "Class D", "Class E from the ground"], answer: 1,
                explanation: "Dashed blue is Class D. Dashed magenta is Class E that reaches the ground."),
        ])
}

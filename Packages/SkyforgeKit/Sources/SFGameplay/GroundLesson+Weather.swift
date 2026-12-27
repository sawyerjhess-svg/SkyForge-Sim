// SKYFORGE — Apache-2.0
// Private Pilot steps 19 and 20, lessons with no flight. See GroundReferences.swift for the sources. Printed tables of
// winds aloft ended on November 3, 2026, and area forecasts and most text AIRMETs earlier; the handbook still shows them.

public extension GroundLesson {
    static let weather = GroundLesson(
        id: "gs-weather",
        title: "Weather",
        summary: "What moves the air, how clouds and fog form, and the weather that is dangerous to a small airplane.",
        minutes: 8,
        sections: [
            GroundSection(
                id: "wind", heading: "The sun drives the wind",
                paragraphs: [
                    "The sun heats the ground unevenly. Warm air rises, cooler air flows in below it, and that is wind. Air moves from high pressure to low, and the turning Earth bends it to the right in the northern hemisphere. So it spins clockwise out of a high and counterclockwise into a low.",
                    "By day, land warms faster than water, and a sea breeze blows in from the sea. At night it turns around.",
                ],
                points: ["Highs usually mean good weather, lows bad."],
                source: "Pilot's Handbook, pages 12-3 to 12-11"),
            GroundSection(
                id: "moisture", heading: "Moisture, clouds and fog",
                paragraphs: [
                    "Warm air can hold more water. Cool it enough and the water shows itself. That temperature is the dew point. When temperature and dew point come within about 3 degrees Celsius, expect fog or low cloud.",
                    "To guess how high cumulus clouds start, take the difference between temperature and dew point in Celsius, divide by 2.5, and you have thousands of feet above the ground.",
                    "On clear, calm nights the ground cools and radiation fog forms in low places. When damp air drifts over a cold surface, as on the coast at Monterey, you get advection fog. Wind clears the first kind and only moves or lifts the second.",
                ],
                points: ["Temperature close to dew point: think fog."],
                source: "Pilot's Handbook, pages 12-12 to 12-16"),
            GroundSection(
                id: "stability", heading: "Smooth air and bumpy air",
                paragraphs: [
                    "If air that is pushed up keeps rising, it is unstable. If it sinks back, it is stable. When it gets colder quickly with height, the air is unstable.",
                ],
                table: GroundTable(["", "Stable air", "Unstable air"], [["Clouds", "Flat layers", "Tall heaps"], ["Ride", "Smooth", "Bumpy"], ["Visibility", "Poor, haze", "Good"], ["Rain", "Steady", "Showers"]]),
                source: "Pilot's Handbook, pages 12-12 and 12-13"),
            GroundSection(
                id: "fronts", heading: "Fronts",
                paragraphs: [
                    "A front is where two masses of air meet. A cold front moves quickly, pushes warm air up steeply, and can bring a narrow line of storms, then clear, gusty weather. A warm front moves slowly and brings wide, low clouds and rain well ahead of it.",
                    "You can tell that you have crossed one: the temperature changes, and the wind always does.",
                ],
                points: ["The wind always shifts across a front."],
                source: "Pilot's Handbook, pages 12-18 to 12-22"),
            GroundSection(
                id: "storms", heading: "Thunderstorms",
                paragraphs: [
                    "A thunderstorm needs three things: moist air, unstable air, and something to lift it. It grows with updrafts only, the cumulus stage. When rain starts to fall it is mature, and most dangerous. When only downdrafts are left, it is dying.",
                    "Stay at least 20 miles away. Never fly under one or try to go between two. Some send down a microburst, a column of falling air that spreads out on the ground: first a headwind lifts you, then a tailwind drops you.",
                ],
                points: ["Stay 20 miles away.", "Rain starting means the storm is mature."],
                source: "Pilot's Handbook, pages 12-22 to 12-25"),
            GroundSection(
                id: "ice-shear", heading: "Ice, wind shear and mountains",
                paragraphs: [
                    "Ice forms on the airplane when it is at or below freezing and you fly through visible water: cloud or rain. Freezing rain builds it fastest. A 172 is not made for ice. Turn back or go where it is warmer.",
                    "Wind shear is a sudden change of wind over a short distance. Expect it near storms and fronts, and when still, cold air lies under a strong wind on a clear night. Lens-shaped clouds standing over mountains warn of strong, rough waves.",
                ],
                points: ["Visible water plus freezing: ice."],
                source: "Pilot's Handbook, pages 12-11, 12-12 and 12-24"),
        ],
        quiz: [
            QuizQuestion(
                id: "fog", prompt: "If the temperature and dew point are close together and getting closer, what is most likely?",
                choices: ["Fog or low clouds", "Clear skies", "Strong gusty winds"], answer: 0,
                explanation: "The air is nearly full of water. A little more cooling makes it visible."),
            QuizQuestion(
                id: "stable", prompt: "A sign of stable air is",
                choices: ["showers and good visibility", "smooth air, haze and flat clouds", "tall cumulus clouds"], answer: 1,
                explanation: "Without rising currents the air is smooth, and dust and haze stay near the ground."),
            QuizQuestion(
                id: "needs", prompt: "What does a thunderstorm need in order to form?",
                choices: ["A cold front and strong winds", "High pressure and dry air", "Moisture, unstable air and a lifting force"], answer: 2,
                explanation: "All three have to be there. Take one away and there is no storm."),
            QuizQuestion(
                id: "ice", prompt: "What two conditions let ice form on an airplane in flight?",
                choices: ["Visible moisture and a surface at or below freezing", "Any temperature below freezing and dry air", "High humidity and strong winds"], answer: 0,
                explanation: "Without water you can see, such as cloud or rain, it does not ice up in flight."),
            QuizQuestion(
                id: "cloud-base", prompt: "The temperature on the ground is 25°C and the dew point is 15°C. Cumulus clouds would start at about",
                choices: ["2,500 feet above the ground", "4,000 feet above the ground", "10,000 feet above the ground"], answer: 1,
                explanation: "The difference is 10 degrees. 10 divided by 2.5 is 4, so 4,000 feet."),
        ],
        passMark: 4,
        references: [.handbook("chapter 12"), GroundReference(title: "Aviation Weather Handbook, FAA-H-8083-28B", url: "https://www.faa.gov/regulations_policies/handbooks_manuals/aviation"), .standards("task I.C")],
        examQuestions: [
            QuizQuestion(
                id: "x-mature", prompt: "What marks the start of the mature stage of a thunderstorm?",
                choices: ["Lightning inside the cloud", "Rain starting to fall from its base", "The anvil top"], answer: 1,
                explanation: "Falling rain drags air down with it, so up and down currents exist side by side."),
            QuizQuestion(
                id: "x-front", prompt: "One change you will always notice when flying across a front is",
                choices: ["a shift in the wind", "rain", "more cloud"], answer: 0,
                explanation: "Wind direction, speed or both change. Rain and cloud may or may not be there."),
            QuizQuestion(
                id: "x-lenticular", prompt: "Lens-shaped clouds standing still over mountains are a sign of",
                choices: ["calm air", "fog later in the day", "very strong turbulence"], answer: 2,
                explanation: "They show a mountain wave, with strong wind blowing through a cloud that seems to stand still."),
            QuizQuestion(
                id: "x-radiation", prompt: "Radiation fog is most likely",
                choices: ["on a clear, calm night over low, flat land", "over the sea on a windy day", "along a mountain slope in strong wind"], answer: 0,
                explanation: "The ground loses its heat to a clear sky and cools the damp air lying on it."),
        ])

    static let weatherReports = GroundLesson(
        id: "gs-weather-reports",
        title: "Weather Reports",
        summary: "Getting a briefing, and reading the codes that every pilot reads.",
        minutes: 7,
        sections: [
            GroundSection(
                id: "briefing", heading: "Three kinds of briefing",
                paragraphs: [
                    "Flight Service, at 1800wxbrief.com or by phone, briefs you for free. Ask for a standard briefing if you have nothing yet, an abbreviated one to update what you have, and an outlook if you leave six hours or more from now.",
                    "Say that you fly by visual rules, and give your route, height, time and airplane. If you hear \"VFR not recommended\", the choice is still yours, but take it seriously.",
                ],
                table: GroundTable(["Briefing", "When"], [["Standard", "You have no weather yet"], ["Abbreviated", "To update or add"], ["Outlook", "Six hours ahead or more"]]),
                source: "Pilot's Handbook, pages 13-5 and 13-6"),
            GroundSection(
                id: "metar", heading: "METAR: what it is like now",
                paragraphs: [
                    "This is an airport's hourly report. Read it from left to right: place, day and time in UTC, wind, visibility, weather, clouds, temperature and dew point, altimeter.",
                    "KMRY 121753Z 28012G18KT 5SM HZ SCT008 BKN015 16/13 A3002. That is Monterey on the 12th at 17:53 UTC. The wind is from 280 degrees true at 12 knots, gusting 18. You can see 5 miles in haze. There are scattered clouds at 800 feet and a broken layer at 1,500. It is 16 degrees with a dew point of 13, and the altimeter setting is 30.02.",
                    "Cloud heights in it are above the ground, in hundreds of feet. The ceiling is the lowest broken or overcast layer: here 1,500 feet.",
                ],
                points: ["Ceiling: the lowest broken or overcast layer."],
                table: GroundTable(["Code", "Means"], [["FEW, SCT", "Up to half the sky"], ["BKN, OVC", "Over half, all of it"], ["RA, SN, TS", "Rain, snow, thunderstorm"], ["BR, FG, HZ", "Mist, fog, haze"], ["-, +", "Light, heavy"], ["VRB, G", "Variable, gusting"]]),
                source: "Pilot's Handbook, pages 13-6 to 13-8"),
            GroundSection(
                id: "taf", heading: "TAF: what is coming",
                paragraphs: [
                    "A TAF is a forecast for the area within 5 miles of an airport, for 24 or 30 hours, written four times a day. It uses the same codes. FM means from that time on, TEMPO means for less than an hour at a time, and PROB30 means a 30 percent chance.",
                    "WS020/18040KT warns of low wind shear: at 2,000 feet, wind from 180 degrees at 40 knots.",
                ],
                points: ["P6SM: more than 6 miles."],
                source: "Pilot's Handbook, pages 13-9 to 13-11"),
            GroundSection(
                id: "pilots", heading: "Reports from pilots",
                paragraphs: [
                    "Pilots pass on what they find: cloud tops, ice, bumps. In a PIREP, UA is routine and UUA is urgent. OV is where, TM when, FL how high, TP the airplane, SK the sky, TB turbulence and IC ice. Heights here are above the sea. Give one yourself when things are not as forecast.",
                ],
                source: "Pilot's Handbook, pages 13-8 and 13-9"),
            GroundSection(
                id: "warnings", heading: "Warnings",
                paragraphs: [
                    "An AIRMET matters most to small airplanes. There are three kinds. Sierra is for low clouds, poor visibility and hidden mountains. Tango is for moderate turbulence and strong surface winds. Zulu is for moderate ice. Today they come as maps, called G-AIRMETs.",
                    "A SIGMET is worse and is for every airplane: severe ice or turbulence, or dust and ash. A convective SIGMET is for dangerous thunderstorms, tornadoes and large hail. Each one also means severe turbulence, ice and wind shear.",
                ],
                points: ["Sierra sees nothing, Tango shakes, Zulu freezes."],
                source: "Pilot's Handbook, pages 13-11 and 13-12"),
            GroundSection(
                id: "maps", heading: "Maps, and what has changed",
                paragraphs: [
                    "On aviationweather.gov, the Graphical Forecasts for Aviation show clouds, visibility and wind on a map, hour by hour, at the height you choose. On weather charts, blue triangles mark a cold front and red half-circles a warm one.",
                    "The old printed tables of winds aloft ended in November 2026. The map has replaced them, and Flight Service can still tell you the winds. Older books, and maybe a test question or two, still show the tables.",
                    "Airport colors: VFR is a ceiling above 3,000 feet and more than 5 miles. Marginal is 1,000 to 3,000 feet or 3 to 5 miles. Below that it is IFR.",
                ],
                source: "Pilot's Handbook, pages 13-12 to 13-15; aviationweather.gov"),
        ],
        quiz: [
            QuizQuestion(
                id: "ceiling", prompt: "A METAR shows FEW010 SCT025 BKN040 OVC080. What is the ceiling?",
                choices: ["1,000 feet", "2,500 feet", "4,000 feet"], answer: 2,
                explanation: "The lowest broken or overcast layer counts. Few and scattered do not make a ceiling."),
            QuizQuestion(
                id: "wind-code", prompt: "In a METAR, 18014G22KT means the wind is",
                choices: ["from the south at 14 knots, gusting 22", "toward the south at 14 knots, gusting 22", "from 140 degrees at 18 knots, gusting 22"], answer: 0,
                explanation: "Direction it comes from first, in degrees true, then speed, then gusts."),
            QuizQuestion(
                id: "outlook", prompt: "You plan to leave in 10 hours and want to know what to expect. Ask for",
                choices: ["an abbreviated briefing", "an outlook briefing", "a standard briefing"], answer: 1,
                explanation: "Outlook briefings are for departures six hours or more away. Get a standard one closer to the time."),
            QuizQuestion(
                id: "convective", prompt: "A convective SIGMET is issued for",
                choices: ["dangerous thunderstorms and tornadoes", "moderate icing", "surface winds of 30 knots"], answer: 0,
                explanation: "It also covers large hail and lines or areas of storms."),
            QuizQuestion(
                id: "taf-area", prompt: "From which source would you learn the weather expected at your destination airport when you arrive?",
                choices: ["The METAR", "A pilot report", "The TAF"], answer: 2,
                explanation: "The TAF is the airport's forecast. The METAR tells you only what it is like now."),
        ],
        passMark: 4,
        references: [.handbook("chapter 13"), GroundReference(title: "Aviation Weather Center", url: "https://aviationweather.gov"), .standards("task I.C")],
        examQuestions: [
            QuizQuestion(
                id: "x-metar-weather", prompt: "In a METAR, +TSRA BR means",
                choices: ["a heavy thunderstorm with rain, and mist", "light rain and blowing snow", "a thunderstorm in the area with fog"], answer: 0,
                explanation: "Plus is heavy, TS thunderstorm, RA rain, BR mist."),
            QuizQuestion(
                id: "x-altimeter", prompt: "In the report 31/19 A2997, what is the dew point?",
                choices: ["31°C", "19°C", "29.97°C"], answer: 1,
                explanation: "Temperature first, then dew point, both in Celsius. A2997 is the altimeter setting."),
            QuizQuestion(
                id: "x-fm", prompt: "In a TAF, FM041600 VRB04KT P6SM SKC means that from 1600 UTC on the 4th",
                choices: ["the visibility will be exactly 6 miles", "the wind will be from 040 degrees", "the wind will be variable at 4 knots under a clear sky"], answer: 2,
                explanation: "VRB04KT is variable at 4 knots, P6SM is more than 6 miles, and SKC is a clear sky."),
            QuizQuestion(
                id: "x-airmet", prompt: "Which weather would an AIRMET Zulu warn about?",
                choices: ["Icing", "Turbulence", "Low clouds"], answer: 0,
                explanation: "Zulu is ice and freezing levels, Tango turbulence, Sierra low clouds and hidden mountains."),
            QuizQuestion(
                id: "x-pirep", prompt: "In a pilot report, SK BKN035-TOP060 means",
                choices: ["broken clouds from 3,500 to 6,000 feet above the ground", "broken clouds from 3,500 to 6,000 feet above sea level", "smooth air between 3,500 and 6,000 feet"], answer: 1,
                explanation: "A pilot reads the altimeter, so heights in pilot reports are above the sea."),
        ])
}

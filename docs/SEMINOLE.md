# Twin trainer: PA-44-180 Seminole

Status: the model, systems, instruments and sounds run in the app's code and pass unit tests on Linux. Not yet flown on a real iPhone, iPad or Mac.
Not affiliated with or endorsed by the manufacturer. No logos are used; the registration (N44SKY) and paint are invented.

## What is modelled

- `ConstantSpeedEngine` (SFFlightModel): two 180 hp engines, each with throttle, propeller governor, mixture, carburettor heat and cowl flap. Manifold pressure, rpm, fuel flow, oil, cylinder and exhaust temperatures follow from the controls and the air. The propellers turn opposite ways, feather, and hold fine pitch below 950 rpm.
- `Seminole` (SFFlightModel): airframe data, `TwinPowerplant` and the uneven thrust that yaws the aircraft when one engine stops.
- `SeminoleModel` (SFQuickFlight/Seminole): outside, cabin and 79 moving parts. `SeminolePanel` (SFInstruments): the gauges.
- Systems come from SFSystems: 14 V electrics with two alternators, two vacuum pumps, two 55 gal tanks with crossfeed, electric-hydraulic gear, breakers.

## Figures and how close the simulation comes

| Quantity | Published | Simulated |
| --- | --- | --- |
| Takeoff over 50 ft, sea level | 2,200 ft | 2,287 ft |
| Climb, both engines | 1,340 ft/min at sea level | 1,267 ft/min near 1,500 ft |
| Climb, one engine feathered | 212 ft/min at sea level | 149 ft/min at 2,000 ft |
| Climb, one engine windmilling | not published | about -40 ft/min |
| Cruise, 75 percent, 7,000 ft | 162 KTAS | 160 KTAS |

`SeminoleFlightTests`, `ConstantSpeedEngineTests` and `SeminoleModelTests` check these within a tolerance.

## Sources

- [EASA type certificate data sheet A.232](https://www.easa.europa.eu/sites/default/files/dfu/EASA%20TCDS%20EASA.A.232-i3-PA44_Piper.pdf): weights, speeds, control travels, engines, propellers
- [2023 specification sheet](https://www.piper.com/wp-content/uploads/2023/01/2023_Seminole-Single-Spec-Sheet_no_price.pdf): size and headline performance
- [1979 pilot's handbook](https://puc.edu/__data/assets/pdf_file/0017/220373/Piper-Seminole-PA-44-1979-POH-.pdf) and [a second copy](https://www.andrews.edu/cp/aviation/resources/seminole-poh.pdf): performance charts, systems, feathering
- [Middle Georgia State systems packet](https://mga.edu/aviation/knight-flight/aircraft-information-procedures/docs/Seminole_Systems_Packet.pdf) and [Southeastern guide](https://www.se.edu/aviation/wp-content/uploads/sites/4/2023/11/Seminloe-Guide-V1.0.pdf): fuel, electrics, gear

One school checklist says to bank toward the dead engine. That is wrong; the simulation is flown with 2 to 3 degrees toward the working engine.

## Estimates

No drawing or 3D model was copied. These were judged from general knowledge and tuned to the published size: fuselage and nacelle sections, wheelbase and track, tailplane span, some control travels, how the main gear folds, the cabin and panel layout, and the aerodynamic coefficients. The panel mixes round gauges with one electronic flight display and is not a copy of a particular model year.

## Known gaps

- The main wheel wells stay partly open with the gear up. There are no rivets, and the cabin side walls are plain.
- The gear motor has no hydraulic pressure of its own; one vacuum pump cannot fail alone.
- Icing and carburettor ice do not act on this engine model.

# Input device checklist (manual, TestFlight)

Automated tests cover the input logic with simulated devices (`SFInputTests/InputModeMatrixTests`).
They cannot cover real hardware. Run this list on a real device before each TestFlight build.
Record the device, OS, and app build for each row. A row passes only if the behaviour matches the expected result exactly.

## Setup
- Use iPhone or iPad (iOS 26+) and a Mac (macOS 26+) with each device paired first.
- Start a Quick Flight in the default aircraft on KMRY, in calm weather.
- Keep the app in landscape for touch and tilt.

## Touch (iPhone and iPad)
- [ ] Tilt steering is on in a fresh install: banking the device rolls the same way, and leaning the screen back raises the nose.
- [ ] The way the device is held when the flight appears is level flight. Calibrate and Restart take a new level hold.
- [ ] Bank the device steeply, in both landscape directions: the screen does not rotate. Menus rotate again after Close.
- [ ] Settings, "Reverse tilt pitch" swaps nose up and down. "Tilt to steer" off brings back the stick.
- [ ] Hold Brake after landing: the aircraft slows. The Trim arrows move the readout and the nose, and the trim stays when released.
- [ ] In the cockpit, one finger on the view turns the pilot's head: the scene follows the finger, and it stays where you leave it. The centre button brings the default view back.
- [ ] Look around with one finger while another holds the throttle: both respond, and the drag does not move any control.
- [ ] The default cockpit view shows the flight display and the round gauges, and no control covers them. All of them move in flight.
- [ ] Tap an instrument in the cockpit: it opens large, stays live and has no jagged edges. A tap closes it.
- [ ] The info strip along the top matches the flight display. Map credits fade after 10 seconds and return from the menu.
- [ ] The buttons fit without overlap on the smallest iPhone and on an iPad.
- [ ] With tilt off, drag the stick pad: the aircraft rolls and pitches, and the stick springs back when released.
- [ ] Drag the throttle: it holds its value after release.
- [ ] Two fingers, one on each control: both respond at once.
- [ ] Rotate the device to portrait and back: no stuck axes.

## Game controllers (one row per family)
For each: Xbox, PlayStation (DualSense and DualShock), 8BitDo, and any other generic pad.
- [ ] Both sticks, both triggers, and the dpad map as in the default profile.
- [ ] Released triggers read zero throttle, not full (touch throttle is not overridden).
- [ ] Buttons B and X toggle flaps down and up.
- [ ] The left trigger brakes progressively. The right and left shoulders trim nose up and nose down.
- [ ] Connect a second pad: it works alongside the first (multi-pad merge).
- [ ] Disconnect mid-flight: controls stop and the aircraft does not run away.
- [ ] Reconnect: the same pad resumes without reconfiguring.

## Flight hardware (joysticks, yokes, pedals, throttle quadrants)
- [ ] Each axis moves the expected flight control after calibration.
- [ ] Centre and full deflection are reached on each axis (no dead zone past the stop).
- [ ] Throttle quadrant at idle reads zero, and at full reads one.
- [ ] Rudder pedals drive yaw.
- [ ] Hot-plug: unplug and replug the device during flight.

## Keyboard and mouse
- [ ] W, A, S, D, Q, E drive pitch, roll, and yaw with the expected sign.
- [ ] Shift+F and F drive flaps up and down (no double firing).
- [ ] Hold a key in the menu: no repeat actions in flight.
- [ ] Mouse wheel and buttons do what the binding screen shows, if bound.
- [ ] Connect a keyboard to an iPad: keys work without the on-screen keyboard.

## Rebinding
- [ ] Rebind a key: capture works, the new key takes effect, the old key stops.
- [ ] Pressing a key already used shows a conflict and resolves on confirm.
- [ ] Hold a key while starting a capture: it is ignored (no false bind).
- [ ] Export and import a profile: bindings match after re-import.
- [ ] Press Escape during capture: capture cancels.

## Multiple devices together
- [ ] Keyboard plus gamepad in flight: both act, and an analog stick is not cancelled by a held key.
- [ ] Touch plus gamepad connected but idle: touch still flies the aircraft.

## Aircraft systems tab and cold start

- [ ] The slim handle on the side away from the throttle opens the tab with a tap or a pull, and closes it the same way.
- [ ] The throttle, rudder and flaps still work while the tab is open.
- [ ] Hub > Cold start opens on the runway with the engine silent, the propeller still, the displays dark and the tab open.
- [ ] Following the arrow line at the top of the tab step by step starts the engine and ends with the parking brake.
- [ ] The starter turns the propeller only while it is held, and scrolling the tab lets go of it.
- [ ] Flight menu > "On the runway, everything off" does the same for the aircraft being flown, and is missing in lessons and missions.
- [ ] At night the navigation, strobe, beacon, taxi and landing lights follow their switches.
- [ ] VoiceOver reads the handle, each switch and its value, and a double tap on Starter turns it on and off.

## Notes
Log each failing row with device, OS, build, and steps. Name the owning thread (touch, controller, flight hardware, keyboard and mouse, or verification).

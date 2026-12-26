// SKYFORGE — Apache-2.0
// Touch yoke/throttle overlay and the press-to-bind bindings screen. The logic lives in SFInput
// (tested on Linux); these views only collect touches and poll devices.
#if canImport(SwiftUI)
import SwiftUI
import SFInput
#if canImport(GameController)
import SFPlatform
#endif
#if os(iOS)
import UIKit
#endif

#if os(iOS)
/// On-screen flight controls for iPhone and iPad: throttle, rudder, flaps, brake and trim, with device tilt for
/// roll and pitch. The on-screen stick replaces tilt when tilt is turned off or the device has no motion sensor.
/// Each control publishes a DeviceState that the flight mapper reads, so the sensitivity in `TouchLayout` and any
/// rebinding apply. Camera gestures are a separate surface (`CameraGestureSurface`).
public struct TouchFlightControls: View {
    public let layout: TouchLayout
    /// Trim in effect, -1 (nose down) … 1 (nose up), for the readout.
    public let trim: Double
    public let flapsDegrees: Double
    /// Changes when a flight starts or restarts: the current hold then becomes level flight.
    public let flightID: Int
    public var onChange: (InputMapper.DeviceState) -> Void
    @State private var stick = TouchStick(centerX: 0, centerY: 0, radius: 1)
    @State private var throttle = TouchThrottle(minY: 0, maxY: 1, value: 0)
    @State private var rudder = 0.0
    @State private var pressed: Set<String> = []
    @State private var tilt: MotionTiltInput?
    private let tick = Timer.publish(every: 1.0 / 60, on: .main, in: .common).autoconnect()

    public init(layout: TouchLayout, trim: Double, flapsDegrees: Double, flightID: Int, onChange: @escaping (InputMapper.DeviceState) -> Void) {
        self.layout = layout.clamped
        self.trim = trim
        self.flapsDegrees = flapsDegrees
        self.flightID = flightID
        self.onChange = onChange
    }

    private var steersByTilt: Bool { layout.tiltEnabled && (tilt?.isAvailable ?? true) }

    /// The controls keep to the corners, so the instrument panel stays clear in the middle. With the stick shown,
    /// brake sits beside the throttle.
    public var body: some View {
        let c = layout
        HStack(alignment: .bottom, spacing: 16) {
            if c.stickSide == .right {
                throttleAndRudder(c)
                if steersByTilt { Spacer(minLength: 0) }
                brakeColumn(c)
                if !steersByTilt {
                    Spacer(minLength: 0)
                    stickPad(c)
                }
            } else {
                if !steersByTilt {
                    stickPad(c)
                    Spacer(minLength: 0)
                }
                brakeColumn(c)
                if steersByTilt { Spacer(minLength: 0) }
                throttleAndRudder(c)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .opacity(c.opacity)
        .onAppear { syncTilt() }
        .onDisappear {
            tilt?.stop()
            FlightOrientationLock.unlock()
        }
        .onChange(of: flightID) { _, _ in tilt?.recentre() }
        .onReceive(tick) { _ in
            if layout.tiltEnabled { publish() }
        }
    }

    private func syncTilt() {
        guard layout.tiltEnabled else {
            tilt?.stop()
            return
        }
        if tilt == nil { tilt = MotionTiltInput(reversePitch: layout.tiltReversePitch) }
        tilt?.start()
        // Banking the device must not turn the screen.
        if steersByTilt { FlightOrientationLock.lockLandscape() }
    }

    private func publish() {
        var state = TouchControls.deviceState(stick: stick, throttle: throttle, rudder: rudder)
        state.pressed = pressed
        if layout.tiltEnabled, let tilt {
            state.analog.merge(tilt.poll().analog) { _, new in new }
        }
        onChange(state)
    }

    private func stickPad(_ c: TouchLayout) -> some View {
        let side = 200 * c.scale
        return GeometryReader { geo in
            let r = min(geo.size.width, geo.size.height) / 2
            ZStack {
                Circle().fill(FlightOverlay.backing)
                Circle().fill(.white.opacity(0.85)).frame(width: r * 0.35, height: r * 0.35)
                    .offset(x: stick.x * r * 0.75, y: stick.y * r * 0.75)
            }
            .contentShape(Circle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { g in
                    stick = TouchStick(centerX: geo.size.width / 2, centerY: geo.size.height / 2, radius: r * 0.75)
                    stick.touch(atX: g.location.x, y: g.location.y)
                    publish()
                }
                .onEnded { _ in
                    if c.stickSpringReturn { stick.release() }
                    publish()
                })
            .accessibilityLabel("Control stick")
        }
        .frame(width: side, height: side)
    }

    /// The throttle at the screen edge with flaps and trim beside it and the rudder bar under them, so the instruments
    /// stay clear in the middle. The bar narrows when the screen has no room for its full width; the layout priority
    /// sizes it before the other buttons.
    private func throttleAndRudder(_ c: TouchLayout) -> some View {
        VStack(alignment: c.stickSide == .right ? .leading : .trailing, spacing: 10 * c.scale) {
            HStack(alignment: .bottom, spacing: 6 * c.scale) {
                if c.stickSide == .right {
                    throttleLever(c)
                    flapStepper(c)
                    trimStepper(c)
                } else {
                    trimStepper(c)
                    flapStepper(c)
                    throttleLever(c)
                }
            }
            if c.showRudder {
                rudderBar(c)
                    .frame(minWidth: 70 * c.scale, maxWidth: 152 * c.scale)
                    .frame(height: 44 * c.scale)
            }
        }
        .layoutPriority(2)
    }

    /// A thin track with a small handle. The whole pill takes the touch.
    private func throttleLever(_ c: TouchLayout) -> some View {
        let percent = Int((throttle.value * 100).rounded())
        return VStack(spacing: 4 * c.scale) {
            Text("\(percent)%")
                .font(.system(size: 12 * c.scale, weight: .semibold).monospacedDigit())
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.7), radius: 2)
                .accessibilityHidden(true)
            GeometryReader { geo in
                let inset = 14 * c.scale
                let travel = max(1, geo.size.height - 2 * inset)
                ZStack(alignment: .bottom) {
                    Capsule().fill(FlightOverlay.backing)
                    Capsule().fill(FlightOverlay.track).frame(width: 3, height: travel).padding(.bottom, inset)
                    Capsule().fill(.white).frame(width: 3, height: travel * throttle.value).padding(.bottom, inset)
                    Capsule().fill(.white).frame(width: 26 * c.scale, height: 10 * c.scale)
                        .padding(.bottom, inset - 5 * c.scale + travel * throttle.value)
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .contentShape(Capsule())
                .gesture(DragGesture(minimumDistance: 0).onChanged { g in
                    throttle = TouchThrottle(minY: inset, maxY: inset + travel, value: throttle.value)
                    throttle.touch(atY: g.location.y)
                    publish()
                })
                .accessibilityElement()
                .accessibilityLabel("Throttle")
                .accessibilityValue("\(percent) percent")
            }
            .frame(width: 44 * c.scale, height: 160 * c.scale)
        }
    }

    /// Spring-return rudder bar: drag left or right, let go to centre.
    private func rudderBar(_ c: TouchLayout) -> some View {
        GeometryReader { geo in
            ZStack {
                Capsule().fill(FlightOverlay.backing)
                Capsule().fill(FlightOverlay.track).frame(width: geo.size.width * 0.8, height: 3)
                Capsule().fill(.white)
                    .frame(width: 10 * c.scale, height: 26 * c.scale)
                    .offset(x: rudder * geo.size.width * 0.4)
            }
            .contentShape(Capsule())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { g in
                    let half = geo.size.width / 2
                    rudder = max(-1, min(1, (g.location.x - half) / max(1, half * 0.8)))
                    publish()
                }
                .onEnded { _ in
                    rudder = 0
                    publish()
                })
            .accessibilityElement()
            .accessibilityLabel("Rudder")
        }
    }

    @ViewBuilder private func flapStepper(_ c: TouchLayout) -> some View {
        if c.showFlapButtons {
            stepper("Flaps", value: "\(Int(flapsDegrees.rounded()))°", c,
                    up: ("Flaps up", TouchControls.flapsUp), down: ("Flaps down", TouchControls.flapsDown))
        }
    }

    private func trimStepper(_ c: TouchLayout) -> some View {
        stepper("Trim", value: TrimReadout.text(trim), c,
                up: ("Trim up", TouchControls.trimUp), down: ("Trim down", TouchControls.trimDown))
    }

    private func brakeColumn(_ c: TouchLayout) -> some View {
        VStack(spacing: 10 * c.scale) {
            if steersByTilt {
                Button {
                    tilt?.recentre()
                    publish()
                } label: {
                    captioned("Calibrate", symbol: "gyroscope", c)
                        .background(FlightOverlay.backing, in: RoundedRectangle(cornerRadius: Self.corner * c.scale))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Calibrate")
                .accessibilityHint("Makes the way you hold the device now level flight")
            }
            held("Brake", control: TouchControls.brake, c) {
                captioned("Brake", symbol: "brakesignal", c)
            }
            .background(FlightOverlay.backing, in: RoundedRectangle(cornerRadius: Self.corner * c.scale))
        }
    }

    private static let corner = 14.0
    private static let clusterWidth = 48.0

    /// Up arrow, name and value, down arrow in one slim pill.
    private func stepper(_ name: String, value: String, _ c: TouchLayout,
                         up: (title: String, control: String), down: (title: String, control: String)) -> some View {
        VStack(spacing: 0) {
            held(up.title, control: up.control, c) { arrow("chevron.up", c) }
            VStack(spacing: 0) {
                Text(name).font(.system(size: 9 * c.scale, weight: .medium)).foregroundStyle(.white.opacity(0.8))
                Text(value).font(.system(size: 12 * c.scale, weight: .semibold).monospacedDigit()).foregroundStyle(.white)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(width: (Self.clusterWidth - 4) * c.scale)
            .accessibilityElement()
            .accessibilityLabel(name)
            .accessibilityValue(value)
            held(down.title, control: down.control, c) { arrow("chevron.down", c) }
        }
        .background(FlightOverlay.backing, in: RoundedRectangle(cornerRadius: Self.corner * c.scale))
    }

    private func arrow(_ symbol: String, _ c: TouchLayout) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 15 * c.scale, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: Self.clusterWidth * c.scale, height: 44 * c.scale)
    }

    private func captioned(_ name: String, symbol: String, _ c: TouchLayout) -> some View {
        VStack(spacing: 2 * c.scale) {
            Image(systemName: symbol).font(.system(size: 17 * c.scale, weight: .medium))
            Text(name).font(.system(size: 9 * c.scale, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .foregroundStyle(.white)
        .frame(width: 58 * c.scale, height: 52 * c.scale)
        .contentShape(Rectangle())
    }

    /// A touch button: held while the finger is down, so the flight sees a pressed control for those frames.
    private func held(_ title: String, control: String, _ c: TouchLayout,
                      @ViewBuilder label: () -> some View) -> some View {
        label()
            .background(.white.opacity(pressed.contains(control) ? 0.4 : 0), in: RoundedRectangle(cornerRadius: Self.corner * c.scale))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard !pressed.contains(control) else { return }
                    pressed.insert(control)
                    publish()
                }
                .onEnded { _ in
                    pressed.remove(control)
                    publish()
                })
            .accessibilityElement()
            .accessibilityLabel(title)
            .accessibilityAddTraits(.isButton)
    }
}

/// The tilt switches in Settings. They apply to the next flight.
struct TiltSettings: View {
    @State private var touch = TouchSettingsStore.load()
    @State private var saveFailed = false

    var body: some View {
        Toggle("Tilt to steer", isOn: $touch.tiltEnabled)
            .onChange(of: touch) { _, new in
                do { try TouchSettingsStore.save(new); saveFailed = false } catch { saveFailed = true }
            }
        Toggle("Reverse tilt pitch", isOn: $touch.tiltReversePitch)
            .disabled(!touch.tiltEnabled)
        if saveFailed { Text("Tilt settings could not be saved.").font(.footnote) }
    }
}

/// Keeps the app in landscape while the player steers by tilting, so a steep bank does not rotate the screen.
/// The app delegate reports `mask` to UIKit.
@MainActor
public enum FlightOrientationLock {
    public private(set) static var mask: UIInterfaceOrientationMask = .all

    static func lockLandscape() { apply(.landscape) }
    static func unlock() { apply(.all) }

    private static func apply(_ new: UIInterfaceOrientationMask) {
        mask = new
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            var controller = scene.keyWindow?.rootViewController
            while let c = controller {
                c.setNeedsUpdateOfSupportedInterfaceOrientations()
                controller = c.presentedViewController
            }
        }
    }
}

/// Camera gestures for the flight view. A double tap toggles the cockpit view. Outside, a pinch sets the chase
/// distance and a two-finger drag orbits the camera. In the cockpit, a drag turns the pilot's head and a tap picks
/// an instrument. It sits under the controls, so the controls keep their touches.
struct CameraGestureSurface: UIViewRepresentable {
    var inCockpit: Bool
    /// Finger travel in points (y down) and the height of the view.
    var onLook: (_ dx: Double, _ dy: Double, _ viewHeight: Double) -> Void
    var onPinch: (Double) -> Void
    var onDrag: (Double) -> Void
    var onDoubleTap: () -> Void
    /// A single tap in the cockpit, from -1 to 1 right and up from the centre, with the view's width over its height.
    var onTap: (_ x: Double, _ y: Double, _ aspect: Double) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pinched(_:)))
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.panned(_:)))
        pan.minimumNumberOfTouches = inCockpit ? 1 : 2
        pan.maximumNumberOfTouches = 2
        context.coordinator.pan = pan
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped(_:)))
        tap.numberOfTapsRequired = 2
        let single = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tappedOnce(_:)))
        single.require(toFail: tap)
        view.addGestureRecognizer(single)
        pinch.delegate = context.coordinator
        pan.delegate = context.coordinator
        view.addGestureRecognizer(pinch)
        view.addGestureRecognizer(pan)
        view.addGestureRecognizer(tap)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.pan?.minimumNumberOfTouches = inCockpit ? 1 : 2
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: CameraGestureSurface
        weak var pan: UIPanGestureRecognizer?

        init(_ parent: CameraGestureSurface) { self.parent = parent }

        @objc func pinched(_ g: UIPinchGestureRecognizer) {
            guard g.state == .changed, !parent.inCockpit else { return }
            parent.onPinch(Double(g.scale))
            g.scale = 1
        }

        @objc func panned(_ g: UIPanGestureRecognizer) {
            guard g.state == .changed else { return }
            let t = g.translation(in: g.view)
            if parent.inCockpit {
                parent.onLook(Double(t.x), Double(t.y), Double(g.view?.bounds.height ?? 0))
            } else {
                parent.onDrag(Double(t.x))
            }
            g.setTranslation(.zero, in: g.view)
        }

        @objc func tappedOnce(_ g: UITapGestureRecognizer) {
            guard parent.inCockpit, let size = g.view?.bounds.size, size.width > 0, size.height > 0 else { return }
            let p = g.location(in: g.view)
            parent.onTap(Double(p.x / size.width) * 2 - 1, 1 - Double(p.y / size.height) * 2, Double(size.width / size.height))
        }

        @objc func tapped(_ g: UITapGestureRecognizer) {
            parent.onDoubleTap()
        }

        func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            true
        }
    }
}
#endif

/// Bindings screen: lists every axis and action with its current bindings; "Bind" waits for the
/// next key, button or stick movement (Esc cancels, 10 s timeout) and warns about conflicts.
public struct BindingsView: View {
    @State private var profile: BindingProfile = BindingsStore.load()
    @State private var capture: BindingCapture?
    @State private var status = "Choose Bind, then press a key or button, or move a stick. Esc cancels."
    @State private var lastTick: Date?

    public init() {}

    private var rows: [BindingTarget] { FlightAxis.allCases.map { .axis($0) } + FlightAction.allCases.map { .action($0) } }

    public var body: some View {
        List {
            Section { Text(status).font(.footnote) }
            Section("Controls") {
                ForEach(rows, id: \.self) { target in
                    HStack {
                        Text(title(target))
                        Spacer()
                        Text(bound(target)).font(.caption.monospaced()).foregroundStyle(.secondary).lineLimit(2)
                        Button(capture?.target == target ? "Waiting…" : "Bind") { begin(target) }
                            .disabled(capture != nil)
                    }
                }
            }
            Section {
                Button("Restore defaults", role: .destructive) {
                    profile = BindingProfile(name: "User", layer: .device, bindings: [])
                    status = "User bindings cleared; defaults apply." + BindingsStore.saveNote(profile)
                }
            }
        }
        .navigationTitle("Controls")
        .background(TimelineView(.animation(paused: capture == nil)) { tl in
            Color.clear.onChange(of: tl.date) { _, now in tick(now) }
        })
    }

    private func title(_ t: BindingTarget) -> String {
        switch t { case .axis(let a): return a.rawValue.capitalized + " (axis)"; case .action(let a): return a.rawValue }
    }

    private func bound(_ t: BindingTarget) -> String {
        let mapper = InputMapper(profiles: [.defaults, .keyboardMouseDefaults, .touchDefaults, profile])
        let list = mapper.effectiveBindings(context: .flight, aircraftID: nil).filter { $0.target == t }
        return list.isEmpty ? "—" : list.map { b in (b.modifiers.map(\.rawValue).sorted() + [b.control]).joined(separator: "+") }.joined(separator: ", ")
    }

    private func begin(_ t: BindingTarget) {
        let existing = InputMapper(profiles: [.defaults, .keyboardMouseDefaults, .touchDefaults, profile]).effectiveBindings(context: .flight, aircraftID: nil)
        capture = BindingCapture(target: t, existing: existing)
        lastTick = nil
        status = "Waiting for input for \(title(t))…"
    }

    private func tick(_ now: Date) {
        guard var c = capture else { return }
        let dt = lastTick.map { now.timeIntervalSince($0) } ?? 0
        lastTick = now
        #if canImport(GameController)
        let state = GameControllerInput.poll()
        #else
        let state = InputMapper.DeviceState()
        #endif
        let outcome = c.feed(state, dt: dt)
        capture = c
        switch outcome {
        case .waiting: return
        case .cancelled: status = "Cancelled."
        case .timedOut: status = "No input within 10 s."
        case let .captured(b, conflicts):
            profile.bindings.removeAll { $0.target == b.target && $0.device == b.device }
            profile.bindings.append(b)
            let note = BindingsStore.saveNote(profile)
            status = (conflicts.isEmpty ? "Bound \(b.control)."
                : "Bound \(b.control). Also used by: \(conflicts.map { title($0.target) }.joined(separator: ", ")).") + note
        }
        capture = nil
    }
}

/// User binding layer persisted as JSON in Application Support.
public enum BindingsStore {
    static var url: URL? {
        try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("SKYFORGE", isDirectory: true).appendingPathComponent("bindings.json")
    }

    public static func load() -> BindingProfile {
        guard let url, let d = try? Data(contentsOf: url), let p = try? BindingProfile.importJSON(d) else {
            return BindingProfile(name: "User", layer: .device, bindings: [])
        }
        return p
    }

    public enum SaveError: Error { case noApplicationSupport }

    /// Writes the user layer; throws when it could not be stored (the UI says so instead of implying it was kept).
    public static func save(_ p: BindingProfile) throws {
        guard let url else { throw SaveError.noApplicationSupport }
        let d = try p.exportJSON()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try d.write(to: url, options: .atomic)
    }

    /// Saves and returns "" on success, or a sentence saying the change applies to this session only.
    static func saveNote(_ p: BindingProfile) -> String {
        do { try save(p); return "" } catch { return " Not saved (\(error.localizedDescription)): applies until the app quits." }
    }
}
/// Touch layout persisted as JSON in Application Support, next to the bindings file.
public enum TouchSettingsStore {
    static var url: URL? {
        try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("SKYFORGE", isDirectory: true).appendingPathComponent("touch.json")
    }

    /// The stored layout, or the defaults when nothing valid is stored.
    public static func load() -> TouchLayout {
        guard let url, let d = try? Data(contentsOf: url), let layout = try? TouchLayout.decode(d) else { return TouchLayout() }
        return layout
    }

    public static func save(_ layout: TouchLayout) throws {
        guard let url else { throw BindingsStore.SaveError.noApplicationSupport }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try layout.encoded().write(to: url, options: .atomic)
    }
}
#endif

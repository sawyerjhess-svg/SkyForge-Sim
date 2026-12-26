// SKYFORGE — Apache-2.0
// The aircraft systems tab: a slim handle at the screen edge that pulls out the switches and levers of this aircraft.
// `AircraftSystems.panel` decides what is in it, so these views know nothing about any one aircraft.
#if canImport(SwiftUI)
import SwiftUI
import SFSystems

struct SystemsTab: View {
    let systems: AircraftSystems
    @Binding var isOpen: Bool
    var scale = 1.0
    /// The side it slides out from: the one without the throttle, so the engine can be set while the tab is open.
    var edge = HorizontalEdge.trailing
    let set: (SystemControlID, Double) -> Void

    private static let panelWidth = 300.0
    /// Clears the top bar.
    private static let top = 60.0

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            if edge == .trailing {
                Spacer(minLength: 0)
                handle
                if isOpen { panel }
            } else {
                if isOpen { panel }
                handle
                Spacer(minLength: 0)
            }
        }
        .padding(.top, Self.top)
        .padding(.bottom, 12)
        .frame(maxHeight: .infinity, alignment: .top)
        .animation(.snappy(duration: 0.25), value: isOpen)
    }

    /// Outward along the screen: negative x for a tab on the right.
    private var outward: Double { edge == .trailing ? -1 : 1 }

    private var handle: some View {
        let pointsLeft = (edge == .trailing) != isOpen
        return VStack(spacing: 8) {
            Circle().fill(systems.cautions.isEmpty ? Color.clear : Color.orange).frame(width: 7, height: 7)
            Image(systemName: pointsLeft ? "chevron.left" : "chevron.right").font(.system(size: 13, weight: .semibold))
            Image(systemName: "switch.2").font(.system(size: 13, weight: .medium))
        }
        .foregroundStyle(.white)
        .frame(width: 26, height: 76 * scale)
        .background(FlightOverlay.backing, in: RoundedRectangle(cornerRadius: 10))
        .frame(width: FlightOverlay.buttonSize, alignment: edge == .trailing ? .trailing : .leading)
        .contentShape(Rectangle())
        .onTapGesture { isOpen.toggle() }
        .gesture(DragGesture(minimumDistance: 12).onEnded { g in
            let pulled = Double(g.translation.width) * outward
            if abs(pulled) > 20 { isOpen = pulled > 0 }
        })
        .padding(.top, 28)
        .accessibilityElement()
        .accessibilityLabel("Aircraft systems")
        .accessibilityValue(isOpen ? "Open" : (systems.cautions.first ?? "Closed"))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { isOpen.toggle() }
    }

    private var panel: some View {
        let next = systems.nextStep
        return ScrollViewReader { scroll in
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    if let next {
                        Button {
                            withAnimation { scroll.scrollTo(next.control, anchor: .center) }
                        } label: {
                            Label(next.text, systemImage: "arrow.right.circle.fill")
                                .font(.callout.weight(.semibold))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Shows the control")
                    }
                    if !systems.cautions.isEmpty {
                        Text(systems.cautions.joined(separator: " · "))
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .lineLimit(2)
                    }
                    if next == nil && systems.cautions.isEmpty {
                        Text("All systems normal").font(.callout.weight(.semibold))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                Rectangle().fill(.white.opacity(0.15)).frame(height: 1)
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        ForEach(systems.panel) { group in
                            SystemGroupView(group: group, systems: systems, highlighted: next?.control, set: set)
                        }
                    }
                    .padding(14)
                }
                .scrollIndicators(.hidden)
            }
        }
        .foregroundStyle(.white)
        .tint(.green)
        .frame(width: Self.panelWidth)
        .background(Color.black.opacity(0.62), in: RoundedRectangle(cornerRadius: 16))
        .environment(\.colorScheme, .dark)
        .transition(.move(edge: edge == .trailing ? .trailing : .leading).combined(with: .opacity))
    }
}

/// One system: its readouts in a row, then its controls. Circuit breakers stay folded until wanted.
private struct SystemGroupView: View {
    let group: SystemGroup
    let systems: AircraftSystems
    let highlighted: SystemControlID?
    let set: (SystemControlID, Double) -> Void
    @State private var unfolded = false

    private var folds: Bool {
        guard case .breaker = group.controls.first?.id else { return false }
        return true
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if folds {
                DisclosureGroup(isExpanded: $unfolded) { controls } label: { title }
            } else {
                title
                if !group.readouts.isEmpty { readouts }
                controls
            }
        }
    }

    private var title: some View {
        Text(group.title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white.opacity(0.65))
            .accessibilityAddTraits(.isHeader)
    }

    private var readouts: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(group.readouts) { r in
                VStack(alignment: .leading, spacing: 0) {
                    Text(r.value)
                        .font(.callout.weight(.semibold).monospacedDigit())
                        .foregroundStyle(r.caution ? Color.orange : Color.white)
                    Text(r.title).font(.caption2).foregroundStyle(.white.opacity(0.65))
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var controls: some View {
        VStack(spacing: 2) {
            ForEach(group.controls) { control in
                SystemControlRow(control: control, value: systems.value(control.id)) { set(control.id, $0) }
                    .padding(.horizontal, 8)
                    .background(.white.opacity(control.id == highlighted ? 0.16 : 0), in: RoundedRectangle(cornerRadius: 10))
                    .padding(.horizontal, -8)
                    .id(control.id)
            }
        }
    }
}

private struct SystemControlRow: View {
    let control: SystemControl
    let value: Double
    let set: (Double) -> Void

    var body: some View {
        content
            .font(.callout)
            .frame(minHeight: FlightOverlay.buttonSize)
    }

    @ViewBuilder private var content: some View {
        switch control.kind {
        case .toggle:
            Toggle(control.title, isOn: Binding(get: { value >= 0.5 }, set: { set($0 ? 1 : 0) }))
                .toggleStyle(.switch)
        case .choice(let names):
            VStack(alignment: .leading, spacing: 4) {
                Text(control.title)
                Picker(control.title, selection: Binding(get: { Int(value.rounded()) }, set: { set(Double($0)) })) {
                    ForEach(Array(names.enumerated()), id: \.offset) { index, name in Text(name).tag(index) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            .padding(.vertical, 4)
        case .lever(let low, let high):
            VStack(alignment: .leading, spacing: 0) {
                Text(control.title)
                HStack(spacing: 8) {
                    Text(low).font(.caption2).foregroundStyle(.white.opacity(0.65))
                    Slider(value: Binding(get: { value }, set: { set($0) }), in: 0...1) { Text(control.title) }
                        .labelsHidden()
                    Text(high).font(.caption2).foregroundStyle(.white.opacity(0.65))
                }
            }
            .padding(.vertical, 4)
        case .hold:
            Button(control.title) {}
                .buttonStyle(HoldButtonStyle { set($0 ? 1 : 0) })
                .accessibilityHint("Hold until the engine catches. Double tap to turn it on or off.")
                .accessibilityAction { set(value >= 0.5 ? 0 : 1) }
        }
    }
}

/// Reports while it is pressed, and lets go when the press ends or is cancelled by a scroll.
private struct HoldButtonStyle: ButtonStyle {
    let onHold: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.semibold)
            .frame(maxWidth: .infinity, minHeight: FlightOverlay.buttonSize - 6)
            .background(.white.opacity(configuration.isPressed ? 0.45 : 0.18), in: Capsule())
            .contentShape(Capsule())
            .onChange(of: configuration.isPressed) { _, pressed in onHold(pressed) }
            .onDisappear { onHold(false) }
    }
}
#endif

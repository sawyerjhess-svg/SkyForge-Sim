// SKYFORGE — Apache-2.0
// The quiet parts of the flight screen: the info strip and the plain icon and text buttons over the view.
#if canImport(SwiftUI)
import SwiftUI
import SFInstruments

enum FlightOverlay {
    /// Backing behind every control: dark enough for white symbols over a bright sky.
    static let backing = Color.black.opacity(0.28)
    static let track = Color.white.opacity(0.4)
    static let buttonSize = 44.0
}

/// Speed, heading, altitude, vertical speed and ground speed in one row. Drops the last fields on a narrow screen.
struct FlightInfoStrip: View {
    let data: InstrumentData
    var scale = 1.0
    var highContrast = false
    @ScaledMetric(relativeTo: .callout) private var valueSize = 16.0
    @ScaledMetric(relativeTo: .caption2) private var labelSize = 9.0

    var body: some View {
        let all = FlightReadout.strip(data)
        ViewThatFits(in: .horizontal) {
            row(all)
            row(Array(all.prefix(4)))
            row(Array(all.prefix(3)))
        }
        .allowsHitTesting(false)
    }

    private func row(_ fields: [FlightReadout]) -> some View {
        HStack(spacing: 14 * scale) {
            ForEach(fields) { f in
                VStack(spacing: 0) {
                    Text(f.label).font(.system(size: labelSize * scale, weight: .medium)).foregroundStyle(.white.opacity(0.8))
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(f.value).font(.system(size: valueSize * scale, weight: .semibold).monospacedDigit())
                        Text(f.unit).font(.system(size: labelSize * scale))
                    }
                    .foregroundStyle(.white)
                }
                // A fixed width keeps the row still while the digits change.
                .frame(width: 58 * scale * valueSize / 16)
                .accessibilityElement(children: .combine)
            }
        }
        .lineLimit(1)
        .padding(.horizontal, 12)
        .frame(minHeight: FlightOverlay.buttonSize)
        .background(highContrast ? Color.black.opacity(0.9) : FlightOverlay.backing, in: Capsule())
    }
}

/// A round symbol for the flight screen's top bar.
struct FlightIcon: View {
    let symbol: String

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(.white)
            .frame(width: FlightOverlay.buttonSize, height: FlightOverlay.buttonSize)
            .background(FlightOverlay.backing, in: Circle())
            .contentShape(Circle())
    }
}

/// Text buttons that sit over the flight view (tower readbacks, weapons).
struct FlightPillButtonStyle: ButtonStyle {
    var active = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .frame(minHeight: FlightOverlay.buttonSize)
            .background(active ? Color.red.opacity(0.75) : (configuration.isPressed ? FlightOverlay.track : FlightOverlay.backing),
                        in: Capsule())
            .contentShape(Capsule())
    }
}
#endif

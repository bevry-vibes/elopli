import SwiftUI

/// A two-thumb brightness range from 0 to 100 percent.
/// The low thumb may sit at 0 or 1, which turns the light off during a pulse.
struct PulseRangeSlider: View {
    @Binding var low: Double
    @Binding var peak: Double
    let color: Color

    @State private var dragging: Thumb?

    private let thumbSize: CGFloat = 18
    private let trackHeight: CGFloat = 10

    private enum Thumb {
        case low
        case peak
    }

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let travel = max(1, width - thumbSize)
            let lowX = fraction(low) * travel
            let peakX = fraction(peak) * travel

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.white.opacity(0.06))
                    .frame(height: trackHeight)
                    .glassEffect(.regular, in: Capsule())
                    .overlay {
                        Capsule()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        .white.opacity(0.60),
                                        .white.opacity(0.10),
                                        .black.opacity(0.10),
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 0.8
                            )
                    }
                    .shadow(color: .black.opacity(0.12), radius: 2, y: 1)

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [color.opacity(0.72), color.opacity(0.34)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: max(0, peakX - lowX), height: trackHeight - 2)
                    .overlay { Capsule().glassSheen() }
                    .overlay {
                        Capsule()
                            .strokeBorder(.white.opacity(0.24), lineWidth: 0.6)
                    }
                    .shadow(color: color.opacity(0.18), radius: 4, y: 1)
                    .offset(x: lowX + thumbSize / 2)

                GlassSliderThumb(
                    size: thumbSize,
                    tint: .white.opacity(0.22),
                    ring: color,
                    glow: false
                )
                .offset(x: lowX)

                GlassSliderThumb(size: thumbSize, tint: color)
                    .offset(x: peakX)
            }
            .frame(height: 26)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        if dragging == nil {
                            dragging = nearestThumb(
                                to: gesture.startLocation.x,
                                lowX: lowX,
                                peakX: peakX
                            )
                        }
                        let location = min(
                            travel,
                            max(0, gesture.location.x - thumbSize / 2)
                        )
                        let value = (location / travel * 100).rounded()
                        switch dragging {
                        case .low:
                            low = min(value, peak)
                        case .peak:
                            peak = max(max(2, value), low)
                        case nil:
                            break
                        }
                    }
                    .onEnded { _ in
                        dragging = nil
                    }
            )
        }
        .frame(height: 26)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Pulse brightness range")
        .accessibilityValue("\(lowLabel) to \(peakLabel)")
    }

    private var lowLabel: String {
        low < 2 ? "Off" : "\(Int(low.rounded())) percent"
    }

    private var peakLabel: String {
        "\(Int(peak.rounded())) percent"
    }

    private func fraction(_ value: Double) -> Double {
        min(1, max(0, value / 100))
    }

    private func nearestThumb(to x: CGFloat, lowX: CGFloat, peakX: CGFloat) -> Thumb {
        let lowCenter = lowX + thumbSize / 2
        let peakCenter = peakX + thumbSize / 2
        return abs(x - lowCenter) <= abs(x - peakCenter) ? .low : .peak
    }
}

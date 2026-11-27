import SwiftUI

struct GradientSlider: View {
	@Binding var value: Double
	let range: ClosedRange<Double>
	let gradient: Gradient
	let thumbColor: Color
	var isReversed = false
	var onEditingChanged: (Bool) -> Void = { _ in }
	var onValueChanged: (Double) -> Void = { _ in }

	@State private var isDragging = false

	private var fraction: Double {
		let span = range.upperBound - range.lowerBound
		guard span > 0 else { return 0 }
		let raw = min(1, max(0, (value - range.lowerBound) / span))
		return isReversed ? 1 - raw : raw
	}

	var body: some View {
		GeometryReader { geometry in
			let width = geometry.size.width
			let thumbSize: CGFloat = 16
			let trackHeight: CGFloat = 10
			let travel = max(1, width - thumbSize)
			let x = fraction * travel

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
							gradient: gradient,
							startPoint: .leading,
							endPoint: .trailing
						)
					)
					.opacity(0.68)
					.frame(height: trackHeight - 2)
					.overlay { Capsule().glassSheen() }
					.overlay {
						Capsule()
							.strokeBorder(.white.opacity(0.24), lineWidth: 0.6)
					}
					.shadow(color: thumbColor.opacity(0.18), radius: 4, y: 1)

				GlassSliderThumb(size: thumbSize, tint: thumbColor)
					.offset(x: x)
			}
			.frame(maxHeight: .infinity)
			.contentShape(Rectangle())
			.gesture(
				DragGesture(minimumDistance: 0)
					.onChanged { gesture in
						if !isDragging {
							isDragging = true
							onEditingChanged(true)
						}
						let location = gesture.location.x - thumbSize / 2
						let newFraction = min(1, max(0, location / travel))
						let valueFraction = isReversed ? 1 - newFraction : newFraction
						let newValue = range.lowerBound
							+ valueFraction * (range.upperBound - range.lowerBound)
						value = newValue
						onValueChanged(newValue)
					}
					.onEnded { _ in
						isDragging = false
						onEditingChanged(false)
					}
			)
		}
		.frame(height: 20)
		.accessibilityElement(children: .ignore)
		.accessibilityAdjustableAction { direction in
			let step = (range.upperBound - range.lowerBound) / 100
			switch direction {
			case .increment:
				value = min(range.upperBound, value + step)
			case .decrement:
				value = max(range.lowerBound, value - step)
			@unknown default:
				break
			}
			onEditingChanged(false)
		}
	}
}

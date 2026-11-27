import SwiftUI

/// A translucent Liquid Glass thumb with a soft top-left light and contact
/// shadow. The tint comes from the light's current colour.
struct GlassSliderThumb: View {
	let size: CGFloat
	let tint: Color
	var ring: Color? = nil
	var glow = true

	var body: some View {
		ZStack {
			Circle()
				.fill(tint.opacity(0.16))
			Circle()
				.fill(
					RadialGradient(
						colors: [
							.white.opacity(0.42),
							.white.opacity(0.06),
							.clear,
						],
						center: UnitPoint(x: 0.32, y: 0.24),
						startRadius: 0,
						endRadius: size * 0.72
					)
				)
		}
		.frame(width: size, height: size)
		.glassEffect(.regular.tint(tint.opacity(0.52)).interactive(), in: Circle())
		.overlay {
			Circle()
				.strokeBorder(
					LinearGradient(
						colors: [
							.white.opacity(0.75),
							.white.opacity(0.10),
							.black.opacity(0.10),
						],
						startPoint: .topLeading,
						endPoint: .bottomTrailing
					),
					lineWidth: 0.8
				)
		}
		.overlay {
			if let ring {
				Circle()
					.strokeBorder(ring.opacity(0.85), lineWidth: 1.5)
			}
		}
		.shadow(
			color: tint.opacity(glow ? 0.40 : 0.0),
			radius: glow ? 6 : 0,
			y: 1
		)
		.shadow(color: .black.opacity(0.16), radius: 2, x: 0, y: 1)
	}
}

extension Shape {
	/// A restrained top-light/bottom-shadow rim for the glass tracks.
	func glassRim(lineWidth: CGFloat = 0.8) -> some View {
		stroke(
			LinearGradient(
				colors: [
					.white.opacity(0.60),
					.white.opacity(0.10),
					.black.opacity(0.10),
				],
				startPoint: .top,
				endPoint: .bottom
			),
			lineWidth: lineWidth
		)
	}

	/// A light vertical wash so the translucent fill reads as rounded glass.
	func glassSheen() -> some View {
		fill(
			LinearGradient(
				stops: [
					.init(color: .white.opacity(0.24), location: 0),
					.init(color: .white.opacity(0.04), location: 0.40),
					.init(color: .clear, location: 0.64),
					.init(color: .black.opacity(0.08), location: 1),
				],
				startPoint: .top,
				endPoint: .bottom
			)
		)
	}
}

import AppKit
import SwiftUI

/// Blend a resolved SwiftUI colour toward white or black for the tinted-light
/// and tinted-dark shadow/glow options.
func labBlend(_ color: Color, with other: NSColor, fraction: CGFloat) -> Color {
	let source = NSColor(cgColor: color.cgColor ?? NSColor.clear.cgColor)
		?? NSColor.clear
	let blended = source.blended(withFraction: fraction, of: other) ?? source
	return Color(nsColor: blended)
}

// MARK: - Composable glass pieces

/// A `Glass` value built from the independent tint and interactivity
/// controls, so those modifiers can be combined with any base glass style.
func labGlassValue(
	_ appearance: GlassLabAppearance,
	paletteTint: Color?
) -> Glass {
	var glass: Glass = appearance.glass == .clear ? .clear : .regular
	if let paletteTint {
		glass = glass.tint(paletteTint.opacity(0.55))
	}
	if appearance.interactive {
		glass = glass.interactive()
	}
	return glass
}

/// The backing of a piece of glass. The base style is exclusive; tint,
/// interactivity, and a material layer underneath are independent switches.
@ViewBuilder
func labGlassBacking<S: Shape>(
	_ shape: S,
	appearance: GlassLabAppearance,
	tint: Color,
	forcedTint: Color? = nil
) -> some View {
	let paletteTint = forcedTint ?? appearance.glassTintColor(fallback: tint)
	switch appearance.glass {
	case .flat:
		shape.fill(Color.white.opacity(0.07))
	case .regular, .clear:
		ZStack {
			if appearance.layered {
				shape.fill(.thinMaterial)
			}
			shape.fill(
				Color.white.opacity(
					appearance.glass == .clear ? 0.06 : 0.10
				)
			)
			// The tint belongs to the Glass value, not to a coloured underlay,
			// so `none` stays neutral instead of inheriting warmth.
			.glassEffect(
				labGlassValue(appearance, paletteTint: paletteTint),
				in: shape
			)
		}
	case .thinMaterial, .regularMaterial, .ultraThinMaterial, .thickMaterial:
		labMaterialBacking(
			shape,
			appearance: appearance,
			paletteTint: paletteTint
		)
	}
}

@ViewBuilder
private func labMaterialBacking<S: Shape>(
	_ shape: S,
	appearance: GlassLabAppearance,
	paletteTint: Color?
) -> some View {
	ZStack {
		// SwiftUI materials sample the SwiftUI hierarchy behind them, not the
		// window's desktop backdrop. A light underlay keeps them from resolving
		// to a near-black fill in dark mode.
		shape.fill(Color.white.opacity(0.24))
		switch appearance.glass {
		case .thinMaterial:
			shape.fill(.thinMaterial)
		case .regularMaterial:
			shape.fill(.regularMaterial)
		case .ultraThinMaterial:
			shape.fill(.ultraThinMaterial)
		case .thickMaterial:
			shape.fill(.thickMaterial)
		default:
			EmptyView()
		}
		if appearance.layered {
			shape.fill((paletteTint ?? .white).opacity(0.10))
				.glassEffect(
					labGlassValue(appearance, paletteTint: paletteTint),
					in: shape
				)
		}
	}
}

/// Renders a link highlight. The colour comes from the model (magenta for
/// linked groups, yellow for selection/command hover); the appearance decides
/// how that colour is expressed – border, glow, shadow, glass, highlight,
/// sheen, edge tint, and their sizes.
@ViewBuilder
func labLinkHighlight<S: Shape>(
	_ shape: S,
	color: Color,
	appearance: GlassLabAppearance
) -> some View {
	ZStack {
		labGlassBacking(
			shape,
			appearance: appearance,
			tint: color,
			forcedTint: color
		)
		if appearance.highlight != .none {
			shape.fill(
				labHighlightColor(appearance: appearance, fallback: color)
					.opacity(0.28 * appearance.highlightIntensity * appearance.highlightOpacity)
			)
		}
		labLinkCardWash(shape, appearance: appearance, tint: color)
		if appearance.sheen != .none {
			shape.fill(
				labSheenGradient(
					style: appearance.sheen,
					tint: labSheenColor(
						appearance: appearance,
						fallback: color
					),
					intensity: appearance.sheenIntensity
				)
			)
		}
		labBorder(shape, appearance: appearance, tint: color)
	}
	.labShadow(appearance.shadow, appearance: appearance, tint: color)
	.labOuterGlow(appearance.glow, appearance: appearance, tint: color)
	.allowsHitTesting(false)
}

private func labBorderColorValue(
	appearance: GlassLabAppearance,
	tint: Color
) -> Color {
	let source = appearance.borderColor == .automatic
		? appearance.border.effectColor.resolved(
			fallback: tint,
			palette: appearance.tint.color
		)
		: appearance.borderColor.resolved(
			fallback: tint,
			palette: appearance.tint.color
		)
	return source.opacity(appearance.borderOpacity)
}

private func labBorderGradient(
	appearance: GlassLabAppearance,
	tint: Color
) -> LinearGradient {
	if appearance.border == .chromatic {
		return LinearGradient(
			colors: [.pink, .purple, .blue, .cyan, .white.opacity(0.9)],
			startPoint: .topLeading,
			endPoint: .bottomTrailing
		)
	}
	if appearance.border == .bright {
		return LinearGradient(
			colors: [
				.white.opacity(0.65),
				.white.opacity(0.10),
				.black.opacity(0.08),
			],
			startPoint: .topLeading,
			endPoint: .bottomTrailing
		)
	}
	if appearance.border == .rim {
		return LinearGradient(
			colors: [
				.white.opacity(0.60),
				.white.opacity(0.10),
				.black.opacity(0.10),
			],
			startPoint: .top,
			endPoint: .bottom
		)
	}
	if appearance.border == .controlRim {
		return LinearGradient(
			colors: [
				.white.opacity(0.75),
				.white.opacity(0.10),
				.black.opacity(0.10),
			],
			startPoint: .topLeading,
			endPoint: .bottomTrailing
		)
	}
	if appearance.border == .linkGradient {
		let color = labBorderColorValue(appearance: appearance, tint: tint)
		return LinearGradient(
			colors: [
				.white.opacity(0.90),
				color,
				color.opacity(0.55),
			],
			startPoint: .topLeading,
			endPoint: .bottomTrailing
		)
	}
	let color = labBorderColorValue(appearance: appearance, tint: tint)
	return LinearGradient(
		colors: [
			.white.opacity(0.90),
			color,
			color.opacity(0.55),
		],
		startPoint: .topLeading,
		endPoint: .bottomTrailing
	)
}

/// Preview-only state render: it shows the panel's border, glow, shadow,
/// sheen and highlight on the card without covering its content in tinted
/// glass.
@ViewBuilder
func labStatePreviewOverlay<S: Shape>(
	_ shape: S,
	color: Color,
	appearance: GlassLabAppearance,
	warmth: Color
) -> some View {
	ZStack {
		labSheenLayer(shape, appearance: appearance, tint: color, warmth: warmth)
		if let fillOpacity = labLinkFillOpacity(appearance) {
			shape.fill(
				labHighlightColor(
					appearance: appearance,
					fallback: color,
					warmth: warmth
				).opacity(fillOpacity)
			)
		} else if appearance.highlight == .vertical {
			shape.fill(
				LinearGradient(
					stops: [
						.init(color: .white.opacity(0.16), location: 0),
						.init(color: .clear, location: 0.6),
						.init(color: .black.opacity(0.02), location: 1),
					],
					startPoint: .top,
					endPoint: .bottom
				)
			)
		} else if appearance.highlight == .radial {
			shape.fill(
				labRadialSheen(
					size: 20,
					tint: labHighlightColor(
						appearance: appearance,
						fallback: color,
						warmth: warmth
					),
					intensity: appearance.highlightIntensity
						* appearance.highlightOpacity
				)
			)
		} else if appearance.highlight != .none {
			shape.fill(
				labHighlightColor(
					appearance: appearance,
					fallback: color,
					warmth: warmth
				)
					.opacity(0.12 * appearance.highlightIntensity * appearance.highlightOpacity)
			)
		}
		labLinkCardWash(
			shape,
			appearance: appearance,
			tint: color,
			warmth: warmth
		)
		labBorder(shape, appearance: appearance, tint: color)
			.labShadow(
				appearance.shadow == .linkGlow ? .linkGlow : .none,
				appearance: appearance,
				tint: color,
				warmth: warmth
			)
	}
	.labShadow(
		appearance.shadow == .linkGlow ? .none : appearance.shadow,
		appearance: appearance,
		tint: color,
		warmth: warmth
	)
	.labOuterGlow(
		appearance.glow,
		appearance: appearance,
		tint: color,
		warmth: warmth
	)
	.allowsHitTesting(false)
}

@ViewBuilder
func labBorder<S: Shape>(
	_ shape: S,
	appearance: GlassLabAppearance,
	tint: Color
) -> some View {
	if appearance.border == .none {
		EmptyView()
	} else {
		switch appearance.borderStyle {
		case .hairline, .fine, .standard, .linkCard, .linkField:
			shape.stroke(
				labBorderGradient(appearance: appearance, tint: tint),
				lineWidth: appearance.borderStyle.width
			)
		case .rimmed:
			shape.stroke(
				labBorderColorValue(appearance: appearance, tint: tint)
					.opacity(0.85),
				lineWidth: appearance.borderStyle.width
			)
			.blur(radius: 2.5)
			shape.stroke(
				labBorderColorValue(appearance: appearance, tint: tint)
					.opacity(0.55),
				lineWidth: 1
			)
		case .double:
			shape.stroke(
				labBorderGradient(appearance: appearance, tint: tint),
				lineWidth: appearance.borderStyle.width
			)
			shape.stroke(
				labBorderColorValue(appearance: appearance, tint: tint)
					.opacity(0.5),
				lineWidth: 5
			)
			.blur(radius: 2)
		case .etched:
			shape.stroke(
				LinearGradient(
					colors: [
						.white.opacity(0.9),
						labBorderColorValue(
							appearance: appearance,
							tint: tint
						),
						.black.opacity(0.2),
					],
					startPoint: .topLeading,
					endPoint: .bottomTrailing
				),
				lineWidth: appearance.borderStyle.width
			)
		}
	}
}

/// `warmth` is the light's current colour. State overlays pass a link colour
/// as `fallback`, so warmth-tinted options must resolve against `warmth`
/// instead of accidentally becoming magenta/yellow.
private func labSheenColor(
	appearance: GlassLabAppearance,
	fallback: Color,
	warmth: Color? = nil
) -> Color {
	if appearance.sheenColor != .automatic {
		return appearance.sheenColor.resolved(
			fallback: fallback,
			palette: appearance.tint.color
		)
	}
	let source: Color
	switch appearance.sheen.effectColor {
	case .warmth, .warmthLight, .warmthDark: source = warmth ?? fallback
	default: source = fallback
	}
	return appearance.sheen.effectColor.resolved(
		fallback: source,
		palette: appearance.tint.color
	)
}

private func labLinkFillOpacity(_ appearance: GlassLabAppearance) -> Double? {
	switch appearance.highlight {
	case .linkCardFill: return 0.10 * appearance.highlightOpacity
	case .linkFieldFill: return 0.12 * appearance.highlightOpacity
	case .flat: return appearance.highlightOpacity
	default: return nil
	}
}

/// The second wash layer in `LightCardView.cardSurface`: a diagonal gradient
/// from the link colour, at 0.22 opacity. The flat 10% fill is applied
/// separately by `labLinkFillOpacity`.
@ViewBuilder
private func labLinkCardWash<S: Shape>(
	_ shape: S,
	appearance: GlassLabAppearance,
	tint: Color,
	warmth: Color? = nil
) -> some View {
	if appearance.highlight == .linkCardFill {
		shape.fill(
			LinearGradient(
				colors: [
					labHighlightColor(
						appearance: appearance,
						fallback: tint,
						warmth: warmth
					),
					.white.opacity(0.04),
					.clear,
				],
				startPoint: .topLeading,
				endPoint: .bottomTrailing
			)
		)
		.opacity(0.22 * appearance.highlightOpacity)
	} else if appearance.highlight == .linkCardFill {
		// The third layer of the pattern: a restrained top-light/bottom-shade
		// sheen, formerly the separate "product sheen" option.
		shape.fill(
			LinearGradient(
				stops: [
					.init(color: .white.opacity(0.16), location: 0),
					.init(color: .clear, location: 0.6),
					.init(color: .black.opacity(0.02), location: 1),
				],
				startPoint: .top,
				endPoint: .bottom
			)
		)
	}
}

private func labHighlightColor(
	appearance: GlassLabAppearance,
	fallback: Color,
	warmth: Color? = nil
) -> Color {
	if appearance.highlightColor != .automatic {
		return appearance.highlightColor.resolved(
			fallback: fallback,
			palette: appearance.tint.color
		)
	}
	switch appearance.highlight {
	case .linkCardFill, .linkFieldFill:
		return appearance.border.effectColor.resolved(
			fallback: fallback,
			palette: appearance.tint.color
		)
	default:
		break
	}
	let source: Color
	switch appearance.highlight.effectColor {
	case .warmth, .warmthLight, .warmthDark: source = warmth ?? fallback
	default: source = fallback
	}
	return appearance.highlight.effectColor.resolved(
		fallback: source,
		palette: appearance.tint.color
	)
}

private func labSheenGradient(
	style: GlassLabSheen,
	tint: Color,
	intensity: Double
) -> LinearGradient {
	if style == .softWash {
		return LinearGradient(
			stops: [
				.init(color: .white.opacity(0.16 * intensity), location: 0),
				.init(color: .clear, location: 0.55),
				.init(color: .black.opacity(0.02 * intensity), location: 1),
			],
			startPoint: .top,
			endPoint: .bottom
		)
	}
	return LinearGradient(
		stops: [
			.init(color: tint.opacity(0.26 * intensity), location: 0),
			.init(color: tint.opacity(0.05 * intensity), location: 0.40),
			.init(color: .clear, location: 0.66),
			.init(color: .black.opacity(0.08 * intensity), location: 1),
		],
		startPoint: .top,
		endPoint: .bottom
	)
}

@ViewBuilder
private func labSheenLayer<S: Shape>(
	_ shape: S,
	appearance: GlassLabAppearance,
	tint: Color,
	warmth: Color? = nil
) -> some View {
	if appearance.sheen != .none {
		let intensity = appearance.sheenIntensity * appearance.sheenOpacity
		let color = labSheenColor(
			appearance: appearance,
			fallback: tint,
			warmth: warmth
		)
		if appearance.sheen == .radial {
			shape.fill(labRadialSheen(size: 20, tint: color, intensity: intensity))
		} else if appearance.sheen == .flat {
			shape.fill(color.opacity(0.16 * intensity))
		} else {
			shape.fill(
				labSheenGradient(
					style: appearance.sheen,
					tint: color,
					intensity: intensity
				)
			)
		}
	}
}

private func labRadialSheen(
	size: CGFloat,
	tint: Color,
	intensity: Double
) -> RadialGradient {
	RadialGradient(
		colors: [
			tint.opacity(0.55 * intensity),
			tint.opacity(0.08 * intensity),
			.clear,
		],
		center: UnitPoint(x: 0.32, y: 0.24),
		startRadius: 0,
		endRadius: size * 0.72
	)
}

private func labShadowBaseColor(
	style: GlassLabShadow,
	appearance: GlassLabAppearance,
	tint: Color,
	warmth: Color? = nil
) -> Color {
	switch appearance.shadowColor {
	case .automatic:
		return (style == .tinted || style == .dual)
			? (warmth ?? tint)
			: .black
	default:
		let source: Color
		switch appearance.shadowColor {
		case .warmth, .warmthLight, .warmthDark: source = warmth ?? tint
		default: source = tint
		}
		return appearance.shadowColor.resolved(
			fallback: source,
			palette: appearance.tint.color
		)
	}
}

private func labGlowBaseColor(
	appearance: GlassLabAppearance,
	tint: Color,
	warmth: Color? = nil
) -> Color {
	let source: Color
	switch appearance.glowColor {
	case .automatic, .warmth, .warmthLight, .warmthDark:
		source = warmth ?? tint
	default:
		source = tint
	}
	return appearance.glowColor == .automatic
		? source
		: appearance.glowColor.resolved(
			fallback: source,
			palette: appearance.tint.color
		)
}

extension View {
	/// SwiftUI has no `spread` parameter on `shadow(color:radius:x:y:)`. A
	/// second, wider, fainter shadow stands in for it.
	@ViewBuilder
	func labShadow(
		_ style: GlassLabShadow,
		appearance: GlassLabAppearance,
		tint: Color,
		warmth: Color? = nil
	) -> some View {
		switch style {
		case .none:
			self
		case .linkGlow:
			let base = labShadowBaseColor(
				style: .tinted,
				appearance: appearance,
				tint: tint,
				warmth: warmth
			)
			self.shadow(
				color: base.opacity(0.55 * appearance.shadowOpacity),
				radius: max(1, appearance.shadowSize),
				x: appearance.shadowX,
				y: appearance.shadowY
			)
		case .thumbGlow:
			// GlassSliderThumb: tint at 0.40, radius 6, y 1, then a contact
			// shadow in black at 0.16, radius 2, y 1.
			let base = labShadowBaseColor(
				style: .tinted,
				appearance: appearance,
				tint: tint,
				warmth: warmth
			)
			self
				.shadow(
					color: base.opacity(0.40 * appearance.shadowOpacity),
					radius: max(1, appearance.shadowSize),
					x: appearance.shadowX,
					y: appearance.shadowY
				)
				.shadow(
					color: .black.opacity(0.16 * appearance.shadowOpacity),
					radius: max(1, appearance.shadowSize * 0.33),
					x: appearance.shadowX,
					y: appearance.shadowY
				)
		case .soft, .deep, .tinted, .dual:
			let base = labShadowBaseColor(
				style: style,
				appearance: appearance,
				tint: tint,
				warmth: warmth
			)
			let alpha: Double = style == .soft
				? 0.14
				: (style == .deep ? 0.34 : (style == .dual ? 0.4 : 0.45))
			let radius = max(1, appearance.shadowSize)
			let secondColor: Color = style == .dual ? .black : base
			self
				.shadow(
					color: base.opacity(alpha * appearance.shadowOpacity * 0.45),
					radius: radius + appearance.shadowSpread,
					x: appearance.shadowX,
					y: appearance.shadowY
				)
				.shadow(
					color: style == .dual
						? secondColor.opacity(0.16 * appearance.shadowOpacity)
						: base.opacity(alpha * appearance.shadowOpacity),
					radius: style == .dual ? max(1, radius * 0.33) : radius,
					x: appearance.shadowX,
					y: appearance.shadowY
				)
		}
	}

	@ViewBuilder
	func labOuterGlow(
		_ style: GlassLabGlow,
		appearance: GlassLabAppearance,
		tint: Color,
		warmth: Color? = nil
	) -> some View {
		switch style {
		case .none, .inner:
			self
		case .soft, .strong, .product:
			let alpha: Double = style == .soft
				? 0.28
				: (style == .product ? 0.4 : 0.55)
			let radius = style == .product
				? appearance.glowSize
				: appearance.glowSize * (style == .soft ? 0.7 : 1.2)
			let base = labGlowBaseColor(
				appearance: appearance,
				tint: tint,
				warmth: warmth
			)
			self
				.shadow(
					color: base.opacity(alpha * appearance.glowOpacity * 0.5),
					radius: radius + appearance.glowSpread,
					x: appearance.glowX,
					y: appearance.glowY
				)
				.shadow(
					color: base.opacity(alpha * appearance.glowOpacity),
					radius: radius,
					x: appearance.glowX,
					y: appearance.glowY
				)
		}
	}
}

struct GlassLabSurface: ViewModifier {
	let appearance: GlassLabAppearance
	let cornerRadius: CGFloat
	let tint: Color
	/// Scale and rotation applied to the glass shape itself. The glass effect is
	/// anchored to its layout bounds, so a render transform on the card would not
	/// move it; transforming the shape keeps the glass with the content.
	var glassScale: CGFloat = 1
	var glassRotation: Angle = .zero

	private var resolvedTint: Color {
		appearance.tintColor(fallback: tint)
	}

	func body(content: Content) -> some View {
		let shape = RoundedRectangle(
			cornerRadius: cornerRadius,
			style: .continuous
		)
		// The glass effect is anchored to the shape's layout bounds, so it does
		// not follow a render transform on the card. Transform the shape so the
		// glass stays with the scaled/tilted content. The border keeps the
		// unscaled shape because it rides the card's render transform instead.
		let glassShape = shape
			.scale(glassScale)
			.rotation(glassRotation)
		content
			.background {
				// The shadow belongs to the surface only. Applying it to the
				// whole card would also shadow the sliders inside it.
				ZStack {
					if appearance.glow == .soft || appearance.glow == .strong {
						glassShape.fill(
							(appearance.glowColor == .automatic
								? resolvedTint
								: appearance.glowColor.resolved(
									fallback: resolvedTint,
									palette: appearance.tint.color
								))
							.opacity(
								(appearance.glow == .strong ? 0.32 : 0.18)
									* appearance.glowOpacity
							)
						)
						.blur(
							radius: appearance.glowSize
								* (appearance.glow == .strong ? 1.4 : 0.9)
								+ appearance.glowSpread
						)
						.offset(x: appearance.glowX, y: appearance.glowY)
					}
					labGlassBacking(
						glassShape,
						appearance: appearance,
						tint: resolvedTint
					)
					if let fillOpacity = labLinkFillOpacity(appearance) {
						glassShape.fill(
							labHighlightColor(
								appearance: appearance,
								fallback: resolvedTint
							).opacity(fillOpacity)
						)
					} else if appearance.highlight == .vertical {
						glassShape.fill(
							LinearGradient(
								stops: [
									.init(color: .white.opacity(0.16), location: 0),
									.init(color: .clear, location: 0.6),
									.init(color: .black.opacity(0.02), location: 1),
								],
								startPoint: .top,
								endPoint: .bottom
							)
						)
					} else if appearance.highlight == .radial {
						glassShape.fill(
							labRadialSheen(
								size: 20,
								tint: labHighlightColor(
									appearance: appearance,
									fallback: resolvedTint
								),
								intensity: appearance.highlightIntensity
									* appearance.highlightOpacity
							)
						)
					} else if appearance.highlight != .none {
						glassShape.fill(
							LinearGradient(
								colors: [
									labHighlightColor(
										appearance: appearance,
										fallback: resolvedTint
									).opacity(
										0.32 * appearance.highlightIntensity * appearance.highlightOpacity
									),
									labHighlightColor(
										appearance: appearance,
										fallback: resolvedTint
									).opacity(
										0.06 * appearance.highlightIntensity * appearance.highlightOpacity
									),
									Color.clear,
								],
								startPoint: .topLeading,
								endPoint: .bottomTrailing
							)
						)
					}
					labLinkCardWash(
						glassShape,
						appearance: appearance,
						tint: resolvedTint
					)
					labSheenLayer(glassShape, appearance: appearance, tint: resolvedTint)
				}
				.labShadow(
					appearance.shadow == .linkGlow ? .none : appearance.shadow,
					appearance: appearance,
					tint: resolvedTint
				)
			}
			.overlay {
				// LightCardView.linkBorder puts its radius-7 shadow on the
				// stroke, not on the filled surface. Keeping it here gives the
				// same tight halo instead of a broad glow around the card.
				labBorder(glassShape, appearance: appearance, tint: resolvedTint)
					.labShadow(
						appearance.shadow == .linkGlow
							? .linkGlow : .none,
						appearance: appearance,
						tint: resolvedTint
					)
			}
	}
}

/// A slider thumb ("slider button") whose glass treatment is independent of
/// the track treatment.
struct GlassLabThumb: View {
	let size: CGFloat
	let tint: Color
	let appearance: GlassLabAppearance
	var ring: Color? = nil

	var body: some View {
		ZStack {
			labGlassBacking(Circle(), appearance: appearance, tint: tint)
			if appearance.highlight != .none {
				Circle()
					.fill(
						LinearGradient(
							colors: [
								labHighlightColor(
									appearance: appearance,
									fallback: tint
								).opacity(
									0.50 * appearance.highlightIntensity
								),
								Color.clear,
							],
							startPoint: .topLeading,
							endPoint: .bottomTrailing
						)
					)
			}
			if appearance.sheen != .none {
				Circle()
					.fill(
						labRadialSheen(
							size: size,
							tint: labSheenColor(
								appearance: appearance,
								fallback: tint
							),
							intensity: appearance.sheenIntensity
						)
					)
			}
			if appearance.glow == .inner {
				Circle()
					.stroke(
						(appearance.glowColor == .automatic
							? tint
							: appearance.glowColor.resolved(
								fallback: tint,
								palette: appearance.tint.color
							))
							.opacity(0.80 * appearance.glowOpacity),
						lineWidth: 2.5 + appearance.glowSpread * 0.35
					)
					.blur(radius: max(1, appearance.glowSize * 0.25))
					.offset(x: appearance.glowX, y: appearance.glowY)
			}
		}
		.frame(width: size, height: size)
		.overlay {
			if let ring {
				Circle().stroke(ring.opacity(0.85), lineWidth: 1.6)
			}
		}
		.overlay { labBorder(Circle(), appearance: appearance, tint: tint) }
		.labShadow(appearance.shadow, appearance: appearance, tint: tint)
		.labOuterGlow(appearance.glow, appearance: appearance, tint: tint)
	}
}

// MARK: - Sliders

/// The brightness track is deliberately tapered: thin on the left, thick on
/// the right. Its colour is passed in by the parent card so it always matches
/// the warmth slider beside it.
struct GlassLabBrightnessSlider: View {
	@Binding var value: Double
	let color: Color
	let trackAppearance: GlassLabAppearance
	let thumbAppearance: GlassLabAppearance
	var isLightOn = false
	var fillOpacity: Double = 0.78

	private let thumbSize: CGFloat = 17

	var body: some View {
		GeometryReader { geometry in
			let width = geometry.size.width
			let travel = max(1, width - thumbSize)
			let fraction = min(1, max(0, (value - 2) / 98))
			let x = fraction * travel
			let glowSize = 6 + fraction * 28
			let glowDiameter = thumbSize + glowSize
			let track = TaperedCapsule(leftHeight: 3, rightHeight: 12)

			// A fixed height keeps the thumb on one horizontal line. The
			// value-driven glow matches TaperedBrightnessSlider: it grows as
			// the light gets brighter.
			ZStack(alignment: .leading) {
				if isLightOn {
					Circle()
						.fill(color.opacity(0.26))
						.frame(width: glowDiameter, height: glowDiameter)
						.blur(radius: 10)
						.offset(x: x - glowSize / 2)
						.allowsHitTesting(false)
					Circle()
						.fill(color.opacity(0.28))
						.frame(width: thumbSize + 8, height: thumbSize + 8)
						.blur(radius: 3)
						.offset(x: x - 4)
						.allowsHitTesting(false)
				}
				ZStack {
					labGlassBacking(
						track,
						appearance: trackAppearance,
						tint: color
					)
					track.fill(
						LinearGradient(
							colors: [color.opacity(0.74), color.opacity(0.36)],
							startPoint: .top,
							endPoint: .bottom
						)
					)
					.opacity(fillOpacity)
					if trackAppearance.sheen != .none {
						track.fill(
							labSheenGradient(
								style: trackAppearance.sheen,
								tint: labSheenColor(
									appearance: trackAppearance,
									fallback: color
								),
								intensity: trackAppearance.sheenIntensity
							)
						)
					}
					labBorder(
						track,
						appearance: trackAppearance,
						tint: color
					)
				}
				.frame(height: 15)
				.labShadow(
					trackAppearance.shadow,
					appearance: trackAppearance,
					tint: color
				)

				GlassLabThumb(
					size: thumbSize,
					tint: color,
					appearance: thumbAppearance
				)
				.offset(x: x)
			}
			.frame(height: 26)
			.contentShape(Rectangle())
			.gesture(
				DragGesture(minimumDistance: 0)
					.onChanged { gesture in
						let location = gesture.location.x - thumbSize / 2
						let newFraction = min(1, max(0, location / travel))
						value = 2 + newFraction * 98
					}
			)
		}
		.frame(height: 26)
	}
}

/// Warm on the left, cool on the right. The thumb colour is the same colour
/// handed to the brightness slider.
struct GlassLabWarmthSlider: View {
	@Binding var value: Double
	let color: Color
	let trackAppearance: GlassLabAppearance
	let thumbAppearance: GlassLabAppearance
	var fillOpacity: Double = 0.82

	private let thumbSize: CGFloat = 17

	private var fraction: Double {
		min(1, max(0, 1 - value / 100))
	}

	var body: some View {
		GeometryReader { geometry in
			let width = geometry.size.width
			let travel = max(1, width - thumbSize)
			let x = fraction * travel

			ZStack(alignment: .leading) {
				ZStack {
					labGlassBacking(
						TaperedCapsule(leftHeight: 11, rightHeight: 11),
						appearance: trackAppearance,
						tint: color
					)
					// Paint the gradient above the glass so tinted and layered
					// tracks keep their warm-to-cool ramp in every state.
					Capsule()
						.fill(
							LinearGradient(
								colors: [
									Color(red: 1.0, green: 0.62, blue: 0.29),
									.white,
									Color(red: 0.55, green: 0.77, blue: 1.0),
								],
								startPoint: .leading,
								endPoint: .trailing
							)
						)
						.opacity(fillOpacity)
					if trackAppearance.sheen != .none {
						Capsule().fill(
							labSheenGradient(
								style: trackAppearance.sheen,
								tint: labSheenColor(
									appearance: trackAppearance,
									fallback: color
								),
								intensity: trackAppearance.sheenIntensity
							)
						)
					}
					labBorder(
						Capsule(),
						appearance: trackAppearance,
						tint: color
					)
				}
				.frame(height: 11)
				.labShadow(
					trackAppearance.shadow,
					appearance: trackAppearance,
					tint: color
				)

				GlassLabThumb(
					size: thumbSize,
					tint: color,
					appearance: thumbAppearance
				)
				.offset(x: x)
			}
			.frame(height: 26)
			.contentShape(Rectangle())
			.gesture(
				DragGesture(minimumDistance: 0)
					.onChanged { gesture in
						let location = gesture.location.x - thumbSize / 2
						let newFraction = min(1, max(0, location / travel))
						value = (1 - newFraction) * 100
					}
			)
		}
		.frame(height: 26)
	}
}

/// Two-thumb range slider using the same track and thumb vocabulary.
struct GlassLabPulseSlider: View {
	@Binding var low: Double
	@Binding var peak: Double
	let color: Color
	let trackAppearance: GlassLabAppearance
	let thumbAppearance: GlassLabAppearance

	@State private var dragging = false

	private let thumbSize: CGFloat = 18

	var body: some View {
		GeometryReader { geometry in
			let width = geometry.size.width
			let travel = max(1, width - thumbSize)
			let lowX = min(1, max(0, low / 100)) * travel
			let peakX = min(1, max(0, peak / 100)) * travel

			ZStack(alignment: .leading) {
				ZStack {
					Capsule().fill(Color.white.opacity(0.06))
					labGlassBacking(
						Capsule(),
						appearance: trackAppearance,
						tint: color
					)
					labBorder(
						Capsule(),
						appearance: trackAppearance,
						tint: color
					)
				}
				.frame(height: 11)
				.labShadow(
					trackAppearance.shadow,
					appearance: trackAppearance,
					tint: color
				)

				Capsule()
					.fill(color.opacity(dragging ? 0.72 : 0.55))
					.frame(width: max(0, peakX - lowX), height: 7)
					.offset(x: lowX + thumbSize / 2)

				GlassLabThumb(
					size: thumbSize,
					tint: .white.opacity(0.22),
					appearance: thumbAppearance,
					ring: color
				)
				.offset(x: lowX)

				GlassLabThumb(
					size: thumbSize,
					tint: color,
					appearance: thumbAppearance
				)
				.offset(x: peakX)
			}
			.frame(height: 28)
			.contentShape(Rectangle())
			.gesture(
				DragGesture(minimumDistance: 0)
					.onChanged { gesture in
						dragging = true
						let location = min(
							travel,
							max(0, gesture.location.x - thumbSize / 2)
						)
						let value = (location / travel * 100).rounded()
						let lowCenter = lowX + thumbSize / 2
						let peakCenter = peakX + thumbSize / 2
						if abs(gesture.startLocation.x - lowCenter)
							<= abs(gesture.startLocation.x - peakCenter)
						{
							low = min(value, peak)
						} else {
							peak = max(max(2, value), low)
						}
					}
					.onEnded { _ in
						dragging = false
					}
			)
		}
		.frame(height: 28)
	}
}

// MARK: - Sample card

struct GlassLabCard: View {
	@Binding var brightness: Double
	@Binding var warmth: Double
	let cardAppearance: GlassLabAppearance
	let trackAppearance: GlassLabAppearance
	let thumbAppearance: GlassLabAppearance
	var title = "Back"
	var subtitle = "Elgato Key Light Air"
	@Binding var isOn: Bool
	var overlayAppearance: GlassLabAppearance? = nil
	var toggleAppearance: GlassLabAppearance? = nil
	var ability: GlassLabAbility = .none

	private var linkColor: Color {
		Color(red: 1, green: 0, blue: 1)
	}

	@Namespace private var namespace

	private var lightColor: Color {
		labTemperatureColor(warmth)
	}

	private var cardContent: some View {
		VStack(alignment: .leading, spacing: 9) {
			HStack(alignment: .top) {
				VStack(alignment: .leading, spacing: 2) {
					Text(title).font(.headline)
					Text(subtitle).font(.caption).foregroundStyle(.secondary)
				}
				Spacer()
				Toggle("", isOn: $isOn)
					.toggleStyle(.switch)
					.controlSize(.small)
					.labelsHidden()
					.overlay {
						if let toggleAppearance {
							labStatePreviewOverlay(
								RoundedRectangle(cornerRadius: 10),
								color: linkColor,
								appearance: toggleAppearance,
								warmth: lightColor
							)
						}
					}
			}

			HStack {
				Image(systemName: "sun.max").foregroundStyle(.secondary)
					.frame(width: 16)
				GlassLabBrightnessSlider(
					value: $brightness,
					color: lightColor,
					trackAppearance: trackAppearance,
					thumbAppearance: thumbAppearance,
					isLightOn: isOn
				)
				Text("\(Int(brightness.rounded()))%")
					.font(.caption.monospacedDigit())
					.frame(width: 38, alignment: .trailing)
			}
			.overlay {
				if let overlayAppearance {
					labStatePreviewOverlay(
						RoundedRectangle(cornerRadius: 8),
						color: linkColor,
						appearance: overlayAppearance,
						warmth: lightColor
					)
				}
			}

			HStack {
				Image(systemName: "flame").foregroundStyle(.secondary)
					.frame(width: 16)
				GlassLabWarmthSlider(
					value: $warmth,
					color: lightColor,
					trackAppearance: trackAppearance,
					thumbAppearance: thumbAppearance
				)
				Text("\(Int(warmth.rounded()))%")
					.font(.caption.monospacedDigit())
					.frame(width: 38, alignment: .trailing)
			}
			.overlay {
				if let overlayAppearance {
					labStatePreviewOverlay(
						RoundedRectangle(cornerRadius: 8),
						color: linkColor,
						appearance: overlayAppearance,
						warmth: lightColor
					)
				}
			}

			HStack(spacing: 6) {
				Text("Both sliders share this colour")
					.font(.caption2)
					.foregroundStyle(.secondary)
				Circle().fill(lightColor).frame(width: 9, height: 9)
			}
		}
		.padding(14)
		.frame(maxWidth: .infinity, alignment: .leading)
		.modifier(
			GlassLabSurface(
				appearance: cardAppearance,
				cornerRadius: 18,
				tint: lightColor
			)
		)
	}

	@ViewBuilder
	var body: some View {
		switch ability {
		case .none:
			cardContent
		case .appKitInteractive:
			cardContent.background {
				LabGlassEffectView(interactive: true)
			}
		case .appKitStatic:
			cardContent.background { LabGlassEffectView() }
		case .appKitClear:
			cardContent.background {
				LabGlassEffectView(style: .clear)
			}
		case .container:
			GlassEffectContainer(spacing: 18) { cardContent }
		case .union:
			cardContent
				.glassEffectUnion(
					id: "lab-card-\(title)",
					namespace: namespace
				)
		case .transitionMatched:
			cardContent.glassEffectTransition(.matchedGeometry)
		case .transitionMaterialize:
			cardContent.glassEffectTransition(.materialize)
		case .glassIdentity:
			cardContent
				.glassEffect(
					.identity,
					in: RoundedRectangle(
						cornerRadius: 18,
						style: .continuous
					)
				)
		case .glassButton:
			cardContent.buttonStyle(.glass)
		case .glassProminentButton:
			cardContent.buttonStyle(.glassProminent)
		case .glassButtonTinted:
			cardContent.buttonStyle(
				GlassButtonStyle(Glass.regular.tint(lightColor))
			)
		}
	}
}

/// The same temperature mapping used by the light cards, so the paired
/// sliders in the lab match the product colours.
func labTemperatureColor(_ warmth: Double) -> Color {
	let t = min(1, max(0, warmth / 100))
	let cool = (r: 0.55, g: 0.77, b: 1.0)
	let white = (r: 1.0, g: 1.0, b: 1.0)
	let warm = (r: 1.0, g: 0.62, b: 0.29)
	let from: (r: Double, g: Double, b: Double)
	let to: (r: Double, g: Double, b: Double)
	let factor: Double
	if t < 0.4 {
		from = cool
		to = white
		factor = t / 0.4
	} else {
		from = white
		to = warm
		factor = (t - 0.4) / 0.6
	}
	return Color(
		red: from.r + (to.r - from.r) * factor,
		green: from.g + (to.g - from.g) * factor,
		blue: from.b + (to.b - from.b) * factor
	)
}

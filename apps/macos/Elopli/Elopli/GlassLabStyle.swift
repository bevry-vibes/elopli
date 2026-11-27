import SwiftUI

// The vocabulary of the lab. Every dimension is independently selectable so a
// gallery preset can be mixed with a different card, track, or thumb preset.

/// Mutually exclusive base treatments. Tint, interactivity, and layering are
/// separate controls because they compose with any glass style.
enum GlassLabGlass: String, CaseIterable, Identifiable {
	case flat
	case regular
	case clear
	case thinMaterial
	case regularMaterial
	case ultraThinMaterial
	case thickMaterial

	var id: String { rawValue }

	var title: String {
		switch self {
		case .flat: return "Flat fill"
		case .regular: return "Regular glass"
		case .clear: return "Clear glass"
		case .thinMaterial: return "Thin material"
		case .regularMaterial: return "Regular material"
		case .ultraThinMaterial: return "Ultra-thin material"
		case .thickMaterial: return "Thick material"
		}
	}
}

enum GlassLabTint: String, CaseIterable, Identifiable {
	case none
	case warmth
	case white
	case warm
	case cool
	case yellow
	case magenta

	var id: String { rawValue }

	var title: String {
		switch self {
		case .none: return "None"
		case .warmth: return "Warmth tinted"
		case .white: return "White"
		case .warm: return "Warm"
		case .cool: return "Cool"
		case .yellow: return "Yellow"
		case .magenta: return "Magenta"
		}
	}

	var color: Color? {
		switch self {
		case .none, .warmth: return nil
		case .white: return .white
		case .warm: return Color(red: 1.0, green: 0.62, blue: 0.29)
		case .cool: return Color(red: 0.55, green: 0.77, blue: 1.0)
		case .yellow: return .yellow
		case .magenta: return Color(red: 1.0, green: 0.0, blue: 1.0)
		}
	}
}

enum GlassLabBorderColor: String, CaseIterable, Identifiable {
	case none
	case bright
	case rim
	case controlRim
	case link
	case linkMagenta
	case linkGradient
	case warmth
	case warmthLight
	case warmthDark
	case light
	case neutral
	case dark
	case yellow
	case magenta
	case chromatic

	var id: String { rawValue }

	var title: String {
		switch self {
		case .none: return "No border"
		case .bright: return "Bright gradient"
		case .rim: return "Track rim"
		case .controlRim: return "Control rim"
		case .link: return "Link tinted"
		case .linkMagenta: return "Link magenta"
		case .linkGradient: return "Link gradient"
		case .warmth: return "Warmth tinted"
		case .warmthLight: return "Warmth tinted light"
		case .warmthDark: return "Warmth tinted dark"
		case .light: return "Light"
		case .neutral: return "Neutral"
		case .dark: return "Dark"
		case .yellow: return "Yellow"
		case .magenta: return "Magenta"
		case .chromatic: return "Chromatic"
		}
	}

	var effectColor: GlassLabEffectColor {
		switch self {
		case .none, .bright, .rim, .controlRim, .linkGradient: return .automatic
		case .link: return .link
		case .linkMagenta: return .linkMagenta
		case .warmth: return .warmth
		case .warmthLight: return .warmthLight
		case .warmthDark: return .warmthDark
		case .light: return .light
		case .neutral: return .neutral
		case .dark: return .dark
		case .yellow: return .yellow
		case .magenta: return .magenta
		case .chromatic: return .chromatic
		}
	}
}

enum GlassLabBorderStyle: String, CaseIterable, Identifiable {
	case hairline
	case fine
	case standard
	case linkCard
	case linkField
	case rimmed
	case double
	case etched

	var id: String { rawValue }

	var title: String {
		switch self {
		case .hairline: return "Hairline"
		case .fine: return "Fine"
		case .standard: return "Standard"
		case .linkCard: return "Link card (2 pt)"
		case .linkField: return "Link field (1.5 pt)"
		case .rimmed: return "Rimmed"
		case .double: return "Double"
		case .etched: return "Etched"
		}
	}

	var width: CGFloat {
		switch self {
		case .hairline: return 0.9
		case .fine: return 1.0
		case .standard: return 1.8
		case .linkCard: return 2
		case .linkField: return 1.5
		case .rimmed: return 3.5
		case .double: return 2.4
		case .etched: return 1.2
		}
	}
}

enum GlassLabEdgeTint: String, CaseIterable, Identifiable {
	case none
	case white
	case tinted
	case dual

	var id: String { rawValue }

	var title: String {
		switch self {
		case .none: return "No edge tint"
		case .white: return "White edge"
		case .tinted: return "Colour edge"
		case .dual: return "Colour + white"
		}
	}
}

enum GlassLabShadow: String, CaseIterable, Identifiable {
	case none
	case dual
	case linkGlow
	case thumbGlow
	case soft
	case deep
	case tinted

	var id: String { rawValue }

	var title: String {
		switch self {
		case .none: return "No shadow"
		case .dual: return "Tinted + dark"
		case .linkGlow: return "Link glow"
		case .thumbGlow: return "Thumb glow"
		case .soft: return "Soft contact"
		case .deep: return "Deep drop"
		case .tinted: return "Tinted drop"
		}
	}
}

enum GlassLabGlow: String, CaseIterable, Identifiable {
	case none
	case product
	case inner
	case soft
	case strong

	var id: String { rawValue }

	var title: String {
		switch self {
		case .none: return "No glow"
		case .product: return "Product glow"
		case .inner: return "Inner rim"
		case .soft: return "Soft outer"
		case .strong: return "Strong outer"
		}
	}
}

enum GlassLabBackdrop: String, CaseIterable, Identifiable {
	case clear
	case ultraThin
	case thin
	case regular
	case thick
	case opaque

	var id: String { rawValue }

	var title: String {
		switch self {
		case .clear: return "Clear"
		case .ultraThin: return "Ultra-thin"
		case .thin: return "Thin"
		case .regular: return "Regular (menu panel)"
		case .thick: return "Thick"
		case .opaque: return "Opaque"
		}
	}
}

/// Glass abilities beyond a single `glassEffect` modifier. The App Kit
/// variants are the only macOS 27-only glass API in the SDK; everything else
/// is a SwiftUI glass ability that the product UI does not use yet.
enum GlassLabAbility: String, CaseIterable, Identifiable {
	case none
	case appKitInteractive
	case appKitStatic
	case appKitClear
	case container
	case union
	case transitionMatched
	case transitionMaterialize
	case glassIdentity
	case glassButton
	case glassProminentButton
	case glassButtonTinted

	var id: String { rawValue }

	var title: String {
		switch self {
		case .none: return "No extra ability"
		case .appKitInteractive: return "App Kit interactive glass (macOS 27)"
		case .appKitStatic: return "App Kit regular glass"
		case .appKitClear: return "App Kit clear glass"
		case .container: return "Glass effect container"
		case .union: return "Glass effect union"
		case .transitionMatched: return "Matched geometry transition"
		case .transitionMaterialize: return "Materialise transition"
		case .glassIdentity: return "Glass identity opt-out"
		case .glassButton: return "Glass button style"
		case .glassProminentButton: return "Prominent glass button"
		case .glassButtonTinted: return "Tinted glass button"
		}
	}

	var detail: String {
		switch self {
		case .none: return "Just the card, track, and thumb appearance above"
		case .appKitInteractive: return "NSGlassEffectView.effectIsInteractive, new in macOS 27"
		case .appKitStatic: return "NSGlassEffectView with the regular style"
		case .appKitClear: return "NSGlassEffectView with the clear style"
		case .container: return "Nearby glass merges inside a GlassEffectContainer"
		case .union: return "Two views share one glass via glassEffectUnion"
		case .transitionMatched: return "Glass reshapes between states with matchedGeometry"
		case .transitionMaterialize: return "Glass materialises between states"
		case .glassIdentity: return "Glass.identity opts one view out of a container"
		case .glassButton: return "Button style .glass"
		case .glassProminentButton: return "Button style .glassProminent"
		case .glassButtonTinted: return "GlassButtonStyle with a tinted Glass value"
		}
	}
}

/// Sheen and highlight are coloured washes, so they get a style dropdown:
/// `none` disables them, `warmth` follows the light, `palette` uses the
/// selected glass tint, and `white` is a neutral highlight.
enum GlassLabEffectColor: String, CaseIterable, Identifiable {
	case automatic
	case link
	case linkMagenta
	case warmth
	case warmthLight
	case warmthDark
	case light
	case neutral
	case dark
	case white
	case black
	case yellow
	case magenta
	case chromatic
	case palette

	var id: String { rawValue }

	var title: String {
		switch self {
		case .automatic: return "Automatic"
		case .link: return "Link colour"
		case .linkMagenta: return "Link magenta"
		case .warmth: return "Warmth tinted"
		case .warmthLight: return "Warmth tinted light"
		case .warmthDark: return "Warmth tinted dark"
		case .light: return "Light"
		case .neutral: return "Neutral"
		case .dark: return "Dark"
		case .white: return "White"
		case .black: return "Black"
		case .yellow: return "Yellow"
		case .magenta: return "Magenta"
		case .chromatic: return "Chromatic"
		case .palette: return "Glass tint"
		}
	}

	/// `automatic` keeps the existing black shadow / light-colour glow rule.
	func resolved(fallback: Color, palette: Color?) -> Color {
		switch self {
		case .linkMagenta:
			return Color(red: 1, green: 0, blue: 1)
		case .automatic, .link, .warmth:
			return fallback
		case .warmthLight:
			return labBlend(fallback, with: .white, fraction: 0.55)
		case .warmthDark:
			return labBlend(fallback, with: .black, fraction: 0.55)
		case .light:
			return Color(white: 0.88)
		case .neutral:
			return Color(white: 0.5)
		case .dark:
			return Color(white: 0.15)
		case .white:
			return .white
		case .black:
			return .black
		case .yellow:
			return .yellow
		case .magenta:
			return Color(red: 1, green: 0, blue: 1)
		case .chromatic:
			return .pink
		case .palette:
			return palette ?? fallback
		}
	}
}

enum GlassLabDragAnimation: String, CaseIterable, Identifiable {
	case none
	case lift
	case shrink
	case tilt
	case spring

	var id: String { rawValue }

	var title: String {
		switch self {
		case .none: return "None"
		case .lift: return "Lift"
		case .shrink: return "Shrink"
		case .tilt: return "Tilt"
		case .spring: return "Spring"
		}
	}

	var animation: Animation? {
		switch self {
		case .none: return nil
		// Long enough to read clearly as an animation rather than a jump.
		case .lift, .shrink, .tilt:
			return .easeInOut(duration: 2)
		case .spring:
			return .spring(duration: 2)
		}
	}

	var scale: CGFloat {
		switch self {
		case .none, .tilt: return 1
		case .lift, .spring: return 1.04
		case .shrink: return 0.94
		}
	}

	var rotation: Angle {
		self == .tilt ? .degrees(-2) : .zero
	}
}

enum GlassLabDraggingMode: String, CaseIterable, Identifiable {
	case card
	case clone
	case placeholder

	var id: String { rawValue }

	var title: String {
		switch self {
		case .card: return "Card"
		case .clone: return "Clone"
		case .placeholder: return "Placeholder"
		}
	}
}

private func labEffectColor(for raw: String, suffix: String) -> GlassLabEffectColor {
	switch raw {
	case "softWash", "tintedWash", "linkCardFill", "linkFieldFill":
		return .automatic
	case "link": return .link
	case "linkMagenta": return .linkMagenta
	case "warmth": return .warmth
	case "palette": return .palette
	case "light": return .light
	case "neutral": return .neutral
	case "dark": return .dark
	case "white": return .white
	case "yellow": return .yellow
	case "magenta": return .magenta
	default: return .automatic
	}
}

enum GlassLabSheen: String, CaseIterable, Identifiable {
	case none
	case flat
	case diagonal
	case radial
	case softWash
	case link
	case warmth
	case palette
	case light
	case neutral
	case dark
	case white
	case yellow
	case magenta

	var id: String { rawValue }

	var title: String {
		switch self {
		case .none: return "No sheen"
		case .flat: return "Flat fill"
		case .diagonal: return "Diagonal wash"
		case .radial: return "Radial wash"
		case .softWash: return "Product sheen"
		default: return "\(effectColor.title) sheen"
		}
	}

	var effectColor: GlassLabEffectColor {
		labEffectColor(for: rawValue, suffix: "sheen")
	}
}

enum GlassLabHighlight: String, CaseIterable, Identifiable {
	case none
	case flat
	case diagonal
	case vertical
	case radial
	case tintedWash
	case link
	case linkCardFill
	case linkFieldFill
	case warmth
	case palette
	case light
	case neutral
	case dark
	case white
	case yellow
	case magenta

	var id: String { rawValue }

	var title: String {
		switch self {
		case .none: return "No wash"
		case .flat: return "Flat fill"
		case .diagonal: return "Diagonal wash"
		case .vertical: return "Vertical wash"
		case .radial: return "Radial wash"
		case .tintedWash: return "Tinted wash"
		// Descriptive pattern names, not the product feature that uses them.
		case .linkCardFill: return "Flat + diagonal + vertical"
		case .linkFieldFill: return "Flat wash"
		default: return "\(effectColor.title) highlight"
		}
	}

	var effectColor: GlassLabEffectColor {
		labEffectColor(for: rawValue, suffix: "highlight")
	}
}

struct GlassLabAppearance: Equatable {
	/// Whether this component is present in its state. Unchecking it hides the
	/// panel's controls and makes the renderer fall back to the next relevant
	/// state instead of drawing the component here.
	var applicable = true
	var glass: GlassLabGlass = .regular
	var tint: GlassLabTint = .none
	var border: GlassLabBorderColor = .none
	var borderStyle: GlassLabBorderStyle = .hairline
	var shadow: GlassLabShadow = .none
	var glow: GlassLabGlow = .none
	var shadowSize: CGFloat = 6
	var shadowOpacity: Double = 1
	var shadowX: CGFloat = 0
	var shadowY: CGFloat = 1
	var shadowSpread: CGFloat = 0
	var glowSize: CGFloat = 8
	var glowOpacity: Double = 1
	var glowX: CGFloat = 0
	var glowY: CGFloat = 1
	var glowSpread: CGFloat = 0
	var interactive = false
	var layered = false
	var sheen: GlassLabSheen = .none
	var sheenIntensity: Double = 1
	var highlight: GlassLabHighlight = .none
	var highlightIntensity: Double = 1
	var shadowColor: GlassLabEffectColor = .automatic
	var glowColor: GlassLabEffectColor = .automatic

	/// Explicit per-effect colour and opacity. `automatic` keeps the value
	/// derived from the style enum; anything else overrides it. Presets in the
	/// controls window write these fields, and editing one marks its preset
	/// as `custom`.
	var borderColor: GlassLabEffectColor = .automatic
	var borderOpacity: Double = 1
	var highlightColor: GlassLabEffectColor = .automatic
	var highlightOpacity: Double = 1
	var sheenColor: GlassLabEffectColor = .automatic
	var sheenOpacity: Double = 1
	var borderPreset: GlassLabBorderPreset = .custom
	var shadowPreset: GlassLabShadowPreset = .custom
	var glowPreset: GlassLabGlowPreset = .custom
	var highlightPreset: GlassLabWashPreset = .custom
	var sheenPreset: GlassLabWashPreset = .custom

	func tintColor(fallback: Color) -> Color {
		tint.color ?? fallback
	}

	/// `none` means no glass tint at all; `warmth` uses the light's current
	/// colour. Palette values are fixed colours.
	func glassTintColor(fallback: Color) -> Color? {
		switch tint {
		case .none:
			return nil
		case .warmth:
			return fallback
		default:
			return tint.color
		}
	}

	/// Visual equality, ignoring the `applicable` flag and the UI-only preset
	/// markers, so a panel can be compared with its fallback.
	func matches(_ other: GlassLabAppearance) -> Bool {
		var mine = self
		var theirs = other
		mine.applicable = true
		theirs.applicable = true
		mine.borderPreset = .custom
		theirs.borderPreset = .custom
		mine.shadowPreset = .custom
		theirs.shadowPreset = .custom
		mine.glowPreset = .custom
		theirs.glowPreset = .custom
		mine.highlightPreset = .custom
		theirs.highlightPreset = .custom
		mine.sheenPreset = .custom
		theirs.sheenPreset = .custom
		return mine == theirs
	}
}

enum GlassLabPreviewState: String, CaseIterable, Identifiable {
	case plain
	case hover
	case commandHover
	case commandClick
	case cardGrouped
	case fieldGrouped

	var id: String { rawValue }

	var title: String {
		switch self {
		case .plain: return "Plain"
		case .hover: return "Hover"
		case .commandHover: return "⌘ Hover"
		case .commandClick: return "⌘ Click"
		case .cardGrouped: return "Card grouped"
		case .fieldGrouped: return "Field grouped"
		}
	}
}

enum LabComponent: CaseIterable {
	case overlay
	case toggle
	case disabledCard
	case enabledCard
	case track
	case thumb
	case thumbOn

	var isCard: Bool {
		self == .disabledCard || self == .enabledCard
	}
}

func labLinkAppearance() -> GlassLabAppearance {
	var appearance = GlassLabAppearance(
		glass: .flat,
		border: .magenta,
		borderStyle: .standard,
		shadow: .tinted,
		shadowSize: 7,
		highlight: .flat,
		shadowColor: .magenta,
		borderColor: .magenta,
		highlightColor: .magenta,
		highlightOpacity: 0.064
	)
	appearance.borderPreset = .linkGradient
	appearance.shadowPreset = .tinted
	appearance.highlightPreset = .flat
	return appearance
}

struct GlassLabStateEffect {
	var overlay = labLinkAppearance()
	var toggle = labLinkAppearance()
	var disabledCard = labLinkAppearance()
	var enabledCard = labLinkAppearance()
	var track = labLinkAppearance()
	var thumb = labLinkAppearance()
	var thumbOn = labLinkAppearance()

	func appearance(for component: LabComponent) -> GlassLabAppearance {
		switch component {
		case .overlay: return overlay
		case .toggle: return toggle
		case .disabledCard: return disabledCard
		case .enabledCard: return enabledCard
		case .track: return track
		case .thumb: return thumb
		case .thumbOn: return thumbOn
		}
	}

	mutating func set(
		_ component: LabComponent,
		to appearance: GlassLabAppearance
	) {
		switch component {
		case .overlay: overlay = appearance
		case .toggle: toggle = appearance
		case .disabledCard: disabledCard = appearance
		case .enabledCard: enabledCard = appearance
		case .track: track = appearance
		case .thumb: thumb = appearance
		case .thumbOn: thumbOn = appearance
		}
	}
}

extension GlassLabStateEffect {
	/// State colours are explicit panel values, never inherited from the
	/// model. Grouped uses magenta; hover/selection states use yellow.
	private static func styled(
		border: GlassLabBorderColor
	) -> GlassLabStateEffect {
		var effect = GlassLabStateEffect()
		// Grouped links use the link colour at 0.55 opacity; selections use
		// full yellow. Colour and opacity are now independent controls.
		let isGroupedAccent = border == .magenta
		let accentColor: GlassLabEffectColor =
			isGroupedAccent ? .linkMagenta : .yellow
		let accentOpacity = isGroupedAccent ? 0.55 : 1.0
		for component in LabComponent.allCases {
			var appearance = effect.appearance(for: component)
			appearance.tint = .none
			appearance.glass = component.isCard ? .ultraThinMaterial : .regular
			appearance.border = isGroupedAccent ? .linkMagenta : border
			appearance.borderStyle =
				component.isCard ? .linkCard : .linkField
			appearance.borderColor = accentColor
			appearance.borderOpacity = accentOpacity
			appearance.shadow = .linkGlow
			appearance.shadowColor = accentColor
			appearance.shadowSize = 7
			appearance.shadowOpacity = accentOpacity
			appearance.shadowX = 0
			appearance.shadowY = 0
			appearance.glow = .none
			// LightCardView.cardSurface adds a vertical white/black sheen and
			// a diagonal coloured wash above the flat link fill.
			appearance.sheen = .none
			appearance.sheenColor = .automatic
			appearance.sheenOpacity = 1
			appearance.highlight = component.isCard
				? .linkCardFill
				: .linkFieldFill
			appearance.highlightColor = accentColor
			appearance.highlightOpacity = accentOpacity
			appearance.highlightIntensity = 1
			let linkPreset: GlassLabWashPreset =
				component.isCard ? .linkCard : .linkField
			appearance.borderPreset = isGroupedAccent
				? (component.isCard ? .linkCard : .linkField) : .custom
			appearance.shadowPreset = .linkGlow
			appearance.glowPreset = .none
			appearance.highlightPreset = isGroupedAccent ? linkPreset : .custom
			appearance.sheenPreset = .none
			effect.set(component, to: appearance)
		}
		return effect
	}

	/// The grouped state is split by what is grouped, so a card group never
	/// restyles its sliders or toggle. Each effect only marks its own
	/// components applicable; the rest are `applicable = false`.
	static func cardGrouped() -> GlassLabStateEffect {
		stating(.magenta) { $0.isCard }
	}

	static func fieldGrouped() -> GlassLabStateEffect {
		stating(.magenta) { !$0.isCard }
	}

	static func command() -> GlassLabStateEffect {
		styled(border: .yellow)
	}

	private static func stating(
		_ border: GlassLabBorderColor,
		where include: (LabComponent) -> Bool
	) -> GlassLabStateEffect {
		var effect = styled(border: border)
		for component in LabComponent.allCases {
			var appearance = effect.appearance(for: component)
			appearance.applicable = include(component)
			effect.set(component, to: appearance)
		}
		return effect
	}

	/// Plain hover has no link colour in the product – `AppModel.linkColor`
	/// only returns yellow for a selection or a ⌘ hover. The card keeps its
	/// normal rim and sheen, and nothing extra is drawn over the fields. Only
	/// thumbs use interactive glass in the product; tracks do not.
	static func hover() -> GlassLabStateEffect {
		var effect = GlassLabStateEffect()
		for component in LabComponent.allCases {
			var appearance = effect.appearance(for: component)
			appearance.tint = .none
			appearance.glass = component.isCard ? .ultraThinMaterial : .regular
			// The slider overlay is not present on plain hover.
			if component == .overlay { appearance.applicable = false }
			appearance.interactive =
				component == .thumb || component == .thumbOn
			appearance.border = component.isCard ? .bright : .none
			appearance.borderStyle = .fine
			appearance.shadow = .none
			appearance.glow = .none
			appearance.sheen = .none
			appearance.highlight = .none
			appearance.borderPreset = component.isCard ? .productRim : .none
			appearance.shadowPreset = .none
			appearance.glowPreset = .none
			appearance.highlightPreset = .none
			appearance.sheenPreset = .none
			effect.set(component, to: appearance)
		}
		return effect
	}
}

struct GlassLabPreset: Identifiable {
	let number: Int
	let title: String
	let detail: String
	let appearance: GlassLabAppearance
	var ability: GlassLabAbility? = nil

	var id: Int { number }
}

private func labPreset(
	_ number: Int,
	_ title: String,
	_ detail: String,
	_ configure: (inout GlassLabAppearance) -> Void
) -> GlassLabPreset {
	var appearance = GlassLabAppearance()
	configure(&appearance)
	return GlassLabPreset(
		number: number,
		title: title,
		detail: detail,
		appearance: appearance
	)
}

enum GlassLabPresets {
	static let cards: [GlassLabPreset] = [
		labPreset(1, "Current recipe", "Ultra-thin material, bright rim, no shadow") {
			$0.glass = .ultraThinMaterial
			$0.border = .light
		},
		labPreset(2, "Plain regular glass", "The system glass with no extras") {
			$0.glass = .regular
		},
		labPreset(3, "Clear glass", "Clear glass with a hairline rim") {
			$0.glass = .clear
			$0.border = .neutral
		},
		labPreset(4, "Tinted glass", "Magenta glass tint") {
			$0.glass = .regular
			$0.tint = .magenta
		},
		labPreset(5, "Interactive glass", "Regular glass with interactive shading") {
			$0.glass = .regular
			$0.interactive = true
		},
		labPreset(6, "Layered", "Thin material beneath tinted glass") {
			$0.glass = .regular
			$0.layered = true
			$0.interactive = true
			$0.tint = .cool
		},
		labPreset(7, "Edge tint", "Colour edge glow with no drawn border") {
			$0.glass = .regular
			$0.tint = .magenta
			$0.border = .warmth
			$0.borderStyle = .rimmed
		},
		labPreset(8, "Border only", "Tinted gradient border, no glow") {
			$0.glass = .regular
			$0.tint = .cool
			$0.border = .warmth
		},
		labPreset(9, "Shadow only", "Deep drop shadow") {
			$0.glass = .regular
			$0.shadow = .deep
		},
		labPreset(10, "Glow only", "Strong warm outer glow") {
			$0.glass = .regular
			$0.tint = .warm
			$0.glow = .strong
		},
		labPreset(11, "Everything", "Layered, tinted, rim, edge, shadow, glow, sheen") {
			$0.glass = .regular
			$0.layered = true
			$0.interactive = true
			$0.tint = .magenta
			$0.border = .chromatic
			$0.borderStyle = .rimmed
			$0.shadow = .tinted
			$0.glow = .strong
			$0.sheen = .white
			$0.highlight = .warmth
		},
		labPreset(12, "Flat control", "No glass, just a translucent fill") {
			$0.glass = .flat
			$0.border = .neutral
		},
	]

	static let tracks: [GlassLabPreset] = [
		labPreset(1, "Current recipe", "Glass backing, sheen, hairline rim") {
			$0.glass = .regular
			$0.sheen = .white
			$0.border = .neutral
		},
		labPreset(2, "Clear + rim", "Clear glass and a bright border") {
			$0.glass = .clear
			$0.border = .light
		},
		labPreset(3, "Tinted fill", "Warm glass tint") {
			$0.glass = .regular
			$0.tint = .warm
		},
		labPreset(4, "Interactive", "Glass that reacts to the pointer") {
			$0.glass = .regular
			$0.interactive = true
		},
		labPreset(5, "Material track", "Thin material instead of glass") {
			$0.glass = .thinMaterial
		},
		labPreset(6, "Layered", "Material with tinted glass on top") {
			$0.glass = .regular
			$0.layered = true
			$0.interactive = true
			$0.tint = .cool
		},
		labPreset(7, "Edge tint", "Magenta edge glow") {
			$0.glass = .regular
			$0.tint = .magenta
			$0.border = .warmth
			$0.borderStyle = .rimmed
		},
		labPreset(8, "Tinted border", "Warm gradient border") {
			$0.glass = .regular
			$0.tint = .warm
			$0.border = .warmth
		},
		labPreset(9, "Shadow + glow", "Soft shadow and soft glow") {
			$0.glass = .regular
			$0.tint = .warm
			$0.shadow = .soft
			$0.glow = .soft
		},
		labPreset(10, "Flat control", "No glass, hairline rim") {
			$0.glass = .flat
			$0.border = .neutral
		},
	]

	static let thumbs: [GlassLabPreset] = [
		labPreset(1, "Current recipe", "Tinted interactive glass, rim, shadow, glow") {
			$0.glass = .regular
			$0.interactive = true
			$0.tint = .magenta
			$0.border = .light
			$0.shadow = .soft
			$0.glow = .soft
		},
		labPreset(2, "Clear glass", "Clear glass, hairline, no glow") {
			$0.glass = .clear
			$0.border = .neutral
		},
		labPreset(3, "Plain regular", "Regular glass, no extras") {
			$0.glass = .regular
		},
		labPreset(4, "Strong tint", "Warm glass with a tinted border") {
			$0.glass = .regular
			$0.tint = .warm
			$0.border = .warmth
		},
		labPreset(5, "Material thumb", "Thin material instead of glass") {
			$0.glass = .thinMaterial
		},
		labPreset(6, "Edge tint", "Cool inner edge glow") {
			$0.glass = .regular
			$0.tint = .cool
			$0.border = .warmth
			$0.borderStyle = .rimmed
		},
		labPreset(7, "Glow only", "Strong warm outer glow") {
			$0.glass = .regular
			$0.tint = .warm
			$0.glow = .strong
		},
		labPreset(8, "Shadow only", "Deep drop shadow") {
			$0.glass = .regular
			$0.shadow = .deep
		},
		labPreset(9, "Layered", "Tinted glass over material with every extra") {
			$0.glass = .regular
			$0.layered = true
			$0.interactive = true
			$0.tint = .magenta
			$0.border = .chromatic
			$0.borderStyle = .rimmed
			$0.shadow = .tinted
			$0.glow = .strong
			$0.highlight = .warmth
		},
		labPreset(10, "Flat control", "No glass, hairline rim") {
			$0.glass = .flat
			$0.border = .neutral
		},
	]

	static let abilities: [GlassLabPreset] = [
		labAbilityPreset(1, .appKitInteractive),
		labAbilityPreset(2, .appKitStatic),
		labAbilityPreset(3, .appKitClear),
		labAbilityPreset(4, .container),
		labAbilityPreset(5, .union),
		labAbilityPreset(6, .transitionMatched),
		labAbilityPreset(7, .transitionMaterialize),
		labAbilityPreset(8, .glassIdentity),
		labAbilityPreset(9, .glassButton),
		labAbilityPreset(10, .glassProminentButton),
		labAbilityPreset(11, .glassButtonTinted),
	]
}

private func labAbilityPreset(
	_ number: Int,
	_ ability: GlassLabAbility
) -> GlassLabPreset {
	GlassLabPreset(
		number: number,
		title: ability.title,
		detail: ability.detail,
		appearance: GlassLabAppearance(),
		ability: ability
	)
}

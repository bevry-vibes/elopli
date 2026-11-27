import SwiftUI

/// Named recipes for one effect family. A preset only prefills the individual
/// controls below it; picking any sub-control turns the preset into `custom`.
/// This keeps one explicit colour/opacity per effect instead of baking colour
/// and alpha into enum names such as "Link accent 55%".

enum GlassLabBorderPreset: String, CaseIterable, Identifiable {
	case custom
	case none
	case productRim
	case linkCard
	case linkField
	case controlRim
	case trackRim
	case linkGradient

	var id: String { rawValue }

	var title: String {
		switch self {
		case .custom: return "Custom"
		case .none: return "None"
		case .productRim: return "Product rim"
		case .linkCard: return "Link card"
		case .linkField: return "Link field"
		case .controlRim: return "Control rim"
		case .trackRim: return "Track rim"
		case .linkGradient: return "Link gradient"
		}
	}

	func configure(_ appearance: inout GlassLabAppearance) {
		switch self {
		case .custom:
			return
		case .none:
			appearance.border = .none
		case .productRim:
			appearance.border = .bright
			appearance.borderStyle = .fine
			appearance.borderColor = .automatic
			appearance.borderOpacity = 1
		case .linkCard:
			appearance.border = .linkMagenta
			appearance.borderStyle = .linkCard
			appearance.borderColor = .linkMagenta
			appearance.borderOpacity = 0.55
		case .linkField:
			appearance.border = .linkMagenta
			appearance.borderStyle = .linkField
			appearance.borderColor = .linkMagenta
			appearance.borderOpacity = 0.55
		case .controlRim:
			appearance.border = .controlRim
			appearance.borderStyle = .fine
			appearance.borderColor = .automatic
			appearance.borderOpacity = 1
		case .trackRim:
			appearance.border = .rim
			appearance.borderStyle = .hairline
			appearance.borderColor = .automatic
			appearance.borderOpacity = 1
		case .linkGradient:
			appearance.border = .linkGradient
			appearance.borderStyle = .fine
			appearance.borderColor = .automatic
			appearance.borderOpacity = 1
		}
	}
}

enum GlassLabShadowPreset: String, CaseIterable, Identifiable {
	case custom
	case none
	case productThumb
	case linkGlow
	case soft
	case deep
	case tinted
	case dual

	var id: String { rawValue }

	var title: String {
		switch self {
		case .custom: return "Custom"
		case .none: return "None"
		case .productThumb: return "Product thumb"
		case .linkGlow: return "Link glow"
		case .soft: return "Soft contact"
		case .deep: return "Deep drop"
		case .tinted: return "Tinted drop"
		case .dual: return "Tinted + dark"
		}
	}

	func configure(_ appearance: inout GlassLabAppearance) {
		switch self {
		case .custom:
			return
		case .none:
			appearance.shadow = .none
		case .productThumb:
			appearance.shadow = .thumbGlow
			appearance.shadowColor = .automatic
			appearance.shadowSize = 6
			appearance.shadowOpacity = 1
			appearance.shadowX = 0
			appearance.shadowY = 1
			appearance.shadowSpread = 0
		case .linkGlow:
			appearance.shadow = .linkGlow
			appearance.shadowColor = .linkMagenta
			appearance.shadowSize = 7
			appearance.shadowOpacity = 0.55
			appearance.shadowX = 0
			appearance.shadowY = 0
			appearance.shadowSpread = 0
		case .soft, .deep, .tinted, .dual:
			appearance.shadow = self == .soft ? .soft
				: (self == .deep ? .deep : (self == .tinted ? .tinted : .dual))
			appearance.shadowColor = .automatic
			appearance.shadowSize = self == .deep ? 10 : 6
			appearance.shadowOpacity = self == .soft ? 0.6 : 1
			appearance.shadowX = 0
			appearance.shadowY = 1
			appearance.shadowSpread = 0
		}
	}
}

enum GlassLabGlowPreset: String, CaseIterable, Identifiable {
	case custom
	case none
	case productThumb
	case soft
	case strong
	case inner

	var id: String { rawValue }

	var title: String {
		switch self {
		case .custom: return "Custom"
		case .none: return "None"
		case .productThumb: return "Product thumb"
		case .soft: return "Soft outer"
		case .strong: return "Strong outer"
		case .inner: return "Inner rim"
		}
	}

	func configure(_ appearance: inout GlassLabAppearance) {
		switch self {
		case .custom:
			return
		case .none, .productThumb:
			appearance.glow = .none
			appearance.glowColor = .automatic
			appearance.glowOpacity = 1
		case .soft:
			appearance.glow = .soft
			appearance.glowColor = .automatic
			appearance.glowSize = 8
			appearance.glowOpacity = 0.6
			appearance.glowX = 0
			appearance.glowY = 1
			appearance.glowSpread = 0
		case .strong:
			appearance.glow = .strong
			appearance.glowColor = .automatic
			appearance.glowSize = 12
			appearance.glowOpacity = 0.8
			appearance.glowX = 0
			appearance.glowY = 1
			appearance.glowSpread = 0
		case .inner:
			appearance.glow = .inner
			appearance.glowColor = .automatic
			appearance.glowSize = 6
			appearance.glowOpacity = 0.8
			appearance.glowX = 0
			appearance.glowY = 0
			appearance.glowSpread = 0
		}
	}
}

enum GlassLabWashSlot {
	case highlight
	case sheen
}

enum GlassLabWashPreset: String, CaseIterable, Identifiable {
	case custom
	case none
	case flat
	case diagonal
	case productSheen
	case linkCard
	case linkField

	var id: String { rawValue }

	var title: String {
		switch self {
		case .custom: return "Custom"
		case .none: return "None"
		case .flat: return "Flat fill"
		case .diagonal: return "Diagonal wash"
		case .productSheen: return "Product sheen"
		case .linkCard: return "Link card"
		case .linkField: return "Link field"
		}
	}

	func configure(_ appearance: inout GlassLabAppearance, slot: GlassLabWashSlot) {
		switch self {
		case .custom:
			return
		case .none:
			switch slot {
			case .highlight: appearance.highlight = .none
			case .sheen: appearance.sheen = .none
			}
		case .flat:
			appearance.highlight = .flat
			appearance.highlightColor = .automatic
			appearance.highlightOpacity = 0.12
			appearance.highlightIntensity = 1
		case .diagonal:
			switch slot {
			case .highlight:
				appearance.highlight = .diagonal
				appearance.highlightColor = .automatic
				appearance.highlightOpacity = 0.28
			case .sheen:
				appearance.sheen = .diagonal
				appearance.sheenColor = .automatic
				appearance.sheenOpacity = 1
			}
			appearance.highlightIntensity = 1
			appearance.sheenIntensity = 1
		case .productSheen:
			appearance.sheen = .softWash
			appearance.sheenColor = .automatic
			appearance.sheenOpacity = 1
			appearance.sheenIntensity = 1
		case .linkCard:
			appearance.highlight = .linkCardFill
			appearance.highlightColor = .linkMagenta
			appearance.highlightOpacity = 0.55
			appearance.highlightIntensity = 1
		case .linkField:
			appearance.highlight = .linkFieldFill
			appearance.highlightColor = .linkMagenta
			appearance.highlightOpacity = 0.55
			appearance.highlightIntensity = 1
		}
	}
}

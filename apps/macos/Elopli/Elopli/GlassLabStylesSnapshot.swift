import Foundation
import SwiftUI

struct LabAppearanceRecord: Codable {
	var glass: String
	var tint: String
	var border: String
	var borderStyle: String
	var shadow: String
	var glow: String
	var shadowSize: Double
	var shadowOpacity: Double
	var shadowX: Double
	var shadowY: Double
	var shadowSpread: Double
	var glowSize: Double
	var glowOpacity: Double
	var glowX: Double
	var glowY: Double
	var glowSpread: Double
	var interactive: Bool
	var layered: Bool
	var sheen: String
	var sheenIntensity: Double
	var highlight: String
	var highlightIntensity: Double
	var shadowColor: String
	var glowColor: String
	var borderColor: String
	var borderOpacity: Double
	var highlightColor: String
	var highlightOpacity: Double
	var sheenColor: String
	var sheenOpacity: Double
	var borderPreset: String
	var shadowPreset: String
	var glowPreset: String
	var highlightPreset: String
	var sheenPreset: String
}

struct GlassLabStylesFile: Codable {
	var version = 1
	var cardDisabled: LabAppearanceRecord
	var cardEnabled: LabAppearanceRecord
	var track: LabAppearanceRecord
	var thumb: LabAppearanceRecord
	var thumbOn: LabAppearanceRecord
	var overlay: LabAppearanceRecord
	var toggle: LabAppearanceRecord
	var draggingCard: LabAppearanceRecord
	var states: [String: [String: LabAppearanceRecord]]
	var ability: String
	var dragging: String
	var baseDragAnimation: String
	var pickupDragAnimation: String
	var dropAnimation: String
	var dragCatchUp: Double
	var trackFillOpacity: Double
	var backdrop: String
}

extension GlassLabAppearance {
	var record: LabAppearanceRecord {
		LabAppearanceRecord(
			glass: glass.rawValue,
			tint: tint.rawValue,
			border: border.rawValue,
			borderStyle: borderStyle.rawValue,
			shadow: shadow.rawValue,
			glow: glow.rawValue,
			shadowSize: Double(shadowSize),
			shadowOpacity: shadowOpacity,
			shadowX: Double(shadowX),
			shadowY: Double(shadowY),
			shadowSpread: Double(shadowSpread),
			glowSize: Double(glowSize),
			glowOpacity: glowOpacity,
			glowX: Double(glowX),
			glowY: Double(glowY),
			glowSpread: Double(glowSpread),
			interactive: interactive,
			layered: layered,
			sheen: sheen.rawValue,
			sheenIntensity: sheenIntensity,
			highlight: highlight.rawValue,
			highlightIntensity: highlightIntensity,
			shadowColor: shadowColor.rawValue,
			glowColor: glowColor.rawValue,
			borderColor: borderColor.rawValue,
			borderOpacity: borderOpacity,
			highlightColor: highlightColor.rawValue,
			highlightOpacity: highlightOpacity,
			sheenColor: sheenColor.rawValue,
			sheenOpacity: sheenOpacity,
			borderPreset: borderPreset.rawValue,
			shadowPreset: shadowPreset.rawValue,
			glowPreset: glowPreset.rawValue,
			highlightPreset: highlightPreset.rawValue,
			sheenPreset: sheenPreset.rawValue
		)
	}
}

extension GlassLabSettings {
	func stylesFile() -> GlassLabStylesFile {
		let stateEffects: [String: GlassLabStateEffect] = [
			"hover": hoverEffect,
			"commandHover": commandHoverEffect,
			"commandClick": commandClickEffect,
			"grouped": groupedEffect,
		]
		var states: [String: [String: LabAppearanceRecord]] = [:]
		for (name, effect) in stateEffects {
			states[name] = [
				"overlay": effect.overlay.record,
			"toggle": effect.toggle.record,
			"draggingCard": effect.draggingCard.record,
				"disabledCard": effect.disabledCard.record,
				"enabledCard": effect.enabledCard.record,
				"track": effect.track.record,
				"thumb": effect.thumb.record,
				"thumbOn": effect.thumbOn.record,
			]
		}
		return GlassLabStylesFile(
			cardDisabled: disabledCardAppearance.record,
			cardEnabled: enabledCardAppearance.record,
			track: trackAppearance.record,
			thumb: thumbAppearance.record,
			thumbOn: thumbOnAppearance.record,
			overlay: overlayAppearance.record,
			toggle: toggleAppearance.record,
			draggingCard: draggingCardAppearance.record,
			states: states,
			ability: ability.rawValue,
			dragging: draggingMode.rawValue,
			baseDragAnimation: baseDragAnimation.rawValue,
			pickupDragAnimation: pickupDragAnimation.rawValue,
			dropAnimation: dropAnimation.rawValue,
			dragCatchUp: dragCatchUp,
			trackFillOpacity: trackFillOpacity,
			backdrop: backdrop.rawValue
		)
	}
}

func labSaveStyles(_ settings: GlassLabSettings) {
	let encoder = JSONEncoder()
	encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
	guard let data = try? encoder.encode(settings.stylesFile()) else { return }

	let home = FileManager.default.homeDirectoryForCurrentUser
	let candidates = [
		home.appendingPathComponent("Desktop/elopli-glass-lab-styles.json"),
		home.appendingPathComponent("Documents/elopli-glass-lab-styles.json"),
	]
	for url in candidates {
		if FileManager.default.fileExists(atPath: url.path) {
			let backup = url.deletingLastPathComponent()
				.appendingPathComponent("elopli-glass-lab-styles.backup.json")
			try? FileManager.default.removeItem(at: backup)
			try? FileManager.default.copyItem(at: url, to: backup)
		}
		if let _ = try? data.write(to: url) {
			return
		}
	}
}

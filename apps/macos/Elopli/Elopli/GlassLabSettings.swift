import SwiftUI

/// Appearance state shared by the lab window and the main-window preview so
/// both show the same customisations at the same time. Defaults mirror the
/// product's card, track, and thumb styling.
final class GlassLabSettings: ObservableObject {
	/// The slider overlay is only drawn on ⌘-hover, ⌘-click and grouped states,
	/// so its plain appearance is explicitly `removed` rather than carrying
	/// values that never render.
	@Published var overlayAppearance: GlassLabAppearance = {
		var appearance = labLinkAppearance()
		appearance.applicable = false
		return appearance
	}()
	private static func productCard() -> GlassLabAppearance {
		var appearance = GlassLabAppearance(
			glass: .ultraThinMaterial,
			border: .bright,
			borderStyle: .fine,
			sheen: .none
		)
		appearance.borderPreset = .productRim
		appearance.sheenPreset = .none
		return appearance
	}

	@Published var disabledCardAppearance = productCard()
	@Published var enabledCardAppearance = productCard()
	@Published var trackAppearance: GlassLabAppearance = {
		var appearance = GlassLabAppearance(
			glass: .regular,
			tint: .warmth,
			border: .rim,
			borderStyle: .hairline,
			shadow: .dual,
			shadowSize: 5,
			shadowOpacity: 0.45,
			shadowY: 1,
			sheen: .diagonal,
			sheenColor: .white
		)
		appearance.borderPreset = .trackRim
		appearance.shadowPreset = .dual
		return appearance
	}()
	private static func productThumb() -> GlassLabAppearance {
		var appearance = GlassLabAppearance(
			glass: .regular,
			tint: .warmth,
			border: .controlRim,
			borderStyle: .fine,
			shadow: .thumbGlow,
			shadowSize: 6,
			shadowY: 1,
			interactive: true,
			sheen: .diagonal,
			sheenColor: .white
		)
		appearance.borderPreset = .controlRim
		appearance.shadowPreset = .productThumb
		appearance.glowPreset = .none
		return appearance
	}

	@Published var thumbAppearance = productThumb()
	@Published var thumbOnAppearance = productThumb()
	@Published var toggleAppearance: GlassLabAppearance = {
		var appearance = GlassLabAppearance(
			glass: .flat,
			border: .linkGradient,
			borderStyle: .fine,
			shadow: .tinted,
			shadowSize: 7,
			highlight: .flat,
			highlightColor: .link,
			highlightOpacity: 0.22
		)
		appearance.borderPreset = .linkGradient
		appearance.shadowPreset = .tinted
		appearance.highlightPreset = .flat
		return appearance
	}()
	@Published var previewState: GlassLabPreviewState = .plain
	@Published var ability: GlassLabAbility = .none
	@Published var draggingMode: GlassLabDraggingMode = .clone
	@Published var baseDragAnimation: GlassLabDragAnimation = .none
	@Published var pickupDragAnimation: GlassLabDragAnimation = .lift
	/// Opacity of the colour gradient painted over the glass track. Lower it
	/// to let the glass layer show through.
	@Published var trackFillOpacity: Double = 0.78
	@Published var backdrop: GlassLabBackdrop = .opaque
	@Published var hoverEffect = GlassLabStateEffect.hover()
	@Published var commandHoverEffect = GlassLabStateEffect.command()
	@Published var commandClickEffect = GlassLabStateEffect.command()
	@Published var cardGroupedEffect = GlassLabStateEffect.cardGrouped()
	@Published var fieldGroupedEffect = GlassLabStateEffect.fieldGrouped()

	func reset() {
		let fresh = GlassLabSettings()
		overlayAppearance = fresh.overlayAppearance
		disabledCardAppearance = fresh.disabledCardAppearance
		enabledCardAppearance = fresh.enabledCardAppearance
		trackAppearance = fresh.trackAppearance
		thumbAppearance = fresh.thumbAppearance
		thumbOnAppearance = fresh.thumbOnAppearance
		toggleAppearance = fresh.toggleAppearance
		hoverEffect = fresh.hoverEffect
		commandHoverEffect = fresh.commandHoverEffect
		commandClickEffect = fresh.commandClickEffect
		cardGroupedEffect = fresh.cardGroupedEffect
		fieldGroupedEffect = fresh.fieldGroupedEffect
		previewState = fresh.previewState
		ability = fresh.ability
		draggingMode = fresh.draggingMode
		baseDragAnimation = fresh.baseDragAnimation
		pickupDragAnimation = fresh.pickupDragAnimation
		trackFillOpacity = fresh.trackFillOpacity
		backdrop = fresh.backdrop
	}

	init() {
		// Hover defaults to the plain styles (the product makes no change on a
		// plain hover), so every hover panel is redundant until the user marks
		// it applicable and edits it.
		hoverEffect = GlassLabStateEffect(
			overlay: overlayAppearance,
			toggle: toggleAppearance,
			disabledCard: disabledCardAppearance,
			enabledCard: enabledCardAppearance,
			track: trackAppearance,
			thumb: thumbAppearance,
			thumbOn: thumbOnAppearance
		)
		markRedundantPanelsNotApplicable()
	}

	/// A panel only needs to be applicable when it differs from the state it
	/// would otherwise fall back to, so redundant panels are marked absent.
	/// `hover → commandHover → commandClick → grouped` are the increasing
	/// relevance states over the plain base.
	func markRedundantPanelsNotApplicable() {
		for component in LabComponent.allCases {
			let base = baseAppearance(for: component)
			// Hover is preview-only and falls back to the base.
			var hoverFallback = base
			dedupe(&hoverEffect, component: component, fallback: &hoverFallback)
			// The interaction chain falls back to the base (⌘-hover), then the
			// previous interaction state (⌘-click), then the grouped state.
			var fallback = base
			dedupe(&commandHoverEffect, component: component, fallback: &fallback)
			dedupe(&commandClickEffect, component: component, fallback: &fallback)
			if component.isCard {
				dedupe(&cardGroupedEffect, component: component, fallback: &fallback)
			} else {
				dedupe(&fieldGroupedEffect, component: component, fallback: &fallback)
			}
		}
	}

	private func baseAppearance(for component: LabComponent) -> GlassLabAppearance {
		switch component {
		case .overlay: return overlayAppearance
		case .toggle: return toggleAppearance
		case .enabledCard: return enabledCardAppearance
		case .disabledCard: return disabledCardAppearance
		case .track: return trackAppearance
		case .thumb: return thumbAppearance
		case .thumbOn: return thumbOnAppearance
		}
	}

	private func dedupe(
		_ effect: inout GlassLabStateEffect,
		component: LabComponent,
		fallback: inout GlassLabAppearance
	) {
		var appearance = effect.appearance(for: component)
		if appearance.matches(fallback) {
			appearance.applicable = false
		} else {
			appearance.applicable = true
			fallback = appearance
		}
		effect.set(component, to: appearance)
	}
}

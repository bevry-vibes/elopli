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
}

import SwiftUI

struct GlassLabView: View {
	@ObservedObject var settings: GlassLabSettings

	var body: some View {
		VStack(spacing: 0) {
			ScrollView {
				VStack(alignment: .leading, spacing: 12) {
					HStack {
						toolbar
					}
					.frame(maxWidth: .infinity, alignment: .center)
					mixSection
				}
				.padding(.horizontal, 48)
				.padding(.top, 24)
				.padding(.bottom, 24)
				.frame(maxWidth: .infinity, alignment: .topLeading)
			}
			.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
		.background { LabWindowBackdrop(
				choice: settings.backdrop,
				role: .controls
			) }
		.frame(minWidth: 1240, idealWidth: 1300)
		.onAppear {
			guard CommandLine.arguments.contains("--lab-group-effect") else {
				return
			}
			settings.previewState = .cardGrouped
			for component in LabComponent.allCases {
				var card = settings.cardGroupedEffect.appearance(for: component)
				Self.groupEffect(&card)
				settings.cardGroupedEffect.set(component, to: card)
				var field = settings.fieldGroupedEffect.appearance(for: component)
				Self.groupEffect(&field)
				settings.fieldGroupedEffect.set(component, to: field)
			}
		}
		.onAppear {
			guard CommandLine.arguments.contains("--lab-save") else { return }
			labSaveStyles(settings)
		}
		.onAppear {
			guard CommandLine.arguments.contains("--lab-neutral-glass") else {
				return
			}
			settings.disabledCardAppearance.glass = .regular
			settings.disabledCardAppearance.tint = .none
			settings.disabledCardAppearance.border = .none
			settings.enabledCardAppearance.glass = .regular
			settings.enabledCardAppearance.tint = .none
			settings.enabledCardAppearance.border = .none
			settings.trackAppearance.tint = .none
			settings.thumbAppearance.tint = .none
			settings.thumbOnAppearance.tint = .none
		}
	}

	private var toolbar: some View {
		HStack(spacing: 20) {
			Picker("State filter", selection: $settings.previewState) {
				ForEach(GlassLabPreviewState.allCases) { item in
					Text(item.title).tag(item)
				}
			}
			.pickerStyle(.menu)
			.labelsHidden()
			.frame(width: 180)
			Picker("Glass ability", selection: $settings.ability) {
				ForEach(GlassLabAbility.allCases) { item in
					Text(item.title).tag(item)
				}
			}
			.pickerStyle(.menu)
			.frame(width: 220)
			LabValueSlider(
				label: "track fill",
				value: $settings.trackFillOpacity,
				range: 0...1,
				step: 0.05
			)
			.frame(width: 120)
			.help("Opacity of the colour painted over the glass track. Lower it to let the glass show through.")
			Picker("Backdrop", selection: $settings.backdrop) {
				ForEach(GlassLabBackdrop.allCases) { item in
					Text(item.title).tag(item)
				}
			}
			.pickerStyle(.menu)
			.frame(width: 220)
			Button {
				labSaveStyles(settings)
			} label: {
				Image(systemName: "square.and.arrow.down")
			}
			.buttonStyle(.borderless)
			.help("Save styles JSON (with a backup of the previous file)")
			Button {
				settings.markRedundantPanelsNotApplicable()
			} label: {
				Image(systemName: "wand.and.stars")
			}
			.buttonStyle(.borderless)
			.help("Mark panels that match their fallback state as not applicable")
			Button {
				settings.reset()
			} label: {
				Image(systemName: "arrow.clockwise")
			}
			.buttonStyle(.borderless)
			.help("Reset styles to defaults")
		}
	}

	private var mixSection: some View {
		HStack(alignment: .top, spacing: 14) {
			EffectColumn(
				title: "Enabled Card",
				base: $settings.enabledCardAppearance,
				cardGrouped: $settings.cardGroupedEffect.enabledCard,
				fieldGrouped: $settings.fieldGroupedEffect.enabledCard,
				hover: $settings.hoverEffect.enabledCard,
				commandHover: $settings.commandHoverEffect.enabledCard,
				commandClick: $settings.commandClickEffect.enabledCard,
				previewState: settings.previewState
			)
			EffectColumn(
				title: "Disabled Card",
				base: $settings.disabledCardAppearance,
				cardGrouped: $settings.cardGroupedEffect.disabledCard,
				fieldGrouped: $settings.fieldGroupedEffect.disabledCard,
				hover: $settings.hoverEffect.disabledCard,
				commandHover: $settings.commandHoverEffect.disabledCard,
				commandClick: $settings.commandClickEffect.disabledCard,
				previewState: settings.previewState
			)
			EffectColumn(
				title: "Slider track",
				base: $settings.trackAppearance,
				cardGrouped: $settings.cardGroupedEffect.track,
				fieldGrouped: $settings.fieldGroupedEffect.track,
				hover: $settings.hoverEffect.track,
				commandHover: $settings.commandHoverEffect.track,
				commandClick: $settings.commandClickEffect.track,
				previewState: settings.previewState
			)
			EffectColumn(
				title: "Slider button",
				base: $settings.thumbAppearance,
				cardGrouped: $settings.cardGroupedEffect.thumb,
				fieldGrouped: $settings.fieldGroupedEffect.thumb,
				hover: $settings.hoverEffect.thumb,
				commandHover: $settings.commandHoverEffect.thumb,
				commandClick: $settings.commandClickEffect.thumb,
				previewState: settings.previewState
			)
			EffectColumn(
				title: "Slider button light on",
				base: $settings.thumbOnAppearance,
				cardGrouped: $settings.cardGroupedEffect.thumbOn,
				fieldGrouped: $settings.fieldGroupedEffect.thumbOn,
				hover: $settings.hoverEffect.thumbOn,
				commandHover: $settings.commandHoverEffect.thumbOn,
				commandClick: $settings.commandClickEffect.thumbOn,
				previewState: settings.previewState
			)
			EffectColumn(
				title: "Toggle button",
				base: $settings.toggleAppearance,
				cardGrouped: $settings.cardGroupedEffect.toggle,
				fieldGrouped: $settings.fieldGroupedEffect.toggle,
				hover: $settings.hoverEffect.toggle,
				commandHover: $settings.commandHoverEffect.toggle,
				commandClick: $settings.commandClickEffect.toggle,
				previewState: settings.previewState
			)
			EffectColumn(
				title: "Slider overlay",
				base: $settings.overlayAppearance,
				cardGrouped: $settings.cardGroupedEffect.overlay,
				fieldGrouped: $settings.fieldGroupedEffect.overlay,
				hover: $settings.hoverEffect.overlay,
				commandHover: $settings.commandHoverEffect.overlay,
				commandClick: $settings.commandClickEffect.overlay,
				previewState: settings.previewState
			)
		}
	}

	private static func groupEffect(_ appearance: inout GlassLabAppearance) {
		appearance.border = .chromatic
		appearance.glow = .strong
		appearance.shadow = .tinted
		appearance.shadowSize = 18
		appearance.glowSize = 18
		appearance.glowSpread = 10
	}

}

// MARK: - Controls

struct LabValueSlider: View {
	let label: String
	@Binding var value: Double
	let range: ClosedRange<Double>
	let step: Double

	var body: some View {
		HStack(spacing: 6) {
			Text(label)
				.font(.caption2)
				.frame(width: 44, alignment: .leading)
			Slider(value: $value, in: range, step: step)
				.controlSize(.small)
			Text(String(format: "%.2f", value))
				.font(.caption2.monospacedDigit())
				.frame(width: 30, alignment: .trailing)
		}
	}
}

protocol LabControlOption: RawRepresentable, CaseIterable, Identifiable,
	Hashable where RawValue == String {
	var title: String { get }
	static var shownCases: [Self] { get }
}

extension LabControlOption {
	static var shownCases: [Self] { Array(Self.allCases) }
}

extension GlassLabGlass: LabControlOption {}
extension GlassLabTint: LabControlOption {}
extension GlassLabEffectColor: LabControlOption {}
extension GlassLabBorderColor: LabControlOption {}
extension GlassLabBorderStyle: LabControlOption {}
extension GlassLabShadow: LabControlOption {}
extension GlassLabGlow: LabControlOption {}
extension GlassLabHighlight: LabControlOption {
	// Colour variants moved to the explicit Colour dropdown; only shapes
	// belong here.
	static var shownCases: [GlassLabHighlight] {
		[
			.none, .flat, .diagonal, .vertical, .radial,
			.linkCardFill, .linkFieldFill,
		]
	}
}
extension GlassLabSheen: LabControlOption {
	static var shownCases: [GlassLabSheen] {
		[.none, .flat, .diagonal, .radial, .softWash]
	}
}
extension GlassLabBorderPreset: LabControlOption {}
extension GlassLabShadowPreset: LabControlOption {}
extension GlassLabGlowPreset: LabControlOption {}
extension GlassLabWashPreset: LabControlOption {}

struct LabPicker<Value: LabControlOption>: View {
	let title: String
	@Binding var selection: Value

	var body: some View {
		Picker(title, selection: $selection) {
			ForEach(Value.shownCases) { item in
				Text(item.title).tag(item)
			}
		}
		.pickerStyle(.menu)
	}
}

struct AppearanceOptionControls: View {
	@Binding var appearance: GlassLabAppearance
	var showsTint = true

	private var borderEnabled: Binding<Bool> {
		Binding(
			get: { appearance.border != .none },
			set: { enabled in
				appearance.border = enabled ? .bright : .none
				appearance.borderPreset = enabled ? .productRim : .none
			}
		)
	}

	private var shadowEnabled: Binding<Bool> {
		Binding(
			get: { appearance.shadow != .none },
			set: { enabled in
				if enabled {
					GlassLabShadowPreset.soft.configure(&appearance)
					appearance.shadowPreset = .soft
				} else {
					appearance.shadow = .none
					appearance.shadowPreset = .none
				}
			}
		)
	}

	private var glowEnabled: Binding<Bool> {
		Binding(
			get: { appearance.glow != .none },
			set: { enabled in
				if enabled {
					GlassLabGlowPreset.soft.configure(&appearance)
					appearance.glowPreset = .soft
				} else {
					appearance.glow = .none
					appearance.glowPreset = .none
				}
			}
		)
	}

	private var highlightEnabled: Binding<Bool> {
		Binding(
			get: { appearance.highlight != .none },
			set: { enabled in
				if enabled {
					GlassLabWashPreset.flat.configure(
						&appearance, slot: .highlight
					)
					appearance.highlightPreset = .flat
				} else {
					appearance.highlight = .none
					appearance.highlightPreset = .none
				}
			}
		)
	}

	private var sheenEnabled: Binding<Bool> {
		Binding(
			get: { appearance.sheen != .none },
			set: { enabled in
				if enabled {
					GlassLabWashPreset.productSheen.configure(
						&appearance, slot: .sheen
					)
					appearance.sheenPreset = .productSheen
				} else {
					appearance.sheen = .none
					appearance.sheenPreset = .none
				}
			}
		)
	}

	var body: some View {
		VStack(alignment: .leading, spacing: 6) {
			Toggle("Applicable", isOn: $appearance.applicable)
			if appearance.applicable {
			LabPicker(title: "Glass", selection: $appearance.glass)
				.help("Fills the card surface, slider track and thumb. The slider overlay itself uses only the border, wash, shadow and glow controls below — not this fill.")
			if showsTint {
				LabPicker(title: "Glass tint", selection: $appearance.tint)
			}
			Toggle("Interactive glass", isOn: $appearance.interactive)
			Toggle("Layered over material", isOn: $appearance.layered)

			Toggle("Border", isOn: borderEnabled)
			if appearance.border != .none {
				LabPicker(title: "Preset", selection: Binding(
					get: { appearance.borderPreset },
					set: { preset in
						preset.configure(&appearance)
						appearance.borderPreset = preset
					}
				))
				LabPicker(title: "Colour", selection: Binding(
					get: { appearance.borderColor },
					set: { appearance.borderColor = $0
						appearance.borderPreset = .custom
					}
				))
					.help("Automatic follows the Border style: link styles use the link colour, rim styles use the built-in white/black gradient. Pick a colour here to override it.")
				LabPicker(title: "Width", selection: $appearance.borderStyle)
				LabValueSlider(
					label: "opacity",
					value: $appearance.borderOpacity,
					range: 0...1,
					step: 0.05
				)
			}

			Toggle("Shadow", isOn: shadowEnabled)
			if appearance.shadow != .none {
				LabPicker(title: "Preset", selection: Binding(
					get: { appearance.shadowPreset },
					set: { preset in
						preset.configure(&appearance)
						appearance.shadowPreset = preset
					}
				))
				LabPicker(title: "Colour", selection: Binding(
					get: { appearance.shadowColor },
					set: { appearance.shadowColor = $0
						appearance.shadowPreset = .custom
					}
				))
					.help("Automatic uses the light colour for tinted shadows and black for plain drop shadows. Pick a colour here to override it.")
				LabValueSlider(
					label: "size",
					value: Binding(
						get: { Double(appearance.shadowSize) },
						set: { appearance.shadowSize = CGFloat($0) }
					),
					range: 1...24,
					step: 1
				)
				LabValueSlider(
					label: "opacity",
					value: $appearance.shadowOpacity,
					range: 0...1,
					step: 0.05
				)
				LabValueSlider(
					label: "x",
					value: Binding(
						get: { Double(appearance.shadowX) },
						set: { appearance.shadowX = CGFloat($0) }
					),
					range: -16...16,
					step: 1
				)
				LabValueSlider(
					label: "y",
					value: Binding(
						get: { Double(appearance.shadowY) },
						set: { appearance.shadowY = CGFloat($0) }
					),
					range: -16...16,
					step: 1
				)
				LabValueSlider(
					label: "spread",
					value: Binding(
						get: { Double(appearance.shadowSpread) },
						set: { appearance.shadowSpread = CGFloat($0) }
					),
					range: 0...12,
					step: 1
				)
			}

			Toggle("Glow", isOn: glowEnabled)
			if appearance.glow != .none {
				LabPicker(title: "Preset", selection: Binding(
					get: { appearance.glowPreset },
					set: { preset in
						preset.configure(&appearance)
						appearance.glowPreset = preset
					}
				))
				LabPicker(title: "Colour", selection: Binding(
					get: { appearance.glowColor },
					set: { appearance.glowColor = $0
						appearance.glowPreset = .custom
					}
				))
					.help("Automatic uses the light colour for the glow. Pick a colour here to override it.")
				LabValueSlider(
					label: "size",
					value: Binding(
						get: { Double(appearance.glowSize) },
						set: { appearance.glowSize = CGFloat($0) }
					),
					range: 1...24,
					step: 1
				)
				LabValueSlider(
					label: "opacity",
					value: $appearance.glowOpacity,
					range: 0...1,
					step: 0.05
				)
				LabValueSlider(
					label: "x",
					value: Binding(
						get: { Double(appearance.glowX) },
						set: { appearance.glowX = CGFloat($0) }
					),
					range: -16...16,
					step: 1
				)
				LabValueSlider(
					label: "y",
					value: Binding(
						get: { Double(appearance.glowY) },
						set: { appearance.glowY = CGFloat($0) }
					),
					range: -16...16,
					step: 1
				)
				LabValueSlider(
					label: "spread",
					value: Binding(
						get: { Double(appearance.glowSpread) },
						set: { appearance.glowSpread = CGFloat($0) }
					),
					range: 0...12,
					step: 1
				)
			}

			Toggle("Wash", isOn: highlightEnabled)
			if appearance.highlight != .none {
				LabPicker(title: "Preset", selection: Binding(
					get: { appearance.highlightPreset },
					set: { preset in
						preset.configure(&appearance, slot: .highlight)
						appearance.highlightPreset = preset
					}
				))
				LabPicker(title: "Shape", selection: Binding(
					get: { appearance.highlight },
					set: { appearance.highlight = $0
						appearance.highlightPreset = .custom
					}
				))
					.help("Flat fill colours the whole shape. Diagonal and vertical wash light one edge and fade out. Flat + diagonal + vertical is the full product card pattern; Flat wash is the smaller field fill. Radial lights the top-left.")
				LabPicker(title: "Colour", selection: Binding(
					get: { appearance.highlightColor },
					set: { appearance.highlightColor = $0
						appearance.highlightPreset = .custom
					}
				))
					.help("Automatic follows the wash shape: patterned fills use the link colour, plain fills use the light colour. Pick a colour here to override it.")
				LabValueSlider(
					label: "opacity",
					value: $appearance.highlightOpacity,
					range: 0...1,
					step: 0.05
				)
				LabValueSlider(
					label: "falloff",
					value: $appearance.highlightIntensity,
					range: 0...1,
					step: 0.05
				)
			}
			}
		}
	}
}

struct AppearanceControls: View {
	let title: String
	@Binding var appearance: GlassLabAppearance

	var body: some View {
		VStack(alignment: .leading, spacing: 6) {
			Text(title).font(.headline)
			AppearanceOptionControls(appearance: $appearance)
		}
		.padding(12)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(
			.tertiary.opacity(0.12),
			in: RoundedRectangle(cornerRadius: 12)
		)
	}
}

/// A full appearance panel for one interaction state. The mirror decides
/// which of the four states is active from the real `AppModel`.
struct StateEffectPanel: View {
	let title: String
	@Binding var appearance: GlassLabAppearance

	var body: some View {
		VStack(alignment: .leading, spacing: 6) {
			Text(title).font(.headline)
			AppearanceOptionControls(
				appearance: $appearance,
				showsTint: false
			)
		}
		.padding(12)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(
			.tertiary.opacity(0.12),
			in: RoundedRectangle(cornerRadius: 12)
		)
	}
}

struct EffectColumn: View {
	let title: String
	@Binding var base: GlassLabAppearance
	@Binding var cardGrouped: GlassLabAppearance
	@Binding var fieldGrouped: GlassLabAppearance
	@Binding var hover: GlassLabAppearance
	@Binding var commandHover: GlassLabAppearance
	@Binding var commandClick: GlassLabAppearance
	var previewState: GlassLabPreviewState

	@ViewBuilder
	private var effectPanel: some View {
		switch previewState {
		case .plain:
			EmptyView()
		case .hover:
			StateEffectPanel(title: "\(title) — hover", appearance: $hover)
		case .commandHover:
			StateEffectPanel(
				title: "\(title) — ⌘ hover",
				appearance: $commandHover
			)
		case .commandClick:
			StateEffectPanel(
				title: "\(title) — ⌘ click",
				appearance: $commandClick
			)
		case .cardGrouped:
			StateEffectPanel(
				title: "\(title) — card grouped",
				appearance: $cardGrouped
			)
		case .fieldGrouped:
			StateEffectPanel(
				title: "\(title) — field grouped",
				appearance: $fieldGrouped
			)
		}
	}

	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			if previewState == .plain {
				AppearanceControls(title: title, appearance: $base)
			} else {
				effectPanel
			}
		}
		.frame(minWidth: 220, maxWidth: .infinity, alignment: .leading)
	}
}

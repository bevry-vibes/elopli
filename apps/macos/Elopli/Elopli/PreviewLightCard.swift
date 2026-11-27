import SwiftUI

/// A fully interactive light card that uses the real session, styled by the
/// lab's mix-and-match appearances.
struct PreviewLightCard: View {
	@ObservedObject var model: AppModel
	@ObservedObject var settings: GlassLabSettings
	let device: LightDevice

	@State private var brightness: Double
	@State private var warmth: Double
	@State private var isEditingBrightness = false
	@State private var isEditingWarmth = false
	@State private var showRename = false
	@State private var showPulse = false
	@State private var showSweep = false
	@State private var showPowerOn = false
	@State private var showPulseGroup = false
	@State private var showSweepGroup = false
	@State private var isDragging = false
	/// Snapshot taken when the drag starts, so the drag image never re-renders
	/// from model or settings changes while the pointer moves.
	@State private var dragAppearanceSnapshot: GlassLabAppearance?
	@State private var dragWindowOrigin: CGPoint?
	@State private var dragStart: CGPoint?
	@State private var dragTimer: Timer?
	@State private var dragToken: UUID?
	@State private var isEndingDrag = false
	@State private var dragStartedAt: Date?
	@State private var dragTranslation: CGSize = .zero
	@State private var cardFrame: CGRect = .zero

	@Namespace private var namespace

	private var linkActive: Bool {
		model.commandDown || NSEvent.modifierFlags.contains(.command)
	}

	private var activeCardAppearance: GlassLabAppearance {
		if let state = linkState(for: .card)?.0 {
			return state.appearance(
				for: isEffectivelyOn ? .enabledCard : .disabledCard
			)
		}
		return isEffectivelyOn
			? settings.enabledCardAppearance
			: settings.disabledCardAppearance
	}

	private func activeTrackAppearance(for kind: LinkKind) -> GlassLabAppearance {
		if let state = linkState(for: kind)?.0 {
			return state.appearance(for: .track)
		}
		return settings.trackAppearance
	}

	private func activeThumbAppearance(for kind: LinkKind) -> GlassLabAppearance {
		if let state = linkState(for: kind)?.0 {
			return state.appearance(for: isEffectivelyOn ? .thumbOn : .thumb)
		}
		return isEffectivelyOn
			? settings.thumbOnAppearance
			: settings.thumbAppearance
	}

	init(model: AppModel, settings: GlassLabSettings, device: LightDevice) {
		self.model = model
		self.settings = settings
		self.device = device
		_brightness = State(
			initialValue: Double(max(2, min(100, device.state?.brightness ?? 50)))
		)
		_warmth = State(initialValue: Double(device.state?.warmth ?? 50))
	}

	private func beginDrag() {
		// A previous drag may still be settling when this one starts. Clear it
		// immediately instead of skipping the new pickup.
		if isDragging {
			dragTimer?.invalidate()
			dragTimer = nil
			LabDragWindowController.shared.hide()
			isDragging = false
			isEndingDrag = false
			dragToken = nil
			dragTranslation = .zero
		}
		dragStartedAt = Date()
		isEndingDrag = false
		dragAppearanceSnapshot = dragAppearance
		dragStart = NSEvent.mouseLocation
		// The floating window has a 20 pt margin for the shadow, so offset the
		// origin to put the visible card exactly over the base card's frame.
		let margin: CGFloat = 20
		let origin = labMirrorScreenPoint(
			CGPoint(
				x: cardFrame.minX - margin,
				y: cardFrame.maxY + margin
			)
		) ?? NSEvent.mouseLocation
		dragWindowOrigin = origin
		dragToken = LabDragWindowController.shared.show(
			AnyView(dragPreview),
			at: origin,
			size: CGSize(
				width: max(440, cardFrame.width + margin * 2),
				height: max(160, cardFrame.height + margin * 2)
			),
			scale: 0.92,
			rotation: .degrees(-2),
			animation: .spring(response: 0.4, dampingFraction: 0.85)
		)
		isDragging = true
	}

	private func endDrag() {
		guard isDragging, !isEndingDrag else { return }
		isEndingDrag = true
		dragTimer?.invalidate()
		dragTimer = nil
		let end = CGPoint(
			x: cardFrame.minX + dragTranslation.width,
			y: cardFrame.minY + dragTranslation.height
		)
		// Dropping on the card's own placeholder is a no-op: return to the
		// original frame instead of treating another card as the target.
		let target = cardFrame.contains(end)
			? nil
			: LabDragRegistry.shared.frames.first(where: { name, frame in
				name != device.name && frame.contains(end)
			})?.key
		// No other card under the pointer means the card goes back where it
		// came from — animate the lift down at its original frame.
		let isSelfDrop = target == nil
		if let target {
			// Frame observers update after layout. Reassign the positional
			// frames to the new device order now, so a quick second drag uses
			// the committed order rather than stale geometry.
			let slots = LabDragRegistry.shared.frames.values
				.sorted { $0.minY < $1.minY }
			for (device, frame) in zip(model.devices, slots) {
				LabDragRegistry.shared.frames[device.name] = frame
			}
		}
		if let token = dragToken {
			LabDragWindowController.shared.settle(
				token: token,
				to: isSelfDrop ? dragWindowOrigin : nil,
				animation: .spring(response: 0.4, dampingFraction: 0.85)
			) {
				self.isDragging = false
				self.isEndingDrag = false
				self.dragStartedAt = nil
				self.dragToken = nil
				self.dragTranslation = .zero
			}
		} else {
			LabDragWindowController.shared.hide()
			isDragging = false
			isEndingDrag = false
			dragStartedAt = nil
			dragTranslation = .zero
		}
	}

	private var cardContent: some View {
		VStack(alignment: .leading, spacing: 9) {
			header
			brightnessRow
			warmthRow
			footer
		}
		.padding(14)
		.frame(maxWidth: .infinity, alignment: .leading)
		.modifier(
			GlassLabSurface(
				appearance: activeCardAppearance,
				cornerRadius: 18,
				tint: lightColor
			)
		)
		.contentShape(Rectangle())
		.opacity(isDragging ? 0 : 1)
		.overlay {
			// The base switches to a plain placeholder with no animation.
			placeholderView
				.opacity(isDragging ? 1 : 0)
				.allowsHitTesting(false)
		}
		.background {
			GeometryReader { geometry in
				Color.clear
					.onAppear {
						let frame = geometry.frame(in: .global)
						cardFrame = frame
						LabDragRegistry.shared.frames[device.name] = frame
					}
					.onChange(of: geometry.frame(in: .global)) { _, frame in
						cardFrame = frame
						LabDragRegistry.shared.frames[device.name] = frame
					}
			}
		}
		.onDrag({
			beginDrag()
			return NSItemProvider(object: device.name as NSString)
		}) {
			Color.clear.frame(width: 1, height: 1)
		}
		.onDragSessionUpdated { session in
			switch session.phase {
			case .initial, .active:
				isDragging = true
			case .ended, .dataTransferCompleted:
				dragTimer?.invalidate()
				dragTimer = nil
				endDrag()
			default:
				break
			}
		}
		.onChange(of: isDragging) { _, dragging in
			if dragging {
				dragTimer?.invalidate()
				dragTimer = Timer.scheduledTimer(
					withTimeInterval: 1 / 60,
					repeats: true
				) { _ in
					// A cancelled native drag may never report an end phase.
					// Release of the mouse button is the reliable signal, but
					// allow a moment for the press to register at pickup.
					if let startedAt = dragStartedAt,
						Date().timeIntervalSince(startedAt) < 0.2
					{
						return
					}
					guard NSEvent.pressedMouseButtons & 1 != 0 else {
						DispatchQueue.main.async { self.endDrag() }
						return
					}
					guard let start = dragStart,
						let origin = dragWindowOrigin
					else { return }
					let mouse = NSEvent.mouseLocation
					let translation = CGSize(
						width: mouse.x - start.x,
						height: mouse.y - start.y
					)
					dragTranslation = translation
					guard let token = dragToken else { return }
					DispatchQueue.main.async {
						LabDragWindowController.shared.move(
							to: CGPoint(
								x: origin.x + translation.width,
								y: origin.y + translation.height
							),
							token: token
						)
					}
				}
			} else {
				dragTimer?.invalidate()
				dragTimer = nil
				LabDragWindowController.shared.hide(token: dragToken)
			}
		}
		.onDisappear {
			dragTimer?.invalidate()
			dragTimer = nil
			LabDragWindowController.shared.hide(token: dragToken)
		}
		.onTapGesture {
			model.reconcileCommandState()
			if linkActive {
				model.toggleLinkSelection(.card, device: device)
			}
		}
		.onHover { hovering in
			model.reconcileCommandState()
			model.setCardHover(device.name, hovering: hovering)
		}
		.dropDestination(for: String.self) { items, _ in
			guard let name = items.first, name != device.name else { return false }
			withAnimation(settings.dropAnimation.animation) {
				model.moveDevice(name, onto: device.name)
			}
			return true
		}
		.onAppear {
			brightness = Double(
				max(2, min(100, device.state?.brightness ?? 50))
			)
			warmth = Double(device.state?.warmth ?? 50)
		}
		.onChange(of: device.state?.brightness) { _, value in
			if !isEditingBrightness,
				model.liveBrightness[device.name] == nil,
				let value
			{
				brightness = Double(max(2, min(100, value)))
			}
		}
		.onChange(of: device.state?.warmth) { _, value in
			if !isEditingWarmth,
				model.liveWarmth[device.name] == nil,
				let value
			{
				warmth = Double(value)
			}
		}
		.onChange(of: model.liveBrightness[device.name]) { _, value in
			if let value {
				brightness = Double(max(2, min(100, value)))
			}
		}
		.onChange(of: model.liveWarmth[device.name]) { _, value in
			if let value {
				warmth = Double(value)
			}
		}
		.sheet(isPresented: $showRename) {
			RenameSheet(model: model, device: device)
		}
		.sheet(isPresented: $showPulse) {
			PulseSheet(model: model, devices: [device])
		}
		.sheet(isPresented: $showSweep) {
			SweepSheet(model: model, devices: [device])
		}
		.sheet(isPresented: $showPowerOn) {
			PowerOnSheet(model: model, device: device)
		}
		.sheet(isPresented: $showPulseGroup) {
			PulseSheet(model: model, devices: model.groupedDevices(for: device))
		}
		.sheet(isPresented: $showSweepGroup) {
			SweepSheet(model: model, devices: model.groupedDevices(for: device))
		}
	}

	private var placeholderView: some View {
		RoundedRectangle(cornerRadius: 18, style: .continuous)
			.fill(Color.secondary.opacity(0.12))
			.overlay {
				RoundedRectangle(cornerRadius: 18, style: .continuous)
					.stroke(
						Color.secondary.opacity(0.55),
						style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])
					)
			}
			.frame(height: 118)
			.padding(14)
	}

	/// The lifted card keeps the card's own surface, border and wash – so a
	/// grouped card stays magenta – while the Dragging Card panel supplies the
	/// pickup shadow and glow.
	private var dragAppearance: GlassLabAppearance {
		var appearance = activeCardAppearance
		let dragging = settings.draggingCardAppearance
		appearance.shadow = dragging.shadow
		appearance.shadowColor = dragging.shadowColor
		appearance.shadowSize = dragging.shadowSize
		appearance.shadowOpacity = dragging.shadowOpacity
		appearance.shadowX = dragging.shadowX
		appearance.shadowY = dragging.shadowY
		appearance.shadowSpread = dragging.shadowSpread
		appearance.glow = dragging.glow
		appearance.glowColor = dragging.glowColor
		appearance.glowSize = dragging.glowSize
		appearance.glowOpacity = dragging.glowOpacity
		appearance.glowX = dragging.glowX
		appearance.glowY = dragging.glowY
		appearance.glowSpread = dragging.glowSpread
		return appearance
	}

	/// Static snapshot for the drag image. It deliberately does not use the
	/// live header/row views: those carry hover and link handlers that would
	/// keep mutating the model and re-rendering the drag image mid-drag.
	private var dragPreview: some View {
		let trackWidth: CGFloat = 300
		let thumbSize: CGFloat = 17
		let brightnessX = min(1, max(0, (brightness - 2) / 98))
			* (trackWidth - thumbSize)
		let warmthX = (1 - min(1, max(0, warmth / 100)))
			* (trackWidth - thumbSize)
		return VStack(alignment: .leading, spacing: 9) {
			HStack(alignment: .top, spacing: 8) {
				VStack(alignment: .leading, spacing: 2) {
					Text(device.title).font(.headline)
					Text(device.subtitle)
						.font(.caption)
						.foregroundStyle(.secondary)
				}
				Spacer()
				Image(systemName: device.info?.wifi == nil ? "wifi.slash" : "wifi")
					.foregroundStyle(device.error != nil ? .red : .green)
				Toggle("", isOn: .constant(isEffectivelyOn))
					.toggleStyle(.switch)
					.controlSize(.small)
					.labelsHidden()
					.allowsHitTesting(false)
			}
			HStack {
				Image(systemName: "sun.max")
					.foregroundStyle(.secondary)
					.frame(width: 16)
				ZStack(alignment: .leading) {
					TaperedCapsule(leftHeight: 3, rightHeight: 12)
						.fill(lightColor.opacity(0.65))
						.frame(width: trackWidth, height: 12)
					Circle()
						.fill(lightColor.opacity(0.9))
						.frame(width: thumbSize, height: thumbSize)
						.offset(x: brightnessX)
				}
				.frame(width: trackWidth, height: 26)
				Text("\(Int(brightness.rounded()))%")
					.font(.caption.monospacedDigit())
					.frame(width: 38, alignment: .trailing)
			}
			HStack {
				Image(systemName: "flame")
					.foregroundStyle(.secondary)
					.frame(width: 16)
				ZStack(alignment: .leading) {
					Capsule()
						.fill(
							LinearGradient(
								colors: [
									Color(red: 1, green: 0.62, blue: 0.29),
									.white,
									Color(red: 0.55, green: 0.77, blue: 1),
								],
								startPoint: .leading,
								endPoint: .trailing
							)
						)
						.frame(width: trackWidth, height: 11)
					Circle()
						.fill(lightColor.opacity(0.9))
						.frame(width: thumbSize, height: thumbSize)
						.offset(x: warmthX)
				}
				.frame(width: trackWidth, height: 26)
				Text("\(Int(warmth.rounded()))%")
					.font(.caption.monospacedDigit())
					.frame(width: 38, alignment: .trailing)
			}
			HStack {
				if let state = device.state {
					Text("\(state.temperatureMired) mired · \(state.kelvin) K")
						.font(.caption2.monospacedDigit())
						.foregroundStyle(.secondary)
				}
				Spacer()
				Image(systemName: "ellipsis.circle")
			}
		}
		.padding(14)
		.frame(width: cardFrame.width, alignment: .leading)
		.modifier(
			GlassLabSurface(
				appearance: dragAppearanceSnapshot ?? dragAppearance,
				cornerRadius: 18,
				tint: lightColor
			)
		)
		// The floating window has no window content behind it, so glass with a
		// Clear style has nothing to sample. An opaque backing gives it the
		// same white backdrop the card has in the mirror.
		.background {
			RoundedRectangle(cornerRadius: 18, style: .continuous)
				.fill(Color(nsColor: .windowBackgroundColor))
		}
		.padding(20)
	}
	@ViewBuilder
	var body: some View {
		switch settings.ability {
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
					id: "lab-mirror-\(device.name)",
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

	private var lightColor: Color {
		labTemperatureColor(warmth)
	}

	private var isEffectivelyOn: Bool {
		device.state?.on == true && (device.state?.brightness ?? 0) >= 2
	}

	private var header: some View {
		HStack(alignment: .top, spacing: 8) {
			VStack(alignment: .leading, spacing: 2) {
				Text(device.title).font(.headline)
				Text(device.subtitle)
					.font(.caption)
					.foregroundStyle(.secondary)
			}
			Spacer()
			Image(systemName: device.info?.wifi == nil ? "wifi.slash" : "wifi")
				.foregroundStyle(device.error != nil ? .red : .green)
			Toggle(
				"",
				isOn: Binding(
					get: { isEffectivelyOn },
					set: { value in
						Task { await model.setOn(device, on: value) }
					}
				)
			)
			.toggleStyle(.switch)
			.controlSize(.small)
			.labelsHidden()
			.overlay {
				if linkActive { linkTapOverlay(.power) }
			}
			.overlay {
				if let effect = linkState(for: .power)?.0 {
					labStatePreviewOverlay(
						RoundedRectangle(cornerRadius: 10),
						color: Color(red: 1, green: 0, blue: 1).opacity(0.55),
						appearance: effect.overlay,
						warmth: lightColor
					)
				}
			}
			.onHover { hovering in
				model.reconcileCommandState()
				model.setFieldHover(
					LinkTarget(device: device.name, kind: .power),
					hovering: hovering
				)
			}
		}
	}

	private var brightnessRow: some View {
		HStack {
			Image(systemName: "sun.max")
				.foregroundStyle(.secondary)
				.frame(width: 16)
			GlassLabBrightnessSlider(
				value: $brightness,
				color: lightColor,
				trackAppearance: activeTrackAppearance(for: .brightness),
				thumbAppearance: activeThumbAppearance(for: .brightness),
				isLightOn: isEffectivelyOn,
				fillOpacity: settings.trackFillOpacity
			)
			Text("\(Int(brightness.rounded()))%")
				.font(.caption.monospacedDigit())
				.frame(width: 38, alignment: .trailing)
		}
		.padding(.vertical, 2)
		.padding(.horizontal, 4)
		.overlay {
			if linkActive { linkTapOverlay(.brightness) }
		}
		.overlay { mirrorLinkEffect(.brightness, cornerRadius: 8) }
		.onHover { hovering in
			model.reconcileCommandState()
			model.setFieldHover(
				LinkTarget(device: device.name, kind: .brightness),
				hovering: hovering
			)
		}
	}

	private var warmthRow: some View {
		HStack {
			Image(systemName: "flame")
				.foregroundStyle(.secondary)
				.frame(width: 16)
			GlassLabWarmthSlider(
				value: $warmth,
				color: lightColor,
				trackAppearance: activeTrackAppearance(for: .warmth),
				thumbAppearance: activeThumbAppearance(for: .warmth),
				fillOpacity: settings.trackFillOpacity
			)
			Text("\(Int(warmth.rounded()))%")
				.font(.caption.monospacedDigit())
				.frame(width: 38, alignment: .trailing)
		}
		.padding(.vertical, 2)
		.padding(.horizontal, 4)
		.overlay {
			if linkActive { linkTapOverlay(.warmth) }
		}
		.overlay { mirrorLinkEffect(.warmth, cornerRadius: 8) }
		.onHover { hovering in
			model.reconcileCommandState()
			model.setFieldHover(
				LinkTarget(device: device.name, kind: .warmth),
				hovering: hovering
			)
		}
	}

	private var footer: some View {
		HStack {
			if let state = device.state {
				Text("\(state.temperatureMired) mired · \(state.kelvin) K")
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
			}
			Spacer()
			Menu {
				if device.error != nil {
					Button("Remove") {
						Task { await model.remove(device) }
					}
				} else {
					Button("Rename…") { showRename = true }
					Button("Power On Behaviour…") { showPowerOn = true }
					Button("Pulse…") { showPulse = true }
					if model.isGrouped(device) {
						Button("Pulse Group…") { showPulseGroup = true }
					}
					Button("Sweep…") { showSweep = true }
					if model.isGrouped(device) {
						Button("Sweep Group…") { showSweepGroup = true }
					}
					Button("Identify") {
						Task { await model.identify(device) }
					}
				}
			} label: {
				Image(systemName: "ellipsis.circle")
			}
			.menuStyle(.borderlessButton)
		}
	}

	private func linkTapOverlay(_ kind: LinkKind) -> some View {
		Color.clear
			.contentShape(Rectangle())
			.highPriorityGesture(
				TapGesture().onEnded {
					model.toggleLinkSelection(kind, device: device)
				}
			)
			.onHover { hovering in
				model.reconcileCommandState()
				model.setFieldHover(
					LinkTarget(device: device.name, kind: kind),
					hovering: hovering
				)
			}
	}

	private func linkTarget(for kind: LinkKind) -> LinkTarget {
		LinkTarget(device: device.name, kind: kind)
	}

	/// The mirror follows the real model: grouped lights and selected or
	/// ⌘-hovered links get a state style. Plain hover gets none — the product
	/// changes no card, track or thumb styling on hover, so those keep their
	/// base appearances. The panels' Show switches are preview-only.
	private func linkState(for kind: LinkKind) -> (GlassLabStateEffect, Color)? {
		let target = linkTarget(for: kind)
		let color = model.linkColor(for: target)
		if color == .yellow {
			return (settings.commandClickEffect, .yellow)
		}
		if model.isLinked(target) {
			return (
				settings.groupedEffect,
				color ?? Color(red: 1, green: 0, blue: 1).opacity(0.55)
			)
		}
		if model.commandDown, model.hoveredLink == target {
			return (settings.commandHoverEffect, .yellow.opacity(0.85))
		}
		return nil
	}

	@ViewBuilder
	private func mirrorLinkEffect(
		_ kind: LinkKind,
		cornerRadius: CGFloat
	) -> some View {
		if let state = linkState(for: kind) {
			labStatePreviewOverlay(
				RoundedRectangle(
					cornerRadius: cornerRadius,
					style: .continuous
				),
				color: state.1,
				appearance: state.0.overlay,
				warmth: lightColor
			)
		}
	}
}

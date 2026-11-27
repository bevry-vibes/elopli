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
	@State private var dragStart: CGPoint?
	@State private var dragTimer: Timer?
	@State private var dragTranslation: CGSize = .zero
	@State private var dragPressConfirmed = false
	@State private var dragReleaseTicks = 0
	@State private var cardFrame: CGRect = .zero
	@ObservedObject private var dragRegistry = LabDragRegistry.shared

	/// Pointer delta is sampled in screen coordinates (y up); SwiftUI offsets
	/// use a top-left origin (y down), so flip the vertical component. The drag
	/// is vertical-only, so the horizontal offset stays zero.
	private var dragOffset: CGSize {
		CGSize(width: 0, height: -dragTranslation.height)
	}

	/// The lifted card tilts left; every card that the pending reorder would
	/// displace tilts the same way to show it is moving.
	private var tiltAngle: Angle {
		if isDragging { return .degrees(-2) }
		if dragRegistry.relocatedNames.contains(device.name) {
			return .degrees(-2)
		}
		return .zero
	}

	@Namespace private var namespace

	private var linkActive: Bool {
		model.commandDown || NSEvent.modifierFlags.contains(.command)
	}

	/// The grouped colour used for any grouped component.
	private var groupedColor: Color {
		Color(red: 1, green: 0, blue: 1).opacity(0.55)
	}

	private var isFieldGrouped: Bool {
		[LinkKind.brightness, .warmth, .power].contains {
			model.isLinked(LinkTarget(device: device.name, kind: $0))
		}
	}

	/// The appearance for a component in the current interaction. Grouped states
	/// win, then ⌘-click, then ⌘-hover; each is skipped when the component is not
	/// applicable there, so a grouped card only restyles what it should.
	private func appearance(
		for component: LabComponent,
		kind: LinkKind
	) -> (GlassLabAppearance, Color)? {
		if model.isInCardGroup(device.name) {
			let candidate = settings.cardGroupedEffect.appearance(for: component)
			if candidate.applicable { return (candidate, groupedColor) }
		}
		if isFieldGrouped {
			let candidate = settings.fieldGroupedEffect.appearance(for: component)
			if candidate.applicable { return (candidate, groupedColor) }
		}
		let target = linkTarget(for: kind)
		if model.linkColor(for: target) == .yellow {
			let candidate = settings.commandClickEffect.appearance(for: component)
			if candidate.applicable { return (candidate, .yellow) }
		}
		if model.commandDown, model.hoveredLink == target {
			let candidate = settings.commandHoverEffect.appearance(for: component)
			if candidate.applicable {
				return (candidate, .yellow.opacity(0.85))
			}
		}
		// Plain hover styles apply only when the panel is applicable; by default
		// the hover panels match the plain base and are marked not applicable.
		if model.hoveredLink == target {
			let candidate = settings.hoverEffect.appearance(for: component)
			if candidate.applicable { return (candidate, lightColor) }
		}
		return nil
	}

	private var activeCardAppearance: GlassLabAppearance {
		if let (appearance, _) = appearance(
			for: isEffectivelyOn ? .enabledCard : .disabledCard,
			kind: .card
		) {
			return dragSafe(appearance)
		}
		return dragSafe(
			isEffectivelyOn
				? settings.enabledCardAppearance
				: settings.disabledCardAppearance
		)
	}

	private func activeTrackAppearance(for kind: LinkKind) -> GlassLabAppearance {
		if let (appearance, _) = appearance(for: .track, kind: kind) {
			return dragSafe(appearance)
		}
		return dragSafe(settings.trackAppearance)
	}

	private func activeThumbAppearance(for kind: LinkKind) -> GlassLabAppearance {
		if let (appearance, _) = appearance(
			for: isEffectivelyOn ? .thumbOn : .thumb,
			kind: kind
		) {
			return dragSafe(appearance)
		}
		return dragSafe(
			isEffectivelyOn
				? settings.thumbOnAppearance
				: settings.thumbAppearance
		)
	}

	/// The macOS 26 glass effect does not scale or tilt cleanly (its surface
	/// stays full size and exposes its glow), so while the card is lifted render
	/// regular/clear glass as its material equivalent. It returns to glass on drop.
	private func dragSafe(_ appearance: GlassLabAppearance) -> GlassLabAppearance {
		guard isDragging,
			appearance.glass == .regular || appearance.glass == .clear
		else { return appearance }
		var result = appearance
		result.glass = .ultraThinMaterial
		return result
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
		guard !isDragging else { return }
		isDragging = true
		dragStart = NSEvent.mouseLocation
		dragTranslation = .zero
		dragRegistry.hoveredName = nil
		dragRegistry.relocatedNames = []
	}

	private func endDrag() {
		guard isDragging else { return }
		dragTimer?.invalidate()
		dragTimer = nil
		// Resolve the drop from the drag position: whatever card the lifted card
		// is over becomes the target, so both directions move the same way.
		withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
			if let target = dragRegistry.hoveredName, target != device.name {
				model.moveDevice(device.name, onto: target)
			}
			dragRegistry.hoveredName = nil
			dragRegistry.relocatedNames = []
			isDragging = false
			dragTranslation = .zero
		}
	}

	/// The cards that shift when this card is moved onto `target`, excluding the
	/// dragged card itself.
	private func relocatedNames(towards target: String?) -> Set<String> {
		guard let target,
			let from = model.devices.firstIndex(where: { $0.name == device.name }),
			let to = model.devices.firstIndex(where: { $0.name == target }),
			from != to
		else { return [] }
		let indexes = from < to ? (from + 1)...to : to...(from - 1)
		return Set(indexes.map { model.devices[$0].name })
	}

	/// The card's actual visual content — header, sliders and footer wrapped in
	/// the glass surface — shared by the base card and the lifted drag card so
	/// the lifted card is the same card, not an imitation.
	private func cardVisual(appearance: GlassLabAppearance) -> some View {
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
				appearance: appearance,
				cornerRadius: 18,
				tint: lightColor
			)
		)
	}

	private var cardContent: some View {
		cardVisual(appearance: activeCardAppearance)
			.contentShape(Rectangle())
		.onDrag({
			// The provider closure must stay side-effect free: SwiftUI can call
			// it more than once. The pickup runs once from the session `.initial`.
			NSItemProvider(object: device.name as NSString)
		}) {
			Color.clear.frame(width: 1, height: 1)
		}
		.onDragSessionUpdated { session in
			switch session.phase {
			case .initial:
				if !isDragging { beginDrag() }
			case .active:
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
				// `.common` keeps the timer firing while the native drag runs in
				// event-tracking mode, so the lifted card keeps following.
				let timer = Timer(timeInterval: 1 / 60, repeats: true) { _ in
					// A cancelled native drag may never report an end phase, and
					// `pressedMouseButtons` reads 0 before the press registers.
					// Confirm the button has been held before treating a release
					// as the end, and debounce the release so a single transient
					// 0 never drops the lifted card mid-drag.
					let pressed = NSEvent.pressedMouseButtons & 1 != 0
					if pressed {
						dragPressConfirmed = true
						dragReleaseTicks = 0
					} else if dragPressConfirmed {
						dragReleaseTicks += 1
						if dragReleaseTicks >= 3 {
							DispatchQueue.main.async { self.endDrag() }
							return
						}
					}
					guard let start = dragStart else { return }
					let mouse = NSEvent.mouseLocation
					dragTranslation = CGSize(
						width: mouse.x - start.x,
						height: mouse.y - start.y
					)
					// The target is whatever card the pointer is over; every card
					// between the dragged card and the target shifts, so they all
					// tilt.
					if let mouse = labMirrorGlobalMouse() {
						let hovered = dragRegistry.frames.first(where: { name, frame in
							name != device.name && frame.contains(mouse)
						})?.key
						if dragRegistry.hoveredName != hovered {
							dragRegistry.hoveredName = hovered
						}
						let relocated = relocatedNames(towards: hovered)
						if dragRegistry.relocatedNames != relocated {
							dragRegistry.relocatedNames = relocated
						}
					}
				}
				RunLoop.main.add(timer, forMode: .common)
				dragTimer = timer
			} else {
				dragTimer?.invalidate()
				dragTimer = nil
			}
		}
		.onDisappear {
			dragTimer?.invalidate()
			dragTimer = nil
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
			// Accept the drop so the session ends normally; `endDrag` resolves the
			// actual target from the drag position so both directions reorder.
			items.first != nil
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

	@ViewBuilder
	private var cardWithAbility: some View {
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

	var body: some View {
		ZStack {
			// The card's empty slot while it is lifted.
			if isDragging {
				placeholderView
					.allowsHitTesting(false)
			}
			// The actual card, not a clone: it stays in the mirror window (whose
			// glass is active) and simply moves with the pointer. The drag is
			// vertical-only and the card scales down (a transform, not a
			// reflow) so the cards around it stay visible.
			cardWithAbility
				.offset(isDragging ? dragOffset : .zero)
				.rotationEffect(tiltAngle)
				.scaleEffect(isDragging ? 0.8 : 1)
				.animation(
					.spring(response: 0.32, dampingFraction: 0.82),
					value: isDragging
				)
				.animation(
					.spring(response: 0.3, dampingFraction: 0.7),
					value: dragRegistry.hoveredName
				)
		}
		.zIndex(isDragging ? 1 : 0)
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
				if let (appearance, color) = appearance(for: .toggle, kind: .power) {
					labStatePreviewOverlay(
						RoundedRectangle(cornerRadius: 10),
						color: color,
						appearance: appearance,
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

	@ViewBuilder
	private func mirrorLinkEffect(
		_ kind: LinkKind,
		cornerRadius: CGFloat
	) -> some View {
		if let (appearance, color) = appearance(for: .overlay, kind: kind) {
			labStatePreviewOverlay(
				RoundedRectangle(
					cornerRadius: cornerRadius,
					style: .continuous
				),
				color: color,
				appearance: appearance,
				warmth: lightColor
			)
		}
	}
}

import AppKit
import Foundation
import ServiceManagement
import SwiftUI

enum LinkKind: String, CaseIterable {
	case card
	case power
	case brightness
	case warmth

	var sessionKind: FfiLinkKind {
		switch self {
		case .card: return .card
		case .power: return .power
		case .brightness: return .brightness
		case .warmth: return .warmth
		}
	}

	init(sessionKind: FfiLinkKind) {
		switch sessionKind {
		case .card: self = .card
		case .power: self = .power
		case .brightness: self = .brightness
		case .warmth: self = .warmth
		}
	}
}

struct LinkTarget: Hashable {
	let device: String
	let kind: LinkKind
}

struct LinkGroup: Identifiable, Equatable {
	var id = UUID()
	let kind: LinkKind
	var deviceNames: [String]

	init(kind: LinkKind, deviceNames: [String]) {
		self.kind = kind
		self.deviceNames = deviceNames
	}

	init(_ group: FfiLinkGroup) {
		self.kind = LinkKind(sessionKind: group.kind)
		self.deviceNames = group.deviceNames
	}
}

struct LightDevice: Identifiable, Equatable {
	let name: String
	let host: String
	let port: UInt16
	let title: String
	let subtitle: String
	var state: FfiLightState?
	var info: FfiAccessoryInfo?
	var powerOn: FfiPowerOnSettings?
	var error: String?
	let wifiTooltip: String
	let hardwareTooltip: String

	var id: String { name }

	init(_ device: FfiSessionDevice) {
		self.name = device.name
		self.host = device.host
		self.port = device.port
		self.title = device.title
		self.subtitle = device.subtitle
		self.state = device.state
		self.info = device.info
		self.powerOn = device.powerOn
		self.error = device.error
		self.wifiTooltip = device.wifiTooltip
		self.hardwareTooltip = device.hardwareTooltip
	}
}

@MainActor
final class AppModel: ObservableObject {
	@Published var devices: [LightDevice] = []
	@Published var configPath = ""
	@Published var isRefreshing = false
	@Published var isScanning = false
	@Published var isScanWindow = false
	@Published var errorMessage: String?
	@Published var launchAtLogin = SMAppService.mainApp.status == .enabled
	@Published var commandDown = false
	@Published var hoveredLink: LinkTarget?
	@Published var selectedLinks: Set<LinkTarget> = []
	@Published private(set) var linkGroups: [LinkGroup] = []
	@Published private(set) var pulsingDevices: Set<String> = []
	@Published private(set) var liveBrightness: [String: UInt8] = [:]
	@Published private(set) var liveWarmth: [String: UInt8] = [:]

	private let session: FfiSession?
	private var snapshotTask: Task<Void, Never>?
	private var eventMonitor: Any?
	private var appliedRevision: UInt64 = 0
	private var commitInFlight = false
	private var refreshInFlight = false
	private var hoveredCardName: String?
	private var hoveredFieldTarget: LinkTarget?
	private static let linkAccent = Color(red: 1.0, green: 0.0, blue: 1.0)

	private struct LegacyLinkGroup: Codable {
		let kind: String
		let deviceNames: [String]
	}

	init() {
		var loaded: FfiSession?
		var loadError: String?
		do {
			loaded = try FfiSession.load(path: nil)
		} catch {
			loadError = Self.describe(error)
		}
		self.session = loaded
		if let loaded {
			apply(loaded.snapshot())
		}
		if let loadError {
			self.errorMessage = loadError
		}
		if let loaded {
			startSnapshotLoop(loaded)
			importLegacyLinksIfNeeded(loaded)
		}

		eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) {
			[weak self] event in
			guard let self else { return event }
			let down = event.modifierFlags.contains(.command)
			if self.commandDown != down {
				self.commandDown = down
				if !down {
					self.commitLinkSelection()
				}
			}
			return event
		}
	}

	func reconcileCommandState() {
		let down = NSEvent.modifierFlags.contains(.command)
		if commandDown != down {
			commandDown = down
			if !down {
				commitLinkSelection()
			}
		}
	}

	var hasRunningAnimations: Bool {
		!pulsingDevices.isEmpty
	}

	func cancelAllAnimations() {
		try? session?.cancelAllAnimations()
	}

	deinit {
		snapshotTask?.cancel()
		if let eventMonitor {
			NSEvent.removeMonitor(eventMonitor)
		}
	}

	nonisolated static func describe(_ error: Error) -> String {
		if let error = error as? FfiError {
			switch error {
			case let .Message(message):
				return message
			case let .Detailed(_, message):
				return message
			}
		}
		return error.localizedDescription
	}

	private func startSnapshotLoop(_ session: FfiSession) {
		snapshotTask = Task.detached { [weak self] in
			var revision = session.snapshot().revision
			while !Task.isCancelled {
				let snapshot = session.waitForSnapshot(after: revision, timeoutMs: 1_000)
				guard snapshot.revision != revision else { continue }
				revision = snapshot.revision
				await self?.apply(snapshot)
			}
		}
	}

	/// Move the link groups from the old UserDefaults store into the shared
	/// `links.json` graph on the first launch after the migration.
	private func importLegacyLinksIfNeeded(_ session: FfiSession) {
		let linksPath = URL(fileURLWithPath: configPath)
			.deletingLastPathComponent()
			.appendingPathComponent("links.json")
		guard !FileManager.default.fileExists(atPath: linksPath.path) else { return }

		let defaults = UserDefaults.standard
		var data = defaults.data(forKey: "ElopliLinkGroupsV2")
		var legacySuite: UserDefaults?
		if data == nil,
			let legacy = UserDefaults(suiteName: "com.bevry.optoli"),
			let legacyData = legacy.data(forKey: "OptoliLinkGroupsV2")
		{
			data = legacyData
			legacySuite = legacy
		}
		guard let data,
			let groups = try? JSONDecoder().decode([LegacyLinkGroup].self, from: data),
			!groups.isEmpty
		else {
			return
		}
		let converted = groups.compactMap { group -> FfiLinkGroup? in
			guard let kind = Self.legacyLinkKind(group.kind) else { return nil }
			return FfiLinkGroup(kind: kind, deviceNames: group.deviceNames)
		}
		guard !converted.isEmpty else { return }

		Task { [weak self] in
			guard let self else { return }
			do {
				let snapshot = try await Task.detached {
					try session.importLinks(groups: converted)
				}.value
				self.apply(snapshot)
				defaults.removeObject(forKey: "ElopliLinkGroupsV2")
				legacySuite?.removeObject(forKey: "OptoliLinkGroupsV2")
			} catch {
				self.errorMessage = Self.describe(error)
			}
		}
	}

	private nonisolated static func legacyLinkKind(_ value: String) -> FfiLinkKind? {
		switch value {
		case LinkKind.card.rawValue: return .card
		case LinkKind.power.rawValue: return .power
		case LinkKind.brightness.rawValue: return .brightness
		case LinkKind.warmth.rawValue: return .warmth
		default: return nil
		}
	}

	private func apply(_ snapshot: FfiSessionSnapshot) {
		guard snapshot.revision >= appliedRevision else { return }
		appliedRevision = snapshot.revision
		configPath = snapshot.configPath
		devices = snapshot.devices.map(LightDevice.init)
		linkGroups = snapshot.groups.map(LinkGroup.init)
		if commitInFlight {
			if snapshot.pendingLinks.isEmpty {
				commitInFlight = false
			}
			selectedLinks.removeAll()
		} else if !commandDown {
			selectedLinks = Set(
				snapshot.pendingLinks.map {
					LinkTarget(device: $0.device, kind: LinkKind(sessionKind: $0.kind))
				}
			)
		}
		pulsingDevices = Set(snapshot.pulsing)
		liveBrightness = Dictionary(
			uniqueKeysWithValues: snapshot.liveBrightness.map { ($0.name, $0.value) }
		)
		liveWarmth = Dictionary(
			uniqueKeysWithValues: snapshot.liveWarmth.map { ($0.name, $0.value) }
		)
		errorMessage = snapshot.error
		isRefreshing = snapshot.refreshing
		isScanning = snapshot.scanning
		isScanWindow = snapshot.scanWindow
	}

	private func perform(
		_ action: @escaping @Sendable (FfiSession) throws -> FfiSessionSnapshot
	) async {
		guard let session else { return }
		do {
			let snapshot = try await Task.detached { try action(session) }.value
			apply(snapshot)
		} catch {
			errorMessage = Self.describe(error)
		}
	}

	func refresh() async {
		guard !refreshInFlight, !isRefreshing else { return }
		refreshInFlight = true
		defer { refreshInFlight = false }
		await perform { try $0.refresh() }
	}

	func setOn(_ device: LightDevice, on: Bool) async {
		let name = device.name
		await perform { try $0.setOn(name: name, on: on) }
	}

	func setAll(on: Bool) async {
		await perform { try $0.setAllOn(on: on) }
	}

	func toggle(_ device: LightDevice) async {
		let effectivelyOn = device.state?.on == true
			&& (device.state?.brightness ?? 0) >= 2
		await setOn(device, on: !effectivelyOn)
	}

	func setBrightness(_ device: LightDevice, value: UInt8) async {
		let name = device.name
		let value = max(2, min(100, value))
		await perform { try $0.setBrightness(name: name, value: value) }
	}

	func setWarmth(_ device: LightDevice, value: UInt8) async {
		let name = device.name
		let value = max(0, min(100, value))
		await perform { try $0.setWarmth(name: name, value: value) }
	}

	func setKelvin(_ device: LightDevice, value: UInt16) async {
		let name = device.name
		await perform { try $0.setKelvin(name: name, value: value) }
	}

	func queueBrightness(_ device: LightDevice, value: UInt8) {
		guard let session else { return }
		let value = max(2, min(100, value))
		liveBrightness[device.name] = value
		try? session.queueBrightness(name: device.name, value: value)
	}

	func queueWarmth(_ device: LightDevice, value: UInt8) {
		guard let session else { return }
		let value = max(0, min(100, value))
		liveWarmth[device.name] = value
		try? session.queueWarmth(name: device.name, value: value)
	}

	func rename(_ device: LightDevice, to name: String) async {
		let current = device.name
		await perform { try $0.rename(name: current, newName: name) }
	}

	func setPowerOn(
		_ device: LightDevice,
		behavior: UInt8,
		brightness: UInt8?,
		temperatureMired: UInt16?
	) async {
		let name = device.name
		await perform {
			try $0.setPowerOn(
				name: name,
				behavior: behavior,
				brightness: brightness,
				temperature: temperatureMired
			)
		}
	}

	func identify(_ device: LightDevice) async {
		let name = device.name
		await perform { try $0.identify(name: name) }
	}

	func pulse(
		_ device: LightDevice,
		count: Int,
		durationMs: Int,
		value: Int,
		low: Int
	) async -> FfiPulseOutcome? {
		let outcomes = await pulseGroup(
			[device],
			count: count,
			durationMs: durationMs,
			value: value,
			low: low
		)
		return outcomes.first ?? nil
	}

	func pulseGroup(
		_ devices: [LightDevice],
		count: Int,
		durationMs: Int,
		value: Int,
		low: Int
	) async -> [FfiPulseOutcome?] {
		guard !devices.isEmpty, let session else { return [] }
		do {
			let results = try await Task.detached {
				try session.pulse(
					names: devices.map(\.name),
					count: UInt32(count),
					durationMs: UInt32(durationMs),
					value: UInt8(value),
					low: UInt8(low)
				)
			}.value
			apply(session.snapshot())
			return devices.map { device in
				results.first { $0.name == device.name }?.outcome
			}
		} catch {
			errorMessage = Self.describe(error)
			return devices.map { _ in nil }
		}
	}

	func sweep(
		_ device: LightDevice,
		count: Int,
		durationMs: Int,
		brightness: Int
	) async -> FfiPulseOutcome? {
		let outcomes = await sweepGroup(
			[device],
			count: count,
			durationMs: durationMs,
			brightness: brightness
		)
		return outcomes.first ?? nil
	}

	func sweepGroup(
		_ devices: [LightDevice],
		count: Int,
		durationMs: Int,
		brightness: Int
	) async -> [FfiPulseOutcome?] {
		guard !devices.isEmpty, let session else { return [] }
		do {
			let results = try await Task.detached {
				try session.sweep(
					names: devices.map(\.name),
					count: UInt32(count),
					durationMs: UInt32(durationMs),
					brightness: brightness >= 2 ? UInt8(brightness) : nil
				)
			}.value
			apply(session.snapshot())
			return devices.map { device in
				results.first { $0.name == device.name }?.outcome
			}
		} catch {
			errorMessage = Self.describe(error)
			return devices.map { _ in nil }
		}
	}

	func cancelPulse(_ device: LightDevice) {
		try? session?.cancelAnimations(names: [device.name])
	}

	func scan() async {
		await perform { try $0.scan(timeoutSeconds: 3.0) }
	}

	func remove(_ device: LightDevice) async {
		let name = device.name
		await perform { try $0.removeDevice(name: name) }
	}

	func setLaunchAtLogin(_ enabled: Bool) {
		do {
			if enabled {
				try SMAppService.mainApp.register()
			} else {
				try SMAppService.mainApp.unregister()
			}
			let status = SMAppService.mainApp.status
			launchAtLogin = status == .enabled
			if enabled, status == .requiresApproval {
				errorMessage = "Approve Elopli in System Settings > General > Login Items."
				SMAppService.openSystemSettingsLoginItems()
			}
		} catch {
			launchAtLogin = SMAppService.mainApp.status == .enabled
			errorMessage = Self.describe(error)
		}
	}

	func moveDevice(_ name: String, onto target: String) {
		guard let from = devices.firstIndex(where: { $0.name == name }),
			let to = devices.firstIndex(where: { $0.name == target }),
			from != to
		else {
			return
		}
		// Match the session's ordered move: remove then insert at the target,
		// shifting the devices in between instead of swapping two entries.
		let device = devices.remove(at: from)
		devices.insert(device, at: to)
		try? session?.moveDevice(name: name, onto: target)
	}

	func setCardHover(_ deviceName: String, hovering: Bool) {
		if hovering {
			hoveredCardName = deviceName
		} else if hoveredCardName == deviceName {
			hoveredCardName = nil
			if hoveredFieldTarget?.device == deviceName {
				hoveredFieldTarget = nil
			}
		}
		refreshHover()
	}

	func setFieldHover(_ target: LinkTarget, hovering: Bool) {
		if hovering {
			hoveredFieldTarget = target
		} else if hoveredFieldTarget == target {
			hoveredFieldTarget = nil
		}
		refreshHover()
	}

	private func refreshHover() {
		if let field = hoveredFieldTarget,
			field.device == hoveredCardName
		{
			hoveredLink = field
		} else if let card = hoveredCardName {
			hoveredLink = LinkTarget(device: card, kind: .card)
		} else {
			hoveredLink = nil
		}
	}

	func toggleLinkSelection(_ kind: LinkKind, device: LightDevice) {
		let active = commandDown || NSEvent.modifierFlags.contains(.command)
		guard active else { return }
		if !commandDown {
			commandDown = true
		}
		let target = LinkTarget(device: device.name, kind: kind)
		if selectedLinks.contains(target) {
			selectedLinks.remove(target)
		} else {
			selectedLinks.insert(target)
		}
		try? session?.toggleLink(name: device.name, kind: kind.sessionKind)
	}

	func isInCardGroup(_ deviceName: String) -> Bool {
		linkGroups.contains {
			$0.kind == .card && $0.deviceNames.contains(deviceName)
		}
	}

	func isGrouped(_ device: LightDevice) -> Bool {
		linkGroups.contains {
			$0.kind == .card
				&& $0.deviceNames.count >= 2
				&& $0.deviceNames.contains(device.name)
		}
	}

	func groupedDevices(for device: LightDevice) -> [LightDevice] {
		guard let card = linkGroups.first(where: {
			$0.kind == .card && $0.deviceNames.contains(device.name)
		}) else {
			return [device]
		}
		return devices.filter { card.deviceNames.contains($0.name) }
	}

	func resetLinkInteraction() {
		commandDown = false
		hoveredLink = nil
		hoveredCardName = nil
		hoveredFieldTarget = nil
		selectedLinks.removeAll()
		commitInFlight = false
		try? session?.clearPendingLinks()
	}

	func linkColor(for target: LinkTarget) -> Color? {
		if selectedLinks.contains(target) {
			return Color.yellow
		}
		if commandDown && hoveredLink == target {
			return Color.yellow.opacity(0.85)
		}
		if isLinked(target) {
			return Self.linkAccent.opacity(0.55)
		}
		return nil
	}

	func isLinked(_ target: LinkTarget) -> Bool {
		if target.kind == .card {
			return linkGroups.contains {
				$0.kind == .card && $0.deviceNames.contains(target.device)
			}
		}
		if isInCardGroup(target.device) {
			return false
		}
		return linkGroups.contains {
			$0.kind == target.kind && $0.deviceNames.contains(target.device)
		}
	}

	private func commitLinkSelection() {
		guard !selectedLinks.isEmpty else { return }
		selectedLinks.removeAll()
		commitInFlight = true
		try? session?.commitLinks()
	}
}

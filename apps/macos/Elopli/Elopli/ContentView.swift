import AppKit
import Combine
import SwiftUI

enum ContentViewMode {
	case original
	case preview
}

struct ContentView: View {
	@ObservedObject var model: AppModel
	var mode: ContentViewMode = .original
	var settings: GlassLabSettings? = nil
	@Environment(\.openWindow) private var openWindow
	@AppStorage("ElopliMonochromeIcon") private var monochromeIcon = false
	@State private var contentHeight: CGFloat = 500

	private let maxContentHeight: CGFloat = 540

	private let timer = Timer.publish(
		every: 5,
		on: .main,
		in: .common
	).autoconnect()

	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			header
			if let error = model.errorMessage {
				Text(error)
					.font(.caption)
					.foregroundStyle(.red)
					.lineLimit(2)
			}
			content
		}
		.padding(18)
		.frame(width: mode == .preview ? 540 : 460)
		.background {
			if let settings {
				LabWindowBackdrop(
					choice: settings.backdrop,
					role: mode == .preview ? .mirror : .main
				)
			}
		}
		.onAppear {
			model.reconcileCommandState()
			Task { await model.refresh() }
		}
		.onReceive(timer) { _ in
			Task { await model.refresh() }
		}
		.onReceive(
			NotificationCenter.default.publisher(
				for: NSApplication.didBecomeActiveNotification
			)
		) { _ in
			model.reconcileCommandState()
			Task { await model.refresh() }
		}
		.onReceive(
			NotificationCenter.default.publisher(
				for: NSApplication.didResignActiveNotification
			)
		) { _ in
			model.reconcileCommandState()
		}
		.onDisappear {
			model.resetLinkInteraction()
		}
	}

	private var header: some View {
		HStack(alignment: .center, spacing: 10) {
			Text("Elopli")
				.font(.title2.bold())
			Spacer()
			if model.isRefreshing || model.isScanning {
				ProgressView()
					.controlSize(.small)
			}
			Button {
				Task { await model.refresh() }
			} label: {
				Image(systemName: "arrow.clockwise")
			}
			.buttonStyle(.borderless)
			.help("Refresh")
			Button {
				Task { await model.scan() }
			} label: {
				Group {
					if model.isScanWindow {
						Image(systemName: "dot.radiowaves.left.and.right")
							.foregroundStyle(Color.green)
					} else {
						Image(systemName: "dot.radiowaves.left.and.right")
					}
				}
			}
			.buttonStyle(.borderless)
			.help(
				model.isScanWindow
					? "Stop scanning for new lights"
					: "Scan for New Lights"
			)
			Button {
				Task { await model.setAll(on: true) }
			} label: {
				Image(systemName: "lightbulb.fill")
			}
			.buttonStyle(.borderless)
			.help("All On")
			Button {
				Task { await model.setAll(on: false) }
			} label: {
				Image(systemName: "lightbulb.slash")
			}
			.buttonStyle(.borderless)
			.help("All Off")
			Button {
				for role in [LabWindowRole.controls, .mirror] {
					labOpenWindow(
						id: role.windowID,
						autosaveName: role.autosaveName,
						openWindow: openWindow
					)
				}
			} label: {
				Image(systemName: "flask")
			}
			.buttonStyle(.borderless)
			.help("Open Liquid Glass Lab")
			Menu {
				Toggle("Monochrome Icon", isOn: $monochromeIcon)
				Divider()
				Toggle(
					"Launch at Login",
					isOn: Binding(
						get: { model.launchAtLogin },
						set: { model.setLaunchAtLogin($0) }
					)
				)
				Divider()
				Button("Reveal Config") {
					let url = URL(fileURLWithPath: model.configPath)
					if FileManager.default.fileExists(atPath: url.path) {
						NSWorkspace.shared.activateFileViewerSelecting([url])
					} else {
						NSWorkspace.shared.open(url.deletingLastPathComponent())
					}
				}
				Divider()
				Button("Quit Elopli") {
					NSApplication.shared.terminate(nil)
				}
			} label: {
				Image(systemName: "gearshape")
			}
			.menuStyle(.borderlessButton)
			.help("Settings")
		}
	}

	@ViewBuilder
	private var content: some View {
		if model.devices.isEmpty {
			ContentUnavailableView(
				"No lights configured",
				systemImage: "lightbulb.slash",
				description: Text(
					"Add devices to \(model.configPath), or scan the local network."
				)
			)
			.frame(maxWidth: .infinity)
			.frame(height: 300)
		} else {
			ScrollView {
				VStack(alignment: .leading, spacing: 12) {
					ForEach(model.devices) { device in
						if mode == .preview, let settings {
							PreviewLightCard(
								model: model,
								settings: settings,
								device: device
							)
						} else {
							LightCardView(model: model, device: device)
						}
					}
					footer
						.padding(.top, 2)
				}
				.coordinateSpace(name: "labMirror")
				.padding(
					 EdgeInsets(
						top: mode == .preview ? 30 : 20,
						leading: 20,
						bottom: mode == .preview ? 60 : 30,
						trailing: 20
					)
				)
				.background {
					GeometryReader { geometry in
						Color.clear.preference(
							key: PanelContentHeightKey.self,
							value: geometry.size.height
						)
					}
				}
			}
			.frame(height: min(contentHeight, maxContentHeight))
			.scrollBounceBehavior(.basedOnSize)
			.onPreferenceChange(PanelContentHeightKey.self) { height in
				contentHeight = height
			}
		}
	}

	private var footer: some View {
		Text("Hold ⌘ and click a card, toggle, or slider to link lights. Linked items change together.")
			.font(.caption2)
			.foregroundStyle(.secondary)
	}
}

private struct PanelContentHeightKey: PreferenceKey {
	static let defaultValue: CGFloat = 0

	static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
		value = max(value, nextValue())
	}
}

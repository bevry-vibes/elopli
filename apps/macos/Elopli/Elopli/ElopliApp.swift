import AppKit
import Foundation
import SwiftUI

enum MenuBarIcon {
	static let colorful: NSImage = {
		let source = NSImage(named: NSImage.applicationIconName)
			?? NSApplication.shared.applicationIconImage
			?? NSImage(systemSymbolName: "lightbulb", accessibilityDescription: "Elopli")
			?? NSImage()
		let image = source.copy() as? NSImage ?? source
		image.size = NSSize(width: 18, height: 18)
		image.isTemplate = false
		return image
	}()
}

/// The menu bar item is alive at launch, so it can open the spike window for
/// visual checks without any UI scripting: `Elopli --glass-lab`.
private struct MenuBarLabel: View {
	@Environment(\.openWindow) private var openWindow
	@State private var didOpenLab = false
	let monochrome: Bool

	var body: some View {
		Group {
			if monochrome {
				Image(systemName: "lightbulb")
			} else {
				Image(nsImage: MenuBarIcon.colorful)
			}
		}
		.accessibilityLabel("Elopli")
		.onAppear {
			guard !didOpenLab,
				CommandLine.arguments.contains("--glass-lab")
			else { return }
			didOpenLab = true
			for role in [LabWindowRole.controls, .mirror] {
				labOpenWindow(
					id: role.windowID,
					autosaveName: role.autosaveName,
					openWindow: openWindow
				)
			}
		}
	}
}

@main
struct ElopliApp: App {
	@NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
	@StateObject private var model = AppModel()
	@StateObject private var labSettings = GlassLabSettings()
	@AppStorage("ElopliMonochromeIcon") private var monochromeIcon = false

	init() {
		// Show every system help tooltip after 500 ms instead of the default.
		UserDefaults.standard.register(defaults: ["NSInitialToolTipDelay": 500])
	}

	var body: some Scene {
		MenuBarExtra {
			ContentView(model: model, settings: labSettings)
				.onAppear {
					appDelegate.model = model
				}
		} label: {
			MenuBarLabel(monochrome: monochromeIcon)
		}
		.menuBarExtraStyle(.window)

		WindowGroup(id: "glass-lab") {
			GlassLabView(settings: labSettings)
		}

		WindowGroup(id: "glass-lab-mirror") {
			ContentView(
				model: model,
				mode: .preview,
				settings: labSettings
			)
		}
	}
}

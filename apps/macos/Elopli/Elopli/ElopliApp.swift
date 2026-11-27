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

@main
struct ElopliApp: App {
	@NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
	@StateObject private var model = AppModel()
	@AppStorage("ElopliMonochromeIcon") private var monochromeIcon = false

	init() {
		// Show every system help tooltip after 500 ms instead of the default.
		UserDefaults.standard.register(defaults: ["NSInitialToolTipDelay": 500])
	}

	var body: some Scene {
		MenuBarExtra {
			ContentView(model: model)
				.onAppear {
					appDelegate.model = model
				}
		} label: {
			if monochromeIcon {
				Image(systemName: "lightbulb")
					.accessibilityLabel("Elopli")
			} else {
				Image(nsImage: MenuBarIcon.colorful)
					.accessibilityLabel("Elopli")
			}
		}
		.menuBarExtraStyle(.window)
	}
}

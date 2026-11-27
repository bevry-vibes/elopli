import AppKit
import Foundation

final class AppDelegate: NSObject, NSApplicationDelegate {
	weak var model: AppModel?

	func applicationShouldTerminate(
		_ sender: NSApplication
	) -> NSApplication.TerminateReply {
		guard let model, model.hasRunningAnimations else {
			return .terminateNow
		}
		Task { @MainActor in
			model.cancelAllAnimations()
			let deadline = Date().addingTimeInterval(5)
			while model.hasRunningAnimations && Date() < deadline {
				try? await Task.sleep(for: .milliseconds(100))
			}
			NSApplication.shared.reply(toApplicationShouldTerminate: true)
		}
		return .terminateLater
	}

	func applicationDidFinishLaunching(_ notification: Notification) {
		if CommandLine.arguments.contains("--lab-dark") {
			NSApp.appearance = NSAppearance(named: .darkAqua)
		}
		guard CommandLine.arguments.contains("--smoke-test") else { return }
		Task.detached {
			do {
				let session = try FfiSession.load(path: nil)
				var snapshot = session.snapshot()
				let deadline = Date().addingTimeInterval(15)
				while Date() < deadline {
					if snapshot.revision > 0, !snapshot.refreshing {
						break
					}
					snapshot = session.waitForSnapshot(
						after: snapshot.revision,
						timeoutMs: 500
					)
				}
				print("config: \(snapshot.configPath)")
				print("revision: \(snapshot.revision), refreshing: \(snapshot.refreshing)")
				for device in snapshot.devices {
					let state = device.state
					let wifi = device.info?.wifi?.ssid ?? "-"
					print(
						"\(device.title): \(state?.on == true ? "on" : "off") "
							+ "\(state?.brightness ?? 0)% "
							+ "\(state?.warmth ?? 0)% wifi=\(wifi) "
							+ "error=\(device.error ?? "-")"
					)
				}
				if let error = snapshot.error {
					print("smoke test failed: \(error)")
					exit(1)
				}
				exit(0)
			} catch {
				print("smoke test failed: \(AppModel.describe(error))")
				exit(1)
			}
		}
	}
}

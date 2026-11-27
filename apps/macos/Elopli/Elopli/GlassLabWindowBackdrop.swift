import AppKit
import SwiftUI

/// Opening a spike window again should focus the existing one, never create a
/// duplicate. The autosave name identifies each singleton window.
func labOpenWindow(
	id: String,
	autosaveName: String,
	openWindow: OpenWindowAction
) {
	if let existing = NSApp.windows.first(where: { window in
		// SwiftUI can replace a WindowGroup's autosave name, so use our own
		// marker first and fall back to the autosave name for older windows.
		window.identifier?.rawValue == autosaveName
			|| window.frameAutosaveName == autosaveName
	}) {
		existing.makeKeyAndOrderFront(nil)
		return
	}
	openWindow(id: id)
}

func labMirrorWindow() -> NSWindow? {
	let name = LabWindowRole.mirror.autosaveName
	return NSApp.windows.first(where: { candidate in
		candidate.identifier?.rawValue == name
			|| candidate.frameAutosaveName == name
	})
}

/// Screen pointer in the mirror window's SwiftUI (top-left) coordinates.
/// `DragGesture` does not receive events while a native `.onDrag` session is
/// active, so the lifted card tracks the pointer by sampling it instead.
func labMirrorLocalMouse() -> CGPoint? {
	guard let window = labMirrorWindow() else { return nil }
	let point = window.convertPoint(fromScreen: NSEvent.mouseLocation)
	return CGPoint(
		x: point.x,
		y: window.contentLayoutRect.height - point.y
	)
}

/// The screen pointer in the mirror's SwiftUI `.global` coordinate space, so it
/// can be matched against `GeometryReader.frame(in: .global)` card frames.
func labMirrorGlobalMouse() -> CGPoint? {
	guard let window = labMirrorWindow(), let content = window.contentView
	else { return nil }
	let inWindow = window.convertPoint(fromScreen: NSEvent.mouseLocation)
	let inContent = content.convert(inWindow, from: nil)
	return CGPoint(
		x: inContent.x,
		y: content.frame.height - inContent.y
	)
}

/// Convert a SwiftUI top-left point in the mirror to screen coordinates
/// (App Kit's bottom-left origin), for positioning the floating drag card.
func labMirrorScreenPoint(_ local: CGPoint) -> CGPoint? {
	guard let window = labMirrorWindow(),
		let content = window.contentView
	else { return nil }
	// SwiftUI uses a top-left origin; NSView uses bottom-left. Convert through
	// the content view so the title-bar offset is accounted for.
	let inWindow = content.convert(
		NSPoint(x: local.x, y: content.frame.height - local.y),
		to: nil
	)
	return window.convertPoint(toScreen: inWindow)
}

enum LabWindowRole {
	case main
	case controls
	case preview
	case mirror

	var autosaveName: String {
		switch self {
		case .main: return "elopli-main-panel"
		case .controls: return "elopli-glass-controls"
		case .preview: return "elopli-glass-preview"
		case .mirror: return "elopli-glass-mirror"
		}
	}

	var windowID: String {
		switch self {
		case .main: return "main"
		case .controls: return "glass-lab"
		case .preview: return "glass-lab-preview"
		case .mirror: return "glass-lab-mirror"
		}
	}
}

/// A SwiftUI material inside a `WindowGroup` only samples the window's own
/// content, so it renders as an opaque fill. The menu panel is translucent
/// because App Kit gives its window a visual effect view behind the content.
/// This installs the same kind of view on the lab window and copies the menu
/// panel's material, so the glass is judged against a real desktop backdrop.
struct LabWindowBackdrop: NSViewRepresentable {
	let choice: GlassLabBackdrop
	var role: LabWindowRole = .controls

	private var title: String {
		switch role {
		case .main: return "Elopli"
		case .controls: return "Glass Lab — Controls"
		case .preview: return "Glass Lab — Preview"
		case .mirror: return "Elopli — Styled Mirror"
		}
	}

	func makeCoordinator() -> Coordinator {
		Coordinator()
	}

	func makeNSView(context: Context) -> LabBackdropAnchorView {
		let anchor = LabBackdropAnchorView(frame: .zero)
		anchor.configure = { window in
			configure(window, coordinator: context.coordinator)
		}
		if let window = anchor.window {
			configure(window, coordinator: context.coordinator)
		}
		return anchor
	}

	func updateNSView(_ anchor: LabBackdropAnchorView, context: Context) {
		anchor.configure = { window in
			configure(window, coordinator: context.coordinator)
		}
		if let window = anchor.window {
			configure(window, coordinator: context.coordinator)
		}
	}

	private func configure(_ window: NSWindow, coordinator: Coordinator) {
		window.title = title
		window.identifier = NSUserInterfaceItemIdentifier(role.autosaveName)
		window.setFrameAutosaveName(role.autosaveName)
		trackFrame(window, coordinator: coordinator)

		// Editing the controls must not make the mirror look inactive: its
		// SwiftUI materials resolve against the window's key state. Re-key the
		// mirror whenever the controls take key, without raising it above the
		// controls. Clicking another app still deactivates the mirror normally.
		if role == .controls, !coordinator.keepsMirrorKey {
			coordinator.keepsMirrorKey = true
			coordinator.observers.append(
				NotificationCenter.default.addObserver(
					forName: NSWindow.didBecomeKeyNotification,
					object: window,
					queue: .main
				) { _ in
					let name = LabWindowRole.mirror.autosaveName
					guard let mirror = NSApp.windows.first(where: { window in
						window.identifier?.rawValue == name
							|| window.frameAutosaveName == name
					}) else { return }
					mirror.makeKey()
				}
			)
		}

		window.isOpaque = choice == .opaque
		window.backgroundColor = choice == .opaque
			? .windowBackgroundColor
			: .clear

		let effect = coordinator.effect
		effect.identifier = NSUserInterfaceItemIdentifier("lab-backdrop")
		effect.blendingMode = .behindWindow
		effect.state = .active

		if coordinator.container == nil, let host = window.contentView {
			// SwiftUI renders its content in the content view itself, so any
			// subview added to it would paint over the content. Wrap it in a
			// plain container with the effect view at the back instead.
			let container = NSView(frame: host.frame)
			container.autoresizingMask = [.width, .height]
			window.contentView = container
			coordinator.container = container
			coordinator.host = host
			container.addSubview(effect, positioned: .below, relativeTo: nil)
			host.frame = container.bounds
			host.autoresizingMask = [.width, .height]
			container.addSubview(host)
		}

		let container = coordinator.container ?? window.contentView
		effect.frame = container?.bounds ?? .zero
		effect.autoresizingMask = [.width, .height]
		effect.isHidden = choice == .clear || choice == .opaque
		effect.material = labMaterial(for: choice, excluding: window)
	}

	/// App Kit's autosave name is not reliable for SwiftUI `WindowGroup`
	/// windows, so remember the frame explicitly whenever the user moves or
	/// resizes a window, and restore it after SwiftUI finishes laying out.
	private func trackFrame(_ window: NSWindow, coordinator: Coordinator) {
		guard !coordinator.tracking else { return }
		coordinator.tracking = true

		let key = "elopli.lab.frame.\(role.autosaveName)"
		let defaults = UserDefaults.standard
		if let stored = defaults.string(forKey: key) {
			let frame = NSRectFromString(stored)
			if frame.width > 200, frame.height > 200 {
				for delay in [0.15, 0.8] {
					DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
						window.setFrame(frame, display: true)
					}
				}
			}
		}

		let save = { [weak window] in
			guard let window,
				window.frame.width > 200,
				window.frame.height > 200
			else { return }
			defaults.set(NSStringFromRect(window.frame), forKey: key)
		}
		coordinator.saveFrame = save
		for name in [
			NSWindow.didMoveNotification,
			NSWindow.didResizeNotification,
			NSWindow.didEndLiveResizeNotification,
		] {
			coordinator.observers.append(
				NotificationCenter.default.addObserver(
					forName: name,
					object: window,
					queue: .main
				) { _ in save() }
			)
		}
	}

	final class Coordinator {
		let effect = NSVisualEffectView()
		var container: NSView?
		var host: NSView?
		var tracking = false
		var keepsMirrorKey = false
		var observers: [NSObjectProtocol] = []
		var saveFrame: (() -> Void)?
	}
}

/// An anchor whose `viewDidMoveToWindow` tells us when SwiftUI has placed the
/// helper in the real window; `updateNSView` alone can run before that.
final class LabBackdropAnchorView: NSView {
	var configure: ((NSWindow) -> Void)?

	override func viewDidMoveToWindow() {
		super.viewDidMoveToWindow()
		guard let window else { return }
		configure?(window)
	}
}

private func labMaterial(
	for choice: GlassLabBackdrop,
	excluding window: NSWindow
) -> NSVisualEffectView.Material {
	switch choice {
	case .clear, .opaque:
		return .popover
	case .ultraThin:
		return .titlebar
	case .thin:
		return .menu
	case .regular:
		// Match the menu panel when it is open; otherwise use a clearly
		// frosted window background so this is distinct from Clear.
		return labMenuPanelMaterial(excluding: window) ?? .windowBackground
	case .thick:
		return .hudWindow
	}
}

private func labMenuPanelMaterial(
	excluding labWindow: NSWindow
) -> NSVisualEffectView.Material? {
	for window in NSApp.windows where window !== labWindow {
		// The menu panel is a small popover-sized window; the lab and mirror
		// are larger and carry their own tagged effect views.
		guard window.frame.size.width < 700 else { continue }
		if let effect = labFindVisualEffect(in: window.contentView) {
			return effect.material
		}
	}
	return nil
}

private func labFindVisualEffect(in view: NSView?) -> NSVisualEffectView? {
	guard let view else { return nil }
	if let effect = view as? NSVisualEffectView {
		guard effect.identifier?.rawValue != "lab-backdrop" else { return nil }
		return effect
	}
	for subview in view.subviews {
		if let effect = labFindVisualEffect(in: subview) {
			return effect
		}
	}
	return nil
}

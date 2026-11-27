import AppKit
import SwiftUI

/// Card frames in the mirror's shared coordinate space, used to find the
/// drop target when a native drag ends.
final class LabDragRegistry {
	static let shared = LabDragRegistry()
	var frames: [String: CGRect] = [:]
}

/// Hosts the lifted card in its own borderless window. A view inside the
/// mirror is clipped to that window's bounds, so a card dragged past the edge
/// would disappear. A floating window can travel anywhere on screen.
final class LabDragWindowController {
	static let shared = LabDragWindowController()

	private var window: NSWindow?

	func show(
		_ view: AnyView,
		at origin: CGPoint,
		size: CGSize,
		scale: CGFloat,
		rotation: Angle,
		animation: Animation?
	) {
		hide()

		let hosting = NSHostingView(
			rootView: LabAnimatedDragView(
				content: view,
				scale: scale,
				rotation: rotation,
				animation: animation
			)
		)
		hosting.frame = NSRect(origin: .zero, size: size)

		let window = NSWindow(
			contentRect: NSRect(origin: origin, size: size),
			styleMask: [.borderless],
			backing: .buffered,
			defer: false
		)
		window.isOpaque = false
		window.backgroundColor = .clear
		window.hasShadow = false
		window.level = .floating
		window.ignoresMouseEvents = true
		window.contentView = hosting
		window.setFrameOrigin(origin)
		window.orderFrontRegardless()
		self.window = window
	}

	/// Position follows the pointer directly; the lift itself is animated in
	/// the hosted view.
	func move(to origin: CGPoint) {
		guard let window else { return }
		window.setFrameOrigin(origin)
	}

	func hide() {
		window?.orderOut(nil)
		window = nil
	}
}

/// Starts at the base card's exact frame and transforms into the lifted card:
/// a smooth shrink and tilt, with no fade and no change to the base left behind.
private struct LabAnimatedDragView: View {
	let content: AnyView
	let scale: CGFloat
	let rotation: Angle
	let animation: Animation?

	@State private var lifted = false

	var body: some View {
		content
			.scaleEffect(lifted ? scale : 1)
			.rotationEffect(lifted ? rotation : .zero)
			.animation(animation, value: lifted)
			.onAppear {
				withAnimation(animation) { lifted = true }
			}
	}
}

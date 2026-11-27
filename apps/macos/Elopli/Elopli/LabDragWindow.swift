import AppKit
import SwiftUI

/// Card frames in the mirror's shared coordinate space, used to find the
/// drop target when a native drag ends.
final class LabDragRegistry {
	static let shared = LabDragRegistry()
	var frames: [String: CGRect] = [:]
}

/// Pointer velocity while dragging. The lifted card feeds it into builtin
/// springs to get a jello-like lean and stretch: fast moves deform the card,
/// slow moves let it settle back.
final class LabDragMotion: ObservableObject {
	@Published var drive: CGVector = .zero
}

/// Hosts the lifted card in its own borderless window. A view inside the
/// mirror is clipped to that window's bounds, so a card dragged past the edge
/// would disappear. A floating window can travel anywhere on screen.
final class LabDragWindowController {
	static let shared = LabDragWindowController()

	private var window: NSWindow?
	let motion = LabDragMotion()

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
				motion: motion,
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

	/// Position follows the pointer directly. The wobble is handled by the
	/// hosted view's springs, not by animating the window frame.
	func move(to origin: CGPoint, velocity: CGVector) {
		guard let window else { return }
		window.setFrameOrigin(origin)
		motion.drive = velocity
	}

	func hide() {
		window?.orderOut(nil)
		window = nil
		motion.drive = .zero
	}
}

/// Runs the pickup transform and the velocity-driven wobble on the card.
private struct LabAnimatedDragView: View {
	let content: AnyView
	@ObservedObject var motion: LabDragMotion
	let scale: CGFloat
	let rotation: Angle
	let animation: Animation?

	@State private var lifted = false

	private var lean: Double {
		min(2.25, max(-2.25, motion.drive.dx * 0.00875))
	}

	private var stretch: Double {
		let speed = abs(motion.drive.dx) + abs(motion.drive.dy) * 0.4
		return 1 + min(0.02, speed * 0.000375)
	}

	var body: some View {
		content
			.scaleEffect(lifted ? scale : 1)
			.rotationEffect(lifted ? rotation : .zero)
			.animation(animation, value: lifted)
			.rotationEffect(.degrees(lean))
			.scaleEffect(x: stretch, y: 2 - stretch)
			.animation(
				// Heavily damped: one soft give per movement, then settles.
				.spring(response: 0.3, dampingFraction: 0.9),
				value: motion.drive
			)
			.onAppear {
				withAnimation(animation) { lifted = true }
			}
	}
}

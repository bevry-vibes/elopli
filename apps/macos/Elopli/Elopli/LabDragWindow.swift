import AppKit
import SwiftUI

/// Card frames in the mirror's shared coordinate space, used to find the
/// drop target when a custom drag ends.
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

	func move(to origin: CGPoint, catchUp: Double) {
		guard let window else { return }
		NSAnimationContext.runAnimationGroup { context in
			context.duration = catchUp
			context.timingFunction = CAMediaTimingFunction(name: .easeOut)
			window.animator().setFrameOrigin(origin)
		}
	}

	func hide() {
		window?.orderOut(nil)
		window = nil
	}
}

/// Runs the pickup transform on the floating card once it appears.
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

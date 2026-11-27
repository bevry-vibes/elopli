import AppKit
import SwiftUI

/// Card frames in the mirror's shared coordinate space, used to find the
/// drop target when a native drag ends.
final class LabDragRegistry {
	static let shared = LabDragRegistry()
	var frames: [String: CGRect] = [:]
}

/// Shared lift state so the controller can transform the card on pickup and
/// reverse the same transform on put-down.
final class LabDragLift: ObservableObject {
	@Published var lifted = false
}

/// Hosts the lifted card in its own borderless window. A view inside the
/// mirror is clipped to that window's bounds, so a card dragged past the edge
/// would disappear. A floating window can travel anywhere on screen.
final class LabDragWindowController {
	static let shared = LabDragWindowController()

	private var window: NSWindow?
	private var token: UUID?
	let lift = LabDragLift()

	@discardableResult
	func show(
		_ view: AnyView,
		at origin: CGPoint,
		size: CGSize,
		scale: CGFloat,
		rotation: Angle,
		animation: Animation?
	) -> UUID {
		hide()
		let token = UUID()
		self.token = token
		lift.lifted = false

		let hosting = NSHostingView(
			rootView: LabAnimatedDragView(
				content: view,
				lift: lift,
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

		// Start a tick later so the view renders at the base frame first.
		DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
			guard self.token == token else { return }
			withAnimation(animation) { self.lift.lifted = true }
		}
		return token
	}

	/// Position follows the pointer directly. The token ignores events from a
	/// drag that has already ended.
	func move(to origin: CGPoint, token: UUID) {
		guard self.token == token, let window else { return }
		window.setFrameOrigin(origin)
	}

	/// Reverse the pickup transform at the drop position, then remove the
	/// floating window and reveal the card in its new place.
	func settle(
		token: UUID,
		to origin: CGPoint?,
		animation: Animation?,
		completion: @escaping () -> Void
	) {
		guard self.token == token, let window else {
			completion()
			return
		}
		if let origin {
			NSAnimationContext.runAnimationGroup { context in
				context.duration = 0.4
				context.timingFunction = CAMediaTimingFunction(name: .easeOut)
				window.animator().setFrameOrigin(origin)
			}
		}
		withAnimation(animation) { lift.lifted = false }
		DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
			guard self.token == token else { return }
			window.orderOut(nil)
			self.window = nil
			self.token = nil
			completion()
		}
	}

	func hide(token: UUID? = nil) {
		if let token, token != self.token { return }
		window?.orderOut(nil)
		window = nil
		self.token = nil
	}
}

/// Starts at the base card's exact frame and transforms into the lifted card,
/// then reverses the same transform on put-down.
private struct LabAnimatedDragView: View {
	let content: AnyView
	@ObservedObject var lift: LabDragLift
	let scale: CGFloat
	let rotation: Angle
	let animation: Animation?

	var body: some View {
		content
			.scaleEffect(lift.lifted ? scale : 1)
			.rotationEffect(lift.lifted ? rotation : .zero)
			.animation(animation, value: lift.lifted)
	}
}

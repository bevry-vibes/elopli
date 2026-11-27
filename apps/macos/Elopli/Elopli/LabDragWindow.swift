import AppKit
import SwiftUI

/// Card frames in the mirror's shared coordinate space, used to find the
/// drop target when a native drag ends.
final class LabDragRegistry {
	static let shared = LabDragRegistry()
	var frames: [String: CGRect] = [:]
}

/// Explicit lift progress, stepped by the controller so the transform is
/// smooth in the separate hosting view.
final class LabDragLift: ObservableObject {
	@Published var progress: Double = 0
}

/// Hosts the lifted card in its own borderless window. A view inside the
/// mirror is clipped to that window's bounds, so a card dragged past the edge
/// would disappear. A floating window can travel anywhere on screen.
final class LabDragWindowController {
	static let shared = LabDragWindowController()

	private var window: NSWindow?
	private var token: UUID?
	private var animationTimer: Timer?
	private var targetScale: CGFloat = 1
	private var targetRotation: Angle = .zero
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
		targetScale = scale
		targetRotation = rotation
		lift.progress = 0

		let hosting = NSHostingView(
			rootView: LabAnimatedDragView(
				content: view,
				lift: lift,
				scale: scale,
				rotation: rotation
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

		animate(duration: 0.4) { progress in
			self.lift.progress = progress
		}
		return token
	}

	/// Position follows the pointer directly; the token ignores events from a
	/// drag that has already ended.
	func move(to origin: CGPoint, token: UUID) {
		guard self.token == token, let window else { return }
		window.setFrameOrigin(origin)
	}

	/// Reverse the pickup transform at the drop position (or back at the
	/// original frame for a self-drop), then reveal the card in its new place.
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
		let startOrigin = window.frame.origin
		let from = lift.progress
		animate(duration: 0.4) { progress in
			self.lift.progress = from * (1 - progress)
			if let origin {
				window.setFrameOrigin(
					CGPoint(
						x: startOrigin.x
							+ (origin.x - startOrigin.x) * CGFloat(progress),
						y: startOrigin.y
							+ (origin.y - startOrigin.y) * CGFloat(progress)
					)
				)
			}
		} completion: {
			self.hide(token: token)
			completion()
		}
	}

	func hide(token: UUID? = nil) {
		if let token, token != self.token { return }
		animationTimer?.invalidate()
		animationTimer = nil
		window?.orderOut(nil)
		window = nil
		self.token = nil
		lift.progress = 0
	}

	private func animate(
		duration: Double,
		step: @escaping (Double) -> Void,
		completion: (() -> Void)? = nil
	) {
		animationTimer?.invalidate()
		let start = Date()
		animationTimer = Timer.scheduledTimer(
			withTimeInterval: 1 / 60,
			repeats: true
		) { timer in
			let progress = min(1, Date().timeIntervalSince(start) / duration)
			DispatchQueue.main.async {
				step(Self.ease(progress))
				if progress >= 1 {
					timer.invalidate()
					self.animationTimer = nil
					completion?()
				}
			}
		}
	}

	private static func ease(_ p: Double) -> Double {
		p < 0.5 ? 2 * p * p : 1 - pow(-2 * p + 2, 2) / 2
	}
}

/// Transform driven by the controller's progress, with no reliance on a
/// SwiftUI transaction crossing into the separate hosting window.
private struct LabAnimatedDragView: View {
	let content: AnyView
	@ObservedObject var lift: LabDragLift
	let scale: CGFloat
	let rotation: Angle

	var body: some View {
		content
			.scaleEffect(1 - (1 - scale) * lift.progress)
			.rotationEffect(.degrees(rotation.degrees * lift.progress))
	}
}

import AppKit
import SwiftUI

/// App Kit's glass view exposes `effectIsInteractive`, which Apple added in
/// macOS 27. SwiftUI's `Glass.interactive()` predates it, so this is the one
/// glass ability that genuinely needs the newer deployment target.
struct LabGlassEffectView: NSViewRepresentable {
	var style: NSGlassEffectView.Style = .regular
	var tintColor: NSColor?
	var cornerRadius: CGFloat = 18
	var interactive = false

	func makeNSView(context: Context) -> NSGlassEffectView {
		let view = NSGlassEffectView()
		updateNSView(view, context: context)
		return view
	}

	func updateNSView(_ view: NSGlassEffectView, context: Context) {
		view.style = style
		view.tintColor = tintColor
		view.cornerRadius = cornerRadius
		view.effectIsInteractive = interactive
	}
}

private func labNSColor(_ color: Color) -> NSColor {
	NSColor(cgColor: color.cgColor ?? NSColor.clear.cgColor) ?? NSColor.clear
}

/// Demonstrates each glass ability the product UI does not use yet.
struct GlassLabAbilityPreview: View {
	let ability: GlassLabAbility
	let tint: Color

	@Namespace private var namespace
	@State private var expanded = false

	var body: some View {
		content
			.frame(maxWidth: .infinity, minHeight: 110, alignment: .center)
		.padding(10)
		.background(
			.tertiary.opacity(0.10),
			in: RoundedRectangle(cornerRadius: 12)
		)
	}

	@ViewBuilder
	private var content: some View {
		switch ability {
		case .none:
			Text("Card, track, and thumb controls above")
				.font(.caption)
				.foregroundStyle(.secondary)
		case .appKitInteractive:
			appKitGlass(style: .regular, interactive: true)
		case .appKitStatic:
			appKitGlass(style: .regular, interactive: false)
		case .appKitClear:
			appKitGlass(style: .clear, interactive: false)
		case .container:
			GlassEffectContainer(spacing: 26) {
				HStack(spacing: 14) {
					glassPill(width: 92)
					glassPill(width: 92)
				}
			}
		case .union:
			HStack(spacing: 10) {
				glassPill(width: 76)
					.glassEffectUnion(id: "lab-union", namespace: namespace)
				glassPill(width: 76)
					.glassEffectUnion(id: "lab-union", namespace: namespace)
			}
		case .transitionMatched:
			transitionDemo(transition: .matchedGeometry)
		case .transitionMaterialize:
			transitionDemo(transition: .materialize)
		case .glassIdentity:
			GlassEffectContainer(spacing: 18) {
				HStack(spacing: 10) {
					Circle()
						.fill(tint.opacity(0.25))
						.frame(width: 56, height: 56)
						.glassEffect(.regular, in: Circle())
					Circle()
						.fill(tint.opacity(0.65))
						.frame(width: 56, height: 56)
						.glassEffect(.identity, in: Circle())
				}
			}
		case .glassButton:
			Button("Glass button") {}
				.buttonStyle(.glass)
		case .glassProminentButton:
			Button("Prominent glass") {}
				.buttonStyle(.glassProminent)
		case .glassButtonTinted:
			Button("Tinted glass") {}
				.buttonStyle(GlassButtonStyle(Glass.regular.tint(tint)))
		}
	}

	private func appKitGlass(
		style: NSGlassEffectView.Style,
		interactive: Bool
	) -> some View {
		RoundedRectangle(cornerRadius: 18)
			.fill(style == .clear ? Color.clear : tint.opacity(0.12))
			.frame(width: 230, height: 72)
			.background {
				LabGlassEffectView(
					style: style,
					tintColor: labNSColor(tint),
					cornerRadius: 18,
					interactive: interactive
				)
			}
			.overlay {
				Text(interactive ? "Interactive (macOS 27)" : "Static")
					.font(.caption)
					.foregroundStyle(.primary)
			}
	}

	private func glassPill(width: CGFloat) -> some View {
		let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
		return shape
			.fill(tint.opacity(0.22))
			.frame(width: width, height: 56)
			.glassEffect(
				.regular.tint(tint.opacity(0.45)).interactive(),
				in: shape
			)
	}

	private func transitionDemo(transition: GlassEffectTransition) -> some View {
		VStack(spacing: 6) {
			Button("Toggle shape") {
				withAnimation(.smooth) { expanded.toggle() }
			}
			.buttonStyle(.borderless)
			.font(.caption)
			if expanded {
				RoundedRectangle(cornerRadius: 20, style: .continuous)
					.fill(tint.opacity(0.28))
					.frame(width: 190, height: 54)
					.glassEffect(
						.regular.tint(tint.opacity(0.45)),
						in: RoundedRectangle(cornerRadius: 20, style: .continuous)
					)
					.glassEffectTransition(transition)
			} else {
				Capsule()
					.fill(tint.opacity(0.28))
					.frame(width: 116, height: 44)
					.glassEffect(
						.regular.tint(tint.opacity(0.45)),
						in: Capsule()
					)
					.glassEffectTransition(transition)
			}
		}
	}
}

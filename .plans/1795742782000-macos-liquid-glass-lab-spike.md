# macOS Liquid Glass Lab spike

Assisted-by: OpenCode · Hy4 Flash <opencode-opencodego-hy4flash@local>

Provenance: [1795742782000-macos-liquid-glass-lab-spike.prompts.md](1795742782000-macos-liquid-glass-lab-spike.prompts.md)

**Status:** implementation complete, left uncommitted for review · 2026-11-27

The last commit (`53d61e0`) moved the cards and sliders to a frosted material with glass sliders, but the result does not read as Liquid Glass. This spike builds a separate, non-product lab window where numbered variations can be compared and combined before any production styling is changed.

## Goal

- Provide a single mix-and-match screen for the light card, its brightness/warmth/pulse sliders, and the slider thumbs (buttons); the numbered gallery tabs were removed after review.
- Cover the Liquid Glass dimensions: glass style/material, glass tint, edge-effect tint, border, shadow, glow, sheen, and highlight wash — each independently on/off or selectable.
- Let the variations be mixed and matched live: pick a card treatment, a track treatment, and a thumb treatment independently, then combine any gallery preset into the live preview.
- Keep the brightness track tapered (small at the left, large at the right) and keep its colour identical to its paired warmth slider in every variation.
- Give the lab window the same frosted material as the main menu panel so the glass is judged against the same backdrop.
- Include glass abilities the product UI does not use, including the macOS 27-only interactive App Kit glass effect, and raise the macOS deployment floor to 27.
- Keep composable modifiers (glass tint, interactivity, layering) as independent controls rather than exclusive dropdown values.
- Open a second window that mirrors the real menu panel and supports the same drag-and-drop, ⌘-click linking, toggles, sliders, and card menus with the lab styling applied.

## Design decisions and options considered

| Decision | Options | Choice | Why |
| --- | --- | --- | --- |
| Present the spike | (a) Separate `WindowGroup` opened from a header button, (b) toggle the existing menu panel into a lab mode, (c) Xcode previews only | (a) | A separate window can sit beside the live panel for comparison; the lab code stays isolated from the product cards. One small header button is the only product-surface change. |
| Lab window backdrop | (a) SwiftUI material inside the window, (b) add a shared material modifier to both windows, (c) install a window-level `NSVisualEffectView` | (c), default the menu panel's material, plus a backdrop picker | SwiftUI materials inside a `WindowGroup` only sample window content and render opaque; the menu panel is translucent at the window level. The lab now sets `isOpaque = false`, clears the window background, wraps the SwiftUI host behind an `NSVisualEffectView`, and copies the panel's material when the panel is open. |
| Variation schema | (a) One shared appearance value for card/track/thumb, (b) independent appearance values per component | (b) | Mix-and-match requires a card preset, a track preset, and a thumb preset to coexist without overwriting each other. |
| Glass implementation | (a) Only `glassEffect`, (b) `glassEffect` + SwiftUI materials + gradient rims/glows/sheens | (b) | The `Glass` value exposes `.regular`, `.clear`, `.identity`, `.tint(_:)`, and `.interactive()` only; rims, shadows and glows must be composed around it. This also makes "with/without" comparisons possible. |
| Deployment floor | (a) Keep macOS 26 and guard the one 27-only API, (b) raise to macOS 27 | (b) | The user approved dropping macOS 26. The SDK has exactly one macOS 27-only glass ability (`NSGlassEffectView.effectIsInteractive`); raising the floor keeps the lab unguarded and lets it use the tinted `GlassButtonStyle` from 26.1 too. |
| Extra abilities | (a) Only card/track/thumb styling, (b) add containers, unions, transitions, identity, glass button styles, and App Kit glass | (b) | These are the remaining Liquid Glass abilities in the SDK and let the user judge whether the product should adopt more than a single `glassEffect`. |
| Glass modifiers | (a) One dropdown mixing base styles with tinted/interactive/layered, (b) exclusive base dropdown plus independent tint, interactive, and layered toggles | (b) | Tint, interactivity, and layering compose with any glass style; a single dropdown prevented combinations such as tinted interactive glass. |
| Replica window | (a) Static preview cards, (b) wire to the real `AppModel` | (b) | The user needs to try drag-and-drop reordering and ⌘-click linking in the customised panel, so the replica uses the same session calls as `LightCardView`. |
| Card effects scope | (a) Apply shadow to the whole card, (b) apply it to the surface background only | (b) | A `.shadow` on the card also shadowed the sliders inside it; the surface background now carries the shadow alone. |
| Colour coupling | (a) Derive brightness colour from warmth in each slider, (b) compute one warmth colour in the parent card and pass it to both sliders | (b) | Guarantees the tapered brightness slider and its warmth slider always share a colour, even while dragging. |

## Variation matrix

Each gallery item is numbered and carries a short label describing its combination.

| Dimension | Values |
| --- | --- |
| Glass style (exclusive base) | flat, regular glass, clear glass, thin/regular/thick/ultraThin material; tint, interactive, and layered are independent toggles |
| Glass tint | none (neutral, no `Glass.tint`), warmth (the light's current colour), white, warm, cool, magenta |
| Edge-effect tint | none, white, colour, dual (colour + white) – blurred inset stroke around the glass edge |
| Border | none, hairline, bright gradient, tinted gradient, chromatic gradient |
| Shadow | none, soft, deep, tinted |
| Glow | none, inner, soft outer, strong outer |
| Sheen / highlight | optional top-light wash and optional colour highlight fill |
| Shadow / glow | size 1...24, opacity 0...1, x/y -16...16, spread 0...12 (a second, wider shadow, since SwiftUI has no spread parameter); highlight intensity 0...1 |
| State | four full appearance panels – hover, ⌘ hover, ⌘ click, grouped – each with every glass, border, edge, shadow, glow, sheen, and highlight option, applied to the magenta/yellow link highlight on each target |
| Backdrop | clear, ultraThin, thin, regular (default, matches the menu panel), thick |

| Ability | none, App Kit glass (regular/clear, static/interactive with the macOS 27-only flag), glass container, glass union, matched-geometry/materialise transitions, glass identity, glass/prominent/tinted button styles |

Gallery sets: 12 card variations, 10 track variations, 10 thumb variations, 11 glass abilities. Each item has a **Use in mix** action that loads its appearance or ability into the live preview.

## Code impact

New, self-contained SwiftUI files under `apps/macos/Elopli/Elopli/`:

- `GlassLabStyle.swift` – vocabulary enums, appearance value, numbered preset tables.
- `GlassLabViews.swift` – composable glass backing, surface modifier, thumb, tapered brightness slider, warmth slider, pulse range slider, sample card.
- `GlassLabAbilities.swift` – `NSGlassEffectView` bridge, container/union/transition/button demos.
- `GlassLabWindowBackdrop.swift` – window-level `NSVisualEffectView` with menu-panel material detection.
- `GlassLabView.swift` – lab screen: section picker, live mix-and-match controls, numbered galleries, backdrop picker.
- `GlassLabSettings.swift` – shared appearance/state object for the lab and replica windows.
- `GlassLabMainReplica.swift` – interactive replica using the real `AppModel`.

Modified:

- `ElopliApp.swift` – add the lab and replica `WindowGroup` scenes and a launch flag that opens both.
- `ContentView.swift` – add one header button that opens both spike windows.
- `project.yml`, `scripts/build-macos.sh`, `docs/platforms.md`, `README.md`, `DESIGN.md`, `CHANGELOG.md` – raise the macOS floor to 27.

Unchanged: Rust core/session, CLI, Windows/Linux apps, production card and slider styling.

## Verification

- `xcrun swiftc -typecheck -target arm64-apple-macosx27.0` passes for the self-contained lab files.
- `./scripts/build-macos.sh` (Debug) ends with `** BUILD SUCCEEDED **`, compiling against `arm64-apple-macos27.0`.
- The lab window was launched from the panel header and visually checked: the section/backdrop pickers, three mix-and-match control columns, tapered brightness track, colour-matched warmth thumb, and regular-material backdrop all render.
- The captured window showed the brightness track thin at the left and thick at the right, with its colour matching the warmth slider thumb.
- `Elopli --glass-lab` opens the lab at launch and `--glass-lab-section=cards|tracks|thumbs|abilities` opens a chosen gallery, so visual checks need no pointer automation. All four galleries were opened and captured; numbered tiles, Use buttons, tapered tracks, colour-matched thumbs, and the macOS 27 App Kit glass tile render correctly.
- The lab window was checked on the desktop: the wallpaper blurs through the window while all content stays legible, matching the menu panel's translucent treatment. The first attempt placed the effect view above SwiftUI content; it was corrected by wrapping the SwiftUI host behind the effect view.
- The brightness slider no longer carries a fixed value-driven glow; the track and thumb use only the configurable shadow/glow effects. A fixed-height ZStack keeps the thumb on one horizontal line at 10% and 95%.
- Slider gallery variations 3 and 6 keep the warm-to-cool gradient: the gradient is painted above the glass backing, including tinted and layered tracks.
- The card's tinted shadow is applied to the surface background only, so it no longer shadows the sliders. Glass tint now comes from the selected tint control rather than the light colour.
- The mix-and-match panel has a fourth State column with group and hover toggles, plus shadow/glow size sliders; the glass base dropdown excludes composable modifiers, which now have their own toggles.
- `--glass-lab` opens both windows. The replica was checked with real devices (Back, Left, Right) and live values, using the same hover, link, drag/drop, toggle, slider, and menu wiring as `LightCardView`.
- Shadow and glow now have opacity, x/y, and spread sliders alongside size; highlight has its own intensity slider. All mix-and-match values start low.
- Clear glass gets a small tint fill so the interactive response has material to shade; material styles get a light underlay so they do not resolve to near-black in dark mode. The dark-mode flag added for verification did not change `NSApp.appearance` in this build, so the dark look was reasoned about rather than visually confirmed.
- Scroll views now pad their content so card shadows and glows are not clipped at the container edges.
- State is four full appearance panels; the replica picks the active state from the real model (hover, ⌘ hover, selected link, grouped link) and renders that panel's border, edge, shadow, glow, tint, and highlight. ⌘-click uses `NSEvent.modifierFlags` plus `reconcileCommandState()`, and the replica menu now matches the product card's actions.
- The glass-ability picker lives in the lab toolbar and now also styles the live card and replica, not just the ability preview.
- State panels style the link highlight itself: the replica resolves the active state per target (card, power, brightness, warmth) and paints the model's magenta/yellow link colour with the panel's glass, border, edge, shadow, glow, highlight, and sheen options. Their tint picker is hidden because the link colour is authoritative.
- `.clipped(antialiased: false)` was removed once confirmed it still clips to a rectangle. Scroll padding was increased (70 pt horizontally in the replica, 90 pt in the lab) and the replica widened to 540 pt. A strong group glow captured with `--lab-group-effect` now has full soft falloff at the card edges with no hard cutoff.
- `Glass tint: none` now applies no `Glass.tint` and uses a neutral white underlay; a new `Warmth (light colour)` option applies the light's current colour explicitly.
- The gallery tabs and numbered tile views were removed; the lab is mix-and-match only. Shadow/glow size, opacity, offset, and spread sliders (and the highlight slider) appear only when their effect is enabled, leaving the previews visible at the bottom.
- Sheen and highlight are style dropdowns (none, warmth tinted, glass tint, light, neutral, dark, white, yellow, magenta) with intensity sliders directly beneath the active picker; shadow controls were moved below the shadow picker.
- Borders use a colour dropdown (none, warmth tinted, light, neutral, dark, yellow, magenta, chromatic) plus a style dropdown (hairline, rimmed, double, etched) shown only when a border is active. Shadow and glow colours gained the same yellow/magenta/shade options.
- Card styling is split into Disabled Card and Enabled Card; slider buttons into Slider button and Slider button light on. A Light on toggle in the preview switches between those states, and the replica picks them from the real device state. Drop animation has a toolbar dropdown applied to replica reordering.
- Backdrop has distinct materials plus an Opaque option; the lab's own effect views are tagged so material detection finds the real menu panel rather than the replica.
- The card-level link overlay was removed and the preview uses no state link appearance, so enabling effect panels no longer turns the preview magenta. State effects still render per target in the replica.
- The main panel's non-scanning Scan for New Lights icon now uses `.secondary` so it matches its neighbours; only the active scan state is green.
- The second window is a mirror of the main panel: it always follows real model state (grouped, hovered, command-hovered, selected) and applies the matching panel's appearance. The effect panels' Show switches only drive preview-only effect chips and never gate the mirror.
- The preview has no separate Light on control; the card's own toggle switches between disabled/enabled card and slider-button styles.
- Both spike windows are placed on the primary display (monitor 1) after SwiftUI restores their frames, confirmed by window coordinates on display 0.
- Mix-and-match defaults now match the product card/track/thumb styling. New descriptive control values (`Bright gradient`, `Soft wash`, `Tinted wash`) express the product rim and washes without using an "Original" label; "original" is internal to default selection only.
- Warmth-tinted sheen, highlight, shadow and glow now resolve against the light's colour even in state overlays, where the fallback is the magenta/yellow link colour. A grouped-effect warmth sheen no longer renders magenta.
- The interactive card has its own drag preview with the styled card background; drag options include Placeholder and Actual card alongside lift/shrink/tilt/spring. Preview-mode scroll padding prevents shadow/glow cutoff.
- The preview moved into its own titled window (`Glass Lab — Preview`); the controls window is `Glass Lab — Controls` and the styled mirror is `Elopli — Styled Mirror`. The lab header, intro text, "Live mix & match" heading and its divider are gone, and the top controls are centred. Window frames are autosaved per role instead of positioned by the lab, so the user's own tiling persists. State-effect panels default to the product link treatment (no glass, link-tinted border, tinted shadow, low link-tinted highlight). Regular backdrop falls back to a window-background material when the menu panel is closed, so it is visibly distinct from Clear.
- The earlier commit was reset on request. Changes remain staged in the working tree; no commit is made until the user approves.

## Final link-parity pass

- Root cause of the grouped-card mismatch: `AppModel.linkColor` returns the link accent at 0.55 opacity (`linkAccent.opacity(0.55)`), while the lab's `magenta` panel value resolved to full-opacity magenta. Added a `Link accent (55%)` effect/border colour and made the grouped state use it for fill, border gradient and shadow, so all three match `LightCardView.linkBorder` exactly.
- Added the two `cardSurface` wash layers the preview lacked: the diagonal link-colour gradient at 0.22 opacity and the vertical white/black sheen. The flat 10% link fill was already present.
- `LightCardView.linkBorder` puts its radius-7 shadow on the stroke, not the filled surface; the lab had it on the surface, producing a broad halo. Link-glow shadows are now applied to the border stroke in both `GlassLabSurface` and `labStatePreviewOverlay`.
- The picked-up card kept only the plain dragging appearance. It now keeps the card's own surface, border and wash (so grouped cards stay magenta) while the Dragging Card panel supplies the pickup shadow and glow; the drag image is padded so those effects are not clipped. The default dragging appearance now includes a soft shadow and glow.
- Verification: rebuilt and relaunched after every change with the audible cue; captured the live main menu panel (opened via a menu-bar click) and the mirror, then compared pixel-aligned crops. The grouped fill, border and halo now read the same. The drag image was verified by temporarily rendering it in the mirror with a diagnostic flag, which was removed afterwards.

## Control redesign and interaction fixes

- Drag animations now use short, well-damped springs (0.22–0.28 s response, damping 0.75–0.9) instead of long wobbly springs, and the pickup transform is applied to the live card as well as the drag image so the lift is smooth rather than appearing late.
- The slider thumb now uses an exact `Thumb glow` shadow recipe: tint at 0.40, radius 6, y 1, plus black at 0.16, radius 2, y 1 — the values in `GlassSliderThumb`.
- Plain hover no longer inherits the command-hover treatment. `AppModel.linkColor` returns nil without ⌘ or a selection, so the mirror's hover state now keeps the card's normal rim/sheen and gives fields only the interactive glass response.
- Highlight and sheen dropped their duplicated colour variants from the dropdowns; each now has a Shape dropdown (flat, diagonal, radial, product sheen, link fills) plus an explicit Colour dropdown and opacity/falloff controls. The underline presets are `Custom` whenever a sub-control is edited.
- Every effect family (Border, Shadow, Glow, Highlight, Sheen) now has an enable toggle, a preset that only prefills the individual controls, a colour dropdown, and explicit opacity/size/offset/spread controls. `Link accent (55%)` was removed: colour is `Link magenta` and the 0.55 lives in the opacity slider (0.55 for the link colour, then a further 0.55 for the shadow).
- Verified by rebuilding and capturing the controls and mirror windows; grouped cards still match the main window in a pixel-aligned composite.

## Drag smoothness, focus and singleton fixes

- The drag image was rebuilt from the live header/row views, which carry hover and link handlers. It now uses static row content and snapshots the drag appearance when the drag begins, so nothing re-renders or mutates model state while the pointer moves. Springs were shortened further (0.16–0.2 s, damping 0.85–0.95).
- The brightness thumb now includes the product's value-driven glow circles (0.26 opacity blurred by 10, plus 0.28 blurred by 3), which grow with the brightness when the light is on.
- Plain hover no longer marks slider tracks interactive. In the product only the thumbs use interactive glass; tracks do not. Added help text explaining that the Glass fill covers the card surface/track/thumb while the slider overlay uses only border/wash/shadow/glow, and help for every `Automatic` colour option.
- The controls window re-keys the mirror whenever it takes key, without raising it, so editing controls keeps the mirror's active look. Clicking another app still deactivates the mirror normally.
- Singleton opening now tags each lab window with a stable `NSUserInterfaceItemIdentifier` in addition to its autosave name, and `labOpenWindow` checks both. Verified with a temporary flag that called the opener seven times per window: only two windows existed. The flag was removed afterwards.

## Final drag and hover semantics

- The Dragging mode dropdown was removed. The source card is always a placeholder during a drag and the picked-up item is always the full card.
- Base and pickup animations are now separate: the base animation applies only to the placeholder, the pickup animation only to the lifted card. The pickup transform is driven by a state flip after the drag preview appears so it can animate instead of jumping to its final value.
- Plain hover no longer applies a state appearance at all. The product only changes link colour for selections and ⌘ hovers, so hovered cards, tracks and thumbs keep their base sheen, shadow and glow instead of falling back to a flat neutral state. The Hover panel is therefore intentionally inert in the mirror for plain hover, matching the product.

## Combined wash and glass visibility

- Highlight and sheen were one concept expressed twice, so they are now a single Wash control with more shapes: flat, diagonal, vertical, radial, and the composite product patterns. "Link card fill" and "Link field fill" were renamed to describe the pattern ("Flat + diagonal + vertical" and "Flat wash"), and the card's vertical sheen was folded into the composite so there is no duplicate layer.
- Added a Track fill toolbar slider (default 0.78) that controls the opacity of the colour painted over the glass track, so lowering it lets the glass layer show. A Catch up slider (default 0.5 s) controls how quickly the detached card follows the pointer.
- The lifted card is now a live view in the mirror rather than the static system drag image, so pickup scale and rotation animate visibly and the card chases the pointer. Drag state is cleaned up on release so the placeholder does not stay layered over the dropped card.

## Custom drag gesture

- Replaced native `.onDrag` in the mirror with a `DragGesture` so the pickup reliably fires and the lifted card can be positioned without the system drag image. Card frames are registered in a shared named coordinate space and used to find the drop target.
- The lifted card is hosted in a borderless floating window, so it is no longer clipped by the mirror window when dragged past its edge. Its screen origin is converted from the card's frame in the mirror's coordinate space.
- Pickup scale/rotation animate on the floating card while the window follows the pointer with the configurable catch-up duration.

## Verified drag fix

- The lifted card's screen origin was being computed from a zero frame because the card's measuring `GeometryReader` was missing, and the floating window was positioned with the wrong coordinate conversion. Both are fixed: the card frame is captured in the global space and converted through the mirror's content view.
- The floating window now follows the pointer directly instead of restarting a catch-up animation every frame, which had left it far behind the cursor.
- Verified with `cliclick` after accessibility was granted: the card detaches at its original position, follows the pointer outside the mirror window, leaves a placeholder, and the floating window is removed on release.

## Fixed pickup animation and automation notes

- Removed the Base drag and Pickup drag dropdowns. The placeholder is static, and the lifted card uses a fixed builtin spring (`response 0.45`, `dampingFraction 0.35`) with a slight -2 degree tilt, starting at the card's original position and following the pointer within one second.
- Added a subtle velocity-driven wobble using builtin springs: pointer speed feeds a small lean (max 0.45 degrees) and stretch (max 0.4%) on the lifted card. There is no builtin jello/velocity distortion, so this is a deliberately restrained approximation.
- Added `robot.md` (later folded into `automate.md`), referenced from `AGENTS.md`, recording the OpenCode desktop permission model, PATH setup, window discovery, `cliclick` drag commands, screen capture, recording frame extraction, and persisted-frame repair.

## Ordered moves, put-down and drag robustness

- Dropping now inserts before the target when it is higher in the list and after it when lower, in both the Rust session and the macOS model, so intervening cards shift rather than swapping two entries.
- Dropping on the card's own placeholder is an explicit no-op and settles the lifted card back to its original frame.
- The floating drag window is token-scoped, so a stale session-end event cannot hide a newer drag. A per-drag token also gates position updates.
- Release now reverses the pickup transform at the drop position before removing the floating window, giving a put-down transition matching the lift.
- Card frames are reassigned to the committed device order at mouse-up, so a fast second drag does not use stale geometry. A mouse-button watchdog ends drags whose native session is cancelled without an end phase, fixing stuck placeholders.

## Untransformable glass (reverted)

Records the attempt to let a card styled with true `glassEffect` keep its exact material while it is lifted. It cannot. The working tree was reverted to `e386b03`; the attempts remain in the commit range `e386b03..c59908e` for reference.

- Symptom: a card with `glass: regular` or `glass: clear` changes height while dragging. The glass surface keeps its pre-drag size while the 80% shrink scales the content, leaving an empty margin and an edge halo. The halo stays axis-aligned even while the card is tilted, and it appears at rest too, although shadow and glow are `none`.
- Root cause: Liquid Glass is anchored to the view's layout bounds. `.scaleEffect`, `.rotationEffect`, and `.transformEffect` are render transforms and never touch layout, so `glassEffect` and its edge halo stay on the old bounds. Apple documents the anchoring and `Glass` exposes no transform-aware option. The halo is the material's own; nothing in `GlassLabSurface` draws outside the card shape when shadow and glow are `none`, and there is no API to disable it.
- Attempts that failed: flattening the card with `.compositingGroup()` on the card and on a parent wrapper (`55b5f45`, `62a2bf7`, `082118c`); rasterising with `.drawingGroup()`, which broke glass and toggle rendering (reverted in `f313818`); `.transformEffect` (`84700c0`, reverted in `daacef6`); swapping the material for its equivalent during the drag, rejected as cheating (`16357d2`); transforming the `Shape` passed to `glassEffect` alone, which fixed the size but left the border behind (`7089de7`); transforming the content and the shape together, which brought the border along but double-applied and misaligned (`1a1ebc2`, `025c732`); drawing the border from the transformed shape (`8029014`); and animating the content and shape in one transaction, which reduced but did not remove the tear and stutter (`c59908e`).
- Progress worth keeping: during the attempt, the glass surface did follow the shape's scale and rotation, and the border, highlight, wash, and sheen could all be driven from the same transformed shape. The drag itself (in-window lift, vertical follow, 80% transform, left tilt, pointer-based target, under-card tilts) is unchanged and stayed usable throughout.
- Decision: true glass stays a lab-only style that is never transformed. The product card keeps its material surface, and the drag keeps the plain card render transform from `e386b03`. Revisit only if the SDK makes Liquid Glass transform-aware or exposes its edge halo.

## Risks

- Tint and interactivity are composed onto a single `Glass` value from independent switches, so every base style can be tinted and interactive together; the material layer is a separate backing.
- Blurred edge strokes are an approximation of a system edge effect; the lab exists to judge whether they read correctly.
- The lab is a spike: no accessibility, localisation, or product polish work is included.

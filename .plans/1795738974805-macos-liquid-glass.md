# macOS Liquid Glass cards and sliders

Assisted-by: OpenCode · DeepSeek V4.1 Flash <opencode-opencodego-deepseekv41flash@local>

Provenance: [1795738974805-macos-liquid-glass.prompts.md](1795738974805-macos-liquid-glass.prompts.md)

**Status:** implementation complete · 2026-11-27

The macOS app now uses the 2025+ Liquid Glass design language directly, without a legacy material fallback.

## Goal

- Make each light card a frosted glass-style surface without dark glass seams.
- Give the brightness, warmth, and pulse sliders glass tracks and thumbs while keeping their colour fills readable.
- Target macOS 26 and later only, matching the 2025 release floor.

## Implementation

- Raise `MACOSX_DEPLOYMENT_TARGET` to `26.0` in the Xcode project, the build script, and the platform docs.
- Replace the card's `glassEffect` surface with a frosted `.ultraThinMaterial` card, layered highlights, and a gradient rim. This removes the dark glass shadows at the rounded corners and between cards, and lets the slider glass sample a non-glass surface.
- Brightness track: translucent colour gradient over a glass backing with restrained sheen, rim, and colour glow.
- Brightness thumb: 16 pt tinted interactive glass with a soft top-left highlight and contact shadow.
- Warmth track: glass capsule with a translucent gradient insert, light sheen, and rim.
- Warmth thumb: 16 pt tinted interactive glass.
- Pulse range: glass base track, translucent colour range, clear glass low thumb with a coloured ring, and a tinted glass peak thumb.
- Add `GlassSliderThumb` and shared `glassRim`/`glassSheen` helpers so every slider uses the same restrained translucent treatment.
- Card group/pending highlights are tinted glass washes with a gradient rim and soft colour glow instead of a flat two-pixel stroke.
- Card and field hover state is tracked centrally so leaving a slider returns the card to its card-level hover highlight without leaving the card.
- Update the design record, changelog, and requirements to macOS 26+.

## Verification

- `DEVELOPMENT_TEAM=A5NWEAQ684 ./scripts/build-macos.sh`
- The signed build replaces `/Users/balupton/Applications/Elopli.app`.
- The running app was relaunched and the live panel was captured for visual checks of the card corners, inter-card gaps, slider transparency, group highlight, and command-hover highlight.
- A command-hover pass moved from a card, onto a slider, then back to the card body; the card highlight returned without leaving the card.

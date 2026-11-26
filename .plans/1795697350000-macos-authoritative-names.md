# macOS authoritative display names

Assisted-by: OpenCode · DeepSeek V4.1 Flash <opencode-opencodego-deepseekv41flash@local>

Provenance: [1795697350000-macos-authoritative-names.prompts.md](1795697350000-macos-authoritative-names.prompts.md)

**Status:** delivery complete · 2026-11-26 · unsigned macOS build verified.

Windows and Linux support landed with a shared naming rule in `elopli-core` and `elopli-session`.
The macOS app kept its Swift session layer, so it did not follow the new rule.
This delivery closes the macOS naming item in [DESIGN.md](../../DESIGN.md) without migrating the rest of the Swift session layer.

## Goal

Make the macOS app adopt the light's display name as the registry key, migrate its Swift link groups when a name changes, and use the remote name during discovery.

## Backend changes consumed

- `Config::rename` renames a registry entry in place and keeps the order.
- `Session` adopts a display name changed by another interface on refresh.
- Rename writes the device name, then updates the registry key and link groups.
- Discovery prefers a unique display name over the mDNS instance.
- Duplicate remote names are allowed by the device; the first is adopted and later duplicates keep their local key.

## Changes

- `elopli-ffi` exports `FfiConfig.rename(from:to:)`.
- `AppModel.refresh` adopts display names after applying snapshots, renames the registry, migrates link groups, and saves both.
- `AppModel.reloadDevices` detects a registry rename made by the CLI or another process by matching host and port, then migrates the Swift link groups.
- `AppModel.rename` uses the display name returned by the light and updates the registry and link groups immediately.
- Discovery resolves the light's display name over HTTP before adding it, falling back to the mDNS instance when the name is empty or taken.
- `LightDevice` exposes `title` and `subtitle`; cards, discovery rows, pulse sheets, and sweep sheets use the display name.
- `DESIGN.md`, `docs/platforms.md`, and `CHANGELOG.md` record the macOS behaviour.

## Verification

- `cargo fmt --all -- --check`
- `cargo check -p elopli-ffi --locked`
- `CODE_SIGNING_ALLOWED=NO ./scripts/build-macos.sh`
- `Elopli.app/Contents/MacOS/Elopli --smoke-test` reads the registry and all three lights.
- The build regenerates the UniFFI Swift bindings and compiles the Swift sources.

Hardware rename adoption was not exercised destructively; the configured lights already carry their registry names.

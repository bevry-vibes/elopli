# Platforms

## Current status

| Platform | Status | UI | Packaging |
| --- | --- | --- | --- |
| macOS 27+ | Implemented and hardware-tested | SwiftUI `MenuBarExtra`, `LSUIElement`, App Intents, Liquid Glass | Local app bundle; Developer ID/notarization still open |
| Windows 10 1809+ x64 | Implemented; hardware discovery verified | Rust Win32 tray panel with GDI+ rendering | Portable ZIP and generated Scoop manifest; Authenticode open |
| Linux (Fedora/Ubuntu) | Implemented and hardware-tested on Fedora 45; Ubuntu/KDE and release publication open | Rust `gtk4-rs` with `ksni` | Portable tarball and AppImage; local AppImage installed through Soar; Flatpak is shelved |

The Rust core and CLI compile for all three platforms.
The shared `elopli-session` crate owns grouping, refresh revisions, live slider writes, automatic discovery, and animation hand-off.
All three UIs render `SessionSnapshot` values from the shared session layer; macOS reaches it through UniFFI.

## Shared rules

- The API is plain HTTP on TCP 9123 with no authentication or encryption.
- Use it only on a trusted local network.
- Never write a serial number or MAC address into documentation, plans, prompts, logs, commits, or persisted configuration. MACs are discarded; a serial is held in memory only for the on-demand hardware tooltip.
- Discovery requires IPv4 mDNS; devices without an IPv4 address are not added.
- Animations require a persistent native HTTP connection and never use `curl`.
- A superseded animation restores the original state before the next action writes.
- The FFI is synchronous. Run its network calls on a worker thread until async wrappers exist.
- The Windows and Linux apps use the native transport only.
- The light's display name is authoritative; the registry key mirrors it, and link groups migrate when it changes.

## Per-platform work

### macOS

- `./scripts/build-macos.sh` with a development team for App Intents.
- `CODE_SIGNING_ALLOWED=NO` is supported for CI-only builds.
- The app runs `elopli-session` on a Rust worker thread and consumes snapshots through UniFFI; Swift no longer owns refresh, link, slider, or discovery state.
- Link groups live in `links.json` beside the registry. The first launch imports the old UserDefaults groups.
- Rename writes the light, updates the registry key, and migrates link groups; a refresh adopts a name changed by another interface.
- The app uses the automatic transport so ordinary actions can fall back to `curl`; animations still require a persistent native connection.
- Accessibility and localization are deferred until after v1.
- Release work: universal binary, hardened runtime, Developer ID signing, notarization, DMG/ZIP.

### Windows

- Supported baseline: Windows 10 1809 or later, x64.
- Build: `cargo build -p elopli-app --features windows --release`.
- Package: `pwsh -NoProfile -File scripts/build-windows.ps1`.
- The Win32 shell uses a tray icon, a `WS_POPUP` panel, a named-mutex single instance, and `HKCU\...\Run` for autostart.
- The panel uses GDI+ because Direct2D HWND targets did not present on the Windows 11 test machine.
- The app embeds the icon and version resource; the version comes from `Cargo.toml`.
- Firewall guidance: allow `ElopliApp.exe` on private networks, keep UDP 5353 and TCP 9123 reachable, and avoid VPN/Hyper-V adapters that shadow the light subnet.
- Release work: Authenticode signing and timestamping, a public Scoop bucket, ARM64, and update policy.

### Linux

- Supported baseline: Fedora 45 and Ubuntu 24.04, x86_64 and aarch64; GNOME Wayland tested.
- Build: `cargo build -p elopli-app-linux --features linux --release`.
- Package: `./scripts/build-linux.sh`; it validates the desktop entry and AppStream metadata, writes a portable tarball and `SHA256SUMS`, and writes an AppImage when `appimagetool` is available.
- The GTK4 shell uses `GtkApplicationWindow` and a header bar, a `ksni` StatusNotifierItem, a worker thread for `elopli-session`, custom-drawn sliders, and Ctrl-click links.
- GNOME needs the AppIndicator extension. Wayland forbids client-side placement, so the panel opens as a regular window from the tray menu.
- Launch at Login writes `~/.config/autostart/com.bevry.elopli.desktop`.
- Single instance uses the `com.bevry.elopli` D-Bus name through `GtkApplication`.
- Local install uses `soar install --name elopli-app ...` so the AppImage does not shadow the `elopli` CLI.
- `ELOPLI_SCREENSHOT` and `ELOPLI_SCREENSHOT_SHEET` render the panel or a sheet to a PNG for docs and visual checks.
- Firewall guidance: allow multicast UDP 5353 and TCP 9123 on the light's network, and avoid VPN or bridge adapters that shadow the light subnet.
- Release work: KDE validation, a clean Ubuntu VM, AppImage signing/distribution, a public Soar repository/install path, and visual regression checks.

## Before the first Windows/Linux beta

- Shared session/state layer extracted: done for all three apps.
- CI green on macOS, Linux, and Windows with formatting, clippy, tests, release builds, and cross-checks: Windows and Linux app jobs added; the Linux job needs its first pushed run.
- Connection reuse, atomic registry writes, and structured errors in place: done.
- Packaging, autostart, single-instance, firewall, and update policy documented: Windows done; Linux packaging built and installed through Soar, AppImage release publication open.
- Real-hardware smoke tests: macOS only; Windows mDNS discovery verified; Linux exercised the full panel on one Key Light Air and two Key Lights, including power, sliders, linking, menus, discovery, and all sheets. Windows UI write actions still need exercise.
# Tooltips, macOS menu icon, and automatic discovery

Assisted-by: OpenCode · DeepSeek V4.1 Flash <opencode-opencodego-deepseekv41flash@local>

Provenance: [1795737406059-tooltips-menu-icon-discovery.prompts.md](1795737406059-tooltips-menu-icon-discovery.prompts.md)

**Status:** implementation complete · 2026-11-27

This delivery removes the discovery sheet, makes discovery automatic while no lights are known, tightens the WiFi and hardware tooltips, and gives the macOS menu bar the full-colour app icon with a monochrome option.

## Goal

- Show `SSID · band · RSSI (quality) · IP address` in the WiFi tooltip on every platform, without an `Address:` label.
- Show `firmware (build) · serial number` in the hardware tooltip on every platform.
- Default the macOS menu-bar icon to the app icon; add **Monochrome Icon** to the app menu to restore the lightbulb template icon.
- Remove the discovery sheet on macOS, Windows, and Linux.
- Keep known lights in place and adopt a changed address silently.
- Add new lights at the bottom of the list, sorted by name.
- Show only **Remove** in the card menu of an offline light.
- Scan automatically only while no lights are known; a manual **Scan for New Lights** repeats for 120 seconds and can be stopped early.
- Show the refresh indicator during each scan and make the scan button green while the repeating scan window is active.
- Keep menu order as Refresh, Scan for New Lights, All On, All Off, … on every platform.

## Answer to the cadence question

Before this change, new devices were scanned for only when the user explicitly opened the discovery sheet or pressed a scan button. Refresh polling never browsed mDNS, so a new light could sit unseen for as long as the app ran.

The final cadence does not need a user-facing setting:

- With no lights, scans repeat automatically, with a 2-second cooldown after each 3-second browse.
- With lights, discovery does not run automatically; it only runs after **Scan for New Lights**.
- A 120-second repeating window covers a light that is still booting or reconnecting.
- Clicking the green scan button again lets the current scan finish and stops further repeats.
- Scan failures are surfaced only when the app has no lights or during a manual-scan window, so a blocked mDNS path does not put a permanent error banner over a working list.

A browse currently spends the full 3-second timeout listening, even when lights answer immediately. A 5-second gap would therefore produce an 8-second cycle. A 2-second cooldown keeps start-to-start scans near the normal 5-second refresh cadence without hammering the network.

The cadence is constants in `elopli-session`; there is no configuration surface.

## Implementation

### Shared session

- `LightDevice::wifi_tooltip` and `LightDevice::hardware_tooltip` own the exact tooltip text.
- `SessionSnapshot` and the FFI snapshot drop `discovered` and `discovery_rows`; `FfiSessionDevice` gains `wifi_tooltip` and `hardware_tooltip`, and its manual `Debug` implementation redacts the hardware tooltip.
- `Session::finish_scan` reconciles discovery: known addresses are updated in place, new devices are resolved, sorted by name, appended, and saved once.
- Known lights that changed address but no longer match by host or name are matched through the display name when that name is not already present.
- `Session::scan_due`, `start_scan_window`, `stop_scan_window`, and `expire_scan_window` own the cadence and the green stop state.
- `Config::remove` and `Session::remove_device` persist removal; `rebuild_devices` prunes link groups.
- Discovery errors are reported only when the dictionary is empty or a manual scan is active.

### macOS

- `MenuBarExtra` uses a custom label: the app icon by default, the `lightbulb` symbol when `ElopliMonochromeIcon` is set.
- The gear menu includes **Monochrome Icon** above Launch at Login.
- The discovery sheet and its row view are gone. The scan button sends the session command.
- An offline card's menu contains only **Remove**.
- The subtitle carries the hardware tooltip; the WiFi popover uses the shared WiFi tooltip.

### Windows

- The discovery sheet, hit targets, row renderer, and scan-again control are gone.
- The tray menu and header use **Scan for New Lights** in the order Refresh, Scan for New Lights, All On, All Off.
- The refresh icon shows the normal refreshing state during scans; the scan icon is green while the manual window is active.
- An offline card's menu contains only **Remove**.
- The model and WiFi popovers use the shared tooltip strings.

### Linux

- The discovery sheet and its content are gone; the scan button and tray item send `Command::Scan`.
- The tray menu and header use **Scan for New Lights** in the order Refresh, Scan for New Lights, All On, All Off.
- The refresh icon shows the normal refreshing state during scans; the scan icon is green while the manual window is active.
- An offline card's menu contains only **Remove**.
- The subtitle and WiFi button use the shared tooltip strings.
- The discovery screenshot and its screenshot-hook value are removed.

## Verification

- `cargo fmt --all -- --check`
- `cargo test -p elopli-core -p elopli-session -p elopli-ffi -p elopli --locked`
- `cargo clippy -p elopli-core -p elopli-session -p elopli-ffi -p elopli --all-targets --locked -- -D warnings`
- `cargo clippy --target x86_64-pc-windows-gnu -p elopli-app --features windows --all-targets --locked -- -D warnings`
- `DEVELOPMENT_TEAM=A5NWEAQ684 ./scripts/build-macos.sh`
- `Elopli.app/Contents/MacOS/Elopli --smoke-test` with a temporary `HOME`, so the real registry was not touched.
- The signed build replaces `/Users/balupton/Applications/Elopli.app` and the running app was relaunched for review.

The Linux app could not be compiled on this macOS host because GTK cross-compilation needs a Linux sysroot. Its changes follow the existing GTK4 patterns and are covered by the Linux CI job.

# automate.md

Local application of the bevry-vibes skills [automate.md](https://github.com/bevry-vibes/skills/blob/main/automate.md) — see the upstream [local tweaks pattern](https://github.com/bevry-vibes/skills#local-tweaks-pattern).

## this project's tweaks

- Development-time automation may use the OpenCode desktop harness grant. That is a development exception. Never grant Terminal or Ghostty.
- For shipped automation, build a task-specific helper app per the remote guide and grant only that app.
- The audible cue rule and the general window, capture, drag, activation, and pixel rules are in the upstream guide.
- The old terminal `osascript` frontmost and window checks were pruned. They needed an Automation grant. Use the helper's Accessibility and `NSWorkspace` APIs for shipped automation.
- The old fixed drag coordinates were tied to one display layout and were pruned. Use the live window bounds and the upstream drag recipe.

## project-specific workflow

### PATH after a harness restart

The OpenCode desktop app does not inherit a login shell's PATH. Add these before building or using Homebrew tools:

```sh
export PATH="$HOME/.cargo/bin:/opt/homebrew/bin:$PATH"
./scripts/build-macos.sh
```

Without this, `cargo`, `xcodegen`, and `cliclick` report "command not found".

### Elopli windows

`CGWindowListCopyWindowInfo` is the reliable way to find the SwiftUI `WindowGroup` and `MenuBarExtra` windows. Do not pass `.optionOnScreenOnly`. It misses the menu-bar panel (layer 101) and floating drag windows. Filter by owner `"Elopli"`.

```sh
xcrun swift -e 'import CoreGraphics
let list = CGWindowListCopyWindowInfo([.excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
for w in list {
  if let owner = w[kCGWindowOwnerName as String] as? String, owner == "Elopli",
     let id = w[kCGWindowNumber as String] as? Int,
     let b = w[kCGWindowBounds as String] as? [String: CGFloat] {
    print("\(id) \(Int(b["Width"] ?? 0))x\(Int(b["Height"] ?? 0)) at \(Int(b["X"] ?? 0)),\(Int(b["Y"] ?? 0)) layer \(w[kCGWindowLayer as String] ?? 0)")
  }
}'
```

`kCGWindowBounds` uses a top-left origin. AppKit uses a bottom-left origin. The upstream guide records the conversion.

An `LSUIElement` menu-bar app may not become frontmost via `tell application "Elopli" to activate`. Click the window title bar once before a drag, and check the frontmost app. The upstream guide records the general rule.

### persisted window frames

The lab windows store frames in `UserDefaults`:

```sh
defaults read com.bevry.elopli elopli.lab.frame.elopli-glass-controls
defaults write com.bevry.elopli elopli.lab.frame.elopli-glass-controls -string '{{100, 200}, {1240, 450}}'
```

If a window comes back off-screen after a display change, reset its frame and relaunch.

### reading a screen recording

The Homebrew `ffmpeg` on this machine is broken (missing `libdvdnav`). Extract frames with Swift and AVFoundation. Resolve the exact path with Python `glob` because screenshot file names contain a narrow no-break space before `am`/`pm`:

```sh
REC=$(python3 -c "import glob; print(glob.glob('/Users/<user>/Desktop/Screen Recording ...*pm.mov')[0])")
```

Use `AVAssetImageGenerator` with `appliesPreferredTrackTransform = true`, then write the `CGImage` to PNG with `NSBitmapImageRep`.

### debug flags

`--glass-lab` opens the controls and mirror windows at launch. Other diagnostic flags (`--lab-group-effect`, `--lab-neutral-glass`, `--lab-save`, `--lab-dark`) are in `ElopliApp.swift` / `GlassLabView.swift`. Remove temporary flags before committing.

### pixel checks

The upstream guide records `NSBitmapImageRep.colorAt(x:y:)`, the Y flip, and the Retina scale. The lab screenshots use the same method.

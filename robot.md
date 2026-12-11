# macOS automation from the harness

This project's development harness is **OpenCode desktop**. For development-time automation, grant Accessibility / Apple-event permission to OpenCode desktop, never to Terminal or Ghostty. For shipped automation, build a task-specific helper app per [automate.md](./automate.md) and grant only that app. The harness grant covers `osascript` (System Events) and `cliclick` launched from the shell.

Before any automation that moves the pointer, types, captures the screen, or relaunches an app, give a three-beat notice: one beep, one second, another beep, one second, a third beep, then start. When it finishes, play two beeps — the normal beep followed by the success beep.

```sh
afplay /System/Library/Sounds/Glass.aiff && sleep 1 \
  && afplay /System/Library/Sounds/Glass.aiff && sleep 1 \
  && afplay /System/Library/Sounds/Glass.aiff
# ... automation ...
afplay /System/Library/Sounds/Glass.aiff && afplay /System/Library/Sounds/Ping.aiff
```

## PATH after a harness restart

The desktop app does not inherit a login shell's PATH. Add these before building or using Homebrew tools:

```sh
export PATH="$HOME/.cargo/bin:/opt/homebrew/bin:$PATH"
./scripts/build-macos.sh
```

Without this, `cargo`, `xcodegen` and `cliclick` are reported as "command not found".

## Finding windows

`CGWindowListCopyWindowInfo` is the reliable way to find SwiftUI `WindowGroup` and `MenuBarExtra` windows. Do **not** pass `.optionOnScreenOnly` — that misses the menu-bar panel (layer 101) and floating drag windows.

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

`kCGWindowBounds` uses a **top-left** origin. `NSWindow.setFrameOrigin` uses App Kit's **bottom-left** origin — convert through the content view (`content.convert(point, to: nil)` then `window.convertPoint(toScreen:)`).

## Capturing screens and windows

```sh
screencapture -x /path/to/full.png                 # full screen
screencapture -x -l <windowID> /path/to/window.png  # one window by CGWindowID
```

Retina captures are 2x the window's point size. The main screen is 2560x1440 points; a full-window PNG is 5120x2880 pixels.

## Pointer and keyboard automation

Use `cliclick` by absolute path. Its `-w <ms>` inserts a wait between events; always give SwiftUI a few hundred milliseconds per step.

```sh
/opt/homebrew/bin/cliclick -m verbose -w 150 \
  m:582,259 dd:582,259 dm:640,300 dm:720,360 dm:920,480
/opt/homebrew/bin/cliclick du:920,480
```

Commands: `m:x,y` move, `c:x,y` click, `dd:x,y` drag down, `dm:x,y` drag move, `du:x,y` drag up, `kp:key` press key. The installed version does **not** accept a `wait:<ms>` command — split the release into a separate invocation instead.

Gotchas learned the hard way:

- Synthetic `CGEvent` posts do not reliably start SwiftUI's native `.onDrag` — `cliclick` with proper accessibility does.
- An LSUIElement menu-bar app may not become frontmost via `tell application "Elopli" to activate`. Click the window once (e.g. its title bar) before dragging, and verify with System Events.
- Check permission/frontmost with:
  ```sh
  osascript -e 'tell application "System Events" to get name of first process whose frontmost is true'
  osascript -e 'tell application "System Events" to tell process "Elopli" to get name of every window'
  ```
  Failures are `-1743` (no Apple-event authorisation) or `-1728` (no assistive access).

## Persisted window frames

The lab windows store frames in `UserDefaults`:

```sh
defaults read com.bevry.elopli elopli.lab.frame.elopli-glass-controls
defaults write com.bevry.elopli elopli.lab.frame.elopli-glass-controls -string '{{100, 200}, {1240, 450}}'
```

If a window comes back off-screen after a display change, reset its frame and relaunch.

## Reading a screen recording

The Homebrew `ffmpeg` here is broken (missing `libdvdnav`). Extract frames with Swift + AVFoundation, and resolve the exact path with Python `glob` because screenshot filenames contain a narrow no-break space before `am`/`pm`:

```sh
REC=$(python3 -c "import glob; print(glob.glob('/Users/<user>/Desktop/Screen Recording ...*pm.mov')[0])")
```

Then use `AVAssetImageGenerator` with `appliesPreferredTrackTransform = true` and write `CGImage`s to PNG with `NSBitmapImageRep`.

## Inspecting pixel colours

Swift with `NSBitmapImageRep.colorAt(x:y:)` works when Pillow is unavailable. Remember to flip Y (`rep.pixelsHigh - 1 - y`) and multiply point coordinates by the retina scale.

## Debug flags in this project

`--glass-lab` opens the controls and mirror windows at launch. Other diagnostic flags used during the spike (`--lab-group-effect`, `--lab-neutral-glass`, `--lab-save`, `--lab-dark`) are in `ElopliApp.swift` / `GlassLabView.swift`. Remove temporary flags before committing.

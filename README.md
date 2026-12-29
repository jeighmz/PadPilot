# PadPilot

Control your Mac with a PS5 DualSense controller. Move the pointer with the left stick or touchpad, scroll with the right stick, and assign buttons to mouse clicks, keyboard shortcuts, apps, or websites.

## Build and launch

You’ll need an Apple silicon Mac running macOS 14 or later and Apple’s Command Line Tools. If the tools are missing, run `xcode-select --install` and finish the installer first.

```sh
git clone https://github.com/jeighmz/ps5.git
cd ps5
./build.sh
open PadPilot.app
```

The script compiles the Swift sources and signs the app locally. If you use a different macOS SDK, set `SDKROOT` to an SDK compatible with your Swift compiler.

## Connect your controller

1. Plug in the DualSense over USB, or hold **Create + PS** until the lights flash and select the controller in **System Settings → Bluetooth**.
2. In PadPilot, click **Open Accessibility** and allow PadPilot under **Privacy & Security → Accessibility**. This lets the app move the pointer and send clicks and keystrokes.
3. Check that PadPilot shows **DualSense connected** and **Enabled**. Press a button to see it light up in the controller diagram.

Use **Pause** in the menu bar before playing a game. Choose **Resume** to restore desktop controls.

## Default controls

| DualSense input | Mac action |
| --- | --- |
| Left stick or touchpad swipe | Move the pointer |
| Right stick | Scroll |
| Cross (✕) or R2 | Left click |
| Circle (○) or L2 | Right click |
| Touchpad click | Middle click |
| Square (□) | Space |
| Triangle (△) | Escape |
| L1 / R1 | `⌘[` / `⌘]` (back / forward in browsers) |
| D-pad | Arrow keys |
| L3, R3, Options, Create | Unassigned |

To drag, hold R2, move the pointer with the left stick, then release R2.

## Customize PadPilot

Click a button in the diagram or under **Button shortcuts**. For example, select **Options**, choose **Record keyboard shortcut**, press **⌘ T**, and click **Save**. In a browser, pressing Options now opens a new tab. PadPilot pauses controller output while you edit.

Under **Motion controls**, you can swap sticks, reverse scrolling, adjust speeds, or turn off touchpad tracking. If the pointer drifts while the stick is centered, increase **Dead zone**.

PadPilot saves settings locally. **Use default** restores one button after you save. **Reset all** restores every shortcut and motion setting.

## Run the tests

From the repository root, compile the core controls and test runner together.

```sh
tmp=$(mktemp -d)
swiftc -sdk /Library/Developer/CommandLineTools/SDKs/MacOSX.sdk \
  -module-cache-path "$tmp/modules" Sources/Core.swift Tests/main.swift -o "$tmp/padpilot-tests"
"$tmp/padpilot-tests"
```

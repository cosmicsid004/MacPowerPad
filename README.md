<div align="center">

<!-- 📷 IMAGE: banner or app icon (1280×400 or 256×256) -->
<img src="docs/images/banner.png" alt="TouchPad Power" width="640">

# MacPowerPad

Turn your MacBook trackpad into a gesture control surface.
Scribble letters to launch apps, hold to open an action wheel for Finder items, and slide the edges for volume and brightness.

![macOS](https://img.shields.io/badge/macOS-14%2B-lightgrey) ![Swift](https://img.shields.io/badge/Swift-SwiftUI-orange)

</div>

<!-- 🎬 IMAGE/GIF: short demo of all gestures (≤10 s) -->
<!-- <p align="center"><img src="docs/images/demo.gif" alt="Demo" width="640"></p> -->

## Features

- ✍️ **Scribble Pad** – draw a letter to open the app assigned to it
- 🎡 **Action Wheel** – hold on a Finder item to open it with an app, AirDrop it, or compress it
- 🔊 **Edge controls** – slide up/down the right edge for volume, left edge for brightness
- 🪟 **Liquid Glass UI** – native on macOS 26, material fallback on earlier versions

## Gestures

| Gesture | Action |
|---|---|
| Twist two fingers | Toggle the Scribble Pad |
| Draw a letter | Launch the assigned app |
| Three-finger tap / **Esc** | Close the Scribble Pad |
| Hold one finger or Force Click (Finder item selected) | Open the Action Wheel |
| Slide toward an action, then lift | Run it |
| Slide along right / left edge | Volume / Brightness |

<!-- 📷 IMAGE: Scribble Pad with a letter matched -->
<div align="center" style="display: flex; justify-content: center; align-items: center; gap: 20px;">
  <img src="docs/images/scribblepad.png" alt="Scribble Pad" width="160">
  <img src="docs/images/actionwheel.png" alt="Action Wheel" width="160">
  <img src="docs/images/hud.png" alt="HUD" width="160">
</div>

## Install

1. Download the latest release and drag **TouchPad Power.app** to `/Applications`.
2. Open it and allow the permissions below.

## Permissions

| Permission | Why |
|---|---|
| Input Monitoring | Detect trackpad and mouse events |
| Accessibility | Handle gestures without passing them to other apps |
| Automation → Finder | Read the selected Finder item |

<!-- 📷 IMAGE: System Settings → Privacy & Security with the app enabled -->
<!-- <p align="center"><img src="docs/images/privacy-settings.png" alt="Privacy settings" width="560"></p> -->

If no prompt appears, add the app manually under **System Settings → Privacy & Security → Accessibility / Input Monitoring** (**+** button), then relaunch it.

## Settings

Open **Settings…** (⌘,) from the menu bar icon.

- **Scribble** – assign an app to each letter A–Z
- **Action Wheel** – add apps or built-ins, drag to reorder, reset to defaults

<!-- 📷 IMAGE: Settings window -->
<!-- <p align="center"><img src="docs/images/settings.png" alt="Settings" width="480"></p> -->

## Troubleshooting

- **Gestures do nothing** – check Input Monitoring and Accessibility are on, then relaunch.
- **Wheel says “Select an item in Finder”** – Finder must be frontmost with an item selected, and Automation → Finder must be allowed.
- **Permission stuck** – toggle it off/on, or remove the app with **−** and add it again.

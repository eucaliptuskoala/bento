# Bento

One quiet menu bar app for focus, sleep and USB.

![Bento panel](docs/panel-light.png)

Bento merges three small utilities into a single 360×560 panel:

- **Focus** — a deadline-based Pomodoro with a scrubbable tick strip, presets and cycle dots.
- **Awake** — a real `IOPMAssertion` that keeps the Mac awake, manually or for the duration of a focus session.
- **Devices** — live IOKit USB enumeration with hubs, speeds, serial numbers and port details.

The visual language is paper and ink: warm neutrals, hairline rules, ultralight timer digits and one persimmon accent.

## Requirements

- macOS 14 Sonoma or newer
- Xcode 15+ **or** Command Line Tools
- No Apple Developer account and no paid signing identity

If Xcode is installed, accept its license once:

```sh
sudo xcodebuild -license accept
```

## Build and run

```sh
swift build
bash scripts/build-app.sh
open build/Bento.app
```

`build-app.sh` assembles the `.app` bundle (required for `LSUIElement`), copies the icon and signs ad-hoc. On Apple Silicon it produces a universal `arm64 + x86_64` binary. The bundle ID is `com.eucaliptuskoala.bento`.

## Using it

- Click the bento mark in the menu bar to open the panel.
- `⌃⌥Space` starts or pauses the focus timer from anywhere.
- While a focus session runs, the menu bar shows a black capsule with the remaining time.
  When it ends, Bento plays a soft chime and opens the panel for the break. It also tries to
  post a system notification; macOS may deny notification permission to ad-hoc builds.
- Starting a focus session automatically holds a sleep assertion. The AWAKE section shows
  `Focus session` while that is the reason the Mac stays awake.
- Manual awake durations (`15m`, `30m`, `1h`, `∞`) are independent of the focus timer.

## Preview without launching

```sh
swift build
.build/debug/Bento --render-panel build/preview
```

Writes 2× PNGs for the light, dark and empty states plus the menu bar pill and icon.
The app icon can be regenerated with `bash scripts/make-icon.sh`.

## Self-test and diagnostics

```sh
.build/debug/Bento --self-test      # popover, timer, pause/reset, assertion, hotkey, pill
.build/debug/Bento --usb-dump       # print the live USB tree
.build/debug/Bento --hold-awake 30  # hold an assertion, then release
```

Check the assertion externally with `pmset -g assertions | grep -i bento`.

Set `BENTO_DEMO_USB=1` to launch with mock devices (useful when no hardware is plugged in)
and `BENTO_SHOW_PANEL_ON_LAUNCH=1` (or pass `--show-panel`) to open the panel on launch.

## Send it to a friend

```sh
bash scripts/package.sh
```

This builds a release bundle and zips `build/dist/Bento-0.1.0.zip`. Send that file.
Because the app is ad-hoc signed and not notarized, the first launch is blocked by
Gatekeeper. On macOS 15+ right-click → Open no longer bypasses this; the friend must:

1. Try to open Bento once.
2. Open **System Settings → Privacy & Security**.
3. Click **Open Anyway** next to Bento and confirm.

Alternatively, if they are comfortable with Terminal:

```sh
xattr -dr com.apple.quarantine /Applications/Bento.app
open /Applications/Bento.app
```

## Status

- Focus, sleep assertion, hotkey, chime, auto-show, menu bar capsule — working.
- System notifications are wired, but macOS may deny the permission for an ad-hoc signed build;
  the chime and auto-opened panel always work.
- USB enumeration, hub tree and details — implemented; verified structurally, needs a real
  device plugged in for an end-to-end check on this Mac.
- USB eject, connection history, settings, launch at login and closed-lid sleep are not in v1.

## Roadmap

0. Skeleton, status item, popover. ✅
1. Design system, panel on mock data. ✅
2. Sounds, notifications, menu bar capsule, auto-show. ✅
3. IOPMAssertion, focus integration. ✅
4. IOKit USB enumeration, live updates, details. ✅
5. Settings, launch at login, USB eject/history, packaging. 🚧

<p align="center">
  <img src="docs/icon.png" width="128" alt="Bento app icon">
</p>

# Bento

[![CI](https://github.com/eucaliptuskoala/bento/actions/workflows/ci.yml/badge.svg)](https://github.com/eucaliptuskoala/bento/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/eucaliptuskoala/bento?label=release)](https://github.com/eucaliptuskoala/bento/releases/latest)

One quiet menu bar app for focus, sleep, USB and color.

![Bento panel](docs/panel-light.png)

Bento merges four small utilities into a single compact panel:

- **Focus** — a deadline-based Pomodoro with a scrubbable 1–120 minute tick strip,
  configurable presets and cycle dots.
- **Awake** — a real `IOPMAssertion` that keeps the Mac awake, manually or for the duration of a focus session.
- **Devices** — live IOKit USB enumeration with hubs, speeds, serial numbers and port details.
- **Color** — a screen color picker with the system loupe, HEX/RGB/HSL output and the last
  eight colors kept between launches.

The panel starts at 344×392 when no USB devices are connected, grows with the device list
up to 344×518 and then scrolls. The default visual language is paper and ink: warm neutrals,
hairline rules, ultralight timer digits and one persimmon accent. An optional macOS
appearance drops the paper and lets the popover's Liquid Glass surface show through, while
keeping Bento's own controls and layout.

## Requirements

- macOS 14 Sonoma or newer
- Xcode 15+ **or** Command Line Tools
- No Apple Developer account and no paid signing identity

If Xcode is installed, accept its license once:

```sh
sudo xcodebuild -license accept
```

## Download

Download the latest `Bento-x.y.z.dmg` from
[Releases](https://github.com/eucaliptuskoala/bento/releases/latest), open it and drag
Bento into Applications. The app is ad-hoc signed and not notarized, so the first launch
needs the Gatekeeper step described below.

Starting with 0.6.0, Bento checks for updates once a day and offers
**Check for Updates…** in the right-click menu. Updates are signed with an EdDSA key and
installed by [Sparkle](https://sparkle-project.org). If you are still on 0.5.0, install
0.6.0 manually once; every later version can update itself.

## Build and run

```sh
swift build
bash scripts/build-app.sh
open build/Bento.app
```

`build-app.sh` assembles the `.app` bundle (required for `LSUIElement`), copies the icon and signs ad-hoc. On Apple Silicon it produces a universal `arm64 + x86_64` binary. The bundle ID is `com.eucaliptuskoala.bento`.

## Tests

```sh
swift test
```

The `BentoTests` target covers the pure business logic in `BentoCore`: timer phases and
formatting, awake deadlines and assertions, settings persistence and preset clamping, panel
height calculations, USB summaries, the tick-strip scale, color parsing/formatting and the
persisted color history. The suite also checks that `Resources/Info.plist` has the Sparkle
feed URL and a valid EdDSA public key. These tests are headless and do not touch IOKit,
`UserDefaults.standard` or the GUI.

GitHub Actions runs `swift test`, builds the universal app, runs the GUI self-test and
uploads the app and rendered previews on every push and pull request.

## Using it

- Click the bento mark in the menu bar to open the panel.
- `⌃⌥Space` starts or pauses the focus timer from anywhere.
- The focus timer runs from 1 to 120 minutes. Scrub the tick strip or pick one of the
  three presets. Presets default to 5/10/15 minutes. In settings, pick a preset slot and
  scrub the single tick strip below to change it; a new session still starts at
  25 minutes. During a session the `⋯` menu offers skip phase and reset cycles.
- While a focus session runs, the menu bar shows a capsule with the remaining time.
  When it ends, Bento plays the selected chime and opens the panel for the break. It also
  tries to post a system notification; macOS may deny notification permission to ad-hoc builds.
- Starting a focus session automatically holds a sleep assertion. The AWAKE section shows
  `Focus session` while that is the reason the Mac stays awake.
- Manual awake durations (`15m`, `30m`, `1h`, `∞`) are independent of the focus timer.
- Right-click the menu bar icon → **Check for Updates…** to look for a new release
  immediately. Bento also checks once a day in the background.
- Click the gear in the panel footer (or right-click the menu bar icon → Settings…) to
  open settings; the power icon quits. Settings replace the panel inside the same popover
  with a `back` link. Choose the macOS, System, Light or Dark appearance, edit the three
  focus presets and pick the completion sound. `macOS` uses the native popover glass and
  system colors but keeps Bento's controls; `System` keeps the paper theme while following
  the system light/dark scheme. Sound choices are the built-in macOS sounds; Glass is the
  default.
- Click the eyedropper in the footer (or right-click the menu bar icon → Pick Color…) to
  open the COLOR pane. Use the system loupe to sample any pixel; the color is copied as
  `#RRGGBB` and added to the eight recent slots. Click a recent color to reuse and copy it,
  click the RGB or HSL row to copy that format, or type a HEX value and press Return.
- `⌃⌥C` samples a color from anywhere without opening the panel. The HEX value is copied
  automatically and a small non-activating toast confirms it below the menu bar.
- The panel closes when you switch Spaces and stays attached to the menu bar icon when the
  icon changes between the bento mark and the timer capsule.

![Bento color picker](docs/color-light.png)

## Preview without launching

```sh
swift build
.build/debug/Bento --render-panel build/preview
```

Writes 2× PNGs for the light, dark, empty and native panel states, the settings and color
panes, the menu bar pill and icon. The app icon can be regenerated with
`bash scripts/make-icon.sh`.

## Self-test and diagnostics

```sh
.build/debug/Bento --self-test      # popover, sizing, timer, settings, color, hotkey, pill
.build/debug/Bento --usb-dump       # print the live USB tree
.build/debug/Bento --hold-awake 30  # hold an assertion, then release
```

The self-test is the GUI-level complement to the unit tests. It covers the 1–120 minute
clamp, settings persistence, live appearance switching (including the native glass theme),
the settings and color panes, popover geometry across pane changes, adaptive panel height,
the actual popover window resize, the color toast and the global hotkey registrations.

Check the assertion externally with `pmset -g assertions | grep -i bento`.

Set `BENTO_DEMO_USB=1` to launch with mock devices (useful when no hardware is plugged in)
and `BENTO_SHOW_PANEL_ON_LAUNCH=1` (or pass `--show-panel`) to open the panel on launch.

## Package a release

```sh
bash scripts/package.sh
```

This builds a universal release bundle and writes both
`build/dist/Bento-0.6.0.zip` and `build/dist/Bento-0.6.0.dmg`. The DMG contains Bento
and an Applications shortcut for drag-to-install.

Pushing a tag like `v0.6.0` runs the release workflow: it checks that the tag matches
`Info.plist`, runs the unit tests and GUI self-test, rebuilds both artifacts, generates
a signed `appcast.xml`, writes `SHA256SUMS.txt` and publishes a GitHub Release. The
workflow uses ad-hoc signing; see the Gatekeeper note below.

The appcast is generated by `scripts/make-appcast.sh` with the private EdDSA key from the
`SPARKLE_PRIVATE_KEY` GitHub secret. The matching public key lives in
`Resources/Info.plist` as `SUPublicEDKey`. The feed is served from
`https://github.com/eucaliptuskoala/bento/releases/latest/download/appcast.xml`, so no
separate hosting is needed. To test the appcast locally, export the private key from the
Keychain with Sparkle's `generate_keys -x`, set `SPARKLE_PRIVATE_KEY`, and run the script
after `scripts/package.sh`.

Because the app is ad-hoc signed and not notarized, the first launch is blocked by
Gatekeeper. On macOS 15+ right-click → Open no longer bypasses this; the user must:

1. Try to open Bento once.
2. Open **System Settings → Privacy & Security**.
3. Click **Open Anyway** next to Bento and confirm.

Alternatively, if they are comfortable with Terminal:

```sh
xattr -dr com.apple.quarantine /Applications/Bento.app
open /Applications/Bento.app
```

## Status

- Focus (1–120 min, presets, scrub, pause/reset/skip), sleep assertion, hotkey, chime,
  auto-show and the menu bar capsule — working.
- Color picker with the system loupe, HEX/RGB/HSL output, eight persisted recent colors,
  `⌃⌥C` from anywhere, automatic HEX copy and the confirmation toast — working.
- Settings pane inside the popover (macOS/System/Light/Dark appearance, preset slots,
  completion sound) — working and persisted in `UserDefaults`.
- Adaptive panel height, compact USB empty state, Space-change dismissal and status icon
  anchoring — working.
- System notifications are wired, but macOS may deny the permission for an ad-hoc signed build;
  the chime and auto-opened panel always work.
- USB enumeration, hub tree and details — implemented; verified structurally, needs a real
  device plugged in for an end-to-end check on this Mac.
- Unit tests, GitHub Actions CI and tagged releases with a DMG, zip and checksums — working.
- Automatic updates through Sparkle 2 with an EdDSA-signed appcast — working.
- Launch at login, USB eject/history, break-length setting and closed-lid sleep are not in v0.6.0.

## Roadmap

0. Skeleton, status item, popover. ✅
1. Design system, panel on mock data. ✅
2. Sounds, notifications, menu bar capsule, auto-show. ✅
3. IOPMAssertion, focus integration. ✅
4. IOKit USB enumeration, live updates, details. ✅
5. Settings, adaptive panel, compact empty state, popover fixes. ✅
6. Settings pane, preset slots. ✅
7. Liquid Glass native theme with Bento controls, icon footer. ✅
8. BentoCore unit tests, CI, DMG releases. ✅
9. Screen color picker, global hotkey, color history. ✅
10. Sparkle 2 updates with a signed appcast. ✅
11. Launch at login, USB eject/history. ⏳

## License

Bento is free software under the [GNU General Public License v3.0](LICENSE).
You can use, study, change and share it. If you distribute a modified version,
it must stay under the GPL and include its source code.

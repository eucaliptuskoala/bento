<p align="center">
  <img src="docs/icon.png" width="128" alt="Bento app icon">
</p>

# Bento

[![CI](https://github.com/eucaliptuskoala/bento/actions/workflows/ci.yml/badge.svg)](https://github.com/eucaliptuskoala/bento/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/eucaliptuskoala/bento?label=release)](https://github.com/eucaliptuskoala/bento/releases/latest)

One quiet menu bar app for focus, sleep, USB and color.

<p align="center">
  <img src="docs/panel-light.png" width="320" alt="Bento panel in light mode">
</p>

Bento merges four small utilities into a single compact panel:

- **Focus** — a deadline-based Pomodoro with a scrubbable 1–120 minute tick strip,
  configurable presets, short and long breaks, auto-start and an extend control.
- **Awake** — a real `IOPMAssertion` that keeps the Mac awake, manually, until a chosen
  time, or for the duration of a focus session.
- **Devices** — live IOKit USB enumeration with hubs, speeds, serial numbers and port
  details, plus safe eject for USB storage and connect/disconnect notifications.
- **Color** — a screen color picker with five copy formats, a named palette library,
  swatch export, color harmonies and a WCAG text-contrast checker.

On first launch a short, non-blocking setup window lets you choose which modules appear,
shows the current shortcuts and asks for notification permission with context. Modules
and global shortcuts can be changed later in Settings, and Reset Bento returns the app
to a clean first-run state.

The panel starts at 312×368 when no USB devices are connected, grows with the device list
up to 312×494, adds 56 points for an in-panel notice and then scrolls. The default visual
language is Paper: warm neutrals, hairline rules, ultralight timer digits and one
persimmon accent. Six more curated presets — Ember, Catppuccin, Everforest, Solarized,
Tokyo Night and Nord — recolor the panel, settings, COLOR, setup and About in
light and dark while keeping the same flat controls and layout. An optional macOS style
drops the paper and lets the popover's Liquid Glass surface show through untouched, with a
**glass darkening** slider that dims it from clear to dark; presets apply only to the
Bento style. The Bento style can follow the system light/dark setting or be forced to
light or dark, while the macOS style always follows macOS like the menu bar.

## Screens

<p align="center">
  <img src="docs/settings-overview.png" width="300" alt="Settings overview with drill-in pages">
  <img src="docs/settings-appearance.png" width="300" alt="Settings appearance page with theme presets">
</p>
<p align="center"><sub>Settings — overview and appearance presets</sub></p>

<p align="center">
  <img src="docs/settings-focus.png" width="300" alt="Settings focus presets and breaks page">
  <img src="docs/settings-system.png" width="300" alt="Settings system page">
</p>
<p align="center"><sub>Settings — focus and breaks, system</sub></p>

<p align="center">
  <img src="docs/settings-native.png" width="300" alt="Settings in the macOS glass style">
  <img src="docs/presets-light.png" width="420" alt="Seven Bento theme presets in light and dark">
</p>
<p align="center"><sub>The macOS glass style and the seven theme presets</sub></p>

<p align="center">
  <img src="docs/color-light.png" width="218" alt="Color pick tab with copy formats and triadic harmony">
  <img src="docs/color-palette.png" width="218" alt="Color palette tab with named pins and recent swatches">
  <img src="docs/color-contrast.png" width="218" alt="Color contrast tab with text samples and WCAG results">
</p>
<p align="center"><sub>COLOR: pick, palette and contrast</sub></p>

<p align="center">
  <img src="docs/panel-dark.png" width="300" alt="Bento panel in dark mode">
  <img src="docs/panel-notice.png" width="300" alt="Bento panel with a fallback USB notice">
</p>
<p align="center"><sub>The dark panel and a fallback notice when macOS notifications are off</sub></p>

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
installed by [Sparkle](https://sparkle-project.org). If you are on 0.5.0 or earlier,
install the latest release manually once. The Updates section in
**Settings → System** lets you turn automatic checks on or off, run a check immediately and
see the last check time. Starting with 0.7.0, Bento can also launch at login.

## Language

Bento ships in English and Russian. By default it follows the system language, including
the per-app language in **System Settings → General → Language & Region → Applications**.
You can also pick **System**, **English** or **Русский** in **Settings → System → Language**;
Bento offers to relaunch, because macOS resolves the interface language at launch. Dates,
numbers and plurals follow the selected interface language, not the region.

## Theme presets

The **Bento** style uses a token-based palette (`paper`, `card`, `ink`, `secondary`,
`hairline`, `selection`, `accent`, `success`) and ships with seven presets, each with
light and dark colors and a mini preview in **Settings → Appearance**:

| Preset | Colors | Attribution |
| --- | --- | --- |
| Paper | light/dark | Original Bento palette; the default, preserving the paper-and-ink identity |
| Ember | light/dark | Original Bento palette |
| Catppuccin | light/dark | Catppuccin contributors, [MIT License](https://github.com/catppuccin/catppuccin) |
| Everforest | light/dark | sainnhe, [MIT License](https://github.com/sainnhe/everforest) |
| Solarized | light/dark | Ethan Schoonover, [MIT License](https://github.com/altercation/solarized) |
| Tokyo Night | light/dark | enkia, [MIT License](https://github.com/tokyo-night/tokyo-night-vscode-theme) |
| Nord | light/dark | Arctic Ice Studio, [MIT License](https://github.com/nordtheme/nord) |

The borrowed presets are Bento's own sRGB palettes inspired by the upstream themes, not
copies of their theme files; their names and attribution follow the upstream projects, and
the same credits and links appear in **About Bento**. Every palette is checked for contrast
in light and dark: `ink` on `paper`, `card` and `selection` stays at or above 7:1, while
`secondary`, `accent` and `success` on `paper` and `card` stay at or above 4:1. Native macOS
style ignores presets and only offers the glass darkening slider. Custom themes, accent
editing and theme import are not part of 1.0.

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

The `BentoTests` target covers the pure business logic in `BentoCore`: timer phases,
long/short breaks, extend, awake deadlines and assertions, awake until, settings
persistence and clamping, panel height calculations including notices, USB summaries,
volume matching and protected volumes, connect/disconnect diffing, the tick-strip scale,
color parsing and copy formats, color-library migration and persistence, harmonies,
WCAG thresholds and CSS/ASE export. It also covers module toggles and last-module
protection, upgrade detection for pre-setup preferences, hotkey validation, conflict
detection, key-code persistence and reset, and full Reset Bento cleanup. Theme tests cover
the seven presets, the Paper palette snapshot, contrast floors in light and dark, and
attribution for borrowed presets. Localization tests keep the English and Russian catalogs
in sync, check format specifiers and plural categories, and fail when a UI literal is
missing from a catalog. The suite also checks that `Resources/Info.plist` has the Sparkle
feed URL and a valid EdDSA public key. These tests are headless and do not touch IOKit,
`UserDefaults.standard` or the GUI.

GitHub Actions runs `swift test`, builds the universal app, runs the GUI self-test and
uploads the app and rendered previews on every push and pull request.

## Using it

- Click the bento mark in the menu bar to open the panel.
- On first launch Bento opens a short, non-blocking **Bento Setup** window. Closing it
  finishes setup; preferences from earlier releases count as already set up.
- `⌃⌥Space` (or your custom shortcut) starts or pauses the focus timer from anywhere.
- The focus timer runs from 1 to 120 minutes. Scrub the tick strip or pick one of the
  three presets. Presets default to 5/10/15 minutes. In settings, pick a preset slot and
  scrub the single tick strip below to change it; a new session still starts at
  25 minutes. During a session the `⋯` menu offers skip phase and reset cycles, and
  **extend +5** adds five minutes to a running or paused focus or break.
- When a focus session ends, Bento starts a short break automatically. Every fourth
  cycle is a long break. **Settings → Focus & Breaks** changes the short break
  (1–60 min), the long break (1–120 min), the cadence (2–8 cycles) and optionally starts
  the next focus session by itself.
- While a focus session runs, the menu bar shows a capsule with the remaining time.
  When it ends, Bento plays the selected chime and opens the panel for the break. It also
  posts a system notification. If macOS notifications are denied or unavailable, the
  message appears as a banner inside the panel or as a toast below the menu bar, and
  **Settings → System** links straight to Notification settings.
- Starting a focus session automatically holds a sleep assertion. The AWAKE section shows
  `Focus session` while that is the reason the Mac stays awake.
- Manual awake durations (`15m`, `30m`, `1h`, `∞`) are independent of the focus timer.
  **until** keeps the Mac awake until a chosen time; a time that already passed means
  tomorrow and is shown as `until tomorrow 18:00`.
- **Devices** lists every USB device with its hub tree. Storage devices with a mounted
  volume get an eject button, and **eject all** safely unmounts every external USB disk.
  Bento uses DiskArbitration without force, reports busy disks instead of forcing them,
  and never offers the boot disk, your home volume or the volume Bento runs from.
  Connect and disconnect events are grouped and posted once per polling cycle; startup
  and wake bursts are suppressed.
- Right-click the menu bar icon → **Check for Updates…** to look for a new release
  immediately. Bento also checks once a day in the background unless you turn that off in
  **Settings → System → Updates**.
- Click the gear in the panel footer (or right-click the menu bar icon → Settings…) to
  open settings; the power icon quits. Settings replace the panel inside the same popover
  and use a fixed 368 px height, matching the empty panel. They open on a compact overview
  with six drill-in pages: **Appearance** (macOS/Bento style, Bento theme, seven presets
  and the macOS glass darkening slider), **Focus & Breaks** (three preset slots, short and
  long break lengths, long-break cadence, auto-start focus and completion sound), **Modules**,
  **Shortcuts**, **System** (launch at login, show panel on launch, language, the
  notification hint and updates) and **About & Reset** (setup, version and Reset Bento).
  Each page has a **back** control in the header that returns to the overview; **back** on
  the overview closes settings. Every page except **Focus & Breaks** fits the 368 px pane
  in English and Russian, including conditional hints for login approval, login errors,
  denied notifications and shortcut conflicts; **Focus & Breaks** keeps the same generous
  spacing and scrolls inside the pane by design. `macOS` uses the native popover glass and system
  colors with a neutral glass darkening slider; `Bento` paints the selected preset. Sound
  choices are the built-in macOS sounds; Glass is the default.
- **Theme** in Settings → Appearance follows macOS by default and applies to the **Bento**
  style. Choosing **light** or **dark** forces that appearance for Bento's panel, settings,
  color picker, setup, About, toasts and the Sparkle update window, and persists across
  launches. The macOS style always follows the system appearance. The selected preset
  applies to the panel, settings, COLOR, setup and About, and also persists.
- **Launch at login** registers Bento with macOS Login Items. If macOS asks for approval,
  the setting shows an **open** link to System Settings → General → Login Items.
- **Show panel on launch** is off by default, so Bento starts quietly in the menu bar.
- **Check for updates automatically** persists your choice; **check now** runs a check
  immediately and the section shows the current version and the last check time.
- The panel closes when you switch Spaces and stays attached to the menu bar icon when the
  icon changes between the bento mark and the timer capsule.

### Setup, modules and hotkeys

- Reopen **Bento Setup** from **Settings → About & Reset → SETUP**, **About Bento → Open
  Setup…**, or right-click the menu bar icon → **Setup…**. It shows module switches, current
  shortcuts, and a notification permission request explaining what Bento notifies about.
- **Settings → Modules** toggles Focus, Awake, Devices and Color. A disabled
  module is hidden from the panel and its shortcut, menu item and footer icon stop
  working, while its data (such as the color library and device details) is preserved.
  At least one module stays enabled, and the panel shrinks to fit the remaining sections.
- **Settings → Shortcuts** records global shortcuts. Click a shortcut field and
  press the new combination; include ⌘, ⌥ or ⌃. **Delete** clears a binding while
  recording and **Escape** cancels. A combination already used by another action is
  rejected with an inline message; if macOS refuses a shortcut because another app owns
  it, the row explains that too. Bindings are stored by key code, so they keep working
  after a keyboard layout change. **reset to defaults** restores `⌃⌥Space` for Toggle
  focus and `⌃⌥C` for Pick color, and leaves the optional **Open Bento** action unset.
  Shortcuts for disabled modules stay inactive until the module is turned back on.
- **About Bento** (right-click the menu bar icon → **About Bento**) shows the version,
  the privacy statement, the GPL-3.0 license, the theme credits and a button to reopen
  setup.

### Reset and uninstall

- **Settings → About & Reset → RESET → Reset Bento…** asks for confirmation, then clears
  settings, the color library and shortcuts (restoring defaults, the system language and
  the Paper preset), turns off launch at login, stops the focus timer and sleep assertions,
  returns settings to the overview, closes transient UI and opens the first-run setup
  window again.
- To uninstall, run **Reset Bento…** first (or remove Bento in **System Settings → General
  → Login Items**), quit Bento and delete `/Applications/Bento.app`. Then remove its
  preferences with `defaults delete com.eucaliptuskoala.bento`. Bento stores settings,
  hotkeys and the color library only in its local preferences.

### Color

Click the eyedropper in the panel footer to open the 312 × 368 pt COLOR pane.

- **pick**: sample a pixel with the loupe or enter a HEX value and press Return. Click a
  chip to copy HEX, CSS `rgb()` or `hsl()`, a SwiftUI `Color(.sRGB, …)` snippet or an AppKit
  `NSColor(srgbRed: …)` snippet. Choose a complementary, analogous or triadic harmony, then
  click a swatch to select and copy it.
- **palette**: keep up to 16 pins and 24 recent colors across launches. Select a pin to
  rename or unpin it; names are optional and can be up to 40 characters. Unpinning puts the
  color at the front of the recents. **clear** clears only recents. **export…** saves CSS
  variables, Adobe Swatch Exchange (`.ase`) or a 2× PNG swatch sheet. Bento exports your pins
  when you have any, otherwise the recents, or the current color if both lists are empty.
- **contrast**: choose a text and a background color from the current color, pins, recents,
  black or white. Swap them to preview the reverse. The checker shows their sRGB contrast
  ratio and [WCAG 2.2](https://www.w3.org/TR/WCAG22/#contrast-minimum) AA and AAA results for
  normal and large text.

Bento copies HEX when you sample a pixel or select a swatch. Right-click the menu bar icon
and choose **Pick Color…**, or press `⌃⌥C`, to sample without opening the pane. A small toast
confirms the copy below the menu bar.

## Preview without launching

```sh
swift build
bash scripts/build-app.sh
build/Bento.app/Contents/MacOS/Bento --render-panel build/preview
build/Bento.app/Contents/MacOS/Bento -AppleLanguages '(ru)' --render-panel build/preview-ru
```

Writes 2× PNGs for the Paper panel states (light, dark, empty, notice, focus-only) and
native macOS glass states; a `panel-<preset>-light/dark` pair for all seven presets plus
`presets-light/dark` contact sheets; every settings page in light and dark (overview,
appearance, focus & breaks, modules, shortcuts, system and about & reset), along with the
macOS style, disabled-module, shortcut-conflict and system-hint states; the three color
tabs; the setup and About windows with Ember alternatives; the menu bar pill and icon.
Run the app bundle binary so the localization resources are loaded; add
`-AppleLanguages '(ru)'` before `--render-panel` to render the Russian interface and
review it for clipped labels. The app icon can be regenerated with
`bash scripts/make-icon.sh`.

## Self-test and diagnostics

```sh
build/Bento.app/Contents/MacOS/Bento --self-test  # panel, setup, modules, hotkeys, reset, timer, breaks, USB, notices, settings, color
.build/debug/Bento --usb-dump       # print the live USB tree
.build/debug/Bento --volume-dump    # print mounted USB volumes and their device match
.build/debug/Bento --hold-awake 30  # hold an assertion, then release
```

From the app bundle, `--login-item-status`, `--login-item-register` and
`--login-item-unregister` print and change the real `SMAppService` login item; use them only
for manual diagnostics.

The self-test is the GUI-level complement to the unit tests. It covers the 1–120 minute
clamp, break lengths and long-break selection, extend, awake until, settings persistence
(including appearance, Bento theme, preset, active settings page, glass darkening,
show-panel and break settings), live appearance and preset switching, USB volume matching
and ejection, the notice banner and toast fallbacks, the settings overview and every
drill-in page, a fitting-height gate for every settings page except **Focus & Breaks**
(which is checked to scroll as designed) and conditional hints in the current language,
popover geometry across pane changes and adaptive panel height. It also
checks the seven presets and their contrast floors, the five clipboard formats,
persistence of a named pin, the native export dialog's Cancel path, writing all three
export formats to chosen destinations, the color toast, first-run setup and About window
open/close with live preset updates, module-driven panel resizing and hotkey gating, hotkey
validation, conflict messages, persistence and reset, and Reset Bento returning to the
setup state, Paper preset and default settings in an isolated preferences suite. Launch at
login and update checks use fakes in the self-test so it never touches your real Login
Items or Sparkle state.

Check the assertion externally with `pmset -g assertions | grep -i bento`.

Set `BENTO_DEMO_USB=1` to launch with mock devices (useful when no hardware is plugged in)
and `BENTO_SHOW_PANEL_ON_LAUNCH=1` (or pass `--show-panel`) to open the panel on launch.

## Package a release

```sh
bash scripts/package.sh
```

This builds a universal release bundle and writes both
`build/dist/Bento-0.9.4.zip` and `build/dist/Bento-0.9.4.dmg`. The DMG contains Bento
and an Applications shortcut for drag-to-install.

Pushing a tag like `v0.9.4` runs the release workflow: it checks that the tag matches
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

## Privacy

Bento has no telemetry and no analytics. It does not send your settings, colors, USB
devices or usage data anywhere. The only network request is the Sparkle update check,
which contacts GitHub Releases when you choose **Check for Updates…** or when automatic
updates checks are enabled. Notifications are delivered locally by macOS. Settings,
hotkeys and the color library are stored locally in `UserDefaults` for
`com.eucaliptuskoala.bento`.

## Status

- Focus (1–120 min, presets, scrub, pause/reset/skip, extend, short and long breaks,
  auto-start focus), sleep assertion, hotkey, chime, auto-show and the menu bar capsule —
  working.
- Color picker with five copy formats, pins and recents, palette export, harmonies, WCAG
  text contrast, `⌃⌥C` from anywhere and automatic HEX copy — working.
- First-run setup window, Focus/Awake/Devices/Color module toggles, custom global
  hotkeys with conflict messages and reset, and Reset Bento returning to setup — working;
  existing 0.9.x preferences skip setup after upgrading.
- Theme presets: token-based theme layer with seven presets (Paper default, Ember,
  Catppuccin, Everforest, Solarized, Tokyo Night and Nord), light/dark pairs, mini
  previews, contrast-floor tests and attribution in README and About — working; presets
  recolor the panel, settings, COLOR, setup and About.
- Settings pane inside the popover with a compact overview and drill-in Appearance, Focus &
  Breaks, Modules, Shortcuts, System and About & Reset pages (macOS/Bento style, Bento theme,
  presets, glass darkening, preset slots, break lengths, long-break cadence, auto-start
  focus, completion sound, launch at login, show panel on launch, language, setup, version,
  reset and updates) — working and persisted in `UserDefaults`; all pages except Focus &
  Breaks fit the 368 px pane in English and Russian, and Focus & Breaks scrolls inside the
  pane with comfortable spacing.
- About window with the privacy statement, version, license, theme credits and a link to
  reopen setup — working.
- Adaptive panel height, compact USB empty state, Space-change dismissal and status icon
  anchoring — working.
- System notifications are wired with an in-panel banner and menu-bar toast fallback when
  macOS denies the permission; the chime and auto-opened panel always work.
- USB enumeration, hub tree, details, DiskArbitration volume matching and safe eject —
  implemented; the volume matcher and protected-volume rules are unit-tested, but a real
  USB drive still needs an end-to-end check on each Mac.
- Unit tests, GitHub Actions CI and tagged releases with a DMG, zip and checksums — working.
- Automatic updates through Sparkle 2 with an EdDSA-signed appcast — working.
- Launch at login through `SMAppService` with the approval flow — implemented; needs a real
  logout/login to verify on each Mac.
- English and Russian interface, including accessibility labels, notifications, menus and
  Russian plurals — implemented; the Russian text is reviewed with rendered previews.

## Roadmap

See [ROADMAP.md](ROADMAP.md) for the path to 1.0, including accessibility, the parked
usability pass, and the plans for later releases.

## License

Bento is free software under the [GNU General Public License v3.0](LICENSE).
You can use, study, change and share it. If you distribute a modified version,
it must stay under the GPL and include its source code. The attributed theme presets
listed above are inspired by MIT-licensed upstream projects.

# Bento Roadmap

Bento 1.0 is the first release that should feel complete rather than promising. The work
below is ordered so that the visual system and settings settle first, the minimal volume
mixer joins next, localization follows on that final layout, and accessibility is audited
last, on the final UI. The usability pass stays parked until there is concrete feedback.

There are no dates here. Releases are sequential; each one ships when its acceptance
criteria are met.

## Constraints

- Free software under GPL-3.0; no paid Apple Developer account and no notarization.
- Stable, unnotarized signing (project self-signed certificate if required for TCC);
  GitHub Releases with DMG/ZIP and Sparkle updates.
- No new runtime dependencies; macOS 14 or newer.
- No telemetry. The only network request is the Sparkle update check.
- The volume mixer uses public Core Audio process taps on macOS 14.2+ and never installs a
  virtual audio driver or kernel extension or changes the system default output.
- Keep the default Bento paper-and-ink identity, the flat control grammar and the
  312 × 368 pt panel. Curated theme presets may change palette and surface character, not
  layout.

## Definition of done for 1.0

- [ ] Every visible string exists in all nine supported languages: panel, settings, COLOR,
      mixer, menus, notifications, errors and accessibility labels.
- [ ] Onboarding explains every enabled module, including the volume mixer, and the current
      hotkeys; notification permission is requested with context.
- [ ] The minimal volume mixer controls per-app volume and mute without mixer-specific
      settings, a virtual driver or a change to the default output, and works in every
      preset and language.
- [ ] Curated Bento theme presets are readable in light and dark, and every settings page
      except Focus & Breaks fits the 368 pt pane without routine scrolling in all nine
      languages; Focus & Breaks scrolls by design.
- [ ] VoiceOver and keyboard-only users can complete the core tasks in the final layout,
      across presets and in the mixer.
- [ ] Reduce Motion, Reduce Transparency and Increase Contrast are respected.
- [x] Custom global hotkeys have conflict handling and a reset.
- [x] Onboarding can be reopened.
- [ ] Reset clears settings, color library, mixer volumes and hotkeys and stops audio taps;
      documented uninstall removes the login item and preferences. Privacy is stated in the
      README and About.
- [ ] Any concrete usability feedback received before 1.0 is either fixed or documented as
      a known issue.
- [ ] Clean install and upgrade from 0.9.x are verified on macOS 14 and the current macOS,
      on Intel and Apple Silicon.
- [ ] Release notes, screenshots and Gatekeeper instructions are current; release notes
      are available in English and Russian.
- [ ] No known P0/P1 bugs.

## Releases

### 0.9.1 — Localization: English and Russian

**Goal:** Bento feels native for Russian-speaking users and lets them switch language without
visiting System Settings.

Work:

- Move user-facing strings to a localization resource bundle (`en` + `ru`), including
  accessibility labels, notifications, menus and errors.
- Handle Russian plurals with `.stringsdict` (1 минута / 2 минуты / 5 минут) and
  locale-aware dates (“до завтра 18:00”).
- Review text expansion at 312 pt: shorten Russian labels where needed; adjust layouts
  only where the meaning is lost.
- Add a localization completeness test: every key exists in both languages and format
  specifiers match.
- Review Russian screenshots rendered with `-AppleLanguages '(ru)'` for clipping.
- Ship bilingual release notes in one file. `generate_appcast` accepts one notes file per
  release, so per-language `xml:lang` notes are deferred.
- Add **Settings → system → Language** with System, English and Русский. The choice writes
  `AppleLanguages` into the app domain and offers a restart, because SwiftUI resolves text
  against the bundle once per process.
- Keep macOS per-app language working; document both paths in the README.

Acceptance:

- No English leaks in the Russian UI.
- No clipped or truncated Russian text in panel, settings or COLOR.
- `swift test` and `--self-test` pass in both languages.

**Why first:** at the time the UI was stable enough to translate, so Russian could ship
early. The 0.9.4 visual pass and 0.9.5 mixer update both language files in the same change,
and the remaining languages follow in 0.9.6.

### 0.9.2 — Compact panel and menu-bar glass

**Goal:** tighten the panel and make the macOS style a true darkenable glass surface that
follows the menu bar.

Work:

- Shrink the panel to 312 × 368 pt, max 494 pt, notice +56 pt, settings and color 368 pt;
  tighten spacing and use a fixed 91-tick scrub scale.
- Make the macOS style always follow the system appearance; keep System/light/dark only
  for Bento.
- Remove the warm paper tint from native glass. Replace glass opacity with a neutral glass
  darkening slider (0% clear, 100% maximum darkening) and clean, untinted toasts.
- Migrate existing glass opacity preferences to the new darkening scale.
- Update localization, tests, previews and docs for the compact layout and glass model.

Acceptance:

- Panel, settings and color panes use the compact geometry without clipping in English
  or Russian.
- Native glass follows macOS appearance and darkens without a paper underlay.
- Toasts stay clean system glass; controls stay flat in both styles.
- `swift test` and `--self-test` pass in both languages.

### 0.9.3 — Custom hotkeys, onboarding and reset

**Goal:** make Bento controllable without the mouse and understandable on first launch.

Work:

- Add custom global hotkeys: record, validate, persist, detect conflicts and reset to
  defaults. Add an optional “Open Bento” action. Store key codes, not letters, so a binding
  survives layout changes.
- Add module toggles for Focus, Awake, Devices and Color in Settings and setup: disabling
  hides the section, stops its shortcut, menu item and footer icon, preserves its data and
  keeps at least one module enabled.
- Add onboarding: one short window on first launch, four sections, current hotkeys and a
  notification permission request with context. Reopenable from About/Settings; never a
  blocker.
- Add “Reset Bento…”: clear settings, color library and hotkeys, unregister the login item,
  stop timers and assertions.
- Use the localization helper for every new string and add English and Russian keys in the
  same change.
- Keep the UI changes additive: no redesign, no new panel sections.

Acceptance:

- Hotkey conflicts produce a clear inline message; defaults can be restored.
- Onboarding can be reopened and shows the current bindings.
- Module toggles hide sections cleanly and leave at least one module enabled.
- Reset returns the app to a true first-run state.
- Every new string exists in English and Russian.

### 0.9.4 — Bento theme presets and compact settings

**Goal:** make the Bento style more expressive through curated theme presets and rework
the compact settings window so every page except Focus & Breaks fits without scrolling,
while keeping the paper-and-ink default.

Work:

- Replace static palette colors with a token-based theme layer (`paper`, `card`, `ink`,
  `secondary`, `hairline`, `selection`, `accent`, `success`). Presets are data, with
  derived surfaces and contrast checks so every pair stays readable.
- Add seven curated presets, including Paper (the default) and Ember. Take cues from
  Hermes Agent's desktop themes and popular IDE themes. Other candidates to prototype:
  GitHub/Nous-like, Catppuccin, Everforest, Solarized, Tokyo Night and Nord;
  choose the remaining five after visual review. Every preset gets a light/dark pair and
  a mini preview.
- Apply presets to the panel, settings, COLOR, onboarding and About. Native style stays
  system glass with only the darkening control. Keep controls flat and the panel at
  312 × 368 pt.
- Keep custom themes, accent editing and VS Code theme import out of 1.0. Check names,
  licenses and attribution for any preset inspired by an existing IDE theme.
- Rework Settings into a compact overview with drill-in pages and a clear Back action
  instead of three long scrolling tabs. Keep every existing control, grouped as:
  Appearance; Focus & Breaks; Modules; Shortcuts; System (Startup, Language, Updates);
  About & Reset (Setup, version, Reset). Every page except Focus & Breaks should fit the
  368 pt pane without routine scrolling; Focus & Breaks keeps comfortable spacing and
  scrolls inside the pane.
- Keep English and Russian strings in sync, and update tests, self-test and previews for
  every preset and the new settings navigation.

Acceptance:

- Paper remains the default and preserves the current Bento identity. All presets are
  readable in light and dark and keep the flat controls and 312 × 368 layout.
- Every setting remains reachable; every settings page except Focus & Breaks fits without
  routine vertical scrolling in English or Russian at the default text size, while
  Focus & Breaks scrolls by design.
- Preset and settings choices persist; Reset returns to Paper and the default settings.
- `swift test`, `--self-test` and EN/RU previews pass.

### 0.9.5 — Minimal volume mixer

**Goal:** give every app that is playing audio its own volume slider and mute, with no
driver, no extra mixer settings and no change to the system output device.

Work:

- Use public Core Audio Process Taps (`AudioHardwareCreateProcessTap`, macOS 14.2+) to
  capture an app's output, apply gain and mute in the IO callback and play it through a
  private aggregate device. Gate the mixer on macOS 14.2+ so Bento keeps its macOS 14.0
  minimum.
- Add Mixer as a fifth Bento module/pane: list apps that are currently outputting audio,
  with one 0–100% volume slider and mute per app. Group helper processes under their app,
  remember volume per app, and leave apps at 100% and unmuted on their normal audio path.
- Keep mixer scope minimal: no per-app output routing, EQ, boost, pinning, system-sounds
  row, extra hotkeys or mixer-specific preferences. Reuse the existing module toggle,
  theme presets, settings patterns and Reset.
- Add `NSAudioCaptureUsageDescription` in English and Russian and explain the System Audio
  Recording permission inside the mixer before the first capture. If permission is denied,
  leave audio untouched and show how to enable it. Verify capture works before muting
  anything, so a denied or failed tap never leaves an app silent.
- Make audio handling real-time safe: preallocated buffers, smooth gain ramps, clean
  teardown order, self-healing when a pipeline stops rendering, and automatic cleanup on
  quit or crash. Apps return to their normal audio path whenever Bento is not mixing them.
- Use a stable project self-signed certificate with a CI secret for release signing so
  System Audio Recording survives Sparkle updates, especially on macOS 27. Verify the
  permission survives an update and that Gatekeeper behavior is unchanged.
- Update onboarding, module toggles, English/Russian strings, self-test, previews and README.
  Test built-in output, headphones/Bluetooth, device switching, sample-rate changes,
  helper apps, sleep/wake, denied permission and Bento quit/crash.

Acceptance:

- A playing app gets its own working volume slider and mute; apps at 100% and the system
  default output are untouched.
- Quitting or crashing Bento restores every app's normal audio path.
- Denied permission, missing device and pipeline failure never leave an app silent without
  a clear recovery path.
- No mixer-specific settings exist; only the standard module toggle and the system
  permission prompt.
- System Audio Recording survives a Sparkle update with the stable signing identity.
- `swift test`, `--self-test`, previews and the manual audio matrix pass.

### 0.9.6 — Nine languages

**Goal:** make Bento feel native across nine languages without breaking the compact
layout.

Work:

- Add French, Italian, German, Spanish, Simplified Chinese (`zh-Hans`), Japanese and
  Korean to English and Russian: nine languages total (FIGS + CJK). No RTL in this
  release.
- Translate every user-facing string, including the mixer, accessibility labels,
  notifications, menus and errors. Add `.stringsdict` plural rules for each language
  where needed.
- Replace the Language chip row with a compact menu or list that fits the 312 pt pane
  with ten choices (System plus nine languages).
- Review text expansion, CJK line breaking and typography across panel, settings, COLOR,
  mixer and onboarding. Re-check the no-scroll guarantee for every page except Focus &
  Breaks in every language, especially German, French, Chinese, Japanese and Korean.
- Extend localization completeness tests to all nine languages, including format
  specifiers and plural categories. Update self-test and previews to cover every
  language and the worst-case layouts.

Acceptance:

- No missing keys or mismatched format specifiers in any of the nine languages.
- No clipped text or inaccessible controls in panel, settings, COLOR, mixer or onboarding
  in any language.
- The Language picker fits without scrolling, and every settings page except Focus &
  Breaks still fits the 368 pt pane without routine scrolling in all nine languages.
- `swift test` and `--self-test` pass; previews cover all languages.

### 0.9.7 — Accessibility, beta channel, 1.0 beta

**Goal:** prove that 1.0 works for keyboard and VoiceOver users, and dogfood it before the
final tag.

Work:

- VoiceOver pass over the panel, settings, COLOR, mixer, onboarding and the menu bar item
  in every supported language and across presets. Add labels, values, traits and grouping
  where missing.
- Keyboard-only pass: focus order, tab navigation, Return/Space activation, Escape to
  close, arrow keys on the tick strip and on mixer sliders.
- Make the custom TickStrip accessible: label, value, adjustable action and keyboard
  increments.
- Make the mixer accessible: every app row, volume slider, mute control and permission
  state gets a label, value and adjustable action.
- Respect Reduce Motion (remove the device animation), Reduce Transparency (opaque
  surface when glass is requested) and Increase Contrast (stronger rules and text) across
  the Bento presets and the native style.
- Check Differentiate Without Color: contrast pass/fail and selection states must not rely
  on color alone in any preset.
- Add the beta channel: Sparkle channels (or a separate beta feed if GitHub hosting makes
  that simpler), opt-in in Settings → System → Updates, stable by default. Use it to ship
  1.0 beta builds.
- Keep the accessibility audit manual; `--self-test` cannot replace VoiceOver.

Acceptance:

- A keyboard-only user can complete every core task, including adjusting and muting an
  app in the mixer.
- A VoiceOver user can identify every control and its state, including every mixer app
  row, volume slider and mute control.
- Reduce Motion/Transparency/Increase Contrast visibly change the UI, including every
  preset.
- A 1.0 beta can be installed by opting in; turning the channel off stops beta updates and
  returns to stable when the next stable build ships.

### 1.0.0 — Stabilization

Only fixes and documentation. No new features.

- Clean install and upgrade from 0.9.x on macOS 14 and current macOS, including the 14.2
  mixer gate, on Intel and Apple Silicon.
- Both surface styles and every Bento theme preset in light and dark; the mixer and
  settings at 368 pt with long labels in all nine languages.
- Verify notifications, the login item and System Audio Recording permission survive an
  update with the stable signing identity.
- Triage any concrete usability feedback received during the beta; fix what is safe, list
  the rest as known issues.
- Rewrite README status, screenshots, install/Gatekeeper steps, privacy and uninstall.
- Release notes cover 0.9.0 → 1.0.0 and are available in English and Russian.
- Tag, package, verify the public ZIP/DMG, appcast and SHA-256.

## Parked: usability pass

Status: parked until there is concrete feedback. “The UI is not intuitive” is not
actionable yet; the first task is to find out where and why.

Trigger: a few specific reports, or one repeated pattern (for example, people cannot find
how to keep the Mac awake, or do not understand the tick strip).

When unparked:

- Ask the people who gave feedback to show what they tried and where they hesitated. Log
  each case as a usability issue.
- Run 3–5 short first-run sessions with tasks: start a 25-minute focus session; pause and
  extend it; keep the Mac awake for 30 minutes; pick and copy a color; save and export a
  palette; adjust and mute one app in the mixer; change a preset; find updates.
- Do a heuristic pass: icon-only actions, affordances, hierarchy, feedback, empty states,
  error prevention and consistency.
- Fix the highest-friction points. Likely candidates:
  - Footer and toolbar icon buttons need visible labels or tooltips.
  - Section headers should say what each section does, not just name it.
  - The tick strip needs a discoverable scrub affordance and a value readout.
  - The primary action (start/pause focus) should be unmistakable.
  - Settings should use plain language and show current values; explain the “until” and
    “focus session” awake reasons.
  - Empty states for devices, pins and recents should point to the next action.
  - Errors should say what happened and what to do next.
  - The mixer needs a clear permission explanation and an obvious empty state when nothing
    is playing.
- Update onboarding and screenshots together with the final UI.

Acceptance:

- At least 4 of 5 first-run testers (or every available tester if fewer) complete the core
  tasks without help.
- No primary control requires a verbal explanation.

Placement:

- If serious feedback arrives before 0.9.4 ships, fold safe fixes into the visual and
  settings pass.
- If it arrives after 0.9.4 and before 0.9.6, update English and Russian in the same
  change.
- If the feedback arrives after 1.0, schedule the pass for 1.1.

## After 1.0

### 1.1 — Integration and polish

- Custom Sparkle window styled with the selected Bento theme preset. The standard window
  already follows light/dark and is localized; this is cosmetic, so it waits.
- Accent overrides, user-authored theme presets and VS Code theme import.
- Mixer extensions: per-app output routing, boost with a limiter, pinned apps,
  system-sounds row and mixer shortcuts.
- URL scheme / Shortcuts: `bento://focus/start?minutes=25`, `bento://awake/30`,
  `bento://color/pick`.
- Usability pass if it did not land before 1.0.
- Beta channel here if it was not needed for 1.0.

### 1.2 — Focus history

- Session labels plus local statistics: today/week focus time, streaks and session history.
  Stored locally, no cloud.
- Awake while an external display or power adapter is connected (define the trigger; “any
  USB device” is not useful).

### Research, not promises

- **Widget** — separate WidgetKit extension; App Group and signing need a spike before it
  can be promised.
- **Closed-lid sleep** — Apple Silicon clamshell behavior depends on power and an external
  display; not planned.
- **Homebrew Cask** — official casks must pass Gatekeeper, which an unnotarized app does
  not. A third-party tap needs `brew trust` and still hits Gatekeeper. Revisit only with a
  Developer ID and notarization.
- **Palette import, P3/alpha, APCA, color-blindness simulation** — outside 1.0; revisit
  after the core is stable.
- **Rethinking borrowed presets** — revisit Catppuccin, Everforest, Solarized, Tokyo Night
  and Nord and consider replacing them with more original custom palettes (in the spirit
  of Hermes) or soft-gradient variants. No version is assigned yet.

## Deliberately not in 1.0

- New modules or panel sections beyond the 0.9.5 volume mixer, or changes to the
  312 × 368 pt panel geometry.
- Mixer extras: per-app output routing, EQ, boost, pinning, system-sounds row, extra
  hotkeys or mixer-specific settings (1.1).
- A user theme editor, custom accent picker, VS Code theme import or third-party theme
  marketplace in 0.9.4; the presets are curated and built in.
- Homebrew Cask (blocked by Gatekeeper policy).
- Custom Sparkle window (1.1).
- Notarization / App Store (requires a paid account).
- Widget and closed-lid sleep (research / not planned).

## Decisions

- **Visual system, mixer, then localization, then accessibility.** The 0.9.4 theme and
  settings rework lands first, 0.9.5 adds the minimal volume mixer, 0.9.6 translates the
  final layout into nine languages, and the 0.9.7 accessibility audit happens last on that
  final UI. The feedback-driven usability pass remains parked.
- **Mixer is minimal and driver-free.** Use public Core Audio Process Taps on macOS 14.2+;
  ship only per-app volume and mute, with no mixer-specific settings, virtual driver,
  kernel extension or change to the default output. Apps at 100% stay on their normal audio
  path. Routing, EQ, boost and other mixer extras wait until after 1.0.
- **Bento presets are curated and first-party.** 0.9.4 ships seven built-in presets,
  including Paper (default) and Ember, each with light and dark variants. Presets change
  palette and surface character, not layout or flat controls. Custom themes, accents and
  imports wait until after 1.0.
- **Settings fit before scrolling, except Focus & Breaks.** Settings use a compact
  overview with drill-in pages; a page that needs routine vertical scrolling in the
  368 pt pane is redesigned, not accepted. Focus & Breaks is the deliberate exception: it
  keeps comfortable spacing and scrolls inside the pane. Every other page and conditional
  state keeps this guarantee in every language.
- **Accessibility last.** Audit the final UI in all nine languages, across presets and in
  the mixer; otherwise labels, contrast and focus order change under the audit.
- **Usability is feedback-driven.** No usability rework from a vague “not intuitive”
  report. The 0.9.4 settings reorganization is an explicit information-architecture change
  and does not replace feedback-driven usability work. Collect specific cases, then fix the
  top friction points.
- **Beta is infrastructure.** It exists to test 1.0, not to be a 1.0 feature. If there are
  no testers, it can move to 1.1.
- **Language switch restarts the app.** The picker writes an `AppleLanguages` override into
  the app domain; a restart is unavoidable because SwiftUI literals are resolved against
  the bundle at process start. macOS per-app language still works when the picker is on
  **System**.
- **English strings are the keys.** `Text("…")` localizes automatically; `L10n.t`,
  `L10n.format` and `L10n.count` cover `BentoCore`, AppKit menus, notifications, errors and
  dynamic text. Plurals for Russian and the other languages live in `.stringsdict` with
  each language's plural categories and format with an explicit language locale so a
  Russian interface on a non-Russian region still says «5 устройств».
- **Stable signing without a paid Developer ID.** Ad-hoc signing breaks TCC permissions
  across updates on current macOS. Use a project self-signed certificate for releases so
  System Audio Recording survives Sparkle updates; Gatekeeper still requires Open Anyway
  and friction is documented, not bypassed.

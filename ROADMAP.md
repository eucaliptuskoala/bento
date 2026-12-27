# Bento Roadmap

Bento 1.0 is the first release that should feel complete rather than promising. The work
below is ordered so that accessibility is audited last, on the final UI. Localization comes
first because the usability pass is parked until there is concrete feedback.

There are no dates here. Releases are sequential; each one ships when its acceptance
criteria are met.

## Constraints

- Free software under GPL-3.0; no paid Apple Developer account and no notarization.
- Ad-hoc signing; GitHub Releases with DMG/ZIP and Sparkle updates.
- No new runtime dependencies; macOS 14 or newer.
- No telemetry. The only network request is the Sparkle update check.
- Keep the paper-and-ink identity and the 312 × 368 pt panel.

## Definition of done for 1.0

- [ ] Every visible string exists in English and Russian: panel, settings, COLOR, menus,
      notifications, errors, accessibility labels and release notes.
- [x] Onboarding explains the four sections and the current hotkeys; notification permission
      is requested with context.
- [ ] VoiceOver and keyboard-only users can complete the core tasks.
- [ ] Reduce Motion, Reduce Transparency and Increase Contrast are respected.
- [x] Custom global hotkeys have conflict handling and a reset.
- [x] Onboarding can be reopened.
- [x] Reset clears settings, color library and hotkeys; documented uninstall removes the
      login item and preferences. Privacy is stated in the README and About.
- [ ] Any concrete usability feedback received before 1.0 is either fixed or documented as
      a known issue.
- [ ] Clean install and upgrade from 0.9.x are verified on macOS 14 and the current macOS,
      on Intel and Apple Silicon.
- [ ] Release notes, screenshots and Gatekeeper instructions are current.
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

**Why first:** the UI is not being redesigned before 1.0, so there is nothing to wait for.
If a later usability fix changes labels or layout, update both language files in the same
change.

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

### 0.9.4 — Accessibility, beta channel, 1.0 beta

**Goal:** prove that 1.0 works for keyboard and VoiceOver users, and dogfood it before the
final tag.

Work:

- VoiceOver pass over the panel, settings, COLOR, onboarding and the menu bar item. Add
  labels, values, traits and grouping where missing.
- Keyboard-only pass: focus order, tab navigation, Return/Space activation, Escape to
  close, arrow keys on the tick strip.
- Make the custom TickStrip accessible: label, value, adjustable action and keyboard
  increments.
- Respect Reduce Motion (remove the device animation), Reduce Transparency (opaque surface
  when glass is requested) and Increase Contrast (stronger rules and text).
- Check Differentiate Without Color: contrast pass/fail and selection states must not rely
  on color alone.
- Add the beta channel: Sparkle channels (or a separate beta feed if GitHub hosting makes
  that simpler), opt-in in Settings → system → Updates, stable by default. Use it to ship
  1.0 beta builds.
- Keep the accessibility audit manual; `--self-test` cannot replace VoiceOver.

Acceptance:

- A keyboard-only user can complete every core task.
- A VoiceOver user can identify every control and its state.
- Reduce Motion/Transparency/Increase Contrast visibly change the UI.
- A 1.0 beta can be installed by opting in; turning the channel off stops beta updates and
  returns to stable when the next stable build ships.

### 1.0.0 — Stabilization

Only fixes and documentation. No new features.

- Clean install and upgrade from 0.9.x on macOS 14 and current macOS, Intel and Apple
  Silicon.
- Both surface styles, Bento's three themes; settings at 368 pt with long Russian labels.
- Verify notifications and the login item survive an ad-hoc update (the signature changes).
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
  palette; change a preset; find updates.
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
- Update onboarding and screenshots together with the final UI.

Acceptance:

- At least 4 of 5 first-run testers (or every available tester if fewer) complete the core
  tasks without help.
- No primary control requires a verbal explanation.

Placement:

- If serious feedback arrives before 0.9.1 ships and the fixes change the UI, do the fixes
  first and let localization follow; otherwise update both language files in the same
  change.
- If the feedback arrives after 1.0, schedule the pass for 1.1.

## After 1.0

### 1.1 — Integration and polish

- Custom Sparkle window in the Bento paper theme. The standard window already follows
  light/dark and is localized; this is cosmetic, so it waits.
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

- **Widget** — separate WidgetKit extension; App Group and ad-hoc signing need a spike
  before it can be promised.
- **Closed-lid sleep** — Apple Silicon clamshell behavior depends on power and an external
  display; not planned.
- **Homebrew Cask** — official casks must pass Gatekeeper, which an ad-hoc, unnotarized app
  does not. A third-party tap needs `brew trust` and still hits Gatekeeper. Revisit only
  with a Developer ID and notarization.
- **Palette import, P3/alpha, APCA, color-blindness simulation** — outside 1.0; revisit
  after the core is stable.

## Deliberately not in 1.0

- A broad visual redesign or new panel sections.
- Homebrew Cask (blocked by Gatekeeper policy).
- Custom Sparkle window (1.1).
- Notarization / App Store (requires a paid account).
- Widget and closed-lid sleep (research / not planned).

## Decisions

- **Localization first, usability parked.** The UI is stable enough to translate; the
  usability pass waits for concrete feedback instead of guessing. Any later UI change
  updates both languages in the same change.
- **Accessibility last.** Audit the final UI in both languages; otherwise labels and focus
  order change under the audit.
- **Usability is feedback-driven.** No redesign from a vague “not intuitive” report. Collect
  specific cases, then fix the top friction points.
- **Beta is infrastructure.** It exists to test 1.0, not to be a 1.0 feature. If there are
  no testers, it can move to 1.1.
- **Language switch restarts the app.** The picker writes an `AppleLanguages` override into
  the app domain; a restart is unavoidable because SwiftUI literals are resolved against
  the bundle at process start. macOS per-app language still works when the picker is on
  **System**.
- **English strings are the keys.** `Text("…")` localizes automatically; `L10n.t`,
  `L10n.format` and `L10n.count` cover `BentoCore`, AppKit menus, notifications, errors and
  dynamic text. Russian plurals live in `.stringsdict` and format with an explicit language
  locale so a Russian interface on a non-Russian region still says «5 устройств».
- **Keep the ad-hoc signing model.** Gatekeeper friction is documented, not bypassed.

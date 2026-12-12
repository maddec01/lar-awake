# Lar Awake: spec

A menu bar app that keeps the Mac awake. The goal is the lightest possible app: native AppKit, no Dock icon, no
background work while it's off, and as few dependencies as the features allow.

## Menu bar icon

- A template image (monochrome, adapts to light/dark menu bars and tinting), with distinct **on** and **off**
  states you can tell apart at a glance. Part of the Lar family (see `lar-brand/brand/SPEC.md`).
- The Settings picker lists every `MenuBarIconStyle` by name with its off and on templates side by side,
  in that order. It uses the same assets as the menu bar (`StatusIcon.swift`). New styles appear automatically
  without widening the window. **Clamshell** is the default. Its empty screen fills with a cutout of the
  **Surge** bolt while awake. **Ember** and **Surge** retain their outline and filled states.
- **Coffee** uses macOS system symbols for an outlined cup when off and a filled cup when awake.
- Clicking the icon opens the native menu without changing the current session.

## Menu

- The native **Keep Awake** switch is blue when on and neutral when off. While off, the
  subtitle shows the default duration the switch will use. While on, it shows the end time or "Awake indefinitely".
- **Turn On For** (**Change Duration** while active) → presets (15 min, 30 min, 1 h, 2 h, 5 h, 1 day, Indefinitely) and **Custom…** (a small
  window: a number plus a minutes/hours/days unit).
- Menu commands use the system appearance with no app-supplied icons. **Settings…** (⌘,), **Check for Updates…**, **About Lar Awake** and **Quit** (⌘Q) follow the duration submenu.

## Settings

- The AppKit window hosts a grouped SwiftUI form so macOS supplies the row layout, separators, switches and pickers.
  The sections are **Keep Awake** (default duration, custom duration fields and
  lid-closed mode) and **General** (menu bar icon picker, open at login, turn on at launch and automatic
  updates). The window fits the visible controls and helper approval instructions.
- For a **Custom…** default, type a value from 1 to 9,999 or use the − and + buttons. Select Minutes, Hours or Days directly in the same row.

## Behaviour

- **Awake:** hold IOKit power assertions (`IOPMAssertionCreateWithName`) that prevent idle system sleep and
  idle display sleep. The Mac stays awake while the screen saver runs. Release the assertions the moment it
  turns off.
- **Lid closed:** macOS sleeps on lid close regardless of assertions unless sleep is disabled system-wide
  (`pmset disablesleep 1`, which needs root). Use a minimal privileged helper registered with
  `SMAppService.daemon` (one-time admin approval) that only sets or clears that one flag over XPC, checking
  the caller's code signature. It must clear the flag when awake turns off, when the app quits, and when the
  app's connection drops (crash), and on helper start if no client is connected. Make this setting opt-in.
- **Manual sleep turns it off:** when the user sleeps the Mac (Apple menu > Sleep, power-button sleep, or
  closing the lid with lid mode off), turn awake off and stay off after wake. Use `NSWorkspace`
  `willSleepNotification`; while awake holds the idle-sleep assertion, any sleep that happens is one the user
  asked for. Note: while lid-closed mode is actively engaged (`pmset disablesleep 1`), macOS itself disables
  Apple menu > Sleep at the `loginwindow` level until `disablesleep` is cleared, so turning Lar Awake off
  with the menu switch immediately clears the flag and restores Apple menu > Sleep. If macOS still initiates sleep,
  the `willSleepNotification` handler clears `disablesleep 0` synchronously and turns Lar Awake off.
- **Timer:** a single one-shot timer to the end time, not a polling loop. It survives display sleep and
  doesn't drift.
- **Open at login:** `SMAppService.mainApp`.
- **Turn on when the app opens:** applies the default duration on launch.
- **Updates:** Sparkle 2 with an EdDSA-signed appcast published by the release pipeline. It checks
  automatically on a sensible interval, with a toggle and a manual "Check for Updates…". Stable builds
  follow GitHub’s latest stable release. Nightlies follow the `nightly-feed` prerelease, refreshed after
  each nightly is published.

## Lightness budget

Measure these and record them in the PR:
- Idle memory under ~20 MB, 0% CPU while idle (on or off), and no wakeups from timers while off.
- The app bundle as small as Sparkle allows. SwiftUI is limited to the Settings form, created when first opened.

## Distribution

Build with the macOS 26 SDK or newer so AppKit uses the modern native switch on macOS 26 and later.
The deployment target remains macOS 14. Older systems use their native controls.

Like lar-factory: a manual `Release` workflow (nightly from main's head once CI passed, stable rebuilds the
latest nightly) that builds a universal app, signs it with the maintainer's Developer ID, notarizes and
staples it, and publishes a `.dmg`, a `.zip`, `SHA256SUMS` and the Sparkle appcast to GitHub Releases.
Secrets live in a `release` environment restricted to main, set with a `scripts/release-secrets.sh` wizard
modelled on lar-factory's.

# Lock Screen

Version 1.5.2

A customizable Omarchy lock screen with secure authentication, multi-monitor
support, and a visual wallpaper selector.

## Features

- Password authentication and fingerprint compatibility
- Multi-monitor support
- Four bundled wallpaper presets
- Current Omarchy wallpaper mode
- Custom absolute-path wallpaper mode
- Safe fallback wallpaper
- Settings with wallpaper appearance and center-widget options
- Clock, Arc Clock, Animated Lock, or no center widget
- Visual feedback for typing and authentication
- Optional user-configured keyboard shortcut

## Requirements

Historical validation: the public v1.4.0 release was tested with Omarchy
4.0.3-1. This records that release's environment, not a permanent compatibility
guarantee for later plugin or host versions.

For v1.5.2, the approved minimum Omarchy host baseline is
**4.6.1-1**. Earlier Omarchy versions are unsupported by v1.5.2. Later
versions require a compatibility review and revalidation. Quickshell and
the plugin system come from Omarchy.

v1.5.2 consumes the host-provided `omarchy-hyprland-session-lock-stranded`
helper on PATH; it does not bundle the helper or provide a legacy recovery
fallback. Do not activate v1.5.2 if that host dependency is missing.

After a host update, compare `Service.qml` and its relative
`FingerprintModel.js` dependency with the installed official files, accounting
for the wallpaper preload difference described below. Review authentication,
session-lock and recovery changes, and revalidate before claiming
compatibility. Custom visuals remain outside Service.

## Installation

Install the Git-managed plugin with:

```bash
omarchy plugin add https://github.com/carlossf12/lock-screen.git
```

Omarchy clones it into
`~/.config/omarchy/plugins/carlossf12.lock-screen`, validates the plugin, and
rescans shell plugins automatically. A manual `rescanPlugins` is not part of
the normal installation flow.

## First Use / Activation

While the session is unlocked, confirm that `omarchy.lock` and an independent
recovery route are available before enabling the custom lock:

```bash
omarchy plugin list
```

Enable the plugin:

```bash
omarchy plugin enable carlossf12.lock-screen
```

The manifest declares `clonedFrom: omarchy.lock`. Enabling this clone makes
Omarchy substitute it for the official lock and disable `omarchy.lock` through
the normal clone mechanism. A shell restart is not normally required.

Check the resulting state:

```bash
omarchy plugin list
```

The list should show `carlossf12.lock-screen` enabled and `omarchy.lock`
disabled. Before depending on the custom lock, perform one normal lock and
confirm that the correct password unlocks the session.

## Usage

Lock the session normally with:

```text
Super + Ctrl + L
```

Open or close Settings with:

```bash
omarchy-shell shell toggle carlossf12.lock-screen '{}'
```

## Settings

The Background tab provides three modes:

- **Fixed:** Misty Torii Shrine, Moonlit Mountain, Celestial Torii, or
  Synthwave Torii Sunset.
- **Current:** uses the current Omarchy wallpaper on the next lock.
- **Custom:** uses an absolute image path supplied by the user.

Selecting a mode, preset, appearance, or center widget changes only the current
draft. `Apply` validates and persists it; `Cancel` closes the panel without
changing the saved configuration. Appearance controls include fit, position,
blur, and overlay. The Center tab offers Clock, Arc Clock, Animated Lock, and
None. None removes the center widget. Animated Lock conceals password bullets,
not password input. Success feedback is opportunistic and never delays unlock.

## Configurable Wallpaper

Settings manages the runtime configuration, so manual editing is not required.
Legacy v1.4.0 configuration is read in memory and migrated to schema v2 on Apply.
The file is stored at:

```text
~/.config/omarchy/carlossf12.lock-screen.json
```

Example:

```json
{
  "schemaVersion": 2,
  "backgroundMode": "fixed",
  "backgroundPath": "",
  "fixedPreset": "misty-torii-shrine",
  "center": { "widget": "arc-clock" }
}
```

- `backgroundMode`: `fixed`, `current`, or `custom`.
- `backgroundPath`: absolute image path used by Custom mode.
- `fixedPreset`: bundled preset remembered even while Current or Custom mode is
  active.

## Keyboard Shortcut

`Super + Ctrl + Alt + L` is the recommended optional shortcut for the
wallpaper selector. Add it to `~/.config/hypr/bindings.lua`:

```lua
o.bind(
  "SUPER + CTRL + ALT + L",
  "Lock Screen settings",
  "omarchy-shell shell toggle carlossf12.lock-screen '{}'"
)
```

The plugin does not create or overwrite bindings. The user owns this entry and
may choose any free key combination. Inspect configured shortcuts with:

```bash
omarchy menu keybindings --print
```

## Wallpaper Troubleshooting

- A missing, empty, or invalid `fixedPreset` falls back to Misty Torii Shrine.
- Missing, empty, or invalid JSON falls back safely to Fixed mode and Misty.
- An invalid or unreadable Custom path falls back to Misty.
- Custom paths must be absolute.
- Custom image paths must refer to readable images. Preview and validation are
  available in Settings.
- If an update or hot reload leaves the panel stale or incomplete, recover with
  `omarchy restart shell`. This is not a normal installation or activation
  step.

## Updating

v1.5.2 keeps the plugin ID `carlossf12.lock-screen` and the existing
preferences file. The update requires no ID change or manual transfer of
preferences.

Before updating from an earlier version, verify Omarchy 4.6.1-1 or later has
been reviewed for compatibility and confirm the official provider is available. The plugin
uses the supported Omarchy update mechanism. Ensure the target version is
available on the public repository default branch; `omarchy plugin update`
tracks that branch and requires a clean Git-managed plugin checkout. With the
session unlocked, disable the clone to restore the official provider, verify
the provider, then update:

```bash
omarchy plugin disable carlossf12.lock-screen
omarchy plugin list
omarchy plugin update carlossf12.lock-screen
```

Confirm the list shows `omarchy.lock` enabled before updating. The update
command validates the plugin and reloads plugin discovery. With the session
still unlocked, enable the clone as described above, open Settings, and review
the migrated configuration before applying changes. Verify the installed version
and perform one normal lock/unlock test when a recovery route is available.

If an Omarchy update changes the official lock implementation, confirm that
this plugin still loads and unlocks correctly before depending on it. Use
`omarchy restart shell` only if the normal hot reload remains incomplete.

## Rollback

Use rollback if the custom plugin does not load, locking fails, an update is
incompatible, or you want to return immediately to the official lock:

Only change providers while the session is confirmed unlocked. Never disable a
live lock client while a session lock is active. With the session unlocked:

```bash
omarchy plugin disable carlossf12.lock-screen
omarchy plugin list
```

The final list should show `carlossf12.lock-screen` disabled and `omarchy.lock`
enabled. If a session is locked or its state is uncertain, do not switch
providers; use an independent recovery route and the official Omarchy recovery
instructions. Do not assume a shell restart is safe during an active lock.

## Remove

With the session unlocked, restore the official lock before removing the plugin:

```bash
omarchy plugin disable carlossf12.lock-screen
omarchy plugin list
omarchy plugin remove carlossf12.lock-screen
```

Confirm that `omarchy.lock` is enabled before running the remove command.
Removal rescans shell plugins automatically. It does not remove the user's
runtime configuration at `~/.config/omarchy/carlossf12.lock-screen.json`.

## Validation limits

One supervised lock and unlock cycle on Omarchy 4.6.3-1 checked two
displays. Both stayed visible during pointer activity, turned off during
inactivity, and woke before password unlock. The official lock, the installed
checkout, and the original configuration were restored and verified.

Physical fingerprint wake was not testable on that host. The internal wake
path and the time from password submission to unlock were not measured.
Forced recovery and suspend/resume were outside the test scope. Results
apply to the tested setup. Revalidate on other host configurations.


## License

This project is available under the [MIT License](LICENSE). The four bundled
wallpaper images were generated specifically for this project.

`Service.qml` is based on the official
[Omarchy v4.6.1 lock service](https://github.com/omacom/omarchy/blob/9cf54d3968224fa84cb3e8e8c326b62a0f6f4a6c/shell/plugins/lock/Service.qml).
The compatibility exception (DEC-006) omits the restricted desktop background
service lookup and uses independent asynchronous wallpaper preloading per display.

Lock Screen v1.5.2 incorporates two changes from the official
[Omarchy v4.6.3 lock service](https://github.com/omacom/omarchy/blob/470ba00c2fc246eaa5903863d9a81c48225687e1/shell/plugins/lock/Service.qml).
The blank timer checks for activity before turning off the display, and activity
during a lock calls `runWake()` when the fingerprint reader is paused.
Authentication, lock recovery, and immediate unlock handling are preserved.
Omarchy 4.6.1-1 remains the approved minimum. Isolated tests cover both
changes using simulated timers and authentication state.

`FingerprintModel.js` remains byte-for-byte identical to the upstream file.
The upstream copyright and permission notice is in [LICENSE.omarchy](LICENSE.omarchy).

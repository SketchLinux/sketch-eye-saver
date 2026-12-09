# Sketch Eye Saver

A break reminder for [niri](https://github.com/YaLTeR/niri), part of
[Sketch Linux](https://github.com/SketchLinux/sketch). Every 20 minutes it
covers the screens with a short guided eye exercise:

- **gaze**: follow a dot with your eyes through a series of movements;
- **blink**: blink slowly, at the speed of a drawn eye;
- **far**: look at something far away while a landscape shows on the screen.

Every third break adds three minutes to stand up and move. A notice shows
15 seconds before each break. If you do not touch the keyboard or the mouse
for 5 minutes, that counts as a break and the time starts again.

During a break, press Esc or click **Skip** to end it, or press S to have it
again in 5 minutes. A break that does not end at its planned time stops 30
seconds later, so the overlay cannot stay on the screens.

The eye saver is a [Quickshell](https://quickshell.org) configuration that runs
as a systemd user service. It needs niri for the focused screen and window and
`pw-play` (PipeWire) for the sound. Without them it still works: all screens
show the exercises, breaks do not wait for full-screen windows, and no sound
plays.

## Command

```
eye-saver start              Start a break now.
eye-saver skip               End the break, or skip the next break.
eye-saver snooze [MINUTES]   Take the break in MINUTES minutes (default 5).
eye-saver pause [MINUTES]    Pause for MINUTES minutes, or until "resume".
eye-saver resume             End a pause.
eye-saver status [--json]    Show the state.
eye-saver run                Run the eye saver. The user service does this.
```

The command fails with exit status 1 when the eye saver does not run, and with
exit status 2 when its arguments are not correct. `status --json` does not
fail: when the eye saver does not run, it prints
`{"running":false,"settingsVersion":1}`.

### Status for programs

`eye-saver status --json` prints one JSON object:

| Key | Value |
| --- | --- |
| `running` | `true` |
| `enabled` | The `enabled` setting in effect. |
| `state` | `"work"`, `"break"`, `"paused"` or `"disabled"`. |
| `pausedUntil` | When a timed pause ends (ISO 8601, UTC), else `null`. A pause until `resume` has `"state": "paused"` and `"pausedUntil": null`. |
| `nextBreak` | When the next break starts (ISO 8601, UTC) in the `"work"` state, else `null`. |
| `delayedBy` | `"video"` or `"fullscreen"` when the next break waits for that reason, else `null`. |
| `settingsVersion` | The newest settings file version that the eye saver reads. |
| `settingsFile` | The path of the user's settings file. |
| `settingsProblem` | Why the eye saver ignores the user's settings file, else `null`. |
| `settings` | The settings in effect, without `version`. |

Example:

```json
{
  "running": true,
  "enabled": true,
  "state": "work",
  "pausedUntil": null,
  "nextBreak": "2026-12-09T15:40:00.000Z",
  "delayedBy": null,
  "settingsVersion": 1,
  "settingsFile": "/home/ada/.config/sketch/eye-saver.json",
  "settingsProblem": null,
  "settings": {
    "enabled": true,
    "intervalMinutes": 20,
    "breakSeconds": 70,
    "exercises": ["gaze", "blink", "far"],
    "chime": true,
    "pauseDuringVideo": true,
    "pauseDuringFullscreen": true
  }
}
```

Programs must ignore keys that they do not know. New keys can come in later
releases.

## Settings

Each user has a settings file, `$XDG_CONFIG_HOME/sketch/eye-saver.json`
(usually `~/.config/sketch/eye-saver.json`). The eye saver only reads it. It
reads the file when it starts and each time the file changes, and the new
values apply at once. A setting that is not in the file has its default
value. The defaults come from the home-manager module, else from the table
below.

[schema/eye-saver.schema.json](schema/eye-saver.schema.json) is the JSON
Schema of version 1:

| Key | Type | Default | Meaning |
| --- | --- | --- | --- |
| `version` | `1` | (required) | The version of the format. |
| `enabled` | boolean | `true` | Show breaks. |
| `intervalMinutes` | integer, 1 to 240 | `20` | Minutes of work between two breaks. A change starts a new work period. |
| `breakSeconds` | integer, 10 to 600 | `70` | Length of a break, shared between the exercises. |
| `exercises` | list of `"gaze"`, `"blink"`, `"far"`, at least one, each at most once | all three | The exercises of a break. They always come in the order gaze, blink, far. |
| `chime` | boolean | `true` | Play a sound when a break ends. |
| `pauseDuringVideo` | boolean | `true` | Delay a break while the focused window plays a video. |
| `pauseDuringFullscreen` | boolean | `true` | Delay a break while the focused window fills its whole screen. |

Example:

```json
{
  "version": 1,
  "intervalMinutes": 30,
  "exercises": ["blink", "far"],
  "chime": false
}
```

A delayed break starts 15 seconds after the reason stops. "Plays a video"
means that a media player reports playback through
[MPRIS](https://specifications.freedesktop.org/mpris-spec/latest/) and that it
is the application of the focused window, for example a web browser that
plays a video. Music that plays in the background does not delay a break. If
niri cannot tell the focused window, any media player that plays delays the
break.

If the file is not valid JSON, does not agree with the schema, or has a
version newer than the eye saver reads, the eye saver ignores all of it, uses
the defaults, and writes the reason to its log
(`journalctl --user -u eye-saver`) and to `settingsProblem` in the status.

A program that writes the file must:

- write `"version": 1` and only the keys of the schema;
- keep the keys that it does not change;
- not change a file whose version is newer than it knows;
- replace the file in one step (write a temporary file in the same directory,
  then rename it), so that the eye saver never reads half a file.

## Nix

The flake gives `packages.<system>.default` and `homeManagerModules.default`
for `x86_64-linux` and `aarch64-linux`.

```nix
{
  inputs.sketch-eye-saver.url = "github:SketchLinux/sketch-eye-saver";

  # In a home-manager configuration:
  imports = [ inputs.sketch-eye-saver.homeManagerModules.default ];
  services.eye-saver = {
    enable = true;
    defaults.intervalMinutes = 30;
  };
}
```

`services.eye-saver.defaults.<key>` sets the default of each setting in the
table above. The user's settings file overrides these values, so that each
user can change their own settings without a rebuild.

`nix flake check` runs `qmllint` on the QML files, checks the example files in
`tests/settings` against the schema and against the parser of the eye saver,
and evaluates the home-manager module.

## License

Licensed under either of MIT ([LICENSE-MIT](LICENSE-MIT)) or Apache-2.0
([LICENSE-APACHE](LICENSE-APACHE)) at your option, without warranty of any
kind.

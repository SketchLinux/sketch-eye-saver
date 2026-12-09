pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland

// Work/break cycle. All durations are in seconds.
Singleton {
    id: root

    readonly property var settings: Settings.values
    readonly property bool enabled: settings.enabled
    readonly property int workDuration: settings.intervalMinutes * 60

    property int warningLead: 15
    property int snoozeDuration: 5 * 60
    // No input for this long counts as a rest and restarts the work period.
    property int idleReset: 5 * 60
    // Every n-th break ends with time to stand up and move.
    property int longBreakEvery: 3
    property int moveDuration: 3 * 60
    // The share of the break time that each exercise gets, in break order.
    readonly property var exerciseWeights: ({ gaze: 38, blink: 12, far: 20 })
    // A break that is still on this long after its planned end is stopped,
    // so that the overlay cannot stay on the screens.
    property int breakGrace: 30

    // Sound file played when a break ends.
    readonly property string chimeFile: Quickshell.env("EYE_SAVER_CHIME") ?? ""
    readonly property bool chime: settings.chime && chimeFile !== ""

    property string state: enabled ? "work" : "disabled" // "work", "break", "paused" or "disabled"
    readonly property bool onBreak: state === "break"

    property double now: Date.now()
    // Not derived from `now`: that would re-evaluate on every tick and never expire.
    property double workEnd: Date.now() + workDuration * 1000
    readonly property int workRemaining: Math.max(0, Math.ceil((workEnd - now) / 1000))
    readonly property bool warning: state === "work" && !idle.isIdle && delayReason === "" && workRemaining <= warningLead
    // 0 when paused until `resume`.
    property double pausedUntil: 0

    property int completedBreaks: 0
    property var phases: []
    property int phaseIndex: 0
    readonly property var phase: onBreak ? phases[phaseIndex] : null
    property double phaseEnd: 0
    readonly property int phaseRemaining: Math.max(0, Math.ceil((phaseEnd - now) / 1000))
    property double breakDeadline: 0

    // Name of the output that shows the exercises; the others are only dimmed.
    property string focusedOutput: ""

    // What niri reported last about the focused output and window, and when.
    property var outputLogical: null
    property string focusedApp: ""
    property bool focusedFullscreen: false
    property double focusCheckedAt: 0
    readonly property bool focusKnown: now - focusCheckedAt < 10 * 1000
    readonly property bool videoPlaying: Mpris.players.values.some(player => player.isPlaying
        && (!focusKnown || sameApp(focusedApp, player)))
    // Why the next break waits: "video", "fullscreen" or "".
    readonly property string delayReason: {
        if (settings.pauseDuringFullscreen && focusKnown && focusedFullscreen)
            return "fullscreen";
        if (settings.pauseDuringVideo && videoPlaying)
            return "video";
        return "";
    }

    onEnabledChanged: {
        if (enabled)
            restartWork();
        else
            state = "disabled";
    }
    onWorkDurationChanged: {
        if (state === "work")
            restartWork();
    }

    // Whether the window with this app ID belongs to the media player.
    function sameApp(appId, player) {
        const app = appId.toLowerCase();
        return [player.desktopEntry, player.identity].some(name => {
            const other = (name ?? "").toLowerCase();
            return other !== "" && (other === app || app.endsWith("." + other) || other.endsWith("." + app));
        });
    }

    function restartWork(seconds) {
        now = Date.now();
        workEnd = now + (seconds ?? workDuration) * 1000;
        pausedUntil = 0;
        state = enabled ? "work" : "disabled";
    }

    // Splits the break time between the chosen exercises.
    function breakPhases() {
        const kinds = ["gaze", "blink", "far"].filter(kind => settings.exercises.includes(kind));
        const total = kinds.reduce((sum, kind) => sum + exerciseWeights[kind], 0);
        let left = settings.breakSeconds;
        const list = kinds.map((kind, index) => {
            const duration = index === kinds.length - 1
                ? left
                : Math.max(1, Math.round(settings.breakSeconds * exerciseWeights[kind] / total));
            left -= duration;
            return { kind: kind, duration: duration };
        });
        if ((completedBreaks + 1) % longBreakEvery === 0)
            list.push({ kind: "move", duration: moveDuration });
        return list;
    }

    function startBreak() {
        phases = breakPhases();
        focusedOutput = "";
        focusedOutputQuery.running = true;
        now = Date.now();
        breakDeadline = now + (phases.reduce((sum, p) => sum + p.duration, 0) + breakGrace) * 1000;
        state = "break";
        enterPhase(0);
    }

    function enterPhase(index) {
        phaseIndex = index;
        now = Date.now();
        phaseEnd = now + phases[index].duration * 1000;
        phaseTimer.restart();
    }

    function finishBreak() {
        completedBreaks++;
        if (chime)
            chimePlayer.running = true;
        restartWork();
    }

    // Ends the break, or skips the next one.
    function skip() {
        if (onBreak || state === "work")
            restartWork();
    }

    function snooze(minutes) {
        if (onBreak || state === "work")
            restartWork(minutes > 0 ? minutes * 60 : snoozeDuration);
    }

    function pause(minutes) {
        if (state === "disabled")
            return;
        now = Date.now();
        pausedUntil = minutes > 0 ? now + minutes * 60 * 1000 : 0;
        state = "paused";
    }

    function resume() {
        if (state === "paused")
            restartWork();
    }

    function isoTime(ms) {
        return new Date(ms).toISOString();
    }

    function statusText() {
        switch (state) {
        case "work":
            return delayReason !== ""
                ? `work, break waits while ${delayReason === "video" ? "a video plays" : "a window is full screen"}`
                : `work, break in ${workRemaining} s`;
        case "break":
            return `break, ${phaseRemaining} s left in this exercise`;
        case "paused":
            return pausedUntil > 0 ? `paused until ${new Date(pausedUntil).toLocaleTimeString()}` : "paused";
        default:
            return "disabled";
        }
    }

    function statusJson() {
        return JSON.stringify({
            running: true,
            enabled: enabled,
            state: state,
            pausedUntil: state === "paused" && pausedUntil > 0 ? isoTime(pausedUntil) : null,
            nextBreak: state === "work" ? isoTime(workEnd) : null,
            delayedBy: state === "work" && delayReason !== "" ? delayReason : null,
            settingsVersion: Settings.version,
            settingsFile: Settings.path,
            settingsProblem: Settings.problem !== "" ? Settings.problem : null,
            settings: settings
        });
    }

    Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: {
            const previous = root.now;
            root.now = Date.now();
            switch (root.state) {
            case "paused":
                if (root.pausedUntil > 0 && root.now >= root.pausedUntil)
                    root.restartWork();
                break;
            case "break":
                if (root.now >= root.breakDeadline) {
                    console.warn("eye saver: the break did not end in time, stopping it");
                    root.restartWork();
                }
                break;
            case "work":
                if (idle.isIdle)
                    break;
                // A long gap between ticks means the machine was suspended.
                if (root.now - previous > root.idleReset * 1000)
                    root.restartWork();
                else if (root.delayReason !== "" && root.workEnd - root.now < root.warningLead * 1000)
                    root.workEnd = root.now + root.warningLead * 1000;
                else if (root.now >= root.workEnd)
                    root.startBreak();
                break;
            }
        }
    }

    Timer {
        id: phaseTimer
        interval: root.phase ? root.phase.duration * 1000 : 0
        running: root.onBreak
        onTriggered: {
            if (root.phaseIndex + 1 < root.phases.length)
                root.enterPhase(root.phaseIndex + 1);
            else
                root.finishBreak();
        }
    }

    IdleMonitor {
        id: idle
        enabled: root.state === "work"
        timeout: root.idleReset
        onIsIdleChanged: {
            if (!isIdle && root.state === "work")
                root.restartWork();
        }
    }

    // Shortly before a break, look at the focused window to find out whether
    // the break must wait.
    Timer {
        interval: 5000
        repeat: true
        triggeredOnStart: true
        running: root.state === "work" && root.workRemaining <= root.warningLead + 10
            && (root.settings.pauseDuringFullscreen || root.settings.pauseDuringVideo)
        onTriggered: {
            focusedOutputQuery.running = true;
            focusedWindowQuery.running = true;
        }
    }

    Process {
        id: focusedOutputQuery
        command: ["niri", "msg", "--json", "focused-output"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const output = JSON.parse(text);
                    root.focusedOutput = output.name;
                    root.outputLogical = output.logical;
                } catch (error) {
                    root.outputLogical = null;
                }
            }
        }
    }

    Process {
        id: focusedWindowQuery
        command: ["niri", "msg", "--json", "focused-window"]
        stdout: StdioCollector {
            onStreamFinished: {
                let window;
                try {
                    window = JSON.parse(text);
                } catch (error) {
                    return;
                }
                const size = window?.layout?.window_size;
                const output = root.outputLogical;
                root.focusedApp = window?.app_id ?? "";
                root.focusedFullscreen = !!size && !!output && size[0] >= output.width && size[1] >= output.height;
                root.focusCheckedAt = Date.now();
            }
        }
    }

    Process {
        id: chimePlayer
        command: ["pw-play", root.chimeFile]
    }

    IpcHandler {
        target: "eyesaver"

        function start(): void { root.startBreak(); }
        function skip(): void { root.skip(); }
        function snooze(minutes: int): void { root.snooze(minutes); }
        function pause(minutes: int): void { root.pause(minutes); }
        function resume(): void { root.resume(); }
        function status(): string { return root.statusText(); }
        function statusJson(): string { return root.statusJson(); }
    }
}

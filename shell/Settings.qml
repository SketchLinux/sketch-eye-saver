pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "settings.js" as Format

// The settings in effect: the user's file over the defaults over the built-in
// values. The user's file is only read, never written. When it changes on
// disk, the new values apply at once.
Singleton {
    id: root

    readonly property int version: Format.version

    readonly property string path: Quickshell.env("EYE_SAVER_SETTINGS")
        || `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/sketch/eye-saver.json`
    // Written by the home-manager module; same format as the user's file.
    readonly property string defaultsPath: Quickshell.env("EYE_SAVER_DEFAULTS") ?? ""

    property var defaults: ({})
    property var user: ({})
    // Why the user's file is ignored; empty when it is used or absent.
    property string problem: ""

    readonly property var values: Object.assign({}, Format.builtinDefaults, defaults, user)

    function load(text, origin) {
        const result = Format.parse(text);
        if (result.problem !== "")
            console.warn(`eye saver: ignoring ${origin}: ${result.problem}. Using the defaults.`);
        return result;
    }

    FileView {
        path: root.defaultsPath
        printErrors: false
        onLoaded: root.defaults = root.load(text(), path).settings
        onLoadFailed: console.warn(`eye saver: cannot read the defaults file ${path}`)
    }

    // The watch also sees the file appear, but only when its directory exists.
    Process {
        running: true
        command: ["mkdir", "-p", root.path.substring(0, root.path.lastIndexOf("/"))]
        onRunningChanged: {
            if (!running)
                userFile.path = root.path;
        }
    }

    FileView {
        id: userFile

        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const result = root.load(text(), path);
            root.user = result.settings;
            root.problem = result.problem;
        }
        onLoadFailed: error => {
            root.user = {};
            if (error === FileViewError.FileNotFound) {
                root.problem = "";
            } else {
                root.problem = FileViewError.toString(error);
                console.warn(`eye saver: cannot read ${path}: ${root.problem}. Using the defaults.`);
            }
        }
    }
}

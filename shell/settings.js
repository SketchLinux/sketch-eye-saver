.pragma library

// The settings file format. schema/eye-saver.schema.json describes the same
// rules; keep the two in step.

var version = 1;

var exerciseKinds = ["gaze", "blink", "far"];

var builtinDefaults = {
    enabled: true,
    intervalMinutes: 20,
    breakSeconds: 70,
    exercises: ["gaze", "blink", "far"],
    chime: true,
    pauseDuringVideo: true,
    pauseDuringFullscreen: true
};

var ranges = {
    intervalMinutes: [1, 240],
    breakSeconds: [10, 600]
};

// Returns why `data` is not a valid settings object, or "" when it is valid.
function problem(data) {
    if (typeof data !== "object" || data === null || Array.isArray(data))
        return "the content is not a JSON object";
    if (!Number.isInteger(data.version))
        return "\"version\" is missing or is not an integer";
    if (data.version > version)
        return `the file has version ${data.version}, but this program reads only version ${version}`;
    if (data.version < 1)
        return `version ${data.version} does not exist`;

    for (const key of Object.keys(data)) {
        const value = data[key];
        switch (key) {
        case "version":
            break;
        case "enabled":
        case "chime":
        case "pauseDuringVideo":
        case "pauseDuringFullscreen":
            if (typeof value !== "boolean")
                return `"${key}" must be true or false`;
            break;
        case "intervalMinutes":
        case "breakSeconds": {
            const [min, max] = ranges[key];
            if (!Number.isInteger(value) || value < min || value > max)
                return `"${key}" must be an integer from ${min} to ${max}`;
            break;
        }
        case "exercises":
            if (!Array.isArray(value) || value.length === 0
                    || value.some(kind => !exerciseKinds.includes(kind))
                    || new Set(value).size !== value.length)
                return `"exercises" must be a list of one or more of ${exerciseKinds.join(", ")}, each at most once`;
            break;
        default:
            return `"${key}" is not a known setting`;
        }
    }
    return "";
}

// Parses the text of a settings file. Returns { settings, problem }: the
// settings without "version", or an empty object and the reason.
function parse(text) {
    let data;
    try {
        data = JSON.parse(text);
    } catch (error) {
        return { settings: {}, problem: `the content is not valid JSON (${error.message})` };
    }
    const reason = problem(data);
    if (reason !== "")
        return { settings: {}, problem: reason };
    const settings = Object.assign({}, data);
    delete settings.version;
    return { settings: settings, problem: "" };
}

// Checks the parser of the eye saver (shell/settings.js) with the example
// settings files: every file in valid/ must pass, every file in invalid/ must
// fail. The schema test uses the same files, so the two stay in step.
const fs = require("fs");
const path = require("path");

const [shellDir, examples] = process.argv.slice(2);
const source = fs.readFileSync(path.join(shellDir, "settings.js"), "utf8").replace(/^\.pragma library$/m, "");
const format = new Function(`${source}\nreturn { parse, builtinDefaults, version };`)();

let failed = false;
function check(name, text, valid) {
    const reason = format.parse(text).problem;
    if (valid && reason !== "") {
        console.log(`${name}: ${reason}`);
        failed = true;
    } else if (!valid && reason === "") {
        console.log(`${name}: accepted, but it is not valid`);
        failed = true;
    }
}

for (const kind of ["valid", "invalid"]) {
    const dir = path.join(examples, kind);
    for (const name of fs.readdirSync(dir).sort())
        check(name, fs.readFileSync(path.join(dir, name), "utf8"), kind === "valid");
}
check("built-in defaults", JSON.stringify({ version: format.version, ...format.builtinDefaults }), true);

process.exit(failed ? 1 : 0);

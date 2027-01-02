"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

// Exercise the actual QML functions without a running compositor.
const config = {};
const scope = vm.createContext({ root: config, ValoraConfig: config });
function load(file, names) {
    const source = fs.readFileSync(path.join(__dirname, "../modules/valora", file), "utf8");
    for (const name of names) {
        const start = source.indexOf("    function " + name + "(");
        assert.ok(start >= 0, name);
        const body = source.slice(start, source.indexOf("\n    }", start) + 6)
            .replace(/: (string|real|void|var)\b/g, "");
        vm.runInContext(body, scope, { filename: file });
        config[name] = scope[name];
    }
}
load("config/ValoraConfig.qml", ["clampNumber", "sanitizeMaterialOverrides", "sanitizeStyle", "defaultStyle"]);
load("ValoraMaterialsEditor.qml", ["chooseMaterial", "resetMaterial"]);
load("ValoraInterfaceSettings.qml", ["setStyle"]);

config.style = config.sanitizeStyle({ interfaceFont: "Inter", frostedWallpaper: true, liquidGlass: true });
assert.equal(config.style.motionAmount, 1, "old profiles retain their previous travel");
assert.equal(require("../defaults/native.json").style.motionAmount, config.defaultStyle().motionAmount);
for (const [amount, expected] of [[-1, 0], [0, 0], [0.55, 0.55], [2, 1]]) {
    const restored = config.sanitizeStyle({ motionScale: 0.8, motionAmount: amount });
    assert.equal(restored.motionAmount, expected);
    assert.equal(restored.motionScale, 0.8);
}
config.setStyle("motionAmount", 0.35);
assert.equal(config.style.glassFinish, "clear");
assert.equal(config.style.glassBlur, config.defaultStyle().glassBlur);
for (const mode of ["off", "blur", "prism", "satin", "grain", "clear", "blur"]) {
    config.chooseMaterial(mode);
    const saved = config.sanitizeStyle(JSON.parse(JSON.stringify(config.style)));
    assert.equal(saved.frostedWallpaper, mode !== "off");
    assert.equal(saved.liquidGlass, !["off", "blur"].includes(mode));
    assert.equal(saved.glassFinish, ["prism", "satin", "grain"].includes(mode) ? mode : "clear");
}
config.chooseMaterial("prism");
config.chooseMaterial("unsupported");
assert.equal(config.style.glassFinish, "prism");
config.setStyle("glassGrain", 1.8);
assert.equal(config.style.glassGrain, 1);
config.setStyle("glassBlur", 0);
config.setStyle("glassDepth", -1);
config.setStyle("glassGloss", 5);
config.setStyle("glassTint", 2);
assert.equal(config.style.glassBlur, 0);
assert.equal(config.style.glassDepth, 0);
assert.equal(config.style.glassGloss, 1);
assert.equal(config.style.glassTint, 0.88);
config.resetMaterial();
assert.equal(config.style.motionAmount, 0.35);
assert.equal(config.style.interfaceFont, "Inter");
for (const [key, value] of Object.entries(config.defaultStyle())) {
    if (/^(glass|frosted|liquid)/.test(key)) {
        assert.equal(config.style[key], value, key);
        assert.equal(require("../defaults/native.json").style[key], value, key);
    }
}

// The low-power backend must not decode another wallpaper or paint a square
// over a rounded surface. The same corner contract drives the shader.
const backdrop = fs.readFileSync(path.join(__dirname, "../modules/valora/ValoraGlassBackdrop.qml"), "utf8");
const shader = fs.readFileSync(path.join(__dirname, "../modules/valora/shaders/liquid.frag"), "utf8");
assert.match(backdrop, /visible: root\.fallback[\s\S]*?topLeftRadius: root\.paneCorners\.x/);
assert.match(backdrop, /source: root\.visible && !root\.fallback \? root\.picture : ""/);
assert.match(backdrop, /active: root\.visible && !root\.fallback && root\.video/);
assert.match(shader, /vec4 corners;/);
assert.match(shader, /vec4 joins;/);
assert.match(shader, /joinedWeight/);
assert.match(shader, /vec4 coatingEdges;/);
assert.match(shader, /coatingWeight \* qt_Opacity/);
assert.match(shader, /mineralPosition = origin \+ local/);
assert.match(backdrop, /readonly property vector4d coatingEdges: root\.coatingJoins/);
assert.doesNotMatch(shader, /float time;/);

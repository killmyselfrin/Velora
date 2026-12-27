#!/usr/bin/env node
"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const path = require("node:path");

const sourcePath = path.join(__dirname, "..", "modules", "valora", "ValoraSeasonalCalendar.js");
const source = fs.readFileSync(sourcePath, "utf8").replace(/^\.pragma library\s*/, "");
const calendar = {};
vm.runInNewContext(source, calendar, { filename: sourcePath });

assert.equal(calendar.seasonForMonth(0, "north"), "winter");
assert.equal(calendar.seasonForMonth(3, "north"), "spring");
assert.equal(calendar.seasonForMonth(6, "north"), "summer");
assert.equal(calendar.seasonForMonth(9, "north"), "autumn");
assert.equal(calendar.seasonForMonth(11, "north"), "winter");
assert.equal(calendar.seasonForMonth(0, "south"), "summer");
assert.equal(calendar.seasonForMonth(3, "south"), "autumn");
assert.equal(calendar.seasonForMonth(6, "south"), "winter");
assert.equal(calendar.seasonForMonth(9, "south"), "spring");
assert.equal(calendar.seasonForMonth(-1, "north"), "");
assert.equal(calendar.seasonForMonth(12, "north"), "");

assert.equal(calendar.newYearGreetingKey(2027, 0, 1, 0, 0, "", 6), "new-year:2027");
assert.equal(calendar.newYearGreetingKey(2027, 0, 1, 5, 59, "", 6), "new-year:2027");
assert.equal(calendar.newYearGreetingKey(2027, 0, 1, 6, 0, "", 6), "");
assert.equal(calendar.newYearGreetingKey(2027, 11, 31, 23, 59, "", 6), "");
assert.equal(calendar.newYearGreetingKey(2027, 0, 2, 0, 1, "", 6), "");
assert.equal(calendar.newYearGreetingKey(2027, 0, 1, 1, 0, "new-year:2027", 6), "");
assert.equal(calendar.newYearGreetingKey(2027, 0, 1, 1, 0, "", 0), "");
assert.equal(calendar.newYearGreetingKey(2027, 0, 1, 1, 0, "", 48), "new-year:2027");
assert.equal(calendar.newYearGreetingKey(1969, 0, 1, 1, 0, "", 6), "");

const snowPath = path.join(path.dirname(sourcePath), "ValoraSnow.js");
const snow = {};
vm.runInNewContext(fs.readFileSync(snowPath, "utf8").replace(/^\.pragma library\s*/, ""), snow, {filename: snowPath});
for (const length of [340, 800, 1920, 5120]) {
    const f = snow.field(length, 44);
    const middle = Math.floor(f.drift.length / 2);
    assert.ok(f.drift[middle] > 0);
    snow.sweep(f, 80, true);
    snow.sweep(f, length - 80, true);
    assert.equal(f.drift[middle], 0);
    assert.ok(f.drift[0] > 0 && f.spray.length <= 36);
    snow.sweep(f, middle * f.step, true);
    for (let i = 0; i < 80; ++i) snow.advance(f, 0.04, true);
    assert.equal(f.drift[middle], 0);
    assert.equal(f.spray.length, 0);
    f.cursor = -1;
    for (let i = 0; i < 180; ++i) snow.advance(f, 0.04, false);
    assert.ok(f.drift[middle] > 0.25 && f.drift.every(v => v >= 0 && v <= 4.5));
    assert.ok(f.drift.length <= 641 && f.flakes.length <= 126);
    snow.sweep(f, middle * f.step, false);
    assert.equal(f.spray.length, 0);
    assert.equal(f.drift[middle], 0);
}
console.log("Seasonal calendar, fast pointer sweeps, snow recovery and bounded particles passed");

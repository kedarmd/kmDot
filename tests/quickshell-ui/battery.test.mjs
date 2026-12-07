import test from "node:test";
import assert from "node:assert/strict";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const battery = require("../../config/quickshell/components/battery.js");

test("percentOf normalizes fractions, percentages, and invalid inputs", () => {
  assert.equal(battery.percentOf(undefined), 0);
  assert.equal(battery.percentOf(null), 0);
  assert.equal(battery.percentOf(Number.NaN), 0);
  assert.equal(battery.percentOf(0.5), 50);
  assert.equal(battery.percentOf(1), 100);
  assert.equal(battery.percentOf(1.2), 100);
  assert.equal(battery.percentOf(73.6), 74);
  assert.equal(battery.percentOf(-5), 0);
  assert.equal(battery.percentOf(120), 100);
});

test("iconName maps percent to Nerd Font decile battery glyph names", () => {
  assert.equal(battery.iconName(0), "battery-empty");
  assert.equal(battery.iconName(4), "battery-10");
  assert.equal(battery.iconName(55), "battery-60");
  assert.equal(battery.iconName(96), "battery-100");
});

test("parseHistory parses valid lines newest-first into oldest-first points", () => {
  const pts = battery.parseHistory([
    "1700000200 80 discharging",
    "bad line",
    "1700000100 85 discharging",
    "notnum 90 discharging",
  ]);
  assert.deepEqual(pts, [
    { epoch: 1700000100, pct: 85 },
    { epoch: 1700000200, pct: 80 },
  ]);
});

test("downsample keeps arrays <= cap intact and caps larger arrays", () => {
  const small = [{ epoch: 1, pct: 10 }, { epoch: 2, pct: 20 }];
  assert.deepEqual(battery.downsample(small, 5), small);

  const many = Array.from({ length: 200 }, (_, i) => ({ epoch: i, pct: i % 100 }));
  const sampled = battery.downsample(many, 50);
  assert.ok(sampled.length <= 51);
  assert.deepEqual(sampled[0], many[0]);
  assert.deepEqual(sampled[sampled.length - 1], many[many.length - 1]);
});

test("plotArea, xForEpoch, and yForPct compute graph coordinates", () => {
  const area = battery.plotArea(204, 102);
  assert.deepEqual(area, { left: 2, top: 8, width: 200, height: 86 });
  const pts = [{ epoch: 100, pct: 0 }, { epoch: 200, pct: 100 }];
  assert.equal(battery.xForEpoch(pts, 100, area), 2);
  assert.equal(battery.xForEpoch(pts, 150, area), 102);
  assert.equal(battery.xForEpoch(pts, 200, area), 202);
  assert.equal(battery.yForPct(100, area), 8);
  assert.equal(battery.yForPct(0, area), 94);
});

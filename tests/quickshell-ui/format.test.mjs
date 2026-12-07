import test from "node:test";
import assert from "node:assert/strict";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const format = require("../../config/quickshell/components/format.js");

test("formatClock formats seconds as m:ss or h:mm:ss and clamps invalid/negative", () => {
  assert.equal(format.formatClock(-10), "0:00");
  assert.equal(format.formatClock(Number.NaN), "0:00");
  assert.equal(format.formatClock(7), "0:07");
  assert.equal(format.formatClock(187), "3:07");
  assert.equal(format.formatClock(3723), "1:02:03");
});

test("formatDuration formats compact spans", () => {
  assert.equal(format.formatDuration(0), "");
  assert.equal(format.formatDuration(-5), "");
  assert.equal(format.formatDuration(15), "<1m");
  assert.equal(format.formatDuration(42 * 60), "42m");
  assert.equal(format.formatDuration(2 * 3600), "2h");
  assert.equal(format.formatDuration(3900), "1h 5m");
});

test("formatHourMinute formats 12-hour wall clock", () => {
  const midnight = new Date(2026, 0, 1, 0, 5, 0).getTime() / 1000;
  const noon = new Date(2026, 0, 1, 12, 0, 0).getTime() / 1000;
  const evening = new Date(2026, 0, 1, 19, 5, 0).getTime() / 1000;
  assert.equal(format.formatHourMinute(midnight), "12:05 AM");
  assert.equal(format.formatHourMinute(noon), "12:00 PM");
  assert.equal(format.formatHourMinute(evening), "7:05 PM");
});

test('relativeTimeLong gives verbose pluralised spans', () => {
  const now = 1_000_000 * 1000;
  assert.equal(format.relativeTimeLong(1_000_000 - 5, now), 'Just now');
  assert.equal(format.relativeTimeLong(1_000_000 - 60, now), '1 minute ago');
  assert.equal(format.relativeTimeLong(1_000_000 - 7200, now), '2 hours ago');
  assert.equal(format.relativeTimeLong(1_000_000 - 86400 * 3, now), '3 days ago');
});

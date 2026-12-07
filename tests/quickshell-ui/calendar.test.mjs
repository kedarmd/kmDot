import test from "node:test";
import assert from "node:assert/strict";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const cal = require("../../config/quickshell/components/calendar.js");

test("fmtDate and sameDate handle calendar dates", () => {
  const d = new Date(2026, 0, 5);
  assert.equal(cal.fmtDate(d), "2026-01-05");
  assert.equal(cal.sameDate(d, new Date(2026, 0, 5, 18, 30)), true);
  assert.equal(cal.sameDate(d, new Date(2026, 0, 6)), false);
  assert.equal(cal.sameDate(d, null), false);
});

test("buildCells returns 42 cells with month, today, selected, and event flags", () => {
  const today = new Date(2026, 11, 7);
  const selected = new Date(2026, 11, 10);
  const events = { "2026-12-10": [{ t: "Standup", s: "09:30" }] };
  const cells = cal.buildCells(2026, 11, today, selected, events);

  assert.equal(cells.length, 42);
  // Dec 1, 2026 is Tuesday (index 2), so index 0 is Nov 29
  assert.equal(cal.fmtDate(cells[0].date), "2026-11-29");
  assert.equal(cells[0].inMonth, false);
  assert.equal(cells[2].inMonth, true);
  assert.equal(cells[2].date.getDate(), 1);

  const todayCell = cells.find((c) => c.isToday);
  assert.equal(cal.fmtDate(todayCell.date), "2026-12-07");

  const selCell = cells.find((c) => c.isSelected);
  assert.equal(cal.fmtDate(selCell.date), "2026-12-10");
  assert.equal(selCell.hasEvents, true);
});

test("shiftMonthState and moveSelectionState wrap across year boundaries", () => {
  const shifted = cal.shiftMonthState(2026, 11, 1);
  assert.equal(shifted.year, 2027);
  assert.equal(shifted.monthIndex, 0);
  assert.equal(cal.fmtDate(shifted.selectedDay), "2027-01-01");

  const moved = cal.moveSelectionState(2026, 0, new Date(2026, 0, 1), -1, 0);
  assert.equal(moved.year, 2025);
  assert.equal(moved.monthIndex, 11);
  assert.equal(cal.fmtDate(moved.selectedDay), "2025-12-31");
});

test("titles and time formatting match 12-hour conventions", () => {
  assert.equal(cal.monthTitle(2026, 11), "December 2026");
  assert.equal(cal.selectedTitle(new Date(2026, 11, 7)), "Monday, December 7");
  assert.equal(cal.fmtTime12("00:05"), "12:05 AM");
  assert.equal(cal.fmtTime12("12:30"), "12:30 PM");
  assert.equal(cal.fmtTime12("17:45"), "5:45 PM");
  assert.equal(cal.nowTime(new Date(2026, 11, 7, 0, 4)), "12:04 AM");
  assert.equal(cal.eventTime({ a: true }), "All day");
  assert.equal(cal.eventTime({ s: "09:00", e: "10:15" }), "9:00 AM - 10:15 AM");
  assert.equal(cal.eventTime({ s: "14:00" }), "2:00 PM");
});

test("parseEventsPayload handles valid, error, and malformed JSON", () => {
  assert.deepEqual(cal.parseEventsPayload('{"events":{"2026-12-07":[{"t":"Sync"}]}}'), {
    events: { "2026-12-07": [{ t: "Sync" }] },
    ok: true,
  });
  assert.deepEqual(cal.parseEventsPayload('{"ok":false,"events":{}}'), {
    events: {},
    ok: false,
  });
  assert.deepEqual(cal.parseEventsPayload("not json"), {
    events: {},
    ok: false,
  });
});

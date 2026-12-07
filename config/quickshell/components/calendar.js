// Pure calendar date math, grid generation, and agenda time formatting.
// No Qt/QML dependencies so Node can test it directly.
var MONTHS = [
  "January", "February", "March", "April", "May", "June",
  "July", "August", "September", "October", "November", "December"
]

var WEEKDAYS = [
  "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"
]

// Same as format.js pad2; kept local so this file stays node-requirable alone.
function pad(n) {
  return n < 10 ? "0" + n : "" + n
}

function fmtDate(d) {
  return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate())
}

function sameDate(a, b) {
  return !!(a && b && a.getFullYear() === b.getFullYear()
    && a.getMonth() === b.getMonth() && a.getDate() === b.getDate())
}

function dayEvents(events, d) {
  return events ? (events[fmtDate(d)] || []) : []
}

function hasEvents(events, d) {
  return dayEvents(events, d).length > 0
}

function buildCells(year, monthIndex, today, selectedDay, events) {
  const first = new Date(year, monthIndex, 1).getDay()
  const arr = []
  for (let i = 0; i < 42; i++) {
    const d = new Date(year, monthIndex, i - first + 1)
    arr.push({
      date: d,
      inMonth: d.getMonth() === monthIndex,
      isToday: sameDate(d, today),
      isSelected: sameDate(d, selectedDay),
      hasEvents: hasEvents(events, d)
    })
  }
  return arr
}

function monthTitle(year, monthIndex) {
  return MONTHS[monthIndex] + " " + year
}

function selectedTitle(d) {
  return WEEKDAYS[d.getDay()] + ", " + MONTHS[d.getMonth()] + " " + d.getDate()
}

function shiftMonthState(year, monthIndex, delta) {
  const d = new Date(year, monthIndex + delta, 1)
  return {
    year: d.getFullYear(),
    monthIndex: d.getMonth(),
    selectedDay: d
  }
}

function moveSelectionState(year, monthIndex, selectedDay, dx, dy) {
  const d = new Date(selectedDay.getFullYear(), selectedDay.getMonth(),
    selectedDay.getDate() + dx + dy)
  const crossMonth = d.getFullYear() !== year || d.getMonth() !== monthIndex
  return {
    year: crossMonth ? d.getFullYear() : year,
    monthIndex: crossMonth ? d.getMonth() : monthIndex,
    selectedDay: d
  }
}

function nowTime(d) {
  const date = d || new Date()
  const h = date.getHours()
  const m = date.getMinutes()
  const ampm = h >= 12 ? "PM" : "AM"
  let h12 = h % 12
  if (h12 === 0) h12 = 12
  return h12 + ":" + pad(m) + " " + ampm
}

function fmtTime12(hhmm) {
  const parts = String(hhmm).split(":")
  if (parts.length < 2) return String(hhmm)
  let h = parseInt(parts[0], 10)
  const m = parts[1]
  const ampm = h >= 12 ? "PM" : "AM"
  h = h % 12
  if (h === 0) h = 12
  return h + ":" + m + " " + ampm
}

function eventTime(ev) {
  if (ev.a) return "All day"
  const s = fmtTime12(ev.s)
  if (ev.e) return s + " - " + fmtTime12(ev.e)
  return s
}

function parseEventsPayload(text) {
  try {
    const obj = JSON.parse(String(text).trim())
    return {
      events: obj.events || {},
      ok: obj.ok !== false
    }
  } catch (e) {
    return { events: {}, ok: false }
  }
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    MONTHS, WEEKDAYS, pad, fmtDate, sameDate, dayEvents, hasEvents,
    buildCells, monthTitle, selectedTitle, shiftMonthState, moveSelectionState,
    nowTime, fmtTime12, eventTime, parseEventsPayload
  }
}

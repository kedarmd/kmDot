import test from 'node:test'
import assert from 'node:assert/strict'
import { createRequire } from 'node:module'

const require = createRequire(import.meta.url)
const NH = require('../../config/quickshell/components/notificationhistory.js')
const Fmt = require('../../config/quickshell/components/format.js')

test('relativeTime formats seconds, minutes, hours, days with optional suffix', () => {
  const now = 1_000_000_000
  assert.equal(Fmt.relativeTime(now - 30_000, now), 'now')
  assert.equal(Fmt.relativeTime(now - 120_000, now), '2m')
  assert.equal(Fmt.relativeTime(now - 120_000, now, ' ago'), '2m ago')
  assert.equal(Fmt.relativeTime(now - 7_200_000, now, ' ago'), '2h ago')
  assert.equal(Fmt.relativeTime(now - 172_800_000, now), '2d')
})

test('buildGroups groups by appName, preserves expanded state and open order', () => {
  const entries = [
    { liveId: 3, appName: 'Slack', summary: 'Ping', body: '', urgency: 1, timestamp: 300 },
    { liveId: 2, appName: 'Mail', summary: 'Hi', body: '', urgency: 1, timestamp: 200 },
    { liveId: 1, appName: 'Slack', summary: 'Older', body: '', urgency: 1, timestamp: 100 }
  ]
  const groups = NH.buildGroups(entries, [{ appName: 'Mail', expanded: true }], true)
  assert.equal(groups.length, 2)
  assert.equal(groups[0].appName, 'Mail')
  assert.equal(groups[0].expanded, true)
  assert.equal(groups[1].appName, 'Slack')
  assert.equal(groups[1].entries.length, 2)
})

test('parseSavedHistory caps entries and survives invalid JSON', () => {
  assert.deepEqual(NH.parseSavedHistory('{bad', 10, 500), [])
  const parsed = NH.parseSavedHistory(JSON.stringify([{ appName: 'A' }, { appName: 'B' }]), 1, 500)
  assert.equal(parsed.length, 1)
  assert.equal(parsed[0].liveId, -1)
  assert.equal(parsed[0].timestamp, 500)
})

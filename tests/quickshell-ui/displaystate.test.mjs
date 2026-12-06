import test from 'node:test'
import assert from 'node:assert/strict'
import { createRequire } from 'node:module'

const require = createRequire(import.meta.url)
const DS = require('../../config/quickshell/components/displaystate.js')

test('parseModes deduplicates, sorts by resolution desc then refresh desc', () => {
  const modes = DS.parseModes([
    '1920x1080@60.00Hz',
    '1920x1080@120.00Hz',
    '2560x1440@60.00Hz',
    'bad'
  ])
  assert.equal(modes.length, 3)
  assert.equal(modes[0].width, 2560)
  assert.equal(modes[1].refresh, 120)
})

test('detectMode recognizes mirror, external, and extend', () => {
  const edp = { name: 'eDP-1', disabled: false, mirrorOf: 'none', width: 1920, height: 1080, scale: 1, x: 0, y: 0 }
  const hdmi = { name: 'HDMI-A-1', disabled: false, mirrorOf: 'none', width: 2560, height: 1440, scale: 1, x: 1920, y: 0 }
  assert.equal(DS.detectMode([edp, hdmi]), 'extend')
  assert.equal(DS.detectMode([edp, { ...hdmi, mirrorOf: 'eDP-1' }]), 'mirror')
  assert.equal(DS.detectMode([{ ...edp, disabled: true }, hdmi]), 'external')
})

test('layoutValid rejects overlapping displays and extendedLayout falls back cleanly', () => {
  const a = { name: 'eDP-1', width: 1920, height: 1080, scale: 1, x: 0, y: 0, disabled: false, mirrorOf: 'none' }
  const b = { name: 'HDMI-A-1', width: 1920, height: 1080, scale: 1, x: 100, y: 0, disabled: false, mirrorOf: 'none' }
  assert.equal(DS.layoutValid([a, b]), false)
  const fixed = DS.extendedLayout([b, a], {}, 'eDP-1')
  assert.equal(DS.layoutValid(fixed), true)
  assert.equal(fixed.find(m => m.name === 'HDMI-A-1').x, 0)
  assert.equal(fixed.find(m => m.name === 'eDP-1').x, 1920)
})

test('monitorRule emits valid Lua hl.monitor call', () => {
  const rule = DS.monitorRule({
    name: 'eDP-1', width: 1920, height: 1080, refresh: 60, x: 0, y: 0, scale: 1,
    disabled: false, mirrorOf: 'none'
  }, { enable: true, clearMirror: true })
  assert.match(rule, /^hl\.monitor\(\{ output = "eDP-1", mode = "1920x1080@60\.00", position = "0x0", scale = 1, disabled = false, mirror = "" \}\)$/)
})

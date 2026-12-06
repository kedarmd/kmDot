import test from 'node:test'
import assert from 'node:assert/strict'
import { createRequire } from 'node:module'

const require = createRequire(import.meta.url)
const Match = require('../../config/quickshell/components/launchermatch.js')

test('toStr handles nullish, strings, arrays, array-likes, numbers', () => {
  assert.equal(Match.toStr(null), '')
  assert.equal(Match.toStr(undefined), '')
  assert.equal(Match.toStr('hello'), 'hello')
  assert.equal(Match.toStr(['a', 'b']), 'a b')
  assert.equal(Match.toStr({ join: sep => ['x', 'y'].join(sep) }), 'x y')
  assert.equal(Match.toStr(42), '42')
})

test('fieldScore ranks exact > prefix > substring > fuzzy > miss', () => {
  const exact = Match.fieldScore('Wi-Fi', 'wi-fi')
  const prefix = Match.fieldScore('Wi-Fi Settings', 'wi-fi')
  const substr = Match.fieldScore('Connect Wi-Fi', 'wi-fi')
  const fuzzy = Match.fieldScore('Wireless Fidelity', 'wf')
  const miss = Match.fieldScore('Bluetooth', 'wf')

  assert.equal(exact, 100000)
  assert.ok(exact > prefix)
  assert.ok(prefix > substr)
  assert.ok(substr > fuzzy)
  assert.ok(fuzzy > 0)
  assert.equal(miss, -1)
})

test('filterAndSort preserves order on empty query and sorts descending on match', () => {
  const items = [
    { label: 'System Monitor', subtitle: 'CPU & memory' },
    { label: 'Wi-Fi', subtitle: 'Wireless' },
    { label: 'Bluetooth', subtitle: 'Devices' }
  ]
  const empty = Match.filterAndSort(items, '')
  assert.deepEqual(empty.map(r => r.item.label), ['System Monitor', 'Wi-Fi', 'Bluetooth'])

  const filtered = Match.filterAndSort(items, 'wi')
  assert.deepEqual(filtered.map(r => r.item.label), ['Wi-Fi'])
})

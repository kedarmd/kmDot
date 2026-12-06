import test from 'node:test'
import assert from 'node:assert/strict'
import { createRequire } from 'node:module'

const require = createRequire(import.meta.url)
const Sysmon = require('../../config/quickshell/components/sysmon.js')

test('appendHistory ignores negatives and caps at limit', () => {
  assert.deepEqual(Sysmon.appendHistory([10], -1, 3), [10])
  assert.deepEqual(Sysmon.appendHistory([1, 2, 3], 4, 3), [2, 3, 4])
})

test('parseProcesses parses tab-separated top output and skips malformed lines', () => {
  const rows = Sysmon.parseProcesses('12.5\t4.2\t1234\tnode\nbadline\n0.5\t1.0\t99\tmy app')
  assert.deepEqual(rows, [
    { cpu: 12.5, mem: 4.2, pid: 1234, name: 'node' },
    { cpu: 0.5, mem: 1.0, pid: 99, name: 'my app' }
  ])
})

test('filterProcesses caps to 4 when not in filterMode and matches by name', () => {
  const procs = [
    { pid: 1, name: 'firefox' }, { pid: 2, name: 'kitty' },
    { pid: 3, name: 'node' }, { pid: 4, name: 'zsh' }, { pid: 5, name: 'htop' }
  ]
  assert.equal(Sysmon.filterProcesses(procs, '', false).length, 4)
  assert.equal(Sysmon.filterProcesses(procs, '', true).length, 5)
  assert.deepEqual(Sysmon.filterProcesses(procs, 'NODE', false).map(p => p.pid), [3])
})

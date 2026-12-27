#!/usr/bin/env node
// Exercise real layer-shell geometry without starting production sockets or agents.
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { cpSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'

const repo = fileURLToPath(new URL('../../', import.meta.url))
const temp = mkdtempSync(join(tmpdir(), 'kmdot-bar-view-'))
try {
  cpSync(join(repo, 'config/quickshell'), temp, { recursive: true })
  writeFileSync(join(temp, 'Colors.qml'), execFileSync(join(repo, 'theme-switcher/render-quickshell.sh'), [join(repo, 'themes/nord/quickshell.conf')]))
  const shell = join(temp, 'shell.qml')
  writeFileSync(shell, `import QtQuick
import Quickshell
import Quickshell.Wayland
import QtTest
import "menu"
Scope {
  id: fixture
  function closeAllExcept(page) { if (page !== a) a.close(); if (page !== b) b.close() }
  TestEvent { id: pointer }
  BarPopupHost {
    id: host
    bars: [host]
    property var dropdownTriggers: [left, right]
    Item { id: left; x: 180; width: 40; property var popupRef: a }
    Item { id: right; x: 500; width: 40; property var popupRef: b }
  }
  function hover(x) { pointer.mouseMove(host.contentItem, x, 16, 1, Qt.NoButton, Qt.NoModifier) }
  PopupBase { id: a; scope: fixture; socketEnabled: false; barHost: host; anchorX: 200; cardWidth: 300; cardMinHeight: 180; Text { text: "First" } }
  PopupBase { id: b; scope: fixture; socketEnabled: false; barHost: host; anchorX: 520; cardWidth: 400; cardMinHeight: 350; Text { text: "Second" } }
  Timer {
    property int step: 0
    running: true; repeat: true; interval: 300
    onTriggered: {
      const frame = host.viewport
      console.log("VIEW", JSON.stringify([step, host.visible, a.opened, b.opened, frame.x, frame.width, frame.height, a.pageBody.visible, b.pageBody.visible]))
      if (step === 1) {
        const material = () => [Glass.enabled, frame.color.a < 1, !!host.BackgroundEffect.blurRegion]
        console.log("MATERIAL", JSON.stringify(material()))
        Glass.enabled = !Glass.enabled
        console.log("MATERIAL", JSON.stringify(material()))
      }
      switch (step++) {
        case 0: a.open(); break
        case 1: b.open(); interval = 80; break
        case 2: a.open(); interval = 360; break
        case 3: fixture.hover(520); fixture.hover(200); break
        case 4: fixture.hover(520); break
        case 5: fixture.hover(200); break
        case 6: a.close(); break
        default: Qt.quit()
      }
    }
  }
}`)
  for (const reduced of ['0', '1']) {
    const log = execFileSync('quickshell', ['--no-color', '-p', shell], {
      env: { ...process.env, XDG_STATE_HOME: join(temp, 'state'), KMDOT_REDUCED_MOTION: reduced }, encoding: 'utf8', timeout: 8000,
      stdio: ['ignore', 'pipe', 'pipe']
    })
    const states = [...log.matchAll(/VIEW (\[.*?\])/g)].map(m => JSON.parse(m[1]))
    // The second launch must restore the first launch's opaque setting.
    const glass = [true, true, true], opaque = [false, false, false]
    const materials = [...log.matchAll(/MATERIAL (\[.*?\])/g)].map(m => JSON.parse(m[1]))
    assert.deepEqual(materials, reduced === '0' ? [glass, opaque] : [opaque, glass], log)
    assert.equal(states.length, 8, log)
    const [, first, mid, reversed, skipped, second, returned, closed] = states
    assert.deepEqual(first.slice(1), [true, true, false, 50, 300, 180, true, false])
    assert.deepEqual(mid.slice(1, 4), [true, false, true])
    if (reduced === '1') assert.deepEqual(mid.slice(4, 7), [320, 400, 350])
    else assert.ok(mid[4] > 50 && mid[4] < 320 && mid[5] > 300 && mid[5] < 400 && mid[6] > 180 && mid[6] < 350, log)
    assert.deepEqual(reversed.slice(1), first.slice(1))
    assert.deepEqual(second.slice(1), [true, false, true, 320, 400, 350, false, true])
    assert.deepEqual(skipped.slice(1), first.slice(1))
    assert.deepEqual(returned.slice(1), first.slice(1))
    assert.equal(closed[1], false)
  }
  console.log('Shared popup geometry, interruption, dismissal and reduced motion passed')
} finally {
  rmSync(temp, { recursive: true, force: true })
}

import test from "node:test";
import assert from "node:assert/strict";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const geom = require("../../config/quickshell/components/displaygeometry.js");

const laptop = { name: "eDP-1", x: 0, y: 0, width: 1920, height: 1080, scale: 1.5 };
const external = { name: "DP-1", x: 1280, y: 0, width: 2560, height: 1440, scale: 1 };

test("logicalWidth and logicalHeight divide by scale (defaulting 0/missing to 1)", () => {
  assert.equal(geom.logicalWidth(laptop), 1280);
  assert.equal(geom.logicalHeight(laptop), 720);
  assert.equal(geom.logicalWidth({ width: 1920, height: 1080, scale: 0 }), 1920);
});

test("visualPosition uses display x/y in extend mode and sorted horizontal layout in mirror mode", () => {
  const displays = [laptop, external];
  assert.deepEqual(geom.visualPosition(external, displays, "extend"), { x: 1280, y: 0 });
  assert.deepEqual(geom.visualPosition(external, displays, "mirror"), { x: 0, y: 0 });
  assert.deepEqual(geom.visualPosition(laptop, displays, "mirror"), { x: 2560 + 48, y: 0 });
});

test("bounds, mapScale, mapX, mapY, tileWidth, tileHeight fit displays into canvas", () => {
  const displays = [laptop, external];
  const b = geom.bounds(displays, "extend");
  assert.deepEqual(b, { minX: 0, minY: 0, width: 3840, height: 1440 });
  assert.deepEqual(geom.bounds([], "extend"), { minX: 0, minY: 0, width: 1, height: 1 });

  const scale = geom.mapScale(b, 400, 176);
  assert.ok(Math.abs(scale - 376 / 3840) < 1e-9);
  assert.ok(geom.mapX(laptop, displays, "extend", 400, 176) >= 12);
  assert.ok(geom.tileWidth(external, displays, "extend", 400, 176) > geom.tileWidth(laptop, displays, "extend", 400, 176));
  assert.ok(geom.tileHeight(external, displays, "extend", 400, 176) > geom.tileHeight(laptop, displays, "extend", 400, 176));
});

test("commitDropPosition snaps moving display beside nearest target", () => {
  const displays = [laptop, external];
  const w = 400, h = 176;
  // Drop external to the left of laptop
  const leftDrop = geom.commitDropPosition("DP-1", -200, 20, displays, "extend", w, h);
  assert.equal(leftDrop.x, -2560);
  // Drop external to the right of laptop
  const rightDrop = geom.commitDropPosition("DP-1", 300, 20, displays, "extend", w, h);
  assert.equal(rightDrop.x, 1280);
  // Single display returns null
  assert.equal(geom.commitDropPosition("eDP-1", 10, 10, [laptop], "extend", w, h), null);
});

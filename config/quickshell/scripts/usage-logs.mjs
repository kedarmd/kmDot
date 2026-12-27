#!/usr/bin/env node

import { closeSync, openSync, readdirSync, readSync, statSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

export const codexSessions = join(process.env.CODEX_HOME || join(homedir(), ".codex"), "sessions");

export function* sessionFiles(dir, remaining = 6) {
  if (remaining < 0) return;
  let entries;
  try { entries = readdirSync(dir, { withFileTypes: true }); } catch { return; }
  for (const entry of entries) {
    const path = join(dir, entry.name);
    if (entry.isDirectory()) yield* sessionFiles(path, remaining - 1);
    else if (entry.isFile() && entry.name.endsWith(".jsonl")) {
      try { yield { path, modified: statSync(path).mtimeMs }; } catch { /* Session moved or deleted. */ }
    }
  }
}

// Scan raw blocks before decoding JSON so large tool payloads need not become strings.
function* lines(fd) {
  const buffer = Buffer.allocUnsafe(256 * 1024);
  let parts = [];
  for (;;) {
    const chunk = buffer.subarray(0, readSync(fd, buffer));
    if (!chunk.length) break;
    let start = 0;
    for (let end = chunk.indexOf(10); end >= 0; end = chunk.indexOf(10, start)) {
      const line = chunk.subarray(start, end);
      yield parts.length ? Buffer.concat([...parts, line]) : line;
      if (parts.length) parts = [];
      start = end + 1;
    }
    if (start < chunk.length) parts.push(Buffer.from(chunk.subarray(start)));
  }
  if (parts.length) yield Buffer.concat(parts);
}

export function* readRows(path, markers) {
  let fd;
  try {
    fd = openSync(path, "r");
  } catch { return; }
  try {
    for (const line of lines(fd)) {
      if (!markers.some(marker => line.includes(marker))) continue;
      try { yield JSON.parse(line.toString()); } catch { /* Ignore partial writes. */ }
    }
  } finally { closeSync(fd); }
}

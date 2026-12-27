#!/usr/bin/env node

import { execFileSync, spawn } from "node:child_process";
import { closeSync, fstatSync, openSync, readdirSync, readSync, statSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";
import { createInterface } from "node:readline";

const quotaKey = Buffer.from('"rate_limits"');
const empty = Buffer.alloc(0);
const blockSize = 64 * 1024;
const maxQuotaLine = 256 * 1024;

function* sessionFiles(dir, depth = 0) {
  if (depth > 6) return;
  let entries;
  try { entries = readdirSync(dir, { withFileTypes: true }); } catch { return; }
  for (const entry of entries) {
    const path = join(dir, entry.name);
    if (entry.isDirectory()) yield* sessionFiles(path, depth + 1);
    else if (entry.isFile() && entry.name.endsWith(".jsonl")) {
      try { yield { path, modified: statSync(path).mtimeMs }; } catch { /* Session moved or deleted. */ }
    }
  }
}

function snapshot(head, tail) {
  // A null tail marks an oversized row (e.g. an embedded image), not a quota event.
  if (!tail || head.length + tail.length > maxQuotaLine) return null;
  const line = !tail.length ? head : !head.length ? tail : Buffer.concat([head, tail]);
  if (!line.includes(quotaKey)) return null;
  try {
    const entry = JSON.parse(line.toString("utf8"));
    if (entry.type !== "event_msg" || entry.payload?.type !== "token_count") return null;
    const limits = entry.payload.rate_limits;
    const updatedAt = Date.parse(entry.timestamp);
    if (!limits || !Number.isFinite(updatedAt)) return null;
    const rows = [["5-hour", limits.primary], ["Weekly", limits.secondary]]
      .filter(([, value]) => value?.used_percent != null && Number.isFinite(Number(value.used_percent)))
      .map(([label, value]) => ({ label, usedPercent: Math.round(Number(value.used_percent)), resetsAt: Number(value.resets_at || 0) * 1000 }));
    return rows.length ? { name: "Codex", rows, updatedAt } : null;
  } catch { return null; } // The session may end in a partial row.
}

function readSessionTail(path) {
  const fd = openSync(path, "r");
  try {
    let end = fstatSync(fd).size;
    let tail = empty;
    while (end > 0) {
      const start = Math.max(0, end - blockSize);
      const block = Buffer.allocUnsafe(end - start);
      if (readSync(fd, block, 0, block.length, start) !== block.length) return null;
      let high = block.length;
      for (let i = block.lastIndexOf(10); i >= 0; i = i > 0 ? block.lastIndexOf(10, i - 1) : -1) {
        const result = snapshot(block.subarray(i + 1, high), tail);
        if (result) return result;
        tail = empty;
        high = i;
      }
      const head = block.subarray(0, high);
      tail = tail && head.length + tail.length <= maxQuotaLine ? Buffer.concat([head, tail]) : null;
      end = start;
    }
    return snapshot(empty, tail);
  } finally { closeSync(fd); }
}

function codexQuota() {
  const files = [...sessionFiles(join(process.env.CODEX_HOME || join(homedir(), ".codex"), "sessions"))];
  files.sort((a, b) => b.modified - a.modified);
  let latest = null;
  for (const { path, modified } of files) {
    // Local append-only logs cannot contain a newer event than their last write.
    // Allow a small timestamp margin for filesystem precision and clock adjustment.
    if (latest && modified + 2000 < latest.updatedAt) break;
    let candidate;
    try { candidate = readSessionTail(path); } catch { continue; }
    if (candidate && (!latest || candidate.updatedAt > latest.updatedAt)) latest = candidate;
  }
  return latest || { name: "Codex", error: "No quota snapshot found in Codex sessions" };
}

function liveCodexQuota() {
  return new Promise(resolve => {
    const server = spawn("codex", ["app-server"], { stdio: ["pipe", "pipe", "ignore"] });
    const messages = createInterface({ input: server.stdout });
    let finished = false;
    function finish(result) {
      if (finished) return;
      finished = true;
      clearTimeout(timer);
      messages.close();
      server.stdin.end();
      server.kill("SIGKILL");
      resolve({ name: "Codex", live: true, ...result });
    }
    const unavailable = () => finish({ error: "Could not refresh Codex quota" });
    const timer = setTimeout(() => finish({ error: "Codex quota request timed out" }), 10000);
    const send = message => server.stdin.write(JSON.stringify(message) + "\n");
    server.on("error", unavailable);
    server.on("close", unavailable);
    server.stdin.on("error", unavailable);
    messages.on("line", line => {
      let reply;
      try { reply = JSON.parse(line); } catch { return; }
      if (reply?.id === 1) {
        if (reply.error) return unavailable();
        send({ method: "initialized" });
        send({ id: 2, method: "account/rateLimits/read" });
      } else if (reply?.id === 2) {
        const limits = reply.result?.rateLimits;
        const rows = [["5-hour", limits?.primary], ["Weekly", limits?.secondary]]
          .filter(([, value]) => Number.isFinite(value?.usedPercent))
          .map(([label, value]) => ({ label, usedPercent: Math.round(value.usedPercent), resetsAt: Number(value.resetsAt || 0) * 1000 }));
        if (rows.length) finish({ rows, updatedAt: Date.now() });
        else unavailable();
      }
    });
    send({ id: 1, method: "initialize", params: { clientInfo: { name: "kmdot", version: "1.0.0" } } });
  });
}

function antigravityQuota() {
  let result;
  try {
    result = JSON.parse(execFileSync("agy", ["usage", "--json"], {
      encoding: "utf8", timeout: 15000, maxBuffer: 4 * 1024 * 1024,
      stdio: ["ignore", "pipe", "pipe"], killSignal: "SIGKILL"
    }));
  } catch (error) {
    const message = error.code === "ETIMEDOUT" ? "Quota request timed out"
      : error.code === "ENOENT" ? "Antigravity CLI not found" : "Could not read Antigravity quota";
    return { name: "Antigravity", error: message };
  }
  const groups = result.command?.data?.groups || result.groups || [];
  const rows = [];
  for (const group of groups) {
    for (const bucket of group.buckets || []) {
      const window = String(bucket.window || "").toLowerCase();
      if (window !== "5h" && window !== "weekly") continue;
      if (bucket.remaining_fraction == null || !Number.isFinite(Number(bucket.remaining_fraction))) continue;
      rows.push({
        label: window === "5h" ? "5-hour" : "Weekly",
        group: group.name,
        usedPercent: Math.round((1 - Number(bucket.remaining_fraction)) * 100),
        resetsAt: bucket.reset_time ? Date.parse(bucket.reset_time) : 0
      });
    }
  }
  return rows.length ? { name: "Antigravity", rows, updatedAt: Date.now() }
    : { name: "Antigravity", error: "No model quota rows returned" };
}

const provider = process.argv[2];
if (provider !== "codex" && provider !== "antigravity") {
  process.stderr.write("Usage: subscription-quotas.mjs <codex|antigravity>\n");
  process.exitCode = 2;
} else {
  const name = provider === "codex" ? "Codex" : "Antigravity";
  try { console.log(JSON.stringify(provider === "codex" ? codexQuota() : antigravityQuota())); }
  catch { console.log(JSON.stringify({ name, error: `Could not read ${name} quota` })); }
  if (provider === "codex" && process.argv[3] === "--live") {
    console.log(JSON.stringify(await liveCodexQuota()));
  }
}

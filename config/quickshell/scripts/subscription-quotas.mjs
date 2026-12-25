#!/usr/bin/env node

import { execFileSync } from "node:child_process";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

const home = homedir();
const filesUnder = (dir, depth = 0) => {
  if (depth > 6 || !existsSync(dir)) return [];
  let files = [];
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    const path = join(dir, entry.name);
    if (entry.isFile() && entry.name.endsWith(".jsonl")) files.push(path);
    else if (entry.isDirectory()) files = files.concat(filesUnder(path, depth + 1));
  }
  return files;
};

function codexQuota() {
  let latest = null;
  for (const path of filesUnder(join(home, ".codex", "sessions"))) {
    let lines;
    try { lines = readFileSync(path, "utf8").split("\n"); } catch { continue; }
    for (const line of lines) {
      if (!line.includes('"rate_limits"')) continue;
      try {
        const row = JSON.parse(line);
        if (row.type !== "event_msg" || row.payload?.type !== "token_count") continue;
        const limits = row.payload.rate_limits;
        const timestamp = Date.parse(row.timestamp || "") || 0;
        if (limits && (!latest || timestamp > latest.timestamp)) latest = { limits, timestamp };
      } catch { /* Ignore incomplete session rows. */ }
    }
  }
  if (!latest) return { name: "Codex", error: "No quota snapshot found in Codex sessions" };
  const rows = [
    ["5-hour", latest.limits.primary],
    ["Weekly", latest.limits.secondary]
  ].filter(([, value]) => value && Number.isFinite(Number(value.used_percent)))
    .map(([label, value]) => ({ label, usedPercent: Math.round(Number(value.used_percent)), resetsAt: Number(value.resets_at || 0) * 1000 }));
  return { name: "Codex", rows, updatedAt: latest.timestamp };
}

function antigravityQuota() {
  const result = JSON.parse(execFileSync("agy", ["usage", "--json"], {
    encoding: "utf8", timeout: 90000, maxBuffer: 4 * 1024 * 1024,
    stdio: ["ignore", "pipe", "pipe"]
  }));
  const groups = result.command?.data?.groups || result.groups || [];
  const rows = [];
  for (const group of groups) {
    for (const bucket of group.buckets || []) {
      const window = String(bucket.window || "").toLowerCase();
      if (window !== "5h" && window !== "weekly") continue;
      if (!Number.isFinite(Number(bucket.remaining_fraction))) continue;
      rows.push({
        label: window === "5h" ? "5-hour" : "Weekly",
        group: group.name,
        usedPercent: Math.round((1 - Number(bucket.remaining_fraction)) * 100),
        resetsAt: bucket.reset_time ? Date.parse(bucket.reset_time) : 0
      });
    }
  }
  if (!rows.length) throw new Error("No model quota rows returned");
  return { name: "Antigravity", rows, updatedAt: Date.now() };
}

const providers = [];
for (const read of [codexQuota, antigravityQuota]) {
  try { providers.push(read()); }
  catch (error) { providers.push({ name: read === codexQuota ? "Codex" : "Antigravity", error: String(error.message || error).slice(0, 160) }); }
}
process.stdout.write(JSON.stringify({ providers, generatedAt: Date.now() }));

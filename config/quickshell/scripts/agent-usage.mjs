#!/usr/bin/env node

import { execFileSync } from "node:child_process";
import { accessSync, constants, existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

const home = homedir();
const providers = [
  { id: "opencode", name: "OpenCode", bin: "opencode" },
  { id: "codex", name: "Codex", bin: "codex" },
  { id: "pi", name: "Pi", bin: "pi" },
  { id: "antigravity", name: "Antigravity", bin: "agy" }
];
const antigravityRoots = ["antigravity", "antigravity-cli"].map(name => join(home, ".gemini", name, "brain"));
const searchPath = (process.env.PATH || "").split(":").filter(Boolean);
const available = providers.filter(provider => searchPath.some(dir => {
  const path = join(dir, provider.bin);
  try {
    accessSync(path, constants.X_OK);
    return statSync(path).isFile();
  } catch { return false; }
}));
const dateKey = date => `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, "0")}-${String(date.getDate()).padStart(2, "0")}`;
const makeDays = () => Array.from({ length: 7 }, (_, index) => {
  const date = new Date(); date.setHours(0, 0, 0, 0); date.setDate(date.getDate() - (6 - index));
  return { date: dateKey(date), label: date.toLocaleDateString(undefined, { weekday: "short" }), tokens: 0 };
});
const jsonlFiles = (dir, maxDepth = 5, depth = 0) => {
  if (depth > maxDepth || !existsSync(dir)) return [];
  let out = [];
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    const path = join(dir, entry.name);
    if (entry.isFile() && entry.name.endsWith(".jsonl")) out.push(path);
    else if (entry.isDirectory()) out = out.concat(jsonlFiles(path, maxDepth, depth + 1));
  }
  return out;
};
function* readRows(path, since, filter = null) {
  let contents;
  try {
    if (statSync(path).mtimeMs < since) return;
    contents = readFileSync(path, "utf8");
  } catch { return; }
  for (const line of contents.split("\n")) {
    if (!line || (filter && !filter.test(line))) continue;
    try { yield JSON.parse(line); } catch { /* Ignore partial writes. */ }
  }
}
const startOfRange = days => new Date(days[0].date + "T00:00:00").getTime();
const finish = (days, models, total, extra = {}) => process.stdout.write(JSON.stringify({
  ok: true, days, models: [...models.values()].sort((a, b) => b.tokens - a.tokens), total,
  generatedAt: Date.now(), ...extra
}));

function opencode() {
  // OpenCode reports daily steps, not daily token counts.
  const stats = JSON.parse(execFileSync("opencode", ["stats", "--days", "7", "--json", "--cost", "--models", "--limit", "1000"],
    { encoding: "utf8", timeout: 15000, maxBuffer: 8 * 1024 * 1024, stdio: ["ignore", "pipe", "pipe"] }));
  const days = makeDays();
  const byDate = new Map(days.map(day => [day.date, day]));
  for (const item of stats.activity || []) {
    if (byDate.has(item.date)) byDate.get(item.date).steps = Number(item.steps || 0);
  }
  const sum = value => Number(value?.input || 0) + Number(value?.output || 0) + Number(value?.reasoning || 0)
    + Number(value?.cache?.read || 0) + Number(value?.cache?.write || 0);
  const models = (stats.models || []).map(item => ({
    model: item.model?.id || item.model, tokens: sum(item.tokens), cost: Number(item.cost || 0)
  }));
  finish(days, models, { tokens: sum(stats.tokens), cost: Number(stats.cost || 0) }, { dayMetric: "steps" });
}

function codex() {
  const days = makeDays();
  const byDate = new Map(days.map(day => [day.date, day]));
  const models = new Map();
  const root = join(process.env.CODEX_HOME || join(home, ".codex"), "sessions");
  const since = startOfRange(days);
  for (const path of jsonlFiles(root, 6)) {
    let model = "Codex";
    let previousTotal = null;
    for (const row of readRows(path, since, /"token_usage_record"|"token_count"|"turn_context"/)) {
      if (row.type === "turn_context") {
        model = row.payload?.model || model;
        continue;
      }
      let tokens;
      if (row.type === "token_usage_record") {
        tokens = row.payload?.usage?.total_tokens;
      } else if (row.type === "event_msg" && row.payload?.type === "token_count") {
        const info = row.payload.info;
        // Quota-only events can repeat the last completion.
        const total = info?.total_token_usage?.total_tokens;
        if (total != null && total === previousTotal) continue;
        if (total != null) previousTotal = total;
        tokens = info?.last_token_usage?.total_tokens;
      }
      if (!Number.isFinite(tokens) || tokens <= 0) continue;
      const day = byDate.get(dateKey(new Date(row.timestamp)));
      if (!day) continue;
      day.tokens += tokens;
      const name = row.payload?.model || model;
      const entry = models.get(name) || { model: name, tokens: 0 };
      entry.tokens += tokens;
      models.set(name, entry);
    }
  }
  finish(days, models, { tokens: days.reduce((sum, day) => sum + day.tokens, 0), costAvailable: false });
}

function antigravity() {
  const days = makeDays();
  const since = startOfRange(days);
  const byDate = new Map(days.map(day => [day.date, day]));
  const models = new Map();
  const seen = new Set();
  let found = false;
  for (const root of antigravityRoots) {
    if (!existsSync(root)) continue;
    for (const conversation of readdirSync(root)) {
      const logs = join(root, conversation, ".system_generated", "logs");
      const current = join(logs, "transcript.jsonl");
      // Full transcripts mirror the compact ones; archived chunks may overlap the current file.
      const files = jsonlFiles(join(logs, "chunks", "transcript"), 0);
      if (existsSync(current)) files.unshift(current);
      if (files.length) found = true;
      for (const file of files) {
        for (const row of readRows(file, since, /"PLANNER_RESPONSE"/)) {
          if (row.type !== "PLANNER_RESPONSE" || !row.model) continue;
          const day = byDate.get(dateKey(new Date(row.created_at)));
          if (!day) continue;
          const tokens = ["input_tokens", "cache_read_tokens", "cache_write_tokens", "output_tokens"]
            .reduce((sum, key) => sum + Number(row[key] || 0), 0);
          if (!Number.isFinite(tokens) || tokens <= 0) continue;
          const key = conversation + ":" + (row.step_index ?? row.response_id);
          if (row.step_index != null || row.response_id) {
            if (seen.has(key)) continue;
            seen.add(key);
          }
          day.tokens += tokens;
          const entry = models.get(row.model) || { model: row.model, tokens: 0 };
          entry.tokens += tokens;
          models.set(row.model, entry);
        }
      }
    }
  }
  if (!found) throw new Error("No local Antigravity transcripts found");
  finish(days, models, { tokens: days.reduce((sum, day) => sum + day.tokens, 0), costAvailable: false });
}

function pi() {
  const days = makeDays(); const byDate = new Map(days.map(day => [day.date, day]));
  const models = new Map(); let cost = 0; let tokens = 0;
  for (const path of jsonlFiles(join(home, ".pi", "agent", "sessions"), 6)) {
    for (const row of readRows(path, startOfRange(days))) {
      if (row.type !== "message" || row.message?.role !== "assistant" || !row.message?.usage) continue;
      const timestamp = Number(row.message.timestamp || Date.parse(row.timestamp || ""));
      const date = dateKey(new Date(timestamp)); const usage = row.message.usage;
      const count = Number(usage.totalTokens || 0);
      if (!byDate.has(date)) continue;
      byDate.get(date).tokens += count; tokens += count;
      const model = String(row.message.model || "Unknown model");
      const entry = models.get(model) || { model, tokens: 0, cost: 0 };
      entry.tokens += count; entry.cost += Number(usage.cost?.total || 0); models.set(model, entry);
      cost += Number(usage.cost?.total || 0);
    }
  }
  for (const day of days) day.tokens = Number(day.tokens || 0);
  finish(days, models, { tokens, cost });
}

try {
  if (process.argv[2] === "--list") {
    process.stdout.write(JSON.stringify({ agents: available }));
  } else {
    const id = process.argv[2] || "opencode";
    if (!available.some(provider => provider.id === id)) throw new Error(`${id} CLI not found`);
    if (id === "opencode") opencode();
    else if (id === "codex") codex();
    else if (id === "pi") pi();
    else if (id === "antigravity") antigravity();
  }
} catch (error) {
  const detail = error.stderr ? String(error.stderr).split("\n").find(Boolean) : error.message;
  process.stdout.write(JSON.stringify({ ok: false, error: `Could not read ${process.argv[2] || "agent"} usage${detail ? ` (${String(detail).slice(0, 120)})` : ""}` }));
}

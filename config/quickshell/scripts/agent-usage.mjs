#!/usr/bin/env node

import { execFileSync } from "node:child_process";
import { accessSync, constants, existsSync, readdirSync, statSync } from "node:fs";
import { codexSessions, readRows, sessionFiles } from "./usage-logs.mjs";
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

function* recentFiles(dir, depth) {
  for (const { path, modified } of sessionFiles(dir, depth)) {
    if (modified >= since) yield path;
  }
}

function opencode() {
  // OpenCode reports daily steps, not daily token counts.
  const stats = JSON.parse(execFileSync("opencode", ["stats", "--days", "7", "--json", "--cost", "--models", "--limit", "1000"],
    { encoding: "utf8", timeout: 15000, maxBuffer: 8 * 1024 * 1024, stdio: ["ignore", "pipe", "pipe"] }));
  for (const item of stats.activity || []) {
    if (byDate.has(item.date)) byDate.get(item.date).steps = Number(item.steps || 0);
  }
  const sum = value => Number(value?.input || 0) + Number(value?.output || 0) + Number(value?.reasoning || 0)
    + Number(value?.cache?.read || 0) + Number(value?.cache?.write || 0);
  const models = (stats.models || []).map(item => ({
    model: item.model?.id || item.model, tokens: sum(item.tokens), cost: Number(item.cost || 0)
  }));
  return { models, total: { tokens: sum(stats.tokens), cost: Number(stats.cost || 0) }, dayMetric: "steps" };
}

function codex(record) {
  for (const path of recentFiles(codexSessions)) {
    let model = "Codex";
    let previousTotal = null;
    for (const row of readRows(path, ['"token_usage_record"', '"token_count"', '"turn_context"'])) {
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
      if (tokens > 0) record(row.timestamp, row.payload?.model || model, tokens);
    }
  }
}

function antigravity(record) {
  const seen = new Set();
  let found = false;
  for (const root of antigravityRoots) {
    if (!existsSync(root)) continue;
    for (const conversation of readdirSync(root)) {
      const logs = join(root, conversation, ".system_generated", "logs");
      const current = join(logs, "transcript.jsonl");
      // Full transcripts mirror the compact ones; archived chunks may overlap the current file.
      const files = [...sessionFiles(join(logs, "chunks", "transcript"), 0)];
      const stat = statSync(current, { throwIfNoEntry: false });
      if (stat) files.unshift({ path: current, modified: stat.mtimeMs });
      if (files.length) found = true;
      for (const { path: file, modified } of files) {
        if (modified < since) continue;
        for (const row of readRows(file, ['"PLANNER_RESPONSE"'])) {
          if (row.type !== "PLANNER_RESPONSE" || !row.model) continue;
          const tokens = ["input_tokens", "cache_read_tokens", "cache_write_tokens", "output_tokens"]
            .reduce((sum, key) => sum + Number(row[key] || 0), 0);
          if (!Number.isFinite(tokens) || tokens <= 0) continue;
          const key = conversation + ":" + (row.step_index ?? row.response_id);
          if (row.step_index != null || row.response_id) {
            if (seen.has(key)) continue;
            seen.add(key);
          }
          record(row.created_at, row.model, tokens);
        }
      }
    }
  }
  if (!found) throw new Error("No local Antigravity transcripts found");
}

function pi(record) {
  for (const path of recentFiles(join(home, ".pi", "agent", "sessions"))) {
    for (const { type, message, timestamp } of readRows(path, ['"usage"'])) {
      if (type !== "message" || message?.role !== "assistant" || !message.usage) continue;
      record(Number(message.timestamp || Date.parse(timestamp)), message.model || "Unknown model",
        Number(message.usage.totalTokens || 0), Number(message.usage.cost?.total || 0));
    }
  }
}

function localReport(reader) {
  const models = new Map();
  const total = reader === pi ? { tokens: 0, cost: 0 } : { tokens: 0, costAvailable: false };
  reader((timestamp, model, tokens, cost) => {
    const day = byDate.get(dateKey(new Date(timestamp)));
    if (!day || !Number.isFinite(tokens) || tokens < 0) return;
    const entry = models.get(model) || { model, tokens: 0 };
    day.tokens += tokens;
    total.tokens += tokens;
    entry.tokens += tokens;
    if (cost !== undefined) {
      entry.cost = (entry.cost || 0) + cost;
      total.cost += cost;
    }
    models.set(model, entry);
  });
  return { models: [...models.values()], total };
}

const id = process.argv[2] || "opencode";
if (id === "--list") {
  console.log(JSON.stringify({ agents: available }));
  process.exit(0);
}
const days = makeDays();
const since = new Date(days[0].date + "T00:00:00").getTime();
const byDate = new Map(days.map(day => [day.date, day]));
try {
  if (!available.some(provider => provider.id === id)) throw new Error(`${id} CLI not found`);
  const readers = { codex, pi, antigravity };
  const report = id === "opencode" ? opencode() : localReport(readers[id]);
  report.models.sort((a, b) => b.tokens - a.tokens);
  console.log(JSON.stringify({ ok: true, days, models: report.models, total: report.total,
    generatedAt: Date.now(), dayMetric: report.dayMetric }));
} catch (error) {
  const detail = error.stderr ? String(error.stderr).split("\n").find(Boolean) : error.message;
  process.stdout.write(JSON.stringify({ ok: false, error: `Could not read ${process.argv[2] || "agent"} usage${detail ? ` (${String(detail).slice(0, 120)})` : ""}` }));
}

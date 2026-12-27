import test from "node:test";
import assert from "node:assert/strict";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const fmt = require("../../config/quickshell/components/usageformat.js");

test("formatTokens formats B, M, K, and small numbers", () => {
  assert.equal(fmt.formatTokens(0), "0");
  assert.equal(fmt.formatTokens(842), "842");
  assert.equal(fmt.formatTokens(1500), "1.5K");
  assert.equal(fmt.formatTokens(12400), "12K");
  assert.equal(fmt.formatTokens(2000000), "2M");
  assert.equal(fmt.formatTokens(3400000000), "3.4B");
});

test("formatCost, formatModelName, and formatUpdated", () => {
  assert.equal(fmt.formatCost(0), "$0.00");
  assert.equal(fmt.formatCost(12.345), "$12.35");
  assert.equal(fmt.formatModelName("anthropic/claude-3_5-sonnet"), "Anthropic Claude 3 5 Sonnet");
  assert.equal(fmt.formatModelName(""), "Unknown Model");
  assert.equal(fmt.formatUpdated(0), "Updated just now");
  assert.match(fmt.formatUpdated(Date.UTC(2026, 0, 1, 14, 5)), /^Updated /);
});

test("parseAgents and agentName resolve agent list and fallback", () => {
  const res = fmt.parseAgents('{"agents":[{"id":"codex","name":"Codex"},{"id":"claude","name":"Claude"}]}', "opencode");
  assert.equal(res.ok, true);
  assert.equal(res.selectedAgent, "codex");
  assert.equal(fmt.agentName(res.agents, "claude"), "Claude");
  assert.equal(fmt.agentName(res.agents, "missing"), "AI agent");

  const bad = fmt.parseAgents("invalid", "opencode");
  assert.equal(bad.ok, false);
  assert.deepEqual(bad.agents, []);
  assert.equal(bad.selectedAgent, "opencode");
});

test("only newer valid quota readings advance the displayed timestamp", () => {
  const previous = { updatedAt: 200, rows: [{ usedPercent: 7 }] };
  const stale = fmt.parseQuota('{"updatedAt":100,"rows":[{"usedPercent":90}]}', previous);
  assert.equal(stale.snapshot, previous);
  for (const bad of ["{", '{"error":"Offline"}', '{"updatedAt":300,"rows":[]}']) {
    const result = fmt.parseQuota(bad, previous);
    assert.equal(result.snapshot, previous);
    assert.ok(result.errorText);
  }
  const live = fmt.parseQuota('{"updatedAt":300,"rows":[{"usedPercent":8}]}', previous);
  assert.equal(live.snapshot.updatedAt, 300);
  assert.equal(live.errorText, "");
});

test("parseReport and maxDayTokens shape valid, error, and empty reports", () => {
  assert.deepEqual(fmt.parseReport("   "), { report: null, errorText: "Could not read usage data" });
  assert.deepEqual(fmt.parseReport("{"), { report: null, errorText: "Could not parse usage data" });
  assert.deepEqual(fmt.parseReport('{"ok":false,"error":"No data"}'), { report: null, errorText: "No data" });

  const ok = fmt.parseReport('{"ok":true,"days":[{"tokens":100},{"tokens":500}]}');
  assert.equal(ok.errorText, "");
  assert.equal(fmt.maxDayTokens(ok.report), 500);
  assert.equal(fmt.maxDayTokens(null), 1);
});

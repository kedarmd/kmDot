import test from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { mkdtempSync, mkdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import fmt from "../../config/quickshell/components/usageformat.js";

const helper = fileURLToPath(new URL("../../config/quickshell/scripts/agent-usage.mjs", import.meta.url));
function fixture(t, agent, cli = "exit 0") {
  const root = mkdtempSync(join(tmpdir(), "kmdot-activity-"));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  writeFileSync(join(root, agent === "antigravity" ? "agy" : agent), `#!/bin/sh\n${cli}\n`, { mode: 0o700 });
  const env = { HOME: root, CODEX_HOME: root, PATH: root };
  const run = () => JSON.parse(execFileSync(process.execPath, [helper, agent], { env, timeout: 3000 }));
  return { root, run };
}

test("discovery requires executable CLIs, not stale transcripts, files or directories", t => {
  const root = mkdtempSync(join(tmpdir(), "kmdot-installed-"));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const env = { HOME: root, PATH: root };
  const query = arg => JSON.parse(execFileSync(process.execPath, [helper, arg], { env }));
  const list = () => query("--list").agents.map(agent => agent.id);
  mkdirSync(join(root, ".gemini", "antigravity-cli", "brain"), { recursive: true });
  mkdirSync(join(root, "codex"));
  writeFileSync(join(root, "agy"), "not executable", { mode: 0o600 });
  assert.deepEqual(list(), []);
  for (const id of ["opencode", "codex", "pi", "antigravity"])
    assert.match(query(id).error, /CLI not found/);
  rmSync(join(root, "codex"), { recursive: true });
  rmSync(join(root, "agy"));
  for (const bin of ["codex", "pi", "agy", "opencode"])
    writeFileSync(join(root, bin), "#!/bin/sh\\nexit 0\\n", { mode: 0o700 });
  assert.deepEqual(list(), ["opencode", "codex", "pi", "antigravity"]);
  rmSync(join(root, "agy"));
  rmSync(join(root, "pi"));
  assert.deepEqual(list(), ["opencode", "codex"]);
});

test("Pi counts UTF-8 rows split across blocks and a final row without a newline", t => {
  const { root, run } = fixture(t, "pi");
  const dir = join(root, ".pi", "agent", "sessions");
  mkdirSync(dir, { recursive: true });
  const row = JSON.stringify({ type: "message", message: {
    role: "assistant", model: "π", timestamp: Date.now(), usage: { totalTokens: 12, cost: { total: 0.25 } }
  } });
  const padding = " ".repeat(256 * 1024 - row.indexOf("π") - 1);
  writeFileSync(join(dir, "example.jsonl"), padding + row + "\n" + row);
  const report = run();
  assert.deepEqual(report.total, { tokens: 24, cost: 0.5 });
  assert.deepEqual(report.models, [{ model: "π", tokens: 24, cost: 0.5 }]);
  assert.equal(report.days.at(-1).tokens, 24);
});

test("Codex activity counts repeated quota events once, tolerates partial writes and excludes older days", t => {
  const { root, run } = fixture(t, "codex");
  mkdirSync(join(root, "sessions"));
  const event = { type: "event_msg", timestamp: new Date().toISOString(), payload: {
    type: "token_count", info: { total_token_usage: { total_tokens: 150 }, last_token_usage: { total_tokens: 50 } }
  } };
  const rows = [
    { type: "turn_context", payload: { model: "test-model" } },
    { type: "token_usage_record", timestamp: "2001-01-01T00:00:00Z", payload: { usage: { total_tokens: 100 } } },
    event, event
  ];
  writeFileSync(join(root, "sessions", "test.jsonl"), rows.map(row => JSON.stringify(row)).join("\n") + '\n{"type":');
  const result = run();
  assert.equal(result.total.tokens, 50);
  assert.equal(result.total.costAvailable, false);
  assert.equal(result.days.length, 7);
  assert.equal(result.days.at(-1).tokens, 50);
  assert.deepEqual(result.models, [{ model: "test-model", tokens: 50 }]);
});

test("Antigravity combines desktop and CLI activity without counting transcript copies twice", t => {
  const { root, run } = fixture(t, "antigravity");
  const row = { type: "PLANNER_RESPONSE", step_index: 0, created_at: new Date().toISOString(),
    model: "first", input_tokens: 5, cache_read_tokens: 15, output_tokens: 10 };
  for (const app of ["antigravity", "antigravity-cli"]) {
    const logs = join(root, ".gemini", app, "brain", app, ".system_generated", "logs");
    const archive = join(logs, "chunks", "transcript");
    mkdirSync(archive, { recursive: true });
    const current = JSON.stringify({ ...row, model: app === "antigravity" ? "first" : "second" });
    writeFileSync(join(logs, "transcript.jsonl"), current + '\n{"partial":');
    writeFileSync(join(logs, "transcript_full.jsonl"), current);
    writeFileSync(join(archive, "00000000.jsonl"), [current,
      JSON.stringify({ ...row, step_index: 1 }),
      JSON.stringify({ ...row, step_index: 2, created_at: "2001-01-01T00:00:00Z" })].join("\n"));
  }
  const result = run();
  assert.equal(result.total.costAvailable, false);
  assert.equal(result.total.tokens, 120);
  assert.equal(result.days.at(-1).tokens, 120);
  assert.deepEqual(result.models, [{ model: "first", tokens: 90 }, { model: "second", tokens: 30 }]);
});

test("OpenCode uses daily steps and the same stats response for model and overall token counts", t => {
  const now = new Date();
  const date = new Date(now.getTime() - now.getTimezoneOffset() * 60000).toISOString().slice(0, 10);
  const tokens = { input: 17, output: 8, cache: { read: 5 } };
  const stats = { tokens, activity: [{ date, steps: 4 }], models: [{ model: { id: "sample" }, tokens }] };
  const { run } = fixture(t, "opencode", `test "$1 $2 $3" = 'stats --days 7' || exit 1\nprintf '%s' '${JSON.stringify(stats)}'`);
  const result = run();
  assert.equal(result.dayMetric, "steps");
  assert.equal(fmt.maxDayTokens(result), 4);
  assert.equal(result.total.tokens, 30);
  assert.deepEqual(result.models, [{ model: "sample", tokens: 30, cost: 0 }]);
});

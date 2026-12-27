import test from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { mkdtempSync, mkdirSync, rmSync, utimesSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const helper = fileURLToPath(new URL("../../config/quickshell/scripts/subscription-quotas.mjs", import.meta.url));

function setup(t) {
  const root = mkdtempSync(join(tmpdir(), "kmdot-quota-"));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const sessions = join(root, "sessions", "2026", "12", "27");
  mkdirSync(sessions, { recursive: true });
  return { root, sessions, env: { ...process.env, CODEX_HOME: root, PATH: root } };
}

function event(timestamp, percent) {
  return JSON.stringify({
    timestamp: new Date(timestamp).toISOString(), type: "event_msg",
    payload: { type: "token_count", rate_limits: { primary: { used_percent: percent, resets_at: 123 }, secondary: { used_percent: null } } }
  });
}

function run(provider, env) {
  return JSON.parse(execFileSync(process.execPath, [helper, provider], { env, timeout: 3000 }));
}

test("Codex reads the newest valid snapshot across sessions without agy installed", t => {
  const { sessions, env } = setup(t);
  const now = Date.now() - 10000;
  const a = join(sessions, "a.jsonl");
  const b = join(sessions, "b.jsonl");
  const c = join(sessions, "c.jsonl");
  // Force the quota row across a read boundary and add an oversized row and a partial write.
  const after = `\n{"logs":"${"x".repeat(320 * 1024 - 75)}"}\n{"rate_limits":`;
  writeFileSync(a, event(now - 1000, 82) + "\n" + event(now, 0) + after);
  writeFileSync(b, event(now - 5000, 90));
  writeFileSync(c, event(now + 1000, null));
  utimesSync(a, new Date(now + 100), new Date(now + 100));
  utimesSync(b, new Date(now + 1500), new Date(now + 1500));
  assert.deepEqual(run("codex", env), {
    name: "Codex", updatedAt: now,
    rows: [{ label: "5-hour", usedPercent: 0, resetsAt: 123000 }]
  });
});

test("Codex emits its local snapshot before a live result, and keeps the fallback on failure", t => {
  const { root, sessions, env } = setup(t);
  const now = Date.now() - 10000;
  writeFileSync(join(sessions, "fallback.jsonl"), event(now, 12));
  const refresh = () => execFileSync(process.execPath, [helper, "codex", "--live"], { env, timeout: 3000 })
    .toString().trim().split("\n").map(line => JSON.parse(line));
  const [fallback, missing] = refresh();
  assert.equal(fallback.updatedAt, now);
  assert.equal(fallback.rows[0].usedPercent, 12);
  assert.match(missing.error, /Could not refresh Codex quota/);
  writeFileSync(join(root, "codex"), `#!/bin/sh
IFS= read -r init
case "$init" in *'"method":"initialize"'*) ;; *) exit 1;; esac
printf '%s\\n' '{"id":1,"result":{}}'
IFS= read -r initialized
IFS= read -r request
case "$request" in *'"method":"account/rateLimits/read"'*) ;; *) exit 1;; esac
printf '%s\\n' '{"id":2,"result":{"rateLimits":{"primary":{"usedPercent":34,"resetsAt":456}}}}'
`, { mode: 0o700 });
  const [local, live] = refresh();
  assert.deepEqual(local, fallback);
  assert.equal(live.live, true);
  assert.ok(live.updatedAt > local.updatedAt);
  assert.deepEqual(live.rows, [{ label: "5-hour", usedPercent: 34, resetsAt: 456000 }]);
});

test("Antigravity reports errors independently and returns valid quota buckets", t => {
  const { root, env } = setup(t);
  assert.match(run("antigravity", env).error, /CLI not found/);
  const json = JSON.stringify({ groups: [{ name: "Model", buckets: [
    { window: "5h", remaining_fraction: 0.75 }, { window: "weekly", remaining_fraction: null }
  ] }] });
  writeFileSync(join(root, "agy"), `#!/bin/sh\nprintf '%s' '${json}'\n`, { mode: 0o700 });
  const result = run("antigravity", env);
  assert.ok(result.updatedAt > 0);
  assert.deepEqual(result.rows, [{ label: "5-hour", group: "Model", usedPercent: 25, resetsAt: 0 }]);
});

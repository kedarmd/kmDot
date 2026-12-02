#!/usr/bin/env node
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const repo = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const themeNames = ["catppuccin", "everforest", "nord", "tokyonight"];
const foregroundRoles = [
  "accent", "success", "error", "warning", "muted", "dim", "text",
  "thinkingText", "customMessageLabel", "toolTitle", "toolOutput",
  "mdHeading", "mdLink", "mdLinkUrl", "mdCode", "mdCodeBlock", "mdQuote",
  "mdListBullet", "toolDiffAdded", "toolDiffRemoved", "toolDiffContext",
  "syntaxComment", "syntaxKeyword", "syntaxFunction", "syntaxVariable",
  "syntaxString", "syntaxNumber", "syntaxType", "syntaxOperator",
  "syntaxPunctuation", "bashMode",
];
const panelRoles = [
  "userMessageBg", "customMessageBg", "toolPendingBg", "toolSuccessBg",
  "toolErrorBg", "selectedBg", "searchMatchBg",
];
const problems = [];

function luminance(hex) {
  const [r, g, b] = hex.slice(1).match(/../g).map((pair) => parseInt(pair, 16) / 255)
    .map((channel) => channel <= 0.04045 ? channel / 12.92 : ((channel + 0.055) / 1.055) ** 2.4);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

function contrast(foreground, background) {
  const [lighter, darker] = [luminance(foreground), luminance(background)].sort((a, b) => b - a);
  return (lighter + 0.05) / (darker + 0.05);
}

for (const themeName of themeNames) {
  const file = path.join(repo, "themes", themeName, "pi.json");
  const theme = JSON.parse(fs.readFileSync(file, "utf8"));
  const label = `kmdot-${themeName}`;

  if (theme.name !== label) problems.push(`${file}: expected name '${label}'`);
  if (theme.appearance !== "dark") problems.push(`${file}: expected dark appearance`);
  if (Object.keys(theme.colors).length !== 56) {
    problems.push(`${file}: expected all 56 Pi color roles; found ${Object.keys(theme.colors).length}`);
  }

  for (const [role, color] of Object.entries({ ...theme.colors, ...theme.export })) {
    if (typeof color !== "string" || !/^#[\da-f]{6}$/i.test(color)) {
      problems.push(`${file}: ${role} must be an explicit #RRGGBB color`);
    }
  }

  const backgrounds = {
    terminal: theme.export.pageBg,
    ...Object.fromEntries(panelRoles.map((role) => [role, theme.colors[role]])),
  };
  for (const role of panelRoles) {
    if (luminance(theme.colors[role]) >= 0.12) {
      problems.push(`${file}: ${role} is too bright to be a dark panel background`);
    }
  }

  let minimum = { ratio: Infinity, pair: "" };
  for (const role of foregroundRoles) {
    for (const [surface, background] of Object.entries(backgrounds)) {
      const ratio = contrast(theme.colors[role], background);
      if (ratio < minimum.ratio) minimum = { ratio, pair: `${role} on ${surface}` };
      if (ratio < 4.5) {
        problems.push(`${file}: ${role} on ${surface} is only ${ratio.toFixed(2)}:1 contrast`);
      }
    }
  }

  if (contrast(theme.colors.searchMatchBg, theme.colors.searchMatchText) < 4.5) {
    problems.push(`${file}: inverse search highlight pair is below 4.5:1 contrast`);
  }
  console.log(`${label}: minimum text contrast ${minimum.ratio.toFixed(2)}:1 (${minimum.pair})`);
}

if (problems.length > 0) {
  console.error(problems.map((problem) => `ERROR: ${problem}`).join("\n"));
  process.exitCode = 1;
} else {
  console.log("All Pi themes pass dark-panel and WCAG AA text-contrast checks.");
}

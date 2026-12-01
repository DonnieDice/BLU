#!/usr/bin/env node
// VM-only namespace rehearsal, not a release builder or runtime unification.
// node tools/consolidation/stage-forever.mjs <Forever git checkout> <existing temp parent>
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdtempSync, readFileSync, writeFileSync, renameSync, mkdirSync } from "node:fs";
import { join, resolve } from "node:path";

const [source, parent] = process.argv.slice(2);
assert(source && parent && process.argv.length === 4, "provide Forever checkout and existing temporary parent");
const baseline = JSON.parse(readFileSync(new URL("./baselines.json", import.meta.url))).targets.forever;
const sourceRoot = resolve(source);
const commit = execFileSync("git", ["-C", sourceRoot, "rev-parse", `${baseline.commit}^{commit}`], { encoding: "utf8" }).trim();
assert.equal(commit, baseline.commit);
const work = mkdtempSync(join(resolve(parent), "blu-forever-rehearsal-"));
const destination = join(work, "BLU");
mkdirSync(destination);
const archive = join(work, "source.tar");
execFileSync("git", ["-C", sourceRoot, "archive", "-o", archive, commit]);
execFileSync("tar", ["-xf", archive, "-C", destination]);

// Keep legacy DB names and schema unchanged. The operator must explicitly copy
// the old SavedVariables file to the new addon's filename before a safe reload.
const changes = [];
function rewrite(path, from, to) {
  const full = join(destination, path);
  const previous = readFileSync(full, "utf8");
  assert(previous.includes(from), `missing expected identity in ${path}`);
  const next = previous.replaceAll(from, to);
  writeFileSync(full, next);
  changes.push({ path, sha256: createHash("sha256").update(next).digest("hex") });
}
rewrite("BLU_Forever.toc", "BLU_Forever", "BLU");
rewrite("BLU_Forever.toc", "## X-Curse-Project-ID: 1712132", "## X-Curse-Project-ID: 697841");
rewrite("BLU_Forever.toc", "## Version: v1.1.18", "## Version: v8.2.13-alpha.1");
rewrite("BLU_Forever.toc", "## Title: ", "## Title: [VM TEST - NOT FOR RELEASE] ");
rewrite("core/interface/minimap.lua", "BLU_Forever", "BLU");
rewrite("core/interface/design.lua", '"BLU_Forever"', '"BLU"');
renameSync(join(destination, "BLU_Forever.toc"), join(destination, "BLU.toc"));
renameSync(join(destination, "BLU_Forever.xml"), join(destination, "BLU.xml"));
// A rehearsal cannot accidentally trigger the copied publishing workflow.
renameSync(join(destination, ".github"), join(work, "disabled-source-github"));
const report = {
  purpose: "VM-only Forever namespace rehearsal; NOT a shared-core or release build",
  sourceCommit: commit,
  addonFolder: "BLU",
  savedVariables: "BLUForeverDB",
  version: "v8.2.13-alpha.1",
  changes,
  settingsTransfer: "Back up the existing BLU_Forever.lua SavedVariables file and copy it as BLU.lua before loading. Preserve BLUForeverDB unchanged; never overwrite an existing BLU.lua without inspection.",
  rollback: "Disable/remove only the candidate BLU folder and restore the backed-up legacy installation. Preserve the original SavedVariables files.",
};
writeFileSync(join(work, "candidate.json"), JSON.stringify(report, null, 2) + "\n");
console.log(JSON.stringify({ work, destination, ...report }, null, 2));

#!/usr/bin/env node
// Builds a flavor candidate from this tree. This replaces the retired
// pinned-fork rehearsal: the canonical source is the only input.
// node tools/consolidation/stage-flavor.mjs <retail|forever|classic> <existing output parent>
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";

const manifest = JSON.parse(readFileSync(new URL("./flavors.json", import.meta.url), "utf8"));
const [flavor, parent] = process.argv.slice(2);
assert(flavor && parent && process.argv.length === 4, "provide a flavor and an existing output parent");
const spec = manifest.flavors[flavor];
assert(spec, `unknown flavor "${flavor}"`);

const root = resolve(new URL("../..", import.meta.url).pathname);
const missing = (spec.requiredFiles || []).filter((path) => !existsSync(join(root, path)));
if (missing.length > 0) {
  console.error(JSON.stringify({
    flavor,
    status: spec.status,
    error: "flavor port is incomplete",
    missing,
  }, null, 2));
  process.exit(2);
}

const pkgmeta = readFileSync(join(root, ".pkgmeta"), "utf8");
const ignored = [...pkgmeta.matchAll(/^\s*-\s+(.+)$/gm)].map((match) => match[1].trim());
ignored.push(".git", ".pkgmeta", ".gitlab-ci.yml", ".gitignore", "node_modules");

function isIgnored(path) {
  return ignored.some((entry) => path === entry || path.startsWith(`${entry}/`));
}

const files = execFileSync("git", [
  "-C", root, "ls-files", "--cached", "--others", "--exclude-standard", "-z",
], { maxBuffer: 128 * 1024 * 1024 }).toString().split("\0").filter(Boolean)
  .filter((path) => !isIgnored(path) && existsSync(join(root, path)))
  .sort();

const work = mkdtempSync(join(resolve(parent), `blu-${flavor}-`));
const destination = join(work, "BLU");
mkdirSync(destination);
for (const path of files) {
  const target = join(destination, path);
  mkdirSync(dirname(target), { recursive: true });
  cpSync(join(root, path), target);
}

function setTocField(text, field, value) {
  const line = new RegExp(`^## ${field}:.*$`, "m");
  assert(line.test(text), `BLU.toc is missing ## ${field}:`);
  return text.replace(line, `## ${field}: ${value}`);
}

let toc = readFileSync(join(root, "BLU.toc"), "utf8");
// Loading the legacy global through this package lets users disable the old
// runtime before the first consolidated login. Migration reads but never
// mutates that table; BLUDB is the only database the runtime code changes.
const savedVariables = [spec.dbName, ...(spec.legacySavedVariables || [])].join(", ");
for (const [field, key] of [
  ["Interface", "interface"],
  ["Title", "title"],
  ["Notes", "notes"],
  ["X-Wago-ID", "wagoId"],
  ["X-WoWI-ID", "wowIId"],
  ["Category", "category"],
  ["Group", "group"],
  ["X-RGX-Framework-MinVersion", "minVersion"],
  ["IconTexture", "iconTexture"],
]) {
  if (spec[key] !== undefined) toc = setTocField(toc, field, spec[key]);
}
toc = setTocField(toc, "SavedVariables", savedVariables);
if (spec.defaultState) {
  assert(!/^## DefaultState:/m.test(toc), "canonical TOC already declares DefaultState");
  toc = toc.replace(/^(## RequiredDeps:.*)$/m, `$1\n## DefaultState: ${spec.defaultState}`);
}
writeFileSync(join(destination, "BLU.toc"), toc);

if (spec.manifest !== "BLU.xml") {
  const manifestPath = join(root, spec.manifest);
  assert(existsSync(manifestPath), `${spec.manifest} is missing`);
  writeFileSync(join(destination, "BLU.xml"), readFileSync(manifestPath));
}
const generatedManifest = readFileSync(join(destination, "BLU.xml"), "utf8");
assert(generatedManifest.includes(`<Script file="${spec.catalog}"/>`),
  `generated BLU.xml does not load ${spec.catalog}`);
assert(!generatedManifest.includes("catalogs/retail.lua") || flavor === "retail",
  `generated BLU.xml loads the Retail catalog for ${flavor}`);

const identity = {
  flavor,
  addonFolder: "BLU",
  version: toc.match(/^## Version:\s*(\S+)/m)?.[1],
  title: toc.match(/^## Title:\s*(.*)$/m)?.[1],
  interface: toc.match(/^## Interface:\s*(.*)$/m)?.[1],
  savedVariables: toc.match(/^## SavedVariables:\s*(.*)$/m)?.[1],
  curseProjectId: Number(toc.match(/^## X-Curse-Project-ID:\s*(\d+)/m)?.[1]),
  wagoId: toc.match(/^## X-Wago-ID:\s*(\S+)/m)?.[1],
  catalog: spec.catalog,
};
assert.equal(identity.title, spec.title);
assert.equal(identity.interface, spec.interface);
assert.equal(identity.savedVariables, savedVariables);
assert.equal(identity.curseProjectId, Number(readFileSync(join(root, "BLU.toc"), "utf8")
  .match(/^## X-Curse-Project-ID:\s*(\d+)/m)[1]));
assert.equal(identity.wagoId, spec.wagoId);

const report = {
  purpose: "canonical BLU flavor candidate; not a release and not a migration-completion claim",
  ...identity,
  sourceFiles: files.length,
  destination,
  settingsAdoption: spec.legacySavedVariables.length > 0
    ? `The generated TOC loads ${spec.legacySavedVariables.join(", ")} alongside BLUDB, so the old addon runtime can stay disabled. The shared database adopts eligible settings once and never writes to the legacy table. Keep the legacy SavedVariables file for rollback.`
    : "No legacy global to adopt.",
  rollback: "Remove only the staged BLU folder and restore the previous installation. Preserve every SavedVariables file.",
};
writeFileSync(join(work, "candidate.json"), JSON.stringify(report, null, 2) + "\n");
console.log(JSON.stringify(report, null, 2));

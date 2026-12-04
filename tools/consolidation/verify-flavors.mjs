#!/usr/bin/env node
// Validates the one-namespace flavor contract.
// node tools/consolidation/verify-flavors.mjs [--strict]
//
// A "ready" flavor must be complete: catalog, manifest, module inventory and
// canonical TOC identity all agree. A "pending-port" flavor reports what is
// still missing without failing CI. --strict turns those gaps into a release
// gate failure.
import assert from "node:assert/strict";
import { existsSync, readFileSync, readdirSync, statSync } from "node:fs";
import { join, relative, resolve } from "node:path";
import { execFileSync } from "node:child_process";

const root = resolve(new URL("../..", import.meta.url).pathname);
const strict = process.argv.includes("--strict");
const manifest = JSON.parse(readFileSync(join(root, "tools/consolidation/flavors.json"), "utf8"));
const tocText = readFileSync(join(root, "BLU.toc"), "utf8");
const coreText = readFileSync(join(root, "core/core.lua"), "utf8");

const failures = [];
const notes = [];
function fail(message) { failures.push(message); }
function note(message) { notes.push(message); }
function exists(path) { return existsSync(join(root, path)); }
function read(path) { return readFileSync(join(root, path), "utf8"); }

function tocField(name) {
  return tocText.match(new RegExp(`^## ${name}:\\s*(.*)$`, "m"))?.[1]?.trim();
}

function walk(dir) {
  const out = [];
  for (const entry of readdirSync(join(root, dir))) {
    const path = join(dir, entry);
    if (statSync(join(root, path)).isDirectory()) out.push(...walk(path));
    else if (entry.endsWith(".lua")) out.push(path);
  }
  return out;
}

// Module ids are the registrations the loaders can actually find at runtime.
const registeredModules = new Set();
for (const file of walk("modules")) {
  const text = read(file);
  for (const match of text.matchAll(/BLU\.Modules\[\s*["']([^"']+)["']\s*\]/g)) registeredModules.add(match[1]);
  for (const match of text.matchAll(/RegisterModule\([^,]+,\s*["']([^"']+)["']/g)) registeredModules.add(match[1]);
}

function quotedList(source, key) {
  const matches = [...source.matchAll(new RegExp(`\\b${key}\\s*=\\s*\\{([^}]*)\\}`, "g"))];
  for (const match of matches) {
    const values = [...match[1].matchAll(/["']([^"']+)["']/g)].map((entry) => entry[1]);
    if (values.length > 0) return values;
  }
  return [];
}

function quotedValues(source, key) {
  const matches = [...source.matchAll(new RegExp(`\\b${key}\\s*=\\s*\\{([^}]*)\\}`, "g"))];
  for (const match of matches) {
    const values = [...match[1].matchAll(/["'][^"']+["']\s*=\s*["']([^"']+)["']/g)].map((entry) => entry[1]);
    if (values.length > 0) return values;
  }
  return [];
}

// Forever derives its compatibility maps from its section declarations. Inspect
// the executed catalog, not a quoted-list regex that cannot see projections.
function sectionProjection(path) {
  const output = execFileSync("lua5.1", ["-"], {
    cwd: root, encoding: "utf8",
    input: `
      BLU = {}
      assert(loadfile(${JSON.stringify(path)}))("BLU")
      local c = BLU.Catalog
      for _, key in ipairs({"defaultSounds", "categoryModules", "moduleAliases", "modules", "legacySavedVariables"}) do
        assert(type(c[key]) == "table", "missing catalog table: " .. key)
      end
      local seen = {}
      for _, s in ipairs(c.sections) do
        assert(not seen[s.key], "duplicate section: " .. s.key)
        seen[s.key] = true
        assert(c.sectionByKey[s.key] == s and c.panelModules[s.key] == (s.controller or s.module))
      end
      for _, name in ipairs(c.modules) do print("module\\t" .. name) end
      for category, owner in pairs(c.categoryModules) do
        assert(c.sectionByAlias[category] == c.sectionByKey[owner], "category ownership diverged: " .. category)
        print("category\\t" .. (c.moduleAliases[owner] or owner))
      end
    `,
  });
  const result = { module: [], category: [] };
  for (const line of output.trim().split("\n")) {
    const [kind, value] = line.split("\t");
    if (!result[kind] || !value) throw new Error(`Invalid catalog projection: ${line}`);
    result[kind].push(value);
  }
  return result;
}

const canonical = manifest.canonical;
const canonicalVersion = tocField("Version");
const canonicalTitle = tocField("Title");
const canonicalNotes = tocField("Notes");
assert(canonicalVersion, "BLU.toc is missing a Version");
assert(canonicalTitle && canonicalNotes, "BLU.toc must define the canonical player-facing identity");
if (tocField("SavedVariables") !== canonical.database) {
  fail(`BLU.toc SavedVariables is ${tocField("SavedVariables")}, expected ${canonical.database}`);
}
if (!coreText.includes(`dbName  = "${canonical.database}"`)) {
  fail(`core/core.lua does not bind dbName to ${canonical.database}`);
}

const legacyOwners = new Map();
let pending = 0;

for (const [flavor, spec] of Object.entries(manifest.flavors)) {
  const missing = [];
  const problems = [];
  let catalogModules = [];

  if (!["ready", "pending-port"].includes(spec.status)) {
    problems.push(`unknown status "${spec.status}"`);
  }
  if (spec.dbName !== canonical.database) {
    problems.push(`dbName ${spec.dbName} must match the canonical ${canonical.database}`);
  }
  if (spec.title !== canonicalTitle) {
    problems.push("title must match the canonical BLU title without a client suffix");
  }
  if (spec.notes !== canonicalNotes) {
    problems.push("notes must match the canonical BLU description");
  }
  if (!/^\d+(,\d+)*$/.test(spec.interface)) {
    problems.push(`interface "${spec.interface}" is not a comma-separated build list`);
  }
  if ("curseProjectId" in spec || !/^[1-9]\d*$/.test(tocField("X-Curse-Project-ID") || "")) {
    problems.push("CurseForge project must be inherited from the main BLU.toc");
  }

  for (const name of spec.legacySavedVariables || []) {
    if (legacyOwners.has(name)) {
      problems.push(`legacy global ${name} is also claimed by ${legacyOwners.get(name)}`);
    } else {
      legacyOwners.set(name, flavor);
    }
    if (name === canonical.database) {
      problems.push(`legacy global ${name} collides with the canonical database`);
    }
  }

  if (spec.catalog) {
    if (!exists(spec.catalog)) {
      missing.push(spec.catalog);
    } else {
      const catalog = read(spec.catalog);
      const target = catalog.match(/\btarget\s*=\s*["']([^"']+)["']/)?.[1];
      if (target !== flavor) {
        problems.push(`${spec.catalog} declares target ${target || "(none)"}, expected ${flavor}`);
      }
      for (const key of ["defaultSounds", "categoryModules", "moduleAliases", "modules", "legacySavedVariables"]) {
        if (!new RegExp(`\\b${key}\\s*=\\s*\\{`).test(catalog)) {
          problems.push(`${spec.catalog} is missing the ${key} table`);
        }
      }
      let projected;
      if (/\bsections\s*=\s*\{/.test(catalog)) {
        try { projected = sectionProjection(spec.catalog); }
        catch (error) { problems.push(`${spec.catalog} section projection failed: ${error.message}`); }
      }
      const modules = projected?.module || quotedList(catalog, "modules");
      catalogModules = modules;
      if (modules.length === 0) problems.push(`${spec.catalog} declares no modules`);
      for (const module of modules) {
        if (!registeredModules.has(module)) missing.push(`module registration: ${module}`);
      }
      const categories = projected?.category || quotedValues(catalog, "categoryModules");
      for (const module of categories) {
        if (!registeredModules.has(module) && !modules.includes(module)) {
          missing.push(`category module: ${module}`);
        }
      }
      const declaredLegacy = quotedList(catalog, "legacySavedVariables");
      for (const name of declaredLegacy) {
        if (!(spec.legacySavedVariables || []).includes(name)) {
          problems.push(`${spec.catalog} adopts ${name}, which the manifest does not declare`);
        }
      }
    }
  } else if (spec.status === "ready") {
    missing.push("catalog");
  }

  for (const path of spec.requiredFiles || []) {
    if (!exists(path)) missing.push(path);
  }

  if (spec.manifest) {
    if (!exists(spec.manifest)) {
      missing.push(spec.manifest);
    } else if (spec.catalog && !read(spec.manifest).includes(`<Script file="${spec.catalog}"/>`)) {
      problems.push(`${spec.manifest} does not load ${spec.catalog}`);
    } else if (spec.catalog) {
      const xml = read(spec.manifest);
      const manifestModules = new Set();
      for (const match of xml.matchAll(/<Script file="modules\/([^/]+)\//g)) {
        manifestModules.add(match[1].toLowerCase());
      }
      for (const module of catalogModules) {
        if (!manifestModules.has(module.toLowerCase())) {
          problems.push(`${spec.manifest} does not load catalog module ${module}`);
        }
      }
    }
  }

  if (flavor === canonical.addon) {
    problems.push("a flavor cannot be named after the canonical addon");
  }

  if (flavor === "retail" && spec.status === "ready") {
    if (tocField("Interface") !== spec.interface) {
      problems.push(`BLU.toc Interface ${tocField("Interface")} does not match ${spec.interface}`);
    }
    if (tocField("X-Wago-ID") !== spec.wagoId) {
      problems.push("BLU.toc Wago id does not match the retail manifest");
    }
    const manifestXml = read(spec.manifest);
    if (!manifestXml.includes('<Script file="core/systems/migration.lua"/>')) {
      problems.push("BLU.xml does not load the settings migration module");
    }
  }

  const uniqueMissing = [...new Set(missing)].sort();
  for (const problem of problems) fail(`${flavor}: ${problem}`);

  if (spec.status === "ready" && uniqueMissing.length > 0) {
    for (const path of uniqueMissing) fail(`${flavor}: ready flavor is missing ${path}`);
  } else if (spec.status === "pending-port") {
    pending += 1;
    if (uniqueMissing.length > 0) {
      note(`${flavor}: pending, ${uniqueMissing.length} item(s) left: ${uniqueMissing.join(", ")}`);
    } else {
      note(`${flavor}: pending, all declared inputs are present; flip status to ready after in-game validation`);
    }
  }
}

// The pinned-fork staging lane is retired. Keep it from coming back by accident.
for (const path of [".github/workflows/release-forever.yml", "tools/consolidation/stage-forever.mjs"]) {
  if (exists(path)) fail(`${path} still exists; the pinned-fork staging lane is retired`);
}
if (exists(".github/workflows")) {
  for (const file of readdirSync(join(root, ".github/workflows"))) {
    const text = read(join(".github/workflows", file));
    if (/repository:\s*RGXMods\/BLU_Forever/.test(text)) {
      fail(`.github/workflows/${file} still builds from the pinned BLU_Forever fork`);
    }
  }
}

for (const message of notes) console.log(`NOTE ${message}`);
for (const message of failures) console.error(`FAIL ${message}`);

const summary = Object.entries(manifest.flavors)
  .map(([flavor, spec]) => `${flavor}=${spec.status}`)
  .join(" ");
console.log(`Flavor contract: ${summary}; ${registeredModules.size} registered modules.`);

if (failures.length > 0) process.exit(1);
if (strict && pending > 0) {
  console.error(`FAIL strict mode: ${pending} flavor(s) still pending port`);
  process.exit(1);
}
if (pending > 0) console.log(`OK with ${pending} pending flavor port(s).`);
else console.log("OK: every flavor is ready.");

#!/usr/bin/env node
// Read-only baseline capture. Reads committed blobs, never executes addon Lua.
// node tools/consolidation/inventory.mjs <Retail checkout> <Forever checkout> <Classic checkout>
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { posix } from "node:path";

const roots = process.argv.slice(2);
assert.equal(roots.length, 3, "provide Retail, Forever and Classic checkouts");
const targets = [
  ["retail", "BLU.toc"],
  ["forever", "BLU_Forever.toc"],
  ["classic", "BLU_Classic.toc"],
];
const output = { format: 1, canonicalAddon: "BLU", curseProjectId: 697841, targets: {} };
for (let i = 0; i < targets.length; i++) {
  const [target, toc] = targets[i];
  const git = (...args) => execFileSync("git", ["-C", roots[i], ...args], { maxBuffer: 128 * 1024 * 1024 });
  const commit = git("rev-parse", "HEAD").toString().trim();
  const records = git("ls-tree", "-rz", commit).toString().split("\0").filter(Boolean);
  const tree = new Map(records.map((record) => {
    const [head, path] = record.split("\t");
    return [path, head.split(" ")[0]];
  }));
  const read = (path) => {
    assert(["100644", "100755"].includes(tree.get(path)), `expected a regular tracked file: ${target}/${path}`);
    return git("show", `${commit}:${path}`);
  };
  const text = read(toc).toString();
  const metadata = Object.fromEntries([...text.matchAll(/^## ([^:]+):\s*(.*)$/gm)]
    .map((m) => [m[1], m[2].trim()]));
  const manifests = {};
  const loadOrder = [];
  const active = new Set();
  function visit(path) {
    path = posix.normalize(path.replaceAll("\\", "/"));
    assert(!path.startsWith("../") && !posix.isAbsolute(path), `unsafe manifest path: ${path}`);
    const bytes = read(path);
    const hash = createHash("sha256").update(bytes).digest("hex");
    if (!path.endsWith(".xml")) {
      loadOrder.push({ path, sha256: hash });
      return;
    }
    assert(!active.has(path), `manifest cycle: ${path}`);
    active.add(path);
    manifests[path] = hash;
    const xml = bytes.toString().replace(/<!--[\s\S]*?-->/g, "");
    for (const match of xml.matchAll(/<(?:Script|Include)\b[^>]*\bfile\s*=\s*["']([^"']+)["']/g)) {
      const ref = match[1].replaceAll("\\", "/");
      visit(tree.has(ref) ? ref : posix.join(posix.dirname(path), ref));
    }
    active.delete(path);
  }
  for (const raw of text.split(/\r?\n/)) {
    const line = raw.trim();
    if (line && !line.startsWith("#")) visit(line);
  }
  assert(loadOrder.length > 0, `empty load graph: ${target}`);
  const assets = [...tree.keys()].filter((path) => /^(sounds|media)\//.test(path)
    && /\.(ogg|mp3|wav|tga|png|blp)$/i.test(path)).sort().map((path) => ({
      path, sha256: createHash("sha256").update(read(path)).digest("hex"),
    }));
  output.targets[target] = { commit, toc, metadata, manifests, loadOrder, assets };
}
process.stdout.write(JSON.stringify(output, null, 2) + "\n");

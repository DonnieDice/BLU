-- The canonical TOC owns the consolidation version; fallbacks must agree.
local function read(path)
    local file = assert(io.open(path, "rb"))
    local value = file:read("*a")
    file:close()
    return value
end

local toc = read("BLU.toc")
local version = assert(toc:match("## Version:%s*(%S+)"))
assert(version == "v9.0.0", "the consolidation candidate uses the approved v9.0.0 line")
local core = read("core/core.lua")
assert(core:find('version = "' .. version .. '"', 1, true),
    "the core fallback agrees with the TOC")
local flavors = read("tools/consolidation/flavors.json")
assert(flavors:find('"versionSource": "BLU.toc"', 1, true),
    "the flavor contract takes its version from the canonical TOC")
assert(not flavors:find("stage-forever", 1, true),
    "the retired pinned-fork staging path is not referenced by the flavor contract")
assert(not flavors:find("(Forever)", 1, true) and not flavors:find("(Classic)", 1, true),
    "all client packages use the canonical BLU title without a flavor suffix")
local options = read("core/interface/options/main.lua")
assert(not options:find("flavorSuffix", 1, true)
    and not options:find("WoW Forever", 1, true)
    and not options:find("WoW Classic", 1, true),
    "the shared options header presents one client-neutral BLU identity")
local changes = read("docs/CHANGES.md")
assert(changes:sub(1, #("# " .. version)) == "# " .. version,
    "the current changelog identifies the same version")
-- The v9.0.0 line is released: its own section must no longer carry a candidate or
-- unreleased marker, and the user-facing notes must exist for the release step.
local firstSection = changes:match("^#" .. "([^#]*)")
assert(firstSection and not firstSection:lower():find("unreleased", 1, true)
    and not firstSection:lower():find("candidate", 1, true),
    "a released version is not described as an unreleased candidate")
local notes = io.open("docs/changelogs/" .. version:sub(2) .. ".md", "rb")
assert(notes, "the release has user-facing notes at docs/changelogs/<version>.md")
notes:close()
print("VERSION CONSISTENCY OK (v9.0.0 released, fallback and flavor version source)")

-- BLU must use the framework's event owner, not a second event frame.
local function read(path)
    local file = assert(io.open(path, "rb"))
    local value = file:read("*a")
    file:close()
    return value
end

local source = read("core/core.lua")
assert(not source:find("eventFrame", 1, true),
    "core must not create or maintain a parallel event frame")
assert(not source:find('SetScript("OnEvent"', 1, true),
    "core must not install a second OnEvent dispatcher")
assert(not source:find("BLU.events", 1, true),
    "the retired event table is not a second source of registration state")
assert(not source:find("function BLU:FireEvent", 1, true)
    and not source:find("BLU.FireEvent", 1, true),
    "framework dispatch owns callback invocation and failure isolation")
assert(source:find('RGX:RegisterEvent(event, callback, id or "core", self)', 1, true),
    "registration delegates to RGX with BLU as the handler owner")
assert(source:find('RGX:UnregisterEvent(event, id or "core")', 1, true),
    "unregistration delegates to the same framework owner")

local toc = read("BLU.toc")
assert(toc:find("## RequiredDeps: RGX%-Framework"),
    "the framework dependency that makes delegation valid is declared in the TOC")
print("EVENT OWNER OK (no parallel frame or dispatcher; registration delegates to RGX)")

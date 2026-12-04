-- Appearance belongs to Collections, not Loot. Retail Loot remains explicitly
-- Coming Soon until it has real item triggers; Forever/Classic Loot stay real.
local function read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a")
    f:close()
    return s
end

local function check(cond, msg)
    if not cond then error("CHECK FAILED: " .. msg, 2) end
end

local tabs = read("core/interface/options/tabs.lua")
check(tabs:find('local function lootPanel(p) CreateComingSoonPanel(p, "Loot") end', 1, true),
    "Retail Loot uses an explicit Coming Soon page instead of an empty event page")
check(tabs:find('text = "Loot",%s+create = lootPanel'), "Retail Loot points at that placeholder")
check(tabs:find('text = "Collections",%s+eventType = "collectibles"'),
    "Retail Collections uses the real event sound builder")
check(tabs:find('text = "Renown",%s+eventType = "renownrank"')
    and tabs:find('text = "Reputation",%s+eventType = "reputation"'),
    "Reputation and Renown remain separate tabs with separate module ownership")

local panel = read("core/interface/options/sound_panel.lua")
check(panel:find('eventType == "loot"', 1, true), "the shared builder retains real Loot pages")
check(panel:find('eventType == "collectibles"', 1, true), "the shared builder creates Collections pages")
check(panel:find('"Appearance Collected Sound", triggerId = "transmog"', 1, true),
    "Retail Collections offers the existing transmog category")
check(panel:find('"Appearance Collected Sound", triggerId = "appearance"', 1, true),
    "Forever Collections retains its existing appearance category")
check(not panel:find('CreateSoundDropdown(content, "loot", "Appearance Collected Sound"', 1, true),
    "Appearance no longer has a second home under Loot")
check(panel:find('loot = "loot",', 1, true) and not panel:find("RETAIL_EVENT_MODULE_MAP", 1, true),
    "Loot no longer borrows the Collectibles module toggle")

local forever = read("core/interface/options/tabs-forever.lua")
check(forever:find('text = "Collections",%s+eventType = "collectibles"'),
    "Forever exposes its new Collections page")
local classic = read("core/interface/options/tabs-classic.lua")
check(classic:find('text = "Collections",%s+create = CreateClassicCollectionsPanel'),
    "Classic uses the same visible Collections home")
check(classic:find('{ "mount", "Mount Learned" }', 1, true)
    and classic:find('{ "toy", "Toy Learned" }', 1, true),
    "Classic retains Mount and Toy rows")

local config = read("core/systems/config.lua")
check(config:find('transmog = "medium"', 1, true), "transmog volume default remains intact")
check(config:find('transmog = "Master"', 1, true), "transmog channel default remains intact")

print("loot-tab-appearance-test OK (one Appearance home, explicit Retail Loot placeholder, separate Renown)")

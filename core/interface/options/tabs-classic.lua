--=====================================================================================
-- BLU - interface/options/tabs-classic.lua
-- Classic tab specification and its small Loot/Collections pages.
--=====================================================================================

local addonName = ...
local BLU = _G["BLU"]
local Tabs = BLU.Modules and BLU.Modules.tabs
if not Tabs or type(Tabs.Init) ~= "function" then
    BLU:PrintError("[Tabs/Classic] Shared tab system is unavailable")
    return
end

local function CreateSimpleSoundPage(panel, title, icon, module, description, rows)
    local content = CreateFrame("Frame", nil, panel)
    content:SetPoint("TOPLEFT", 10, -10)
    content:SetPoint("BOTTOMRIGHT", -10, 10)
    local bg = content:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(BLU.Color("fill", 0.04, 0.06, 0.08, 0.35))
    local header = BLU.CreatePageHeader(content, {
        title = title, icon = icon, module = module, description = description,
    })

    -- Use the same cards and spacing as every other sound page. Long lists get
    -- a real viewport and reserve space for the window's Close button.
    local spacing = BLU.Modules.design.OptionsLayout
    local stride = spacing.soundRowHeight + spacing.gap
    local scrollHost = CreateFrame("Frame", nil, content)
    scrollHost:SetPoint("TOPLEFT", header.bar, "BOTTOMLEFT", 0, -12)
    scrollHost:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", 0, -32)
    local canvas = BLU.Modules.design:CreateOptionsScrollPage(scrollHost, math.max(1, #rows * stride))
    for index, row in ipairs(rows) do
        BLU.CreateSoundDropdown(canvas, row[1], row[2], -((index - 1) * stride), row[1])
    end
end

local function CreateClassicLootPanel(panel)
    CreateSimpleSoundPage(panel, "Loot Sounds", BLU.GetOptionIcon("loot"),
        "loot", "Item quality and coin sounds", {
            { "lootuncommon", "Uncommon Item Looted" },
            { "lootrare", "Rare Item Looted" },
            { "lootopepic", "Epic Item Looted" },
            { "lootlegendary", "Legendary Item Looted" },
            { "lootcoin", "Coin Looted" },
        })
end

local function CreateClassicCollectionsPanel(panel)
    CreateSimpleSoundPage(panel, "Collection Sounds", BLU.GetOptionIcon("collectibles"),
        "collectibles", "Mount and toy collection sounds", {
            { "mount", "Mount Learned" },
            { "toy", "Toy Learned" },
        })
end

local baseInit = Tabs.Init
function Tabs:Init()
    baseInit(self)
    BLU.OptionsTabs = {
        -- Management
        {text = "General",      create = BLU.CreateGeneralPanel,   row = 1, col = 1, section = "management", icon = BLU.GetOptionIcon("general")},
        {text = "Profiles",     create = BLU.CreateProfilesPanel,  row = 1, col = 2, section = "management", icon = BLU.GetOptionIcon("profiles")},
        {text = "Sounds",       create = BLU.CreateSoundsPanel,    row = 1, col = 3, section = "management", icon = BLU.GetOptionIcon("sounds")},
        {text = "Debug",        create = BLU.CreateDebugPanel,     row = 1, col = 4, section = "management", icon = BLU.GetOptionIcon("debug")},
        -- Feature row 1
        {text = "Level Up",     eventType = "levelup",             row = 1, col = 1, feature = "levelup", icon = BLU.GetOptionIcon("levelup")},
        {text = "Quest",        eventType = "quest",               row = 1, col = 2, feature = "quest", icon = BLU.GetOptionIcon("quest")},
        {text = "Reputation", eventType = "reputation", row = 1, col = 3, feature = "reputation", icon = BLU.GetOptionIcon("reputation")},
        -- Feature row 2
        {text = "Combat", create = BLU.CreateCombatPanel, row = 2, col = 1, feature = "combat", icon = BLU.GetOptionIcon("combat")},
        {text = "Bosses", create = BLU.CreateCombatPagePanel, pageKind = "encounters", row = 2, col = 2, feature = "encounter", icon = BLU.GetOptionIcon("encounter")},
        {text = "Honor", eventType = "honorrank", row = 2, col = 3, feature = "honorrank", icon = BLU.GetOptionIcon("honorrank")},
        {text = "Hardcore", create = BLU.CreateHardcorePanel, row = 2, col = 4, feature = "hardcore", icon = BLU.GetOptionIcon("hardcore")},
        {text = "Loot", create = CreateClassicLootPanel, row = 3, col = 1, feature = "loot", icon = BLU.GetOptionIcon("loot")},
        {text = "Collections", create = CreateClassicCollectionsPanel, row = 3, col = 2, feature = "collectibles", icon = BLU.GetOptionIcon("collectibles")},
    }

    -- Fill the progression and collection rows only where those options exist.
    if BLU.Catalog and BLU.Catalog.hasAchievements then
        BLU.OptionsTabs[#BLU.OptionsTabs + 1] = {
            text = "Achievement", eventType = "achievement", row = 1, col = 4,
            feature = "achievement", icon = BLU.GetOptionIcon("achievement"),
        }
    end
    if BLU.Catalog and BLU.Catalog.hasBattlePets then
        BLU.OptionsTabs[#BLU.OptionsTabs + 1] = {
            text = "Battle Pets", eventType = "battlepet", row = 3, col = 3,
            feature = "battlepet", icon = BLU.GetOptionIcon("battlepet"),
        }
    end
    for _, page in ipairs(BLU.Catalog and BLU.Catalog.combatPageTabs or {}) do
        if page == "Music" then
            BLU.OptionsTabs[#BLU.OptionsTabs + 1] = {
                text = "Music", create = BLU.CreateCombatPagePanel, pageKind = "music",
                row = 3, col = 4, feature = "music", icon = BLU.GetOptionIcon("music"),
            }
        end
    end
    BLU:PrintDebug("[Tabs/Classic] Registered " .. #BLU.OptionsTabs .. " tabs")
end

--=====================================================================================
-- BLU - interface/options/reputation.lua
-- Reputation options: global triggers plus one sound trigger per known faction.
-- Top-level faction headers own pages. One column is used through four rows;
-- larger pages split in two and framework scroll canvases own overflow.
--=====================================================================================

local addonName = ...
local BLU = _G["BLU"]

local SPACING = BLU.Modules.design.OptionsLayout
local FACTION_ROW_STRIDE = SPACING.soundRowHeight + SPACING.gap
local FACTION_ROW_GAP = SPACING.gap
local TWO_COLUMN_MINIMUM = 5

local function FactionCount()
    local RGX = _G.RGXFramework
    if RGX and RGX.API and type(RGX.API.GetFactionCount) == "function" then
        return tonumber(RGX.API.GetFactionCount()) or 0
    end
    return 0
end

local function FactionData(index)
    local RGX = _G.RGXFramework
    if RGX and RGX.API and type(RGX.API.GetFactionDataByIndex) == "function" then
        return RGX.API.GetFactionDataByIndex(index)
    end
    return nil
end

local function ScanReputationCategories()
    local categories = {}
    local current = nil

    for index = 1, FactionCount() do
        local data = FactionData(index)
        if data and data.name then
            if data.isHeader and not data.isChild then
                current = { name = data.name, factions = {} }
                categories[#categories + 1] = current
                if data.isHeaderWithRep and data.factionID then current.factions[#current.factions + 1] = data end
            else
                if not current then
                    current = { name = "Other", factions = {} }
                    categories[#categories + 1] = current
                end
                if data.factionID and (not data.isHeader or data.isHeaderWithRep) then
                    current.factions[#current.factions + 1] = data
                end
            end
        end
    end

    local populated = {}
    for _, category in ipairs(categories) do
        if #category.factions > 0 then populated[#populated + 1] = category end
    end
    return populated
end

local function BuildSoundRows(pageFrame, entries)
    local columns = #entries >= TWO_COLUMN_MINIMUM and 2 or 1
    local visualRows = math.ceil(#entries / columns)
    local canvas = BLU.Modules.design:CreateOptionsScrollPage(
        pageFrame, math.max(280, visualRows * FACTION_ROW_STRIDE + SPACING.gap))
    local rows = {}

    for index, entry in ipairs(entries) do
        local host = CreateFrame("Frame", nil, canvas)
        host:SetHeight(68)
        BLU.CreateSoundDropdown(host, "reputation", entry.name, 0, entry.triggerId, "reputation")
        rows[index] = host
    end

    local function LayoutRows()
        local availableWidth = canvas:GetWidth()
        if not availableWidth or availableWidth <= 0 then availableWidth = pageFrame:GetWidth() or 600 end
        if availableWidth <= 0 then availableWidth = 600 end
        local rowWidth = columns == 2
            and math.max(120, (availableWidth - FACTION_ROW_GAP) / 2)
            or availableWidth
        for index, host in ipairs(rows) do
            local column = (index - 1) % columns
            local visualRow = math.floor((index - 1) / columns)
            host:ClearAllPoints()
            host:SetPoint("TOPLEFT", column * (rowWidth + FACTION_ROW_GAP), -(visualRow * FACTION_ROW_STRIDE))
            host:SetWidth(rowWidth)
        end
    end

    canvas:HookScript("OnSizeChanged", LayoutRows)
    pageFrame:HookScript("OnShow", LayoutRows)
    LayoutRows()
    return canvas
end

function BLU.CreateReputationSoundContent(content, header)
    local categories = ScanReputationCategories()

    if header and header.description then
        header.description:SetText("Rank-up and individual faction sounds")
    end

    local labels = { "Global" }
    for _, category in ipairs(categories) do labels[#labels + 1] = category.name end

    local pager = BLU.CreateSoundSubpages(content, labels, 4)
    content.reputationPager = pager

    local global = { { name = "Reputation Rank-Up Sound" } }
    if BLU.Catalog and BLU.Catalog.target == "forever" then
        global[#global + 1] = { name = "New Faction Discovered Sound", triggerId = "factiondiscovery" }
    end
    BuildSoundRows(pager.frames[1], global)

    for index, category in ipairs(categories) do
        local entries = {}
        for _, data in ipairs(category.factions) do
            entries[#entries + 1] = {
                name = data.name,
                triggerId = "reputation_faction_" .. tostring(data.factionID),
            }
        end
        BuildSoundRows(pager.frames[index + 1], entries)
    end
end

-- Sound rows keep one fixed height, and their card, selector and action-button
-- borders use the same effective pixel size at non-unit UI scales.
local function check(value, message)
    if not value then error("CHECK FAILED: " .. message, 2) end
end

local frames = {}
local function widget(kind, parent)
    local frame = {
        kind = kind, parent = parent, children = {}, points = {}, scripts = {},
        width = 0, height = 0, shown = true,
    }
    frames[#frames + 1] = frame
    if parent then parent.children[#parent.children + 1] = frame end
    function frame:SetPoint(...) self.points[#self.points + 1] = { ... } end
    function frame:ClearAllPoints() self.points = {} end
    function frame:SetAllPoints(other) self.allPoints = other or self.parent end
    function frame:SetSize(width, height) self.width, self.height = width, height end
    function frame:SetWidth(width) self.width = width end
    function frame:SetHeight(height) self.height = height end
    function frame:GetWidth() return self.width end
    function frame:GetHeight() return self.height end
    function frame:GetEffectiveScale() return 0.8 end
    function frame:SetBackdrop(backdrop) self.backdrop = backdrop end
    function frame:SetBackdropColor(...) self.backdropColor = { ... } end
    function frame:SetBackdropBorderColor(...) self.borderColor = { ... } end
    function frame:SetColorTexture(...) self.color = { ... } end
    function frame:SetTexture(texture) self.texture = texture end
    function frame:SetVertexColor(...) self.vertexColor = { ... } end
    function frame:SetText(text) self.text = text end
    function frame:GetText() return self.text end
    function frame:SetTextColor(...) self.textColor = { ... } end
    function frame:SetJustifyH(justify) self.justifyH = justify end
    function frame:SetWordWrap(wrap) self.wordWrap = wrap end
    function frame:SetMaxLines(lines) self.maxLines = lines end
    function frame:SetScript(event, fn) self.scripts[event] = fn end
    function frame:HookScript(event, fn) self.scripts[event] = fn end
    function frame:RegisterForClicks(...) self.clicks = { ... } end
    function frame:EnableMouseWheel(enabled) self.mouseWheel = enabled end
    function frame:SetAlpha(alpha) self.alpha = alpha end
    function frame:SetScale(scale) self.scale = scale end
    function frame:Hide() self.shown = false end
    function frame:Show() self.shown = true end
    function frame:IsVisible() return self.shown end
    function frame:CreateTexture() return widget("Texture", self) end
    function frame:CreateFontString() return widget("FontString", self) end
    return frame
end

CreateFrame = function(kind, _, parent) return widget(kind, parent) end
_G.RGXDesign = nil
UIDropDownMenu_SetWidth = function(dropdown, width) dropdown.width = width end
UIDropDownMenu_SetText = function(dropdown, text) dropdown.text = text end
UIDropDownMenu_Initialize = function(dropdown, fn) dropdown.initialize = fn end
ToggleDropDownMenu = function() end
CloseDropDownMenus = function() end
_G.GameTooltip = { Hide = function() end }

_G.BLU = {
    db = { selectedSounds = {}, soundVolumes = {} },
    Modules = {},
    PrintDebug = function() end,
    PrintError = function(_, message) error(message) end,
    RegisterModule = function() end,
}
assert(loadfile("core/interface/design.lua"))("BLU")
BLU.Modules.design:Init()
assert(loadfile("core/interface/options/sound_panel.lua"))("BLU")

local parent = widget("Frame", nil)
parent.width = 600
local first = BLU.CreateSoundDropdown(parent, "quest", "Quest Turn-In Sound", 0, "questturnin")
local second = BLU.CreateSoundDropdown(parent, "quest", "Quest Accept Sound", -76, "questaccept")
check(first:GetHeight() == 68 and second:GetHeight() == 68,
    "every event sound card uses the shared 68px row height")
check(first.backdrop.edgeSize == 1.25,
    "the card border is scale-aware (one physical pixel at 0.8 scale)")

local selector, testButton
for _, child in ipairs(first.children) do
    if child.kind == "Button" and child.backdrop and not child.border then
        selector = child
    elseif child.kind == "Button" and child.border then
        testButton = child
    end
end
check(selector and selector:GetHeight() == 22, "the sound selector keeps its 22px height")
check(testButton and testButton:GetHeight() == 22 and testButton:GetWidth() == 60,
    "the Test button retains its accepted 60x22 geometry")
check(selector.backdrop.edgeSize == first.backdrop.edgeSize,
    "selector and card borders use the same effective pixel size")
check(testButton.border.allPoints == testButton, "the Test button border covers the full button")
check(testButton.border.backdrop.edgeSize == first.backdrop.edgeSize,
    "action-button and card borders use the same effective pixel size")

local function read(path)
    local file = assert(io.open(path, "rb"))
    local source = file:read("*a")
    file:close()
    return source
end
local combat = read("core/interface/options/combat.lua")
check(not combat:find("dropdownButton:SetBackdrop(BLU.Modules.design.Backdrops.Button)", 1, true),
    "Combat selectors use the same scale-aware backdrop path")
check(not combat:find("previewButton:SetBackdrop(BLU.Modules.design.Backdrops.Button)", 1, true),
    "Combat inline preview buttons use the same scale-aware backdrop path")
local sounds = read("core/interface/options/sounds.lua")
check(sounds:find('BLU.Modules.design:ApplyBackdrop(installedPanel, "Dark"', 1, true)
    and sounds:find('BLU.Modules.design:ApplyBackdrop(managerPanel, "Dark"', 1, true),
    "both Sounds manager cards share the scale-aware backdrop path")
check(sounds:find('BLU.Modules.design:ApplyBackdrop(row, "Solid"', 1, true),
    "custom-sound rows share the scale-aware backdrop path")

print("SOUND CARD LAYOUT OK (uniform rows, selector/button borders, manager cards)")

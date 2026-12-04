-- Reproduces the live blank navigation on the main options page without
-- changing the older fixture that explicitly expects hidden feature buttons.
_G.BLU = {
    Modules = { tabs = { Init = function() end } },
    GetOptionIcon = function() return "icon" end,
    PrintDebug = function() end,
}
assert(loadfile("core/interface/options/tabs-forever.lua"))("BLU")
local tabs = BLU.Modules.tabs
tabs:Init()
tabs.container = { GetWidth = function() return 682 end }
tabs.buttons = {}
for index in ipairs(BLU.OptionsTabs) do
    tabs.buttons[index] = {
        UpdatePosition = function() end,
        SetShown = function(self, shown) self.shown = shown end,
        Show = function(self) self.shown = true end,
    }
end
for cycle = 1, 20 do
    for index, page in ipairs(BLU.OptionsTabs) do
        tabs:ResolveSelection(index, page.text == "Sounds")
        tabs:RefreshLayout()
        local features = 0
        for i, spec in ipairs(BLU.OptionsTabs) do
            assert(tabs.buttons[i].shown, spec.text .. " disappears on " .. page.text)
            if spec.feature then features = features + 1 end
        end
        assert(features == 12, "all twelve category buttons remain available")
    end
end
print("FOREVER NAVIGATION VISIBILITY OK (all pages, 20 cycles)")

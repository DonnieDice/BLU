--=====================================================================================
-- BLU - interface/widgets.lua
-- UI Widget creation helpers
--=====================================================================================

local addonName = ...
local BLU = _G["BLU"]

local Widgets = {}
BLU.Modules = BLU.Modules or {}
BLU.Modules["widgets"] = Widgets
BLU.Widgets = Widgets

-- Initialize widgets
function Widgets:Init()
    -- Widget system is ready
    BLU:PrintDebug("[Widgets] Widgets initialized")
end

-- Create a checkbox
function Widgets:CreateCheckbox(parent, label, tooltip)
    BLU:PrintDebug("[Widgets] CreateCheckbox called for '" .. tostring(label) .. "'")
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check.text = check:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    check.text:SetPoint("LEFT", check, "RIGHT", 5, 0)
    check.text:SetTextColor(BLU.TextColor("text"))
    check.text:SetText(label)
    
    if tooltip then
        check:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(tooltip, nil, nil, nil, nil, true)
            GameTooltip:Show()
        end)
        check:SetScript("OnLeave", GameTooltip_Hide)
    end
    
    return check
end

-- Create a slider
function Widgets:CreateSlider(parent, label, min, max, step, tooltip)
    BLU:PrintDebug("[Widgets] CreateSlider called for '" .. tostring(label) .. "' with range [" .. tostring(min) .. ", " .. tostring(max) .. "]")
    local slider = CreateFrame("Slider", nil, parent, "OptionsSliderTemplate")
    slider:SetMinMaxValues(min, max)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    
    slider.Low:SetText(min)
    slider.High:SetText(max)
    slider.Text:SetText(label)
    
    slider.value = slider:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    slider.value:SetPoint("TOP", slider, "BOTTOM", 0, -2)
    
    if tooltip then
        slider:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(tooltip, nil, nil, nil, nil, true)
            GameTooltip:Show()
        end)
        slider:SetScript("OnLeave", GameTooltip_Hide)
    end
    
    return slider
end

-- Create a dropdown
function Widgets:CreateDropdown(parent, label, width, items, tooltip)
    BLU:PrintDebug("[Widgets] CreateDropdown called for '" .. tostring(label) .. "' with " .. tostring(items and #items or 0) .. " items")
    local dropdown = CreateFrame("Frame", nil, parent, "UIDropDownMenuTemplate")
    UIDropDownMenu_SetWidth(dropdown, width or 200)
    
    local dropLabel = dropdown:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    dropLabel:SetPoint("BOTTOMLEFT", dropdown, "TOPLEFT", 16, 3)
    dropLabel:SetTextColor(BLU.TextColor("primary"))
    dropLabel:SetText(label)
    
    dropdown.items = items
    
    if tooltip then
        dropdown:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(tooltip, nil, nil, nil, nil, true)
            GameTooltip:Show()
        end)
        dropdown:SetScript("OnLeave", GameTooltip_Hide)
    end
    
    return dropdown
end

-- Create a button
function Widgets:CreateButton(parent, text, width, height, tooltip)
    BLU:PrintDebug("[Widgets] CreateButton called for '" .. tostring(text) .. "'")
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width or 100, height or 22)
    button:SetText(text)
    
    if tooltip then
        button:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(tooltip, nil, nil, nil, nil, true)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", GameTooltip_Hide)
    end
    
    return button
end

-- Create a color picker
function Widgets:CreateColorPicker(parent, label, r, g, b, callback)
    BLU:PrintDebug("[Widgets] CreateColorPicker called for '" .. tostring(label) .. "'")
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(150, 22)
    
    local text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("LEFT")
    text:SetTextColor(BLU.TextColor("primary"))
    text:SetText(label)
    
    local swatch = CreateFrame("Button", nil, frame)
    swatch:SetSize(16, 16)
    swatch:SetPoint("RIGHT")
    
    local bg = swatch:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(BLU.Color("fill", 1, 1, 1))
    
    local tex = swatch:CreateTexture(nil, "OVERLAY")
    tex:SetAllPoints()
    tex:SetColorTexture(r, g, b)
    
    swatch.tex = tex
    swatch.r = r
    swatch.g = g
    swatch.b = b
    swatch.callback = callback
    
    swatch:SetScript("OnClick", function(self)
        BLU:PrintDebug("[Widgets] Color picker opened for '" .. tostring(label) .. "'")
        local function ColorCallback(restore)
            local newR, newG, newB
            if restore then
                newR, newG, newB = restore.r, restore.g, restore.b
            else
                newR, newG, newB = ColorPickerFrame:GetColorRGB()
            end
            
            self.tex:SetColorTexture(newR, newG, newB)
            self.r, self.g, self.b = newR, newG, newB
            BLU:PrintDebug("[Widgets] Color picker updated '" .. tostring(label) .. "' to (" .. tostring(newR) .. ", " .. tostring(newG) .. ", " .. tostring(newB) .. ")")
            
            if self.callback then
                self.callback(newR, newG, newB)
            end
        end
        
        ColorPickerFrame.func = ColorCallback
        ColorPickerFrame.cancelFunc = ColorCallback
        ColorPickerFrame.previousValues = {r = self.r, g = self.g, b = self.b}
        ColorPickerFrame:SetColorRGB(self.r, self.g, self.b)
        ColorPickerFrame:Show()
    end)
    
    return frame, swatch
end

-- Create section header
function Widgets:CreateHeader(parent, text)
    BLU:PrintDebug("[Widgets] CreateHeader called for '" .. tostring(text) .. "'")
    local header = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    header:SetText(text)
    return header
end

-- Create divider line
function Widgets:CreateDivider(parent, width)
    BLU:PrintDebug("[Widgets] CreateDivider called with width " .. tostring(width or 550))
    local divider = parent:CreateTexture(nil, "OVERLAY")
    divider:SetHeight(1)
    divider:SetWidth(width or 550)
    divider:SetColorTexture(BLU.Color("fill", 0.3, 0.3, 0.3, 0.5))
    return divider
end

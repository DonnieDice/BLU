--=====================================================================================
-- BLU Module Loader System
-- Handles dynamic loading and unloading of modules based on user settings
--=====================================================================================

local addonName = ...
local BLU = _G["BLU"]
BLU.Modules = BLU.Modules or {}
BLU.LoadedModules = {}

-- Module loader registration
local Loader = {}
BLU.Modules["loader"] = Loader

-- Initialize
function Loader:Init()
    -- Module loading functions are attached to BLU directly
    BLU:PrintDebug("Loader module initialized")
end

-- Module registry: feature aliases resolve UI/event names to module ids.
-- Unknown names pass through unchanged (core systems and sound packs rely on that).
local moduleRegistry = {
    -- Feature modules (loaded on demand)
    features = assert(BLU.Catalog, "BLU target catalog must load before the module loader").moduleAliases,
    

}

local function ResolveModuleKey(moduleType, moduleName)
    local moduleKey = moduleRegistry[moduleType] and moduleRegistry[moduleType][moduleName]
    if moduleKey then
        BLU:PrintDebug("[Loader] Resolved module '" .. tostring(moduleName) .. "' in type '" .. tostring(moduleType) .. "' to key '" .. tostring(moduleKey) .. "'")
        return moduleKey
    end

    BLU:PrintDebug("[Loader] Using passthrough module key for '" .. tostring(moduleName) .. "'")
    return moduleName
end

local moduleSettingKeyMap = BLU.ModuleSettingKeys or {}
local moduleLegacyToggleMap = BLU.ModuleLegacyToggles or {}

local function IsFeatureEnabled(db, moduleName)
    if not db then
        return true
    end

    local moduleSettingKey = moduleSettingKeyMap[moduleName] or moduleName
    if db.modules and db.modules[moduleSettingKey] == false then
        return false
    end

    local legacyKey = moduleLegacyToggleMap[moduleName]
    if legacyKey and db[legacyKey] == false then
        return false
    end

    return true
end

-- Forever's physical file inventory is not its lifecycle inventory: Combat,
-- Encounters and Music are independent controllers from one source file.
local sections = BLU.Catalog.sections
BLU.StartedModules = BLU.StartedModules or {}

function BLU:IsSectionEnabled(key)
    local section = self.Catalog.sectionByAlias and self.Catalog.sectionByAlias[key]
    if not section then return false end
    local db = self.db
    if not db then return false end
    if db.modules and db.modules[section.key] == false then return false end
    return not (section.legacy and db[section.legacy] == false)
end

local function StartSection(section)
    local name = section.controller or section.module
    if BLU.StartedModules[name] then return true end
    local module = BLU.Modules[name]
    if not module or type(module.Init) ~= "function" then return false end
    local ok, result = pcall(module.Init, module)
    if not ok or result == false then
        -- Init may have partially registered resources before failing.
        if module.Cleanup then pcall(module.Cleanup, module) end
        BLU:PrintError("[Loader] Could not start " .. name .. ": " .. tostring(result))
        return false
    end
    BLU.StartedModules[name], BLU.LoadedModules[name] = module, module
    return true
end

local function StopSection(section)
    local name = section.controller or section.module
    local module = BLU.StartedModules[name]
    if not module then return true end
    local ok, err = pcall(module.Cleanup, module)
    if not ok then
        BLU:PrintError("[Loader] Could not stop " .. name .. ": " .. tostring(err))
        return false
    end
    BLU.StartedModules[name], BLU.LoadedModules[name] = nil, nil
    local registry = BLU.SoundRegistry
    if registry then
        for category, owner in pairs(BLU.Catalog.sectionByAlias) do
            if owner == section then
                if registry.uiSoundCache then registry.uiSoundCache[category] = nil end
                if registry.lastCategoryPlayAt then registry.lastCategoryPlayAt[category] = nil end
            end
        end
    end
    return true
end

-- The sole settings -> running-resources transition. A profile replacement
-- restarts enabled sections too, dropping old baselines/timers/music choices.
function BLU:ReconcileSections(restart, stopping)
    if not sections or not self.sectionsReady or not self.db then return end
    local enabled = self.db.enabled ~= false and not stopping
    local ok = true
    for _, section in ipairs(sections) do
        if restart or not enabled or not self:IsSectionEnabled(section.key) then
            if not StopSection(section) then ok = false end
        end
    end
    if enabled then
        for _, section in ipairs(sections) do
            if self:IsSectionEnabled(section.key) and not StartSection(section) then ok = false end
        end
    end
    return ok
end

function BLU:SetSectionEnabled(key, enabled)
    local section = self.Catalog.sectionByAlias and self.Catalog.sectionByAlias[key]
    if not section or not self.db then return false end
    self.db.modules = self.db.modules or {}
    self.db.modules[section.key] = enabled == true
    if section.legacy then self.db[section.legacy] = enabled == true end
    return self:ReconcileSections()
end

-- Module loader function
function BLU:LoadModule(moduleType, moduleName)
    self:PrintDebug("[Loader] LoadModule called for type='" .. tostring(moduleType) .. "', module='" .. tostring(moduleName) .. "'")
    -- All modules must be pre-loaded via XML files in WoW
    -- This function now just enables/initializes already loaded modules
    
    if sections and moduleType == "features" then
        local section = self.Catalog.sectionByAlias[moduleName]
        if section then
            if self.sectionsReady then return self:ReconcileSections() end
            return StartSection(section)
        end
    end
    local moduleKey = ResolveModuleKey(moduleType, moduleName)
    
    -- Check if module exists in BLU.Modules (pre-loaded via XML)
    local module = self.Modules[moduleKey]
    
    if not module then
        self:PrintDebug("Module not found: " .. tostring(moduleName) .. " (key: " .. tostring(moduleKey) .. ")")
        return false
    end
    
    -- Check if already initialized
    if self.LoadedModules[moduleName] or self.LoadedModules[moduleKey] then
        self:PrintDebug("Module already loaded: " .. moduleName)
        return true
    end
    
    -- Mark as loaded
    self.LoadedModules[moduleName] = module
    self.LoadedModules[moduleKey] = module
    
    -- Initialize module if it has an Init function
    if type(module.Init) == "function" then
        local success, err = pcall(module.Init, module)
        if success then
            self:PrintDebug("Successfully initialized module: " .. moduleName)
        else
            self:PrintDebug("Failed to initialize module: " .. moduleName .. " - " .. tostring(err))
            self.LoadedModules[moduleName] = nil
            self.LoadedModules[moduleKey] = nil
            return false
        end
    else
        self:PrintDebug("Module loaded (no Init): " .. moduleName)
    end
    
    return true
end

-- Module unloader function
function BLU:UnloadModule(moduleName)
    self:PrintDebug("[Loader] UnloadModule called for '" .. tostring(moduleName) .. "'")
    if sections then
        local section = self.Catalog.sectionByAlias[moduleName]
        if section then
            if self.sectionsReady then return self:ReconcileSections() end
            return StopSection(section)
        end
    end
    local moduleKey = ResolveModuleKey("features", moduleName)
    local module = self.LoadedModules[moduleName] or self.LoadedModules[moduleKey]
    if not module then
        return
    end

    -- Call cleanup if available
    if module and type(module.Cleanup) == "function" then
        module:Cleanup()
    end
    
    -- Unregister events if available
    if module and type(module.UnregisterEvents) == "function" then
        module:UnregisterEvents()
    end
    
    self.LoadedModules[moduleName] = nil
    self.LoadedModules[moduleKey] = nil
    self:PrintDebug("Unloaded module: " .. moduleName)
end

-- Load modules based on saved settings
function BLU:LoadModulesFromSettings()
    if sections then return self:ReconcileSections() end
    self:PrintDebug("[Loader] LoadModulesFromSettings called")
    if not self.db then
        self:PrintDebug("[Loader] LoadModulesFromSettings aborted; profile not ready")
        return
    end

    local db = self.db
    
    -- Load all feature modules if addon is enabled
    if db.enabled then
        local featureModules = BLU.Catalog.modules

        for _, moduleName in ipairs(featureModules) do
            if IsFeatureEnabled(db, moduleName) then
                self:PrintDebug("[Loader] Feature module enabled by settings: " .. tostring(moduleName))
                self:LoadModule("features", moduleName)
            else
                self:PrintDebug("[Loader] Feature module disabled by settings: " .. tostring(moduleName))
                self:UnloadModule(moduleName)
            end
        end
    end
    
    -- Load sound modules for selected games
    local soundsToLoad = {}
    
    -- Collect all unique sound modules needed from selectedSounds
    if db.selectedSounds then
        for category, game in pairs(db.selectedSounds) do
            if game and game ~= "default" and game ~= "None" then
                soundsToLoad[game:lower()] = true
            end
        end
    end
    
    -- Always load WoW default sounds as fallback
    soundsToLoad["wowdefault"] = true
    
    -- Load Final Fantasy if we have the files
    -- soundsToLoad["finalfantasy"] = true
    
    -- Load required sound modules
    for soundModule in pairs(soundsToLoad) do
        self:PrintDebug("[Loader] Loading sound module dependency '" .. tostring(soundModule) .. "'")
        self:LoadModule("sounds", soundModule)
    end
    
    -- Initialize sound browser
    if BLU.SoundBrowser and BLU.SoundBrowser.Init then
        BLU.SoundBrowser:Init()
    end
end

-- Update module loading when settings change
function BLU:UpdateModuleLoading(feature, enabled)
    if sections then return self:ReconcileSections() end
    self:PrintDebug("[Loader] UpdateModuleLoading called for '" .. tostring(feature) .. "' => " .. tostring(enabled))
    if enabled then
        self:LoadModule("features", feature)
    else
        self:UnloadModule(feature)
    end
end

-- Debug print function removed - using core framework BLU:PrintDebug() instead

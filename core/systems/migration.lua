--=====================================================================================
-- BLU | Per-flavor settings adoption
-- One canonical database name (BLUDB) now serves Retail, Forever and Classic.
-- Each flavor catalog names the legacy SavedVariables global it may adopt from.
-- Adoption is one-way, runs once, and never overwrites a profile the canonical
-- database already holds.
--=====================================================================================

local addonName = ...
local BLU = _G["BLU"]
local Migration = {}
BLU.Modules = BLU.Modules or {}
BLU.Modules["migration"] = Migration

local MIGRATION_VERSION = 1

-- Appearance keeps its original category key and all selection/volume/channel
-- values. Its new Collections toggle must not enable a formerly muted Loot
-- sound. Fold in the old off state once, then let Collections stand alone.
function Migration:UpgradeCollectionsProfile(profile)
	if not (BLU.Catalog and BLU.Catalog.target == "forever")
		or type(profile) ~= "table" or profile.bluCollectionsMigration == 1 then
		return
	end
	profile.modules = type(profile.modules) == "table" and profile.modules or {}
	if profile.modules.loot == false then profile.modules.collectibles = false end
	profile.bluCollectionsMigration = 1
end

-- Moving Encounters/Music to their own tabs splits enable ownership, never
-- trigger IDs or sound/volume storage. Both inherit the old Combat value once
-- per profile; subsequent changes to any toggle are independent and idempotent.
function Migration:UpgradeCombatPagesProfile(profile)
	if not (BLU.Catalog and BLU.Catalog.target == "forever")
		or type(profile) ~= "table" or profile.bluCombatPagesMigration == 1 then
		return
	end
	profile.modules = type(profile.modules) == "table" and profile.modules or {}
	local inherited = profile.modules.combat ~= false
	if profile.modules.encounter == nil then profile.modules.encounter = inherited end
	if profile.modules.music == nil then profile.modules.music = inherited end
	profile.bluCombatPagesMigration = 1
end

function Migration:UpgradeCombatPagesProfiles(raw)
	for _, profile in pairs(raw.profiles or {}) do
		self:UpgradeCombatPagesProfile(profile)
	end
end

function Migration:UpgradeCollectionsProfiles(raw)
	for _, profile in pairs(raw.profiles or {}) do
		self:UpgradeCollectionsProfile(profile)
	end
end

local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, entry in pairs(value) do
		copy[deepCopy(key)] = deepCopy(entry)
	end
	return copy
end

-- The framework fills the protected Default profile with defaults on creation,
-- so an empty table is not proof of a fresh install. A profile counts as user
-- data once it has been saved or a second profile exists.
local function hasUserData(raw)
	local profiles = type(raw.profiles) == "table" and raw.profiles or {}
	for name, profile in pairs(profiles) do
		if name ~= "Default" then
			return true
		end
		if type(profile) == "table" and (profile.lastSaved ~= nil or profile.migratedFrom ~= nil) then
			return true
		end
	end
	return false
end

local function hasLegacyProfiles(legacy)
	return type(legacy) == "table"
		and type(legacy.profiles) == "table"
		and next(legacy.profiles) ~= nil
end

-- Catalogs may rename legacy keys whose meaning changed with the shared schema.
-- Values are copied through untouched because sound names already match.
local function applyKeyMap(profile, keyMap)
	if type(keyMap) ~= "table" then
		return profile
	end
	for oldKey, newKey in pairs(keyMap) do
		if type(oldKey) == "string" and type(newKey) == "string" and profile[oldKey] ~= nil then
			if profile[newKey] == nil then
				profile[newKey] = profile[oldKey]
			end
			profile[oldKey] = nil
		end
	end
	return profile
end

local function mergeMissing(target, source)
	if type(target) ~= "table" or type(source) ~= "table" then
		return
	end
	for key, value in pairs(source) do
		if target[key] == nil then
			target[key] = deepCopy(value)
		elseif type(target[key]) == "table" and type(value) == "table" then
			mergeMissing(target[key], value)
		end
	end
end

-- Copy the legacy profile store into the canonical one. Returns the source
-- name and imported profile names, or nil when nothing was adopted.
function Migration:Adopt(sourceName, legacy, raw)
	local keyMap = BLU.Catalog and BLU.Catalog.legacyKeyMap
	local transform = BLU.Catalog and BLU.Catalog.legacyProfileTransform
	local imported = {}
	local staged = {}
	local freshCanonical = not hasUserData(raw)

	for name, profile in pairs(legacy.profiles) do
		-- EnsureDefault creates a protected Default profile before migration.
		-- On a fresh canonical store it is only generated defaults, not user
		-- data, so the legacy Default profile must replace it rather than be
		-- mistaken for a collision. All other existing profiles stay protected.
		local replaceFreshDefault = name == "Default" and freshCanonical
		if type(name) == "string" and type(profile) == "table"
			and (raw.profiles[name] == nil or replaceFreshDefault) then
			local copy = applyKeyMap(deepCopy(profile), keyMap)
			if type(transform) == "function" then
				-- Transform every profile before committing any of them. A bad
				-- legacy value cannot leave a half-migrated canonical store.
				local ok, result = pcall(transform, copy)
				if not ok or type(result) ~= "table" then
					error("Legacy profile transform failed for " .. tostring(name)
						.. ": " .. tostring(result), 0)
				end
				copy = result
			end
			copy.migratedFrom = sourceName
			copy.migrationVersion = MIGRATION_VERSION
			self:UpgradeCollectionsProfile(copy)
			self:UpgradeCombatPagesProfile(copy)
			staged[name] = copy
			imported[#imported + 1] = name
		end
	end

	if #imported == 0 then return nil end
	for name, copy in pairs(staged) do raw.profiles[name] = copy end

	local active = legacy.activeProfile
	if type(active) == "string" and raw.profiles[active] ~= nil then
		raw.activeProfile = active
	end

	raw.global = type(raw.global) == "table" and raw.global or {}
	raw.char = type(raw.char) == "table" and raw.char or {}
	mergeMissing(raw.global, legacy.global)
	mergeMissing(raw.char, legacy.char)

	table.sort(imported)
	return sourceName, imported
end

function Migration:Init()
	local db = BLU.db
	local raw = db and db._raw
	if type(raw) ~= "table" then
		BLU:PrintDebug("[Migration] No canonical database yet; nothing to adopt")
		return
	end

	raw.profiles = type(raw.profiles) == "table" and raw.profiles or {}
	self:UpgradeCollectionsProfiles(raw)
	self:UpgradeCombatPagesProfiles(raw)
	local previous = type(raw.migration) == "table" and raw.migration or nil
	if previous and (previous.version or 0) >= MIGRATION_VERSION then
		BLU:PrintDebug("[Migration] Settings adoption already recorded")
		return
	end

	if hasUserData(raw) then
		raw.migration = {
			version = MIGRATION_VERSION,
			skipped = "canonical database already has user data",
			at = time and time() or nil,
		}
		BLU:PrintDebug("[Migration] Canonical settings already present; legacy adoption skipped")
		return
	end

	local legacyNames = (BLU.Catalog and BLU.Catalog.legacySavedVariables) or {}
	if #legacyNames == 0 then
		BLU:PrintDebug("[Migration] Target declares no legacy SavedVariables")
		return
	end

	local adoptedSource
	for _, globalName in ipairs(legacyNames) do
		local legacy = _G[globalName]
		if hasLegacyProfiles(legacy) then
			adoptedSource = select(1, self:Adopt(globalName, legacy, raw))
			if adoptedSource then
				break
			end
		end
	end

	if not adoptedSource then
		-- Leave the store unmarked: a later login with the legacy SavedVariables
		-- global declared can adopt before this database has user data.
		BLU:PrintDebug("[Migration] No legacy settings to adopt")
		return
	end

	raw.migration = {
		version = MIGRATION_VERSION,
		source = adoptedSource,
		at = time and time() or nil,
	}

	-- Newly adopted profiles predate the shared schema; fill missing keys and
	-- let every profile observer refresh against the imported values.
	local defaults = BLU.Modules.config and BLU.Modules.config.defaults
	if db.RegisterDefaults and defaults and defaults.profile then
		pcall(function() db:RegisterDefaults(defaults.profile) end)
	end

	BLU:Print("Imported settings from " .. tostring(adoptedSource) ..
		". The old SavedVariables file is untouched; it can be removed after a reload.")
end

return Migration

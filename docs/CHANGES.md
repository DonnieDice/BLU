# v9.0.2 - 2026-12-04 — returning-user login and sound-card patch

- Fixed the returning-user `PLAYER_LOGIN` failure by using `CreateAddonHeader` only when the installed Framework provides it, with BLU's established options header as the compatibility path. Existing `BLUDB` settings are preserved and RGX-Framework remains required.
- Routed sound cards, selectors and action-button borders through the shared backdrop helper so heights and effective border sizes stay consistent at non-unit UI scales.
- Completed the full fixed-column feature grids: Retail 4x4 with an independent Trading Post page, Forever and Mists 4x3, and Era and Anniversary 3x3.
- Added returning-user login and sound-card layout regression suites. Updated release metadata and notes so the TOC, core fallback, in-game changelog and packaged release all identify v9.0.2; this supersedes the incomplete v9.0.1 metadata bump.

# v9.0.0 - 2026-12-03 — consolidated Retail, Forever and Classic release

- Shipped from one tree as three packages on one CurseForge project: `BLU-v9.0.0.zip` (Retail), `BLU-v9.0.0-forever.zip` and `BLU-v9.0.0-classic.zip`. Every package carries `## Version: v9.0.0` and `X-Curse-Project-ID: 697841`. User-facing notes live in `docs/changelogs/9.0.0.md`.
- Options navigation is ordered per game and only lists pages the client supports. Forever: Level Up/Quest/Reputation/Legacy, Combat/Bosses/Honor/Hardcore, Loot/Professions/Collections/Music. Retail: Combat/Bosses/Honor/Delve on the second row, Loot and Prey on the fourth with Music in the fourth column. Classic: Combat/Bosses and Honor on the second row, Music bottom-right on Mists only.
- Combat keeps its four subpages, and Boss Encounters plus Music are standalone pages on Retail, Forever and Mists. Reputation and Combat share `BLU.CreateSoundSubpages`; Reputation passes four columns so its four tabs stay on one row.
- Debug Mode: the switch Button now spans the whole track instead of the 18px knob, both master switches share one write path, and enabling prints a normal-channel confirmation. `BLU:Print`, `BLU:PrintDebug` and `BLU:PrintError` route through a resolved chat frame, because a client with several chat windows can leave `DEFAULT_CHAT_FRAME` hidden and silently swallow every line.
- Forever section lifecycle follow-up: its catalog derives startup, switch, loader and category ownership from one section table. Registration no longer marks a feature started; login, switches, profile/reset/copy/import and global enable/disable reconcile actual resources. Combat, Encounters and Music have independent controllers; Music stop restores ambience and cancels restarts. Hardcore has cleanup, and Quest/Reputation/Honor pending work and feature caches are released on stop. Retail/Classic lifecycle paths and Framework eager watchers are not changed by this phase.
- Validation: all 30 Lua tests pass, every Lua file parses under `luac5.1 -p`, all XML manifests pass `xmllint`, and `verify-flavors.mjs --strict` reports retail=ready forever=ready classic=ready.

- Reserved version for the canonical BLU consolidation of Retail, Forever and Classic.
- Extracted default-sound mappings, category ownership, module aliases and initialization orders into Retail, Forever and Classic catalogs consumed by the shared registry and loader. All three manifests stage local candidates; this is not three-client certification.
- Added one-way, idempotent settings adoption: a flavor catalog names the legacy SavedVariables global it may import, and the shared `BLUDB` database copies those profiles only when it has no user data of its own. The old file is never modified.
- Added a machine-checked flavor contract (`tools/consolidation/flavors.json`) that records each flavor's catalog, manifest and identity. All declared inputs are present; Forever and Classic are `ready` after the v9 candidate ran on the Forever client and their staged packages passed the flavor verifier.
- Ported the Forever Hardcore and Profession modules and their options pages onto the shared core. Forever-only settings live in its catalog's `profileDefaults`, so Retail defaults are unchanged.
- General tab: changed the Channel Volume slider anchors to span the Sound Output card. In the Forever VM, clicking changed 50% to 25%, reset returned to 100%, and the original 50% was restored.
- Retired the pinned `BLU_Forever` staging workflow and its whole-fork rehearsal script. `tools/consolidation/stage-flavor.mjs` now builds a candidate from this tree and refuses a flavor whose declared port files are missing, instead of republishing a renamed fork.
- Ported approved Forever UI components into the shared tree and added a Classic schema transform. Each game must retain its own UI, not inherit one forced layout. Shared header, navigation, combat and management-page changes still require per-flavor fidelity review; their presence is not approval for Retail or Classic.
- Corrected migration of a legacy `Default` profile into a fresh generated canonical `Default`; all profile transforms are staged before adoption. Actual legacy-file loading and reload persistence remain client validation gates.
- Current local checks: 30 Lua tests pass, every Lua file parses under `luac5.1 -p`, all three XML manifests pass `xmllint`, `verify-flavors.mjs --strict` passes with every flavor ready, and three staged candidates have no missing active XML includes. CRLF-aware diff whitespace checks pass.
- RGX audit: no findings in changed production Lua; the repository-wide scan still reports existing slash globals in `core/commands.lua`, raw aura paths in `modules/Delve/Delve.lua`, and test-fixture matches. These are not a clean whole-repository audit.
- Corrected Classic custom-sound identity to use normalized paths, not registration indexes, and reconciled epic-loot ownership/defaults with `lootopepic`. Regression assertions cover Classic numeric/custom/missing selections, volumes, explicit None, and auto-slot insertion without selecting a different file.
- Corrected the bootstrap's database declaration to the shipped table-form contract. Contract validation and changed-production-Lua audits pass.
- Uniformity pass: aligned sound cards and scroll pages with their headers, matched Sounds to General's 8px column gutter, standardized feature-row gaps, refreshed selectors after late width changes, and added compact preset arrows. Selector width now stays consistent when None hides volume; selected names stay on one line.
- Debug page: restored the approved titled Debug Scopes card, centered two-column grid, compact descriptions and 40px rows; uses the common page header and text color roles without changing scope keys or saved selections.
- Unified the player-facing identity as BLU: all target packages use the canonical addon-list title and notes, and the options header no longer adds Forever or Classic suffixes. Target-specific UIs, feature inventories, interface values and migration manifests remain intact.
- Unified option artwork and Classic page geometry: every client uses the same Level Up icon, tab and page-header icons share one owner, long Classic sound pages scroll above Close, and Combat subpages use rounded materialround pills while feature tabs keep their cut-corner styling. Mists alone gains the full Combat page set, combat music and the achievement/pet-battle options; Era and Anniversary retain their reduced feature set pending live audits.
- Options consistency follow-up: the bundled Level Up icon now uses the actual Level 100 artwork and every flavor's tab row consumes it through the shared icon owner. Feature tabs keep their cut corners during theme overrides, Combat pager chips are styled only once at construction, and all Sound Output controls share the Channel Volume slider's card insets.
- Updated the Retail package to Interface 120107 from the VM's installed 12.1.7.71240 `.build.info`; Classic remains pending until its installed build is available.
- The latest Forever v9 candidate is installed and running in the VM after reload. The approved v1.3.0 runtime is retained disabled with backups; SavedVariables files were not manually edited. Actual screenshots cover the management and feature pages, preset page changes, Combat Offensive, and the full-width Reputation Other page.
- Remaining blockers include real trigger and upgrade/reload/profile acceptance, reputation discovery/collapsed-header behavior, framework dependency provenance, and Retail/Classic client validation. Retail and Forever packages are deployed on the test VM; Classic installation and deployment remain pending.
- Implementation and per-client UI/settings/trigger validation remain incomplete. No commit, push, tag or publication was performed. This entry is not release or migration-completion evidence.
- Implemented the approved one-home options design: four feature columns, ordered flavor grids, a real Collections page, separate Reputation and Renown tabs, and an explicit Retail Loot Coming Soon page. Mists retains its conditional Achievement/Battle Pet tabs and full Combat inventory.
- Combat encounters now have Boss Start, clearly labelled End (victory or wipe) and Victory options. Boss Start overrides generic Combat Start when configured, general sound/music remain fallbacks, and boss/general music replacement does not overlap tracks. Target Lost and Interrupt share Control.
- Forever Collections keeps its existing `appearance` settings key and adds Mount, Toy and Pet Learned; recipe learning is labelled separately from recipe drops and Blizzard's verified recipe toast (sound kit 73919) joins the existing mute/unmute list.
- RGXCombat candidate changes enable Forever combat-log callbacks for direct/periodic crits, including self-heals outside combat, and edge-detect primary-resource thresholds across both power events. Live client validation remains required.

# v8.2.12 - 2026-11-22

- Fresh installs now include `sounds\user` for custom audio. The release workflow uses the corrected framework packager.
- The missing-file message points at that same shipped folder. The separate `BLU_Sounds` folder and legacy paths keep working.

# v8.2.11 - 2026-11-18

- Custom sounds have a folder updates never touch: create `Interface\AddOns\BLU_Sounds\` beside the addon folder and put your .ogg, .mp3 or .wav files there. Updates never touch it, files named custom01 to custom99 appear on their own, and a name you add is looked for there first. `/blu folder` shows the folder and what was found. The not-found message and the Add Custom Sound dialog say where to put files and that a full game restart is needed. Older folders keep working.
- BLU's sounds are in folders: `sounds\wow_default` (the game's own sounds), `sounds\game` (sounds from other games) and an empty `sounds\user` for your own files. `BLU_Sounds` beside the addon stays the folder updates never touch; BLU looks in both.
- Typing a custom sound's name is forgiving: the extension can be left off, wrong or doubled (Windows hides extensions), spaces, underscores and hyphens count as the same, files in subfolders of `BLU_Sounds` are found by name, and a pasted full path works.
- Removing a custom sound updates every page at once, including each event's sound list.
- BLU follows the RGX-Framework theme override (beta, off by default): while it is on, BLU's options take the framework's main colour and palette, and change as soon as the theme changes, without a reload. With it off BLU looks exactly as before. Requires RGX-Framework 2.19.0.

# v8.2.10 - 2026-11-14

- Delve lives sounds no longer risk a Lua error in combat on Retail. When the game withholds the Lives Remaining aura data during combat, BLU keeps the last known count and checks again once the data is readable, so a life lost in a fight still plays its sound afterwards.

# v8.2.9 - 2026-11-10

- Internal: every timer now runs through the RGX-Framework timer API (RGX:After). No behaviour changes.

# v8.2.8 - 2026-11-07

- Nine more Warcraft III soundtrack tracks join the Warcraft III Music pack, each with Low/Medium/High volume: The Lich King's Theme, Reign of Chaos Main Theme, Frozen Throne Main Theme, Blood Elf Theme, Heroic Victory, Dark Victory, Tragic Confrontation, Pursuit Theme and the Human Theme. They were picked as the most recognisable tracks of the game (no public play-count ranking exists); the pack now has 21 tracks.

# v8.2.7 - 2026-11-07

- Combat music restarts line up with the track now: the Warcraft III tracks used lengths rounded down by up to a second, so a long fight restarted the track early and cut its last moments off (or left a gap). They now use the exact length of each file, restart within a fraction of a second of the end, and let the finishing track end naturally instead of stopping it.

# v8.2.6 - 2026-11-06

- Adding a sound by name no longer searches other addons' folders or guesses at similar names. BLU looks in its own documented folders (user\sounds and friends), then at sounds already registered in BLU by exact name; anything else needs its full path. When a name cannot be found, BLU says where to put the file and that new files need a full game restart.

# v8.2.5 - 2026-11-06

- Chat messages no longer show two BLU prefixes ("[BLU] BLU: Options cannot be opened in combat..."). Every BLU chat line now has exactly one.
- Combat music restarts are seamless: when a long fight outlasts the track and it starts over, the ambience is left muted and the zone music is not stopped again, so the restart no longer hitches the sound engine.

# v8.2.4 - 2026-11-06

- BLU now finds your sounds where the documentation says it does. Files in BLU's own user folders (user\sounds and user) are picked up automatically when named custom01, sound01, usersound01 or blu_custom01 (up to 99).
- Adding a sound by name now also searches the sound folders of every other installed addon (sound packs and media addons first), not only BLU's own folders. The search is bounded so it cannot stall the game, and a full Interface\AddOns path still works for sounds in unusual folders.

# v8.2.3 - 2026-11-06

- Removed the user sound manifest tool and the BLU_UserSounds companion-addon support added in the previous release. BLU is back to finding user sounds the way it did before, with no scripts or generated files.

# v8.2.1 - 2026-11-06

- Combat music keeps playing for the whole fight: when a track ends while you are still in combat it starts again, and leaving combat stops it. Before, a long fight outlasted the track and the music just stopped. (Only music-length tracks are restarted.)

# v8.2.0 - 2026-11-06

- New Loot tab with an Appearance Collected sound (plays when a new appearance is added to your collection).
- New Warcraft III Music sound pack: 12 tracks, each with Low, Medium and High volume variants. Pick them under Combat > Combat Music Track or for any other sound. (After updating, fully quit and relaunch WoW so the new sound files load.)
- Combat music starts when combat starts and stops when it ends, for any sound, on the Music channel.
- Dropdown menus: the Play button stays inside the menu row, and menus use BLU's colours (the menu background needs RGX-Framework 2.14.2). The Test button goes back from Stop to Play when the sound ends.
- Volume sliders keep their position after loading, resizing or reloading; the Channel Volume slider re-reads the game volume each time the General page opens.
- General page cards: section headers use the same fill and border as the card.
- Minimap icon: hiding it with Ctrl+Right-click or /blu icon now updates the saved setting and the options checkbox together, so the setting stays in step across clicks and reloads.

# v8.2.0-beta.4 - 2026-11-05

- Dropdown menus now use BLU's own colours: the list background and border, and the Play button, match the rest of BLU (needs RGX-Framework 2.14.2 for the menu background).
- General page cards: the section header now uses the same fill and border as the card and controls instead of a separate cyan frame.

# v8.2.0-beta.3 - 2026-11-05

- Volume sliders keep their position: the per-sound Low/Medium/High slider redraws from its current width whenever the page is shown or resized, instead of staying where it was first drawn.
- The Channel Volume slider re-reads the WoW volume each time the General page is shown, so it matches the game's own setting after a reload.

# v8.2.0-beta.2 - 2026-11-05

- New Loot tab with an Appearance Collected sound (plays when a new appearance is added to your collection).
- The Test button on sound dropdowns goes back from Stop to Play when the sound ends.

# v8.2.0-beta.1 - 2026-11-05

- New sound pack: Warcraft III Music. 12 tracks from the game's soundtrack (Battle A and B, Battle Intense A to C, Alliance Battle March, Combat 1 to 3, Doom, Illidan's Theme, Arthas' Theme), each with Low, Medium and High volume variants.
- Pick them under Combat > Combat Music Track, or for any other sound. Tracks are 1 to 2 minutes long and play once per combat.
- Adds about 14 MB to the addon.

## v8.1.1 - 2026-11-05
- No gameplay changes.
- Release tooling updated to RGX-Framework v2.13.0: CurseForge and Wago now list the correct game version (Retail 12.1.5, Interface `120105`) and no longer list WoW Forever on this retail-only addon. Forever players use BLU Forever.

## v8.1.0 - 2026-10-23
- Collectibles module: mount, pet, toy, and transmog appearance acquisitions now play their selected category sound (issue #17).
- Code cleanup: removed the unused combat prototype panel and its trigger-page fixtures (~430 lines), the unused `QuestPanel.lua` module, unused tab/helper functions, and duplicate module-toggle maps in the loader and initialization manager.

# Changes

## Release: [v8.0.11](changelogs/8.0.11.md) - 2026-10-22

Retail 12.1.5 / Interface `120105`.

`docs/CHANGES.md` is the canonical changelog summary for BLU.

## Current Development Release

### [v8.0.10](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/8.0.10.md) - 2026-09-29

- Corrected the TOC interface list to `120100,16001` (the v8.0.9 `120007` entry was Retail `12.0.7`, misattributed to the Forever beta; `1.60.1` derives as `16001`).
- Synchronized the `core/core.lua` version fallback with the TOC.
- Added the `AGENTS.md` framework-build and interface-versioning directives.

### [v8.0.9](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/8.0.9.md) - 2026-09-24

- Restored the WoW Forever Beta interface `120007` to the TOC (validated against build `1.60.1.69893`); it was incorrectly removed in v8.0.8.
- TOC interface list is now `120007,120100,16001`, covering WoW Forever Beta, Retail live, and the additional beta flavor.

### [v8.0.8](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/8.0.8.md) - 2026-09-20

- Added a minimap button via the RGX-Framework minimap system with BLU branding, a **Show minimap icon** toggle in the General options pane, and `/blu icon on|off`. Visibility and drag angle persist in the active profile.
- Added the WoW Forever beta interface `16001` to the TOC for clean loading during beta testing, but incorrectly removed the validated `120007` entry (restored in v8.0.9).

### [v8.0.7](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/8.0.7.md) - 2026-09-17

- Added WoW Forever Beta compatibility for build `1.60.1.69893` (Interface `120007`) while retaining Retail `120100` support.
- Validated the RGX-backed event and combat paths against the Forever client without using a hard-coded Blizzard build check.

### [v8.0.6](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/8.0.6.md) - 2026-08-22

- Updated Retail interface metadata to `120100` for WoW 12.1.0.

### [v8.0.5](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/8.0.5.md) - 2026-08-21

- Migrated Delve Companion `UNIT_AURA` registration from `BLU:RegisterEvent` to `RGX:RegisterUnitEvent("UNIT_AURA", "player", ...)`, removing the manual `unitToken` guard and aligning with the RGX-Framework event delegation pattern used by the Combat module.
- Requires RGX-Framework v2.5.1 or later.

### [v8.0.4](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/8.0.4.md) - 2026-08-13

- Fixed repeated `UNIT_AURA` errors on Midnight when `updateInfo.addedAuras` is secret. BLU no longer reads the raw aura event payload: generic proc handling comes from `RGXCombat`, while Lust/Heroism detection queries player aura state through `RGXAuras` and edge-detects gains.
- Requires RGX-Framework v2.5.1 or later.

### [v8.0.3](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/8.0.3.md) - 2026-07-03

- **New combat trigger: Lust / Heroism Sound.** Plays a dedicated sound (configurable in the Combat tab, separate from the generic proc trigger) when Bloodlust, Heroism, Time Warp, Ancient Hysteria, or Primal Rage lands on you — matched by spell ID via the `UNIT_AURA` event's `updateInfo.addedAuras` payload, not name (locale-independent).

### [v8.0.2](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/8.0.2.md) - 2026-07-03

- Fixed `LUA_WARNING: Error loading core/sounds/user_sounds_generated.lua` — the file was gitignored and never shipped in any package, so every player hit this on login.
- Fixed the Channel Volume slider not reliably restoring its visual position and looking inconsistent with the rest of the options UI — migrated to `RGX-Framework`'s `UI:CreateSlider`.
- Fixed nested-dropdown Play buttons not flipping to Stop on the first click (playback was correct; only the label lagged).
- Migrated external-sound discovery to the shared `RGXSharedMedia` framework module. `core/sounds/sharedmedia.lua` is now a ~217-line bridge that imports the framework's scan results into `BLU.SoundRegistry` and re-exports the public bridge API, with dedup-on-import so the shared registry can scan every addon folder (including BLU's own) without duplicating entries. Removes ~640 lines of duplicated local scanning.

### [v8.0.0](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/8.0.0.md) - 2026-06-30

- Stable BLU v8 release for WoW Retail 12.0.7.
- Ships the RGX-Framework migration for events, timers, hooks, slash commands, database/profiles, dropdowns, and combat-safe runtime paths.
- Keeps the v8 launch Combat tab focused on Combat Start, Combat End, and Combat Music.
- Fixes user custom sound discovery, fuzzy custom sound matching, User Custom Sounds table display, and combat music playback routing.

Full notes:
- [v8.0.0 changelog](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/8.0.0.md)

### [v8.0.0-alpha.2](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/8.0.0-alpha.2.md) - 2026-06-28

- User custom sound manifests now resolve through the same filename/path resolver as `/blu addcustom`.
- Short custom filenames in `BLU\\media` and `BLU\\media\\sounds` now register correctly in the combat picker.
- Profile-stored custom sound entries are normalized through the same resolver on refresh.

Full notes:
- [v8.0.0-alpha.2 changelog](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/8.0.0-alpha.2.md)

### [v8.0.0-alpha.1](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/8.0.0-alpha.1.md) - 2026-06-11

- **Framework Migration — Stages 1-5 complete.** BLU now delegates events, timers, hooks, slash commands, and database to RGX-Framework.
- Database proxy stabilization: fixed `__newindex`/`__index` metamethod guards so internal fields (`_guard`, `_raw`, `_defaults`, `_callbacks`, `_onSwitch`) never leak into profile SavedVars.
- `BLU.db` proxy must never be overwritten — removed `BLU.db = profile` from `onProfileSwitch`.
- Fixed `MergeDefaults` → `MergeTable`, `Database:InitializeDatabase()` → `Database:Init()`, `BLU.db.currentProfile` → `BLU.db:GetActiveProfile()`.
- `ResetProfile("Default")` now works — removed incorrect `PROTECTED_PROFILE` block from Reset.
- Dead code purge: removed `ResetAdvancedSettings`, `RebuildDatabase`, `GetDB`/`SetDB` shims, shadowed `ShowExportDialog`/`ShowImportDialog`/`ShowCharacterCopyDialog`, broken `ExportSettings`/`ImportSettings` (iterated proxy methods, not data), triple `PlayTestSound` definitions, shadowed `CreateHousingPanel`, empty `housing.lua`.
- All 16 direct `_G.BLUDB` references in profiles.lua now route through `GetRawDB()` helper.
- `RGX.Addon()` bootstrap passes `opts.onSwitch` through to `NewDatabase`.
- Version string in `core/core.lua` synced to `v8.0.0-alpha.1`.
- Combat panel stripped to 3 launch-ready triggers (Combat Start / Combat End / Combat Music); removed 11 placeholder triggers and paging UI.
- Quest debug-mode handlers guarded against nil/invalid quest IDs (was crashing on `QUEST_ACCEPTED`/`QUEST_TURNED_IN`).

Full notes:
- [v8.0.0-alpha.1 changelog](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/8.0.0-alpha.1.md)

## Production Releases

### [v7.1.1](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/7.1.1.md) - 2026-06-10

- Utility deduplication: removed local DeepCopy, Throttle, Debounce, SafeCall — use RGX equivalents.
- Sound muter rewritten to use `RGX:GetSound():MuteList(ids)`.

### [v7.1.0](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/7.1.0.md) - 2026-06-10

- Removed local `combat_protection.lua` (344 lines) → `RGX:QueueForCombat()`.
- Removed local `dropdown.lua` (252 lines) → `RGX:GetDropdowns()`.

### [v7.0.0](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/7.0.0.md) - 2026-06-09

- Migrated from `RGX:OpenDB` to `RGX:NewDatabase` proxy (`BLU.db`).
- Combat load screen safety — deferred registration with `C_Timer.After` + `PLAYER_REGEN_ENABLED` retry.

### [v6.5.1](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/6.5.1.md) - 2026-05-02

- Fixed volume sliders not appearing for BLU game sounds (Lua pattern bug in registry).
- Replaced OptionsSliderTemplate with consistent custom track-style volume control across all panels.
- Volume label (Low/Medium/High) now shows below slider on hover only.
- Single-column rows shrunk from 90px to 68px so 4 housing options fit without overlap.
- Test buttons always align to the right side of the row.
- Volume slider centered between dropdown and test button in both single and 2-column layouts.
- Volume fill/thumb uses percentage-based positioning with deferred layout fix.

Full notes:
- [v6.5.1 changelog](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/6.5.1.md)

### [v6.5.0](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/6.5.0.md) - 2026-04-10

- Added a real `Combat` options page with the same module toggle header pattern used by the other panels.
- Replaced the old mock combat layout with a compact 2-column trigger grid that supports 8 trigger cards per page.
- Added real placeholder combat trigger rows with nested sound selection, compact volume control, and test playback buttons.
- Added dedicated combat cue slots for `Combat Start`, `Combat End`, and `Combat Music Track`.
- Cleaned up the Combat page layout by removing extra explanatory sections that were wasting vertical space.

Full notes:
- [v6.5.0 changelog](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/6.5.0.md)

## Recent History
- [v6.4.1](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/6.4.1.md)
- [v6.4.0](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/6.4.0.md)
- [v6.3.0](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/6.3.0.md)
- [v6.2.5](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/6.2.5.md)
- [v6.2.4](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/6.2.4.md)
- [v6.2.3](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/6.2.3.md)
- [v6.2.1](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/6.2.1.md)
- [v6.2.0](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/6.2.0.md)
- [v6.1.3](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/6.1.3.md)
- [v6.1.2](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/6.1.2.md)
- [v6.1.1](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/6.1.1.md)
- [v6.1.0](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/6.1.0.md)
- [v6.0.0](https://github.com/RGXMods/BLU/blob/main/docs/changelogs/6.0.0.md)

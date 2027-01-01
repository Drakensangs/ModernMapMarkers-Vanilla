-- MMM_Compat.lua
-- Everything that deals with other addons: Atlas, Atlas-CFM, AtlasLoot, AtlasQuest,
-- DungeonMapsVanilla, pfUI, pfQuest, Cartographer, Magnify and ShaguTweaks.

local L = MMM.L

local pairs		  = pairs
local type		  = type
local pcall		  = pcall
local getn		  = table.getn
local math_max	  = math.max
local math_min	  = math.min
local math_random = math.random

local SOUND_CLICK = "Sound\\Interface\\uCharacterSheetOpen.wav"

-- AtlasLoot page of each world boss, by NPC ID.
local WORLD_BOSS_MAP = {
	[6109]	= "AAzuregos",
	[12397]	= "KKazzak",
}

-- Position of each world boss in Atlas' world boss list, by NPC ID.
local ATLAS_OUTDOOR_INDEX = {
	[6109]	= 1,
	[12397]	= 3,
}

-- The four Emerald Dragons: AtlasLoot page, NPC ID, Atlas-CFM boss ID.
local NIGHTMARE_DRAGONS = {
	{"DLethon",  14888, "WBLethon"},
	{"DEmeriss", 14889, "WBEmeriss"},
	{"DTaerar",  14890, "WBTaerar"},
	{"DYsondre", 14887, "WBYsondre"},
}

-- Atlas lists Eastern Kingdoms first: continent 1 (Kalimdor) is Atlas type 2.
local ATLAS_CONTINENT_MAP = {2, 1}

-- DungeonMapsVanilla map ID and starting floor of each atlasID, by continent.
local DMV_MARKER_MAPS = {
	[1] = {
		{48}, {429, 5}, {429}, {429, 2}, {349}, {249}, {389},
		{129}, {47}, {509}, {531}, {43}, {209},
	},
	[2] = {
		{230}, {469}, {36}, {90}, {229}, {409}, {533, 5},
		{189, 3}, {189, 4}, {189}, {189, 2}, {289}, {33},
		{34}, {329}, {109}, {70}, {229, 4}, {309},
	},
}

local DMV_FLOOR_OVERRIDES = {
	[2] = {
		[4] = {[L["Workshop Entrance"]] = 3},
		[15] = {[L["Back Gate"]] = 2},
	},
}

-- ============================================================
-- World map layering (Magnify, ShaguTweaks, pfQuest)
-- ============================================================

local STRATA_RANK = {
	BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5,
	FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8,
}

local PFQUEST_PIN_LEVEL = 112
local sort = table.sort
local ScheduleMarkerLayer
local restoringLayer = false
local layerPending = false
local orderDirty = false
local pinState = {}
local pinOrder = {}

local function IsButtonInsideMap()
	local parent = WorldMapButton:GetParent()
	while parent do
		if parent == WorldMapDetailFrame then return true end
		parent = parent:GetParent()
	end
	return false
end

-- Magnify: keeps the player arrow above the markers.
local function RaisePlayerArrow(strata, level)
	local arrow = WorldMapPlayer
	if not arrow then return end
	if (STRATA_RANK[arrow:GetFrameStrata()] or 0) < (STRATA_RANK[strata] or 0) then
		arrow:SetFrameStrata(strata)
	end
	if arrow:GetFrameLevel() <= level then arrow:SetFrameLevel(level + 1) end
end

function MMM.GetMarkerLayer()
	local detail, button = WorldMapDetailFrame, WorldMapButton
	local strata = detail:GetFrameStrata()
	local level = math_max(detail:GetFrameLevel() + 3, button:GetFrameLevel() + 1)
	local pins = pfMap and pfMap.pins
	local inside = IsButtonInsideMap()
	if type(pins) ~= "table" then
		if inside then
			RaisePlayerArrow(strata, level)
			if not restoringLayer then ScheduleMarkerLayer() end
		end
		return strata, level
	end

	local pinStrata, lowestPin
	for i = 1, getn(pins) do
		local pin = pins[i]
		if pin:IsShown() then
			local pinLevel = pin:GetFrameLevel()
			if not lowestPin or pinLevel < lowestPin then lowestPin = pinLevel end
			pinStrata = pinStrata or pin:GetFrameStrata()
		end
	end
	pinStrata = pinStrata or button:GetFrameStrata()
	if pinStrata ~= strata and ((STRATA_RANK[pinStrata] or 0) >
		(STRATA_RANK[strata] or 0) or inside) then
		strata = pinStrata
		level = button:GetFrameLevel() + 1
	end
	level = math_min(level, PFQUEST_PIN_LEVEL - 1)
	if lowestPin and lowestPin <= level then level = lowestPin - 1 end
	level = math_max(level, button:GetFrameLevel() + 1)
	if strata == detail:GetFrameStrata() then
		level = math_max(level, detail:GetFrameLevel() + 1)
	end

	local rebase = inside and lowestPin and lowestPin <= level
	local baseLevel = math_max(PFQUEST_PIN_LEVEL, level + 1)
	for i = 1, getn(pins) do
		local pin = pins[i]
		if pin:IsShown() then
			if inside and (STRATA_RANK[pin:GetFrameStrata()] or 0) < (STRATA_RANK[strata] or 0) then
				pin:SetFrameStrata(strata)
			end
			local pinLevel = pin:GetFrameLevel()
			if rebase then
				local target = baseLevel + (pin.layer or 0)
				if pinLevel ~= target then pin:SetFrameLevel(target) end
			elseif pinLevel <= level then
				pin:SetFrameLevel(math_max(PFQUEST_PIN_LEVEL + (pin.layer or 0), level + 1))
			end
		end
	end
	if inside then
		RaisePlayerArrow(strata, level)
		if not restoringLayer then ScheduleMarkerLayer() end
	end
	return strata, level
end

local function IsMMMMarker(frame)
	return frame.texture and frame.highlight and frame.originalSize and frame.point
end

local function PinOrder(a, b)
	if a.rank ~= b.rank then return a.rank < b.rank end
	if a.layer ~= b.layer then return a.layer < b.layer end
	return a.index < b.index
end

local function RestoreMarkerLayer()
	layerPending = false
	if not WorldMapFrame:IsVisible() then return end
	restoringLayer = true
	local inside = IsButtonInsideMap()
	local detail, button = WorldMapDetailFrame, WorldMapButton
	local target, source = detail, button
	if inside then target, source = button, detail end
	local children = {source:GetChildren()}
	local dirty = orderDirty
	orderDirty = false
	for i = 1, getn(children) do
		local marker = children[i]
		if IsMMMMarker(marker) then
			-- Keep markers and quest pins in the same scroll-child branch.
			marker:SetParent(target)
			dirty = true
		end
	end

	MMM.ApplyMarkerLayer()
	local pins = pfMap and pfMap.pins
	if inside and type(pins) == "table" then
		local count = 0
		for i = 1, getn(pins) do
			local pin = pins[i]
			local state = pinState[i]
			if not state then state = {}; pinState[i] = state end
			local shown = pin:IsShown()
			local strata = pin:GetFrameStrata()
			local layer = pin.layer or 0
			if state.pin ~= pin or state.shown ~= shown or state.strata ~= strata
				or state.layer ~= layer then dirty = true end
			state.pin, state.shown, state.strata, state.layer = pin, shown, strata, layer
			state.rank, state.index = STRATA_RANK[strata] or 0, i
			if shown then
				count = count + 1
				pinOrder[count] = state
			end
		end
		for i = count + 1, getn(pinOrder) do pinOrder[i] = nil end
		if dirty then
			sort(pinOrder, PinOrder)
			-- Older scroll frames draw by attachment order, not frame level.
			for i = 1, count do
				local state = pinOrder[i]
				local pin = state.pin
				local parent, level = pin:GetParent(), pin:GetFrameLevel()
				if parent == button then
					pin:SetParent(detail)
					pin:SetParent(button)
					pin:SetFrameStrata(state.strata)
					pin:SetFrameLevel(level)
				end
			end
		end
	end
	local arrow = WorldMapPlayer
	if inside and dirty and arrow then
		local parent, strata, level = arrow:GetParent(), arrow:GetFrameStrata(), arrow:GetFrameLevel()
		arrow:SetParent(detail)
		arrow:SetParent(parent)
		arrow:SetFrameStrata(strata)
		arrow:SetFrameLevel(level)
	end
	restoringLayer = false
end

ScheduleMarkerLayer = function(forceOrder)
	if forceOrder == true then orderDirty = true end
	if layerPending or restoringLayer then return end
	layerPending = true
	C_Timer.After(0, RestoreMarkerLayer)
end

local function MapLayoutChanged()
	ScheduleMarkerLayer(true)
end

local pfQuestHooked = false
local function HookPfQuestPins()
	if pfQuestHooked or not (pfMap and type(pfMap.UpdateNodes) == "function") then return end
	pfQuestHooked = true
	hooksecurefunc(pfMap, "UpdateNodes", function()
		if IsButtonInsideMap() then ScheduleMarkerLayer() else MMM.ApplyMarkerLayer() end
	end)
	WorldMapFrame:HookScript("OnShow", MapLayoutChanged)
	if type(WorldMapFrame_Minimize) == "function" then
		hooksecurefunc("WorldMapFrame_Minimize", MapLayoutChanged)
	end
	if type(WorldMapFrame_Maximize) == "function" then
		hooksecurefunc("WorldMapFrame_Maximize", MapLayoutChanged)
	end
	MapLayoutChanged()
end

-- Keeps a panel above map overlays (e.g. exploration points) and blocks their tooltips.
function MMM.RaiseAboveMapOverlays(panel)
	panel:SetFrameStrata("FULLSCREEN_DIALOG")
	panel:EnableMouse(true)
end

-- Atlas has one page for all four dragons; AtlasLoot has one per dragon.
-- Returns the AtlasLoot page, the dragon's name and its Atlas-CFM boss ID.
local function GetRandomNightmareDragon()
	local d = NIGHTMARE_DRAGONS[math_random(1, getn(NIGHTMARE_DRAGONS))]
	local info = C_CreatureInfo.GetCreatureInfoByID(d[2])
	return d[1], info and info.name, d[3]
end

-- A fullscreen map would cover the Atlas window, so it is closed first.
local function IsWorldMapFullscreen()
	if BlackoutWorld and BlackoutWorld:IsVisible() then return true end
	return (WorldMapFrame:GetWidth()  / GetScreenWidth()  > 0.9 and
			WorldMapFrame:GetHeight() / GetScreenHeight() > 0.9)
end

local function CloseFullscreenWorldMap()
	if WorldMapFrame:IsVisible() and IsWorldMapFullscreen() then
		HideUIPanel(WorldMapFrame)
	end
end

-- ============================================================
-- Atlas and Atlas-CFM
-- ============================================================

-- Atlas-CFM map key of each atlasID, by continent.
local CFM_KALIMDOR_MAP = {
	[1]  = "BlackfathomDeeps",
	[2]  = "DireMaulEast",
	[3]  = "DireMaulNorth",
	[4]  = "DireMaulWest",
	[5]  = "Maraudon",
	[6]  = "OnyxiasLair",
	[7]  = "RagefireChasm",
	[8]  = "RazorfenDowns",
	[9]  = "RazorfenKraul",
	[10] = "TheRuinsofAhnQiraj",
	[11] = "TheTempleofAhnQiraj",
	[12] = "WailingCaverns",
	[13] = "ZulFarrak",
}
local CFM_EK_MAP = {
	[1]  = "BlackrockDepths",
	[2]  = "BlackwingLair",
	[3]  = "TheDeadmines",
	[4]  = "Gnomeregan",
	[5]  = "BlackrockSpireLower",
	[6]  = "MoltenCore",
	[7]  = "Naxxramas",
	[8]  = "ScarletMonasteryArmory",
	[9]  = "ScarletMonasteryCathedral",
	[10] = "ScarletMonasteryGraveyard",
	[11] = "ScarletMonasteryLibrary",
	[12] = "Scholomance",
	[13] = "ShadowfangKeep",
	[14] = "TheStockade",
	[15] = "Stratholme",
	[16] = "TheSunkenTemple",
	[17] = "Uldaman",
	[18] = "BlackrockSpireUpper",
	[19] = "ZulGurub",
}

local CFM_CONTINENT_ID_MAP = { CFM_KALIMDOR_MAP, CFM_EK_MAP }

local CFM_WORLD_BOSS_BOSS_ID = {
	[6109]	= "WBAzuregos",
	[12397]	= "WBLordKazzak",
}

local CFM_WORLD_BOSS_KEY = {
	[6109]	= "Azuregos",
	[12397]	= "LordKazzak",
}

local CFM_NIGHTMARE_KEY = "FourDragons"

-- Atlas-CFM replaces Atlas when both are installed.

local function IsCFMBackend()
	return (AtlasCFM ~= nil) and (AtlasFrame == nil or AtlasFrame == AtlasCFMFrame)
end

-- The same three things, from whichever Atlas is in use.
local function GetAtlasOptions()
	if IsCFMBackend() then return AtlasCFMOptions end
	return AtlasOptions
end
local function GetAtlasDropDowns()
	if IsCFMBackend() then return AtlasCFM and AtlasCFM.DropDowns end
	return ATLAS_DROPDOWNS
end
local function DoAtlasPopulateDropdowns()
	if IsCFMBackend() then
		if AtlasCFM and AtlasCFM.PopulateDropdowns then AtlasCFM.PopulateDropdowns() end
	else
		if Atlas_PopulateDropdowns then Atlas_PopulateDropdowns() end
	end
end

local function UpdateAtlasDropdowns()
	if IsCFMBackend() then
		if AtlasCFM.UpdateDropdownLabels then AtlasCFM.UpdateDropdownLabels() end
	else
		if AtlasFrameDropDownType_OnShow then AtlasFrameDropDownType_OnShow() end
		if AtlasFrameDropDown_OnShow then AtlasFrameDropDown_OnShow() end
	end
end

-- ============================================================
-- Atlas sort modes
-- ============================================================
-- atlasIDs are positions in Atlas' "sort by continent" lists. With another
-- sort mode active, Atlas is switched to continent sorting for the lookup
-- and back again afterwards.

-- The page opened last, so reopening Atlas returns to it.
local mmmZoneID
local mmmAtlasType
local mmmAtlasZone

-- Selects zoneID in the current Atlas lists. Returns false if it is not listed.

local function ParkAtlasOnZone(zoneID)
	if not zoneID then return false end
	local opts = GetAtlasOptions()
	if not opts then return false end
	local dropDowns = GetAtlasDropDowns()
	if not dropDowns then return false end
	for t, zones in pairs(dropDowns) do
		for z, id in pairs(zones) do
			if id == zoneID then
				opts.AtlasType = t
				opts.AtlasZone = z
				return true
			end
		end
	end
	return false
end

-- Runs callback with Atlas sorted by continent, then restores the user's
-- sort mode and keeps Atlas on the page the callback opened.
local function WithContinentSort(callback)
	local opts = GetAtlasOptions()
	if not opts then
		callback()
		return
	end

	local savedSortBy = opts.AtlasSortBy
	local needsSwitch = savedSortBy and savedSortBy ~= 1

	if needsSwitch then
		local savedType = opts.AtlasType
		local savedZone = opts.AtlasZone

		opts.AtlasSortBy = 1
		DoAtlasPopulateDropdowns()

		callback()

		local dropDowns = GetAtlasDropDowns()
		local openedZoneID = dropDowns and dropDowns[opts.AtlasType]
						and dropDowns[opts.AtlasType][opts.AtlasZone]

		opts.AtlasSortBy = savedSortBy
		DoAtlasPopulateDropdowns()

		if not ParkAtlasOnZone(openedZoneID) then
			opts.AtlasType = savedType
			opts.AtlasZone = savedZone
		end
	else
		callback()
	end
end

local function CFM_FindDropDownIndices(zoneKey)
	if not (AtlasCFM and AtlasCFM.DropDowns) then return nil, nil end
	for t, zones in pairs(AtlasCFM.DropDowns) do
		for z, id in pairs(zones) do
			if id == zoneKey then
				return t, z
			end
		end
	end
	return nil, nil
end

-- Opens an Atlas-CFM map without its loot panel. Returns false if unknown.
local function CFM_OpenMap(zoneKey)
	local t, z = CFM_FindDropDownIndices(zoneKey)
	if not t then return false end
	local opts = AtlasCFMOptions
	local savedAutoSelect = opts.AtlasAutoSelect
	opts.AtlasAutoSelect = false
	AtlasCFM.SkipRestore = true
	opts.AtlasType = t
	opts.AtlasZone = z
	AtlasCFM.Refresh()
	-- The world map uses the FULLSCREEN layer, so Atlas-CFM goes one above it to stay on top.
	AtlasCFMFrame:SetFrameStrata("FULLSCREEN_DIALOG")
	local backdrop = AtlasCFMFrame.backdrop
	if backdrop then
		backdrop:SetFrameStrata("FULLSCREEN_DIALOG")
		backdrop:SetFrameLevel(math_max(AtlasCFMFrame:GetFrameLevel() - 1, 0))
	end
	AtlasCFMFrame:Show()
	UpdateAtlasDropdowns()
	if AtlasCFMLootItemsFrame then
		AtlasCFMLootItemsFrame.StoredElement = nil
		AtlasCFMLootItemsFrame.StoredMenu	 = nil
		AtlasCFMLootItemsFrame.activeElement = nil
		AtlasCFMLootItemsFrame:Hide()
		if AtlasCFM.LootBrowserUI and AtlasCFM.LootBrowserUI.ScrollBarUpdate then
			AtlasCFM.LootBrowserUI.ScrollBarUpdate()
		end
	end
	opts.AtlasAutoSelect = savedAutoSelect
	mmmZoneID = zoneKey
	return true
end

-- Makes the Atlas toggle (button, key binding) reopen the page a marker
-- opened, and forgets that page once the user picks another one.
local atlasToggleHooked = false
local function HookAtlasToggle()
	if atlasToggleHooked then return end

	if IsCFMBackend() then
		if not (AtlasCFM and AtlasCFM.Refresh and AtlasCFM.ToggleAtlas) then return end
		atlasToggleHooked = true

		hooksecurefunc(AtlasCFM, "Refresh", function()
			if mmmZoneID and AtlasCFMOptions and AtlasCFM.DropDowns then
				local currentKey = AtlasCFM.DropDowns[AtlasCFMOptions.AtlasType]
								and AtlasCFM.DropDowns[AtlasCFMOptions.AtlasType][AtlasCFMOptions.AtlasZone]
				if currentKey ~= mmmZoneID then
					mmmZoneID = nil
				end
			end
		end)

		local original_Toggle = AtlasCFM.ToggleAtlas
		AtlasCFM.ToggleAtlas = function()
			local frame = AtlasCFMFrame
			local willShow = frame and not frame:IsVisible()
			if willShow and mmmZoneID then
				CFM_OpenMap(mmmZoneID)
			else
				original_Toggle()
			end
		end
		if Atlas_Toggle == original_Toggle then
			Atlas_Toggle = AtlasCFM.ToggleAtlas
		end
	else
		atlasToggleHooked = true
		if not Atlas_Toggle then return end
		local original_Atlas_Toggle = Atlas_Toggle
		Atlas_Toggle = function()
			local willShow = not AtlasFrame:IsVisible()
			if willShow
				and mmmAtlasType
				and AtlasOptions
				and AtlasOptions.AtlasSortBy ~= 1
			then
				local savedType = mmmAtlasType
				local savedZone = mmmAtlasZone
				WithContinentSort(function()
					AtlasOptions.AtlasType = savedType
					AtlasOptions.AtlasZone = savedZone
					original_Atlas_Toggle()
				end)
				UpdateAtlasDropdowns()
			else
				original_Atlas_Toggle()
			end
		end

		local function ClearAtlasSelection()
			mmmZoneID	 = nil
			mmmAtlasType = nil
			mmmAtlasZone = nil
		end
		if AtlasFrameDropDownType_OnClick then
			hooksecurefunc("AtlasFrameDropDownType_OnClick", ClearAtlasSelection)
		end
		if AtlasFrameDropDown_OnClick then
			hooksecurefunc("AtlasFrameDropDown_OnClick", ClearAtlasSelection)
		end
	end
end

-- The map's zone name draws above every window, so hide it while an Atlas window is open.
-- The marker name moves to the map's own layer, so the Atlas window covers it.
local atlasWindows = {}
local atlasWindowOpen = false

local function UpdateMarkerNameLayer()
	local label = MMMMarkerLabelFrame
	if not label then return end
	local strata = atlasWindowOpen and WorldMapFrame:GetFrameStrata() or "TOOLTIP"
	if label:GetFrameStrata() ~= strata then
		label:SetFrameStrata(strata)
		label:SetFrameLevel(WorldMapFrame:GetFrameLevel() + 20)
	end
end

local function UpdateMapAreaName()
	atlasWindowOpen = false
	for i = 1, getn(atlasWindows) do
		if atlasWindows[i]:IsShown() then
			atlasWindowOpen = true
			break
		end
	end
	UpdateMarkerNameLayer()
	local label = WorldMapFrameAreaLabel
	local area = label and label:GetParent()
	if not area or area == WorldMapFrame then return end
	if atlasWindowOpen then area:Hide() else area:Show() end
end

local function HookAtlasWindow(frame)
	if not frame then return end
	for i = 1, getn(atlasWindows) do
		if atlasWindows[i] == frame then return end
	end
	if getn(atlasWindows) == 0 then hooksecurefunc(MMM, "ShowMarkerInfo", UpdateMarkerNameLayer) end
	atlasWindows[getn(atlasWindows) + 1] = frame
	frame:HookScript("OnShow", UpdateMapAreaName)
	frame:HookScript("OnHide", UpdateMapAreaName)
	UpdateMapAreaName()
end

-- Atlas-CFM loads its main part only when first used, so load it on demand.
local function LoadCFMCore()
	if AtlasCFM.LoadCore and not AtlasCFM.LoadCore() then return false end
	if not (AtlasCFM.Refresh and AtlasCFMFrame and AtlasCFMOptions) then return false end
	HookAtlasToggle()
	HookAtlasWindow(AtlasCFMFrame)
	return true
end

-- Shows a world boss in Atlas with its loot. target: marker or menu entry.
function MMM.OpenWorldBoss(target)
	local bossName = target.name
	local bossKey  = target.creatureID

	if IsCFMBackend() then
		if not LoadCFMCore() then return end
		local zoneKey, cfmBossID, _
		if target.isEmeraldDragon then
			zoneKey = CFM_NIGHTMARE_KEY
			_, _, cfmBossID = GetRandomNightmareDragon()
		else
			zoneKey   = CFM_WORLD_BOSS_KEY[bossKey]
			cfmBossID = CFM_WORLD_BOSS_BOSS_ID[bossKey]
		end
		if not zoneKey then
			return
		end
		PlaySoundFile(SOUND_CLICK)
		CloseFullscreenWorldMap()
		if not CFM_OpenMap(zoneKey) then
			return
		end
		-- Select the boss in the list and show its loot.
		if cfmBossID and AtlasCFM.ScrollList then
			local zoneID = AtlasCFM.DropDowns
					   and AtlasCFM.DropDowns[AtlasCFMOptions.AtlasType]
					   and AtlasCFM.DropDowns[AtlasCFMOptions.AtlasType][AtlasCFMOptions.AtlasZone]
			for i = 1, getn(AtlasCFM.ScrollList) do
				local entry = AtlasCFM.ScrollList[i]
				if entry and entry.id == cfmBossID then
					local lootTable = AtlasCFM.DataResolver.GetLootByElemName(entry.name, zoneID)
					if lootTable then
						AtlasCFMLootItemsFrame.StoredElement = entry.name
						AtlasCFMLootItemsFrame.StoredMenu	 = zoneID
						AtlasCFMLootItemsFrame.activeElement = i
						AtlasCFMLootItemsFrame:Show()
						AtlasCFM.LootBrowserUI.ShowScrollBarLoading()
						AtlasCFM.LootCache.CacheAllItems(lootTable, function()
							AtlasCFM.LootBrowserUI.HideScrollBarLoading()
							AtlasCFM.LootBrowserUI.ScrollBarLootUpdate()
						end)
						AtlasCFM.LootBrowserUI.ScrollBarUpdate()
					end
					break
				end
			end
		end
	else
		if not AtlasLoot_ShowBossLoot or not AtlasFrame or not AtlasOptions or not Atlas_Refresh then
			return
		end
		local dataID	  = WORLD_BOSS_MAP[bossKey]
		local atlasIndex  = ATLAS_OUTDOOR_INDEX[bossKey]
		local displayName = bossName
		if target.isEmeraldDragon then
			local dragonName
			dataID, dragonName = GetRandomNightmareDragon()
			displayName = dragonName or bossName
			atlasIndex = 2
		end
		if not (dataID and atlasIndex) then
			return
		end
		PlaySoundFile(SOUND_CLICK)
		CloseFullscreenWorldMap()
		WithContinentSort(function()
			AtlasOptions.AtlasType = 3
			AtlasOptions.AtlasZone = atlasIndex
			local savedAutoSelect = AtlasOptions.AtlasAutoSelect
			AtlasOptions.AtlasAutoSelect = false
			Atlas_Refresh()
			AtlasFrame:SetFrameStrata("FULLSCREEN_DIALOG")
			AtlasFrame:Show()
			AtlasOptions.AtlasAutoSelect = savedAutoSelect
			mmmAtlasType = 3
			mmmAtlasZone = atlasIndex
			mmmZoneID = ATLAS_DROPDOWNS[3] and ATLAS_DROPDOWNS[3][atlasIndex]
		end)
		UpdateAtlasDropdowns()
		-- AtlasLoot needs the Atlas page to be drawn first.
		C_Timer.After(0.1, function()
			pcall(AtlasLoot_ShowBossLoot, dataID, displayName, AtlasFrame)
		end)
	end
end

-- Shows a dungeon in DungeonMapsVanilla. target: marker or menu entry.
-- Returns false if DungeonMapsVanilla is missing or has no map for it.
function MMM.OpenDungeonMap(target)
	local maps = DMV_MARKER_MAPS[target.continent]
	local map = maps and target.atlasID and maps[target.atlasID]
	local entry = map and DMV_DungeonByMapID and DMV_DungeonByMapID[map[1]]
	if not entry or type(DMV_SyncInstanceDropdowns) ~= "function"
		or type(UIDropDownMenu_AddButton) ~= "function"
		or type(DMV_LevelDropDown_SetFloor) ~= "function" then
		return false
	end

	local selectMap
	local addButton = UIDropDownMenu_AddButton
	-- Use DMV's own selection action so its preview state stays in sync.
	UIDropDownMenu_AddButton = function(info, level)
		if info.text == entry[2] and type(info.func) == "function" then
			selectMap = info.func
		end
		return addButton(info, level)
	end
	local ok = pcall(DMV_SyncInstanceDropdowns, map[1])
	UIDropDownMenu_AddButton = addButton
	if not ok or not selectMap then return false end

	local floor = map[2]
	local overrides = DMV_FLOOR_OVERRIDES[target.continent]
	local floors = overrides and overrides[target.atlasID]
	if floors then floor = floors[target.comment] or floor end

	selectMap()
	if floor then DMV_LevelDropDown_SetFloor(floor) end
	PlaySoundFile(SOUND_CLICK)
	return true
end

-- Opens the Atlas page of a dungeon or raid. target: marker or menu entry.
function MMM.OpenAtlas(target)
	local atlasID = target.atlasID
	if not atlasID then return end

	if IsCFMBackend() then
		if not LoadCFMCore() then return end
		PlaySoundFile(SOUND_CLICK)
		CloseFullscreenWorldMap()
		local continentMap = CFM_CONTINENT_ID_MAP[target.continent]
		local zoneKey = continentMap and continentMap[atlasID]
		if not zoneKey then
			return
		end
		CFM_OpenMap(zoneKey)
	else
		local atlasType = ATLAS_CONTINENT_MAP[target.continent]
		if not (AtlasFrame and AtlasOptions and Atlas_Refresh and atlasType) then return end
		PlaySoundFile(SOUND_CLICK)
		CloseFullscreenWorldMap()
		WithContinentSort(function()
			AtlasOptions.AtlasType = atlasType
			AtlasOptions.AtlasZone = atlasID
			local savedAutoSelect = AtlasOptions.AtlasAutoSelect
			AtlasOptions.AtlasAutoSelect = false
			Atlas_Refresh()
			AtlasFrame:SetFrameStrata("FULLSCREEN_DIALOG")
			AtlasFrame:Show()
			AtlasOptions.AtlasAutoSelect = savedAutoSelect
			mmmAtlasType = atlasType
			mmmAtlasZone = atlasID
			mmmZoneID = ATLAS_DROPDOWNS[atlasType] and ATLAS_DROPDOWNS[atlasType][atlasID]
		end)
		UpdateAtlasDropdowns()
		if AtlasQuestFrame then AtlasQuestFrame:Show() end
	end
end

-- ============================================================
-- Atlas priming
-- ============================================================

-- Atlas only builds its lists on first use. Refresh it once, hidden, so the
-- first marker click opens the right page.
local function PrimeAtlasSilently()
	if IsCFMBackend() then return end
	if not Atlas_Refresh or not AtlasOptions then return end
	WithContinentSort(function()
		AtlasOptions.AtlasType = 1
		AtlasOptions.AtlasZone = 7
		Atlas_Refresh()
	end)
end

function MMM.ScheduleAtlasPriming()
	C_Timer.After(0.5, function()
		PrimeAtlasSilently()
		HookAtlasToggle()
		if not IsCFMBackend() then HookAtlasWindow(AtlasFrame) end
	end)
end


-- ============================================================
-- Dropdown placement (pfQuest, pfUI, Cartographer, ShaguTweaks)
-- ============================================================

-- Set by MMM.ResolveCompatState once every addon and its settings are loaded.
local isPfUI
local pfDrop			-- pfQuest's map dropdown
local pfLevelDrop		-- pfQuest's level dropdown, below it
local isShaguMap		-- ShaguTweaks windowed world map
local isPfUIMapOn		-- pfUI world map module
local isCartographer

-- Dropdown offset from the map's top right corner under Cartographer.
local CART_OFFSET_X = 0
local CART_OFFSET_Y = -10

local MMM_FRAMES = {"MMMFilterDropdown", "MMMFindDropdown", "MMMFindPanel", "MMMMarkerLabelFrame", "MMMMarkerMenu"}

-- Cartographer's map transparency also fades the addon's frames; undo that.
local cartAlphaHooked = false
local function RestoreMMMAlpha()
	for i = 1, getn(MMM_FRAMES) do
		local f = getglobal(MMM_FRAMES[i])
		if f then f:SetAlpha(1) end
	end
	MMM.RestorePinAlpha()
end
local function HookCartographerAlpha()
	if cartAlphaHooked then return end
	if not Cartographer_LookNFeel then return end
	cartAlphaHooked = true
	if Cartographer_LookNFeel.SetAlpha then
		hooksecurefunc(Cartographer_LookNFeel, "SetAlpha", RestoreMMMAlpha)
	end
	if Cartographer_LookNFeel.SetOverlayAlpha then
		hooksecurefunc(Cartographer_LookNFeel, "SetOverlayAlpha", RestoreMMMAlpha)
	end
end

-- Works out which map addons are active. Called once every addon is loaded
-- and again on entering the world.
function MMM.ResolveCompatState()
	isPfUI		   = IsAddOnLoaded("pfUI")
	pfDrop		   = getglobal("pfQuestMapDropdown")
	pfLevelDrop	   = pfDrop and getglobal("pfQuestMapLevelDropdown")
	local stKey	   = ShaguTweaks and ShaguTweaks.T and ShaguTweaks.T["WorldMap Window"]
	isShaguMap	   = stKey and ShaguTweaks_config and ShaguTweaks_config[stKey] == 1
	isPfUIMapOn	   = isPfUI and not (pfUI_config and pfUI_config["disabled"] and pfUI_config["disabled"]["map"] == "1")
	isCartographer = (not pfDrop) and (Cartographer ~= nil)
	if isCartographer then HookCartographerAlpha() end
	HookPfQuestPins()
end

local function UnparentZoomedDropdown(dropdown)
	if not dropdown or dropdown:GetParent() == WorldMapFrame then return end
	local strata, level = dropdown:GetFrameStrata(), dropdown:GetFrameLevel()
	dropdown:SetParent(WorldMapFrame)
	dropdown:SetFrameStrata(strata)
	dropdown:SetFrameLevel(level)
end

-- Places the two dropdowns where the active map addons leave room for them.
function MMM.PositionDropdowns()
	if not MMMFilterDropdown then return end
	local viewport = WorldMapButton.zoomViewport
	if ShaguTweaks and viewport and pfDrop then
		-- Keep quest controls outside Magnify's zoomed map.
		UnparentZoomedDropdown(pfDrop)
		UnparentZoomedDropdown(pfLevelDrop)
		pfDrop:ClearAllPoints()
		pfDrop:SetPoint("TOPRIGHT", viewport, "TOPRIGHT", 0, -10)
	end
	MMMFilterDropdown:ClearAllPoints()
	if pfLevelDrop then
		MMMFilterDropdown:SetPoint("TOPRIGHT", pfLevelDrop, "BOTTOMRIGHT")
	elseif pfDrop then
		MMMFilterDropdown:SetPoint("TOPRIGHT", pfDrop, "BOTTOMRIGHT", 0, 0)
	elseif isCartographer then
		MMMFilterDropdown:SetPoint("TOPRIGHT", WorldMapDetailFrame, "TOPRIGHT", CART_OFFSET_X, CART_OFFSET_Y)
	elseif isShaguMap then
		-- ShaguTweaks resizes the map window, so follow the map itself.
		MMMFilterDropdown:SetPoint("TOPRIGHT", WorldMapButton.zoomViewport or WorldMapDetailFrame,
			"TOPRIGHT", CART_OFFSET_X, CART_OFFSET_Y)
	elseif isPfUIMapOn then
		MMMFilterDropdown:SetPoint("TOPRIGHT", WorldMapFrame, "TOPRIGHT", -8, -56)
	else
		MMMFilterDropdown:SetPoint("TOPRIGHT", WorldMapFrame, "TOPRIGHT", -183, -79)
	end
	MMMFindDropdown:ClearAllPoints()
	MMMFindDropdown:SetPoint("TOPRIGHT", MMMFilterDropdown, "BOTTOMRIGHT", 0, 0)
end

-- Cartographer shows the zone name in white; the marker label follows it.
-- Returns r, g, b, or nil to keep the map's own colour.
function MMM.GetLabelColorOverride()
	if isCartographer then return 1, 1, 1 end
end

-- pfUI and ShaguTweaks move the world map on login; place the dropdowns after them.
function MMM.DeferDropdownPosition()
	if ShaguTweaks or (isPfUIMapOn and not pfDrop) then
		C_Timer.After(0, function()
			-- ShaguTweaks only marks its map window as active after this event.
			if ShaguTweaks and ShaguTweaks.WorldMapWindowActive then isShaguMap = true end
			MMM.PositionDropdowns()
		end)
	end
end

-- ============================================================
-- pfUI skin
-- ============================================================

-- Gives the dropdowns and the Find Marker panel pfUI's look.
function MMM.ApplyPfUISkin(filterDropdown, findDropdown, findPanel, typeCount)
	local api = isPfUI and pfUI and pfUI.api
	if not (api and api.SkinDropDown) then return end
	api.SkinDropDown(filterDropdown)
	api.SkinDropDown(findDropdown)
	if api.CreateBackdrop then
		api.CreateBackdrop(findPanel)
		findPanel:Hide()
	end
	if api.SkinButton then
		api.SkinButton(getglobal("MMMFind_Kalimdor"))
		api.SkinButton(getglobal("MMMFind_EK"))
		for i = 1, typeCount do
			api.SkinButton(getglobal("MMMFind_Type" .. i))
		end
	end
end

-- Gives the marker menu pfUI's look.
function MMM.ApplyPfUIMenuSkin(menu)
	local api = isPfUI and pfUI and pfUI.api
	if api and api.CreateBackdrop then api.CreateBackdrop(menu) end
end
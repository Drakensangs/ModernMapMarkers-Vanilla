-- ModernMapMarkers.lua
-- Core: marker index, pin pool, drawing and events.
-- Text lives in Localization\, marker entries in MarkerData.lua, code for other
-- addons in MMM_Compat.lua and the menus, label and options in ModernMapMarkers_UI.lua.

local L = MMM.L

-- ============================================================
-- Constants
-- ============================================================

local HOVER_SIZE_MULTIPLIER	  = 1.15
local HOVER_ALPHA			  = 0.5
local FIND_SIZE_MULTIPLIER	  = 1.4
local FIND_HIGHLIGHT_ALPHA	  = 0.9
local FIND_HIGHLIGHT_DURATION = 3.5
local SMALL_MARKER_RATIO	  = 0.75  -- transport icons, relative to the Marker Size option
local UPDATE_THROTTLE		  = 0.1

-- Marker Size option. Minimum and maximum are placeholders.
local MARKER_SIZE_MIN	  = 24
local MARKER_SIZE_MAX	  = 48
local MARKER_SIZE_DEFAULT = 32

-- Selection excludes the empty margins; hover and find effects stay visual.
local PIN_BOUNDS = {
	dungeon = {44 / 64, 44 / 64},
	raid = {44 / 64, 44 / 64},
	worldboss = {40 / 64, 40 / 64},
	boat = {44 / 64, 1},
	zepp = {40 / 64, 60 / 64},
	tram = {40 / 64, 48 / 64},
	portal = {1, 1},
}

local SOUND_MAP_PING = "Sound\\Interface\\MapPing.wav"

local TEXTURES = {
	dungeon   = "Interface\\Addons\\ModernMapMarkers\\Textures\\dungeon.tga",
	raid	  = "Interface\\Addons\\ModernMapMarkers\\Textures\\raid.tga",
	worldboss = "Interface\\Addons\\ModernMapMarkers\\Textures\\worldboss.tga",
	zepp	  = "Interface\\Addons\\ModernMapMarkers\\Textures\\zepp.tga",
	boat	  = "Interface\\Addons\\ModernMapMarkers\\Textures\\boat.tga",
	tram	  = "Interface\\Addons\\ModernMapMarkers\\Textures\\tram.tga",
	portal	  = "Interface\\Addons\\ModernMapMarkers\\Textures\\portal.tga",
}

-- Saved setting that shows or hides each marker type.
local FILTER_KEY = {
	dungeon   = "showDungeons",
	raid	  = "showRaids",
	worldboss = "showWorldBosses",
	boat	  = "showBoats",
	zepp	  = "showZeppelins",
	tram	  = "showTrams",
	portal	  = "showPortals",
}

-- Name patterns for transports with one and with two destinations.
local TRANSPORT_FORMAT = {
	boat   = "Boat to %s",
	zepp   = "Zeppelin to %s",
	tram   = "Tram to %s",
	portal = "Portal to %s",
}
local DUAL_FORMAT = {
	boat   = "Boats to %s & %s",
	zepp   = "Zeppelins to %s & %s",
	tram   = "Tram to %s & %s",
	portal = "Portal to %s & %s",
}

-- ============================================================
-- Cached globals
-- ============================================================

local pairs		  = pairs
local type		  = type
local pcall		  = pcall
local format	  = string.format
local strfind	  = string.find
local strsub	  = string.sub
local math_sin	  = math.sin
local getn		  = table.getn
local tinsert	  = table.insert
local GetTime	  = GetTime
local GetCreatureInfoByID	 = C_CreatureInfo.GetCreatureInfoByID

-- ============================================================
-- State
-- ============================================================

local db								-- ModernMapMarkersDB
local pointsByMapID			= {}		-- map ID -> list of resolved markers
local mapAreaIDs			= {}		-- map texture folder -> area ID
local areaIDByContinentZone	= {}		-- [continent][zone index] -> area ID
local zoomTargetByAreaID	= {}		-- area ID -> {continent, zone index}
local continentMapID		= {}		-- continent index -> continent map ID
local continentByMapID		= {}		-- continent map ID -> continent index
local trackedCreatureIDs	= {}		-- NPC IDs whose names the markers need
local warnedEntries			= {}		-- invalid MarkerData entries already reported
local markerPool			= {}
local markerPoolCount		= 0
local activeMarkers			= {}
local activeMarkersCount	= 0
local lastMapID				= 0
local lastUpdateTime		= 0
local updateEnabled			= false
local creatureUpdatePending	= false
local flatDataCache
local pendingTransport
local redrawTimer
local UpdateMarkers
local frame					= CreateFrame("Frame")

local function CancelMarkerUpdate()
	if redrawTimer then
		redrawTimer:Cancel()
		redrawTimer = nil
	end
end

local function QueueMarkerUpdate(delay)
	if redrawTimer then return end
	redrawTimer = C_Timer.NewTimer(delay, function()
		redrawTimer = nil
		UpdateMarkers()
	end)
end

-- ============================================================
-- Shared with the other files
-- ============================================================

MMM.MARKER_SIZE_MIN = MARKER_SIZE_MIN
MMM.MARKER_SIZE_MAX = MARKER_SIZE_MAX

-- Makes the next update redraw even if the map has not changed.
function MMM.ForceRedraw()
	lastMapID = 0
end

function MMM.SetUpdateEnabled(state)
	if state and not updateEnabled then
		frame:RegisterEvent("WORLD_MAP_UPDATE")
		updateEnabled = true
	elseif not state and updateEnabled then
		frame:UnregisterEvent("WORLD_MAP_UPDATE")
		updateEnabled = false
		CancelMarkerUpdate()
	end
end

function MMM.IsTransport(kind)
	return TRANSPORT_FORMAT[kind] ~= nil
end

-- ============================================================
-- Map lookup
-- ============================================================

-- Name of a map ID: an area, or a continent (negative ID).
local function GetAreaInfo(id)
	if type(id) ~= "number" then return nil end
	if id > 0 then return C_Map.GetAreaInfo(id) end
	local info = C_Map.GetMapInfo(id)
	return info and info.name or nil
end

-- Links the game's continent and zone indexes to ClassicAPI map IDs.
local function BuildZoneLookupTables()
	mapAreaIDs = C_Map.GetMapAreaIDs()

	local continentNames = {GetMapContinents()}
	local continents = C_Map.GetMapChildrenInfo(C_Map.GetFallbackWorldMapID())
	for i = 1, getn(continents) do
		local continent = continents[i]
		local continentID = i
		for j = 1, getn(continentNames) do
			if continentNames[j] == continent.name then
				continentID = j
				break
			end
		end
		continentMapID[continentID] = continent.mapID
		continentByMapID[continent.mapID] = continentID

		local byName = {}
		local children = C_Map.GetMapChildrenInfo(continent.mapID)
		for j = 1, getn(children) do
			byName[children[j].name] = children[j].mapID
		end

		local byZone = {}
		areaIDByContinentZone[continentID] = byZone
		local zones = {GetMapZones(continentID)}
		for zoneIndex = 1, getn(zones) do
			local areaID = byName[zones[zoneIndex]]
			byZone[zoneIndex] = areaID
			if areaID then
				zoomTargetByAreaID[areaID] = {continentID, zoneIndex}
			end
		end
	end
end

-- Returns the ID of the map on screen: an area ID for a zone, a negative
-- continent ID for a continent, nil for the world map.
local function GetViewedMapID()
	local continentID = GetCurrentMapContinent()
	local zoneIndex = GetCurrentMapZone()
	if zoneIndex == 0 then return continentMapID[continentID] end
	local byZone = areaIDByContinentZone[continentID]
	return byZone and byZone[zoneIndex] or mapAreaIDs[GetMapInfo()]
end

MMM.GetViewedMapID = GetViewedMapID

function MMM.ZoomToMap(mapID)
	local target = zoomTargetByAreaID[mapID]
	if target then
		SetMapZoom(target[1], target[2])
		return true
	end
	local continentID = continentByMapID[mapID]
	if continentID then
		SetMapZoom(continentID)
		return true
	end
	return false
end

function MMM.GetContinentName(continentID)
	return GetAreaInfo(continentMapID[continentID])
end

-- ============================================================
-- Marker index
-- ============================================================

-- Text from MarkerData: a number is an area ID, a string is translated.
local function LocalText(source)
	if type(source) == "number" then return GetAreaInfo(source) end
	if type(source) == "string" then return L[source] end
	return nil
end

-- Adds text to a name. A translation holding "%s" places the name itself.
local function ApplyInline(name, text, before)
	local first, last = strfind(text, "%s", 1, true)
	if first then
		return strsub(text, 1, first - 1) .. name .. strsub(text, last + 1)
	end
	if before then return text .. name end
	return name .. text
end

-- Resolves the name value of a MarkerData entry.
-- plain: skip the transport prefix (menu titles and menu entries).
-- Returns name, comment, creatureID, isEmeraldDragon; nil if an ID is unknown.
local function ResolveName(name, kind, plain)
	local source, inline, inlineBefore, comment = name
	if type(name) == "table" then
		source = name[1]
		local mode = name[3]
		if mode == "inline" or mode == "before" or mode == true then
			inline, inlineBefore, comment = name[2], (mode == "before"), name[4]
		else
			comment = name[2]
		end
	end

	local base, creatureID, isEmeraldDragon
	if type(source) == "table" then
		base, isEmeraldDragon = L["Emerald Dragon"], true
	elseif type(source) ~= "number" then
		return nil
	elseif kind == "worldboss" and not plain then
		local info = GetCreatureInfoByID(source)
		base, creatureID = info and info.name, source
	else
		base = GetAreaInfo(source)
		if base and not plain and TRANSPORT_FORMAT[kind] then
			base = format(L[TRANSPORT_FORMAT[kind]], base)
		end
	end
	if not base then return nil end

	if inline ~= nil then
		local text = LocalText(inline)
		if not text then return nil end
		base = ApplyInline(base, text, inlineBefore)
	end
	if comment ~= nil then
		comment = LocalText(comment)
		if not comment then return nil end
	end
	return base, comment, creatureID, isEmeraldDragon
end

local function ClickHint(action, text)
	return "|cFFFFD700" .. L[action] .. "|r " .. text
end

-- Remembers the NPC IDs a world boss name needs, so they can be requested.
local function TrackCreatures(name, kind)
	if kind ~= "worldboss" then return end
	local source = type(name) == "table" and name[1] or name
	if type(source) == "table" then
		for i = 1, getn(source) do
			trackedCreatureIDs[source[i]] = true
		end
	elseif type(source) == "number" then
		trackedCreatureIDs[source] = true
	end
end

-- Builds the entries of a marker menu. Unknown entries are left out.
-- Entry: {name, type, info, atlasID, destination}; type and info fall back
-- to the marker's own.
local function ResolveMenu(list, kind, info, continent)
	local menu = {}
	for i = 1, getn(list) do
		local e = list[i]
		local entryKind = e[2] or kind
		if TEXTURES[entryKind] then
			TrackCreatures(e[1], entryKind)
			local isTransport = TRANSPORT_FORMAT[entryKind] ~= nil
			local name, comment, creatureID, isEmeraldDragon = ResolveName(e[1], entryKind, isTransport)
			if name then
				local entry = {
					name			= name,
					comment			= comment,
					kind			= entryKind,
					info			= e[3] or info,
					continent		= continent,
					creatureID		= creatureID,
					isEmeraldDragon	= isEmeraldDragon,
				}
				if isTransport then
					entry.dest = e[5] or (type(e[1]) == "number" and e[1]) or nil
					entry.route = e[6]
				else
					entry.atlasID = e[4]
				end
				tinsert(menu, entry)
			end
		end
	end
	if getn(menu) > 0 then return menu end
	return nil
end

-- Turns one MarkerData entry into the record the pins use, or nil to skip it.
local function ResolvePoint(p, continent)
	local kind = p[5]
	if type(p[1]) ~= "number" or type(p[2]) ~= "number" or type(p[3]) ~= "number"
		or not TEXTURES[kind] then
		error("invalid entry")
	end

	local extra = p[8]
	local isTransport = TRANSPORT_FORMAT[kind] ~= nil
	local point = {
		x		  = p[2],
		y		  = p[3],
		kind	  = kind,
		info	  = p[6],
		atlasID   = p[7],
		continent = continent,
		route	  = p[9],
	}

	local name, comment
	if type(extra) == "table" and type(extra[1]) == "table" then
		-- Menu marker: the name is always an area.
		name, comment = ResolveName(p[4], kind, true)
		point.menu = name and ResolveMenu(extra, kind, p[6], continent)
		if not point.menu then return nil end
		point.hint = ClickHint("Click:", L["Show the list"])
	elseif isTransport and type(extra) == "table" and type(p[4]) == "table" then
		-- Transport with two destinations.
		local left, right = GetAreaInfo(p[4][1]), GetAreaInfo(p[4][2])
		if not left or not right then return nil end
		name = format(L[DUAL_FORMAT[kind]], left, right)
		point.dest = {extra[1], extra[2]}
		point.hint = ClickHint("Left-click:", left) .. "   " .. ClickHint("Right-click:", right)
	else
		TrackCreatures(p[4], kind)
		name, comment, point.creatureID, point.isEmeraldDragon = ResolveName(p[4], kind)
		if type(extra) == "table" then
			point.dest = {extra[1], extra[2]}
		elseif type(extra) == "number" then
			point.dest = extra
		end
	end
	if not name then return nil end

	point.name	  = name
	point.comment = comment
	-- key: full text, used to find this marker again. label: text shown on hover.
	point.key = comment and (name .. "\n|cFF808080(" .. comment .. ")|r") or name
	point.label = (extra == "dropdown") and name or point.key
	return point
end

local function BuildPointIndex()
	pointsByMapID = {}
	flatDataCache = nil
	for continent, entries in pairs(MMM_MarkerData) do
		for i = 1, (type(entries) == "table" and getn(entries) or 0) do
			local entry = entries[i]
			local ok, point = pcall(ResolvePoint, entry, continent)
			if not ok then
				-- A broken entry must not take the other markers down with it.
				local id = tostring(continent) .. ":" .. i
				if not warnedEntries[id] then
					warnedEntries[id] = true
					DEFAULT_CHAT_FRAME:AddMessage("|cFFFF0000ModernMapMarkers: " .. format(
						L["Skipped an invalid entry in MarkerData.lua: [%d], line %d of that list."],
						tonumber(continent) or 0, i) .. "|r")
				end
			elseif point then
				local mapID = entry[1]
				local bucket = pointsByMapID[mapID]
				if not bucket then
					bucket = {}
					pointsByMapID[mapID] = bucket
				end
				tinsert(bucket, point)
			end
		end
	end
end

-- Asks the server for boss names the client has not seen yet.
local function WarmCreatureCache()
	for creatureID in pairs(trackedCreatureIDs) do
		if not GetCreatureInfoByID(creatureID) then
			C_CreatureInfo.RequestLoadCreatureByID(creatureID)
		end
	end
end

-- Returns the dungeon, raid and world boss markers on zone maps, for the
-- Find Marker panel.
function MMM.GetFlatData()
	if flatDataCache then return flatDataCache end
	local result = {}
	for areaID, points in pairs(pointsByMapID) do
		local target = zoomTargetByAreaID[areaID]
		if target then
			for i = 1, getn(points) do
				local point = points[i]
				if not TRANSPORT_FORMAT[point.kind] then
					tinsert(result, {
						continent	= target[1],
						zone		= areaID,
						name		= point.name,
						comment		= point.comment,
						key			= point.key,
						type		= point.kind,
						description	= point.info,
					})
				end
			end
		end
	end
	flatDataCache = result
	return result
end

-- ============================================================
-- Pins
-- ============================================================

local function IsKindShown(kind, info)
	if not db[FILTER_KEY[kind]] then return false end
	local faction
	if kind == "portal" then
		faction = db.portalFaction
	elseif TRANSPORT_FORMAT[kind] then
		faction = db.transportFaction
	end
	return not faction or faction == "all" or info == faction or info == "Neutral"
end

-- A menu marker is shown while at least one of its entries is.
local function IsPointShown(point)
	local menu = point.menu
	if not menu then return IsKindShown(point.kind, point.info) end
	for i = 1, getn(menu) do
		if IsKindShown(menu[i].kind, menu[i].info) then return true end
	end
	return false
end

MMM.IsKindShown = IsKindShown

local function GetPinSize(kind)
	if TRANSPORT_FORMAT[kind] then return db.markerSize * SMALL_MARKER_RATIO end
	return db.markerSize
end

local function SetPinVisualSize(pin, size)
	pin.texture:SetSize(size, size)
	pin.highlight:SetSize(size, size)
end

local function SetPinSize(pin, size)
	local bounds = PIN_BOUNDS[pin.point.kind]
	pin:SetSize(size * bounds[1], size * bounds[2])
	SetPinVisualSize(pin, size)
end

local function GetPinHint(pin)
	return db.showTransportHints and pin.point.hint or nil
end

local function OnPinHighlightUpdate()
	this.findTimer = this.findTimer + arg1
	local progress = this.findTimer / FIND_HIGHLIGHT_DURATION
	if progress >= 1 then
		SetPinVisualSize(this, this.originalSize)
		this.highlight:SetAlpha(0)
		this.findTimer = nil
		this:SetScript("OnUpdate", nil)
	else
		local envelope = 1 - progress
		local pulse    = (math_sin(progress * 3.14159 * 8) + 1) * 0.5
		local size = this.originalSize
			+ (this.originalSize * (FIND_SIZE_MULTIPLIER - 1)) * pulse * envelope
		SetPinVisualSize(this, size)
		this.highlight:SetAlpha(FIND_HIGHLIGHT_ALPHA * pulse * envelope)
	end
end

local function StartPinHighlight(pin)
	pin.highlight:SetAlpha(0)
	pin.findTimer = 0
	pin:SetScript("OnUpdate", OnPinHighlightUpdate)
end

-- A route ID belongs to one connection, not to a map or translated name.
-- Dual destinations may supply one ID per click in the same order.
local function GetRouteID(route, index)
	if type(route) == "table" then return route[index] end
	return route
end

local function TransportLeadsBack(target, journey)
	if target.kind ~= journey.kind or not IsKindShown(target.kind, target.info)
		or (journey.info and target.info ~= journey.info) then return false end
	local dest = target.dest
	local count = type(dest) == "table" and 2 or 1
	for i = 1, count do
		local mapID = type(dest) == "table" and dest[i] or dest
		if mapID == journey.origin
			and (not journey.route or GetRouteID(target.route, i) == journey.route) then
			return true
		end
	end
	return false
end

local function PinLeadsBack(pin, journey)
	local point = pin.point
	if point.menu then
		for i = 1, getn(point.menu) do
			if TransportLeadsBack(point.menu[i], journey) then return true end
		end
		return false
	end
	return TransportLeadsBack(point, journey)
end

local function HighlightTransport(journey, skip)
	local match
	for i = 1, activeMarkersCount do
		local pin = activeMarkers[i]
		if pin ~= skip and PinLeadsBack(pin, journey) then
			-- Ambiguous data must never pulse an arbitrary endpoint.
			if match then return end
			match = pin
		end
	end
	if match then StartPinHighlight(match) end
end

-- Shows the destination map and pulses only the matching return endpoint.
local function FollowTransport(target, button, pin)
	local index = (button == "RightButton" and type(target.dest) == "table") and 2 or 1
	local dest = type(target.dest) == "table" and target.dest[index] or target.dest
	if not dest then return end
	local currentMapID = GetViewedMapID()
	local journey = {
		origin = currentMapID,
		destination = dest,
		kind = target.kind,
		info = target.info,
		route = GetRouteID(target.route, index),
	}
	pendingTransport = nil
	PlaySoundFile(SOUND_MAP_PING)
	if dest == currentMapID then
		-- Both ends are on this map (e.g. the Feralas boats).
		HighlightTransport(journey, pin)
		return
	end
	-- Set before zooming: the map can redraw while it changes.
	pendingTransport = journey
	if not MMM.ZoomToMap(dest) then
		pendingTransport = nil
	end
end

-- Runs the click action of a marker or of a marker menu entry.
-- target: the marker or entry record. pin: the pin that was clicked.
function MMM.ActivateMarker(target, button, pin)
	local kind = target.kind
	if TRANSPORT_FORMAT[kind] then
		FollowTransport(target, button, pin)
	elseif kind == "worldboss" then
		MMM.OpenWorldBoss(target)
	elseif button == "RightButton" and MMM.OpenDungeonMap(target) then
		return
	elseif target.atlasID then
		MMM.OpenAtlas(target)
	end
end

local function OnPinEnter()
	this.hovered = true
	local point = this.point
	MMM.ShowMarkerInfo(point.label, point.info, GetPinHint(this))
	local size = this.originalSize * HOVER_SIZE_MULTIPLIER
	SetPinVisualSize(this, size)
	this.highlight:SetAlpha(HOVER_ALPHA)
end

local function OnPinLeave()
	this.hovered = nil
	MMM.HideMarkerInfo()
	SetPinVisualSize(this, this.originalSize)
	this.highlight:SetAlpha(0)
end

local function OnPinClick()
	local point = this.point
	if point.menu then
		MMM.ToggleMarkerMenu(this)
	else
		MMM.ActivateMarker(point, arg1, this)
	end
end

local function GetMarkerFromPool()
	if markerPoolCount > 0 then
		local marker = markerPool[markerPoolCount]
		markerPool[markerPoolCount] = nil
		markerPoolCount = markerPoolCount - 1
		return marker
	end
	local marker = CreateFrame("Button", nil, WorldMapDetailFrame)
	marker.texture = marker:CreateTexture(nil, "OVERLAY")
	marker.texture:SetPoint("CENTER", marker, "CENTER", 0, 0)
	marker.highlight = marker:CreateTexture(nil, "HIGHLIGHT")
	marker.highlight:SetPoint("CENTER", marker, "CENTER", 0, 0)
	marker.highlight:SetBlendMode("ADD")
	marker:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	marker:SetScript("OnEnter", OnPinEnter)
	marker:SetScript("OnLeave", OnPinLeave)
	marker:SetScript("OnClick", OnPinClick)
	return marker
end

local function ReturnMarkerToPool(marker)
	marker:Hide()
	marker:ClearAllPoints()
	if marker.findTimer then
		marker:SetScript("OnUpdate", nil)
		marker.findTimer = nil
	end
	marker.hovered	 = nil
	marker.point	 = nil
	-- Frames cannot be destroyed, so every pin is kept for reuse.
	markerPoolCount = markerPoolCount + 1
	markerPool[markerPoolCount] = marker
end

-- The pin is anchored by its centre, so its size never moves it.
local function CreateMapPin(point, x, y, strata, level)
	local pin = GetMarkerFromPool()
	local size = GetPinSize(point.kind)
	local texture = TEXTURES[point.kind]
	pin.point		 = point
	pin.originalSize = size
	SetPinSize(pin, size)
	pin:SetPoint("CENTER", WorldMapDetailFrame, "TOPLEFT", x, -y)
	pin:SetFrameStrata(strata)
	pin:SetFrameLevel(level)
	pin.texture:SetTexture(texture)
	pin.highlight:SetTexture(texture)
	pin.highlight:SetAlpha(0)
	pin:Show()
	return pin
end

-- ============================================================
-- Drawing
-- ============================================================

local STRATA_ABOVE = {
	BACKGROUND = "LOW", LOW = "MEDIUM", MEDIUM = "HIGH", HIGH = "DIALOG",
	DIALOG = "FULLSCREEN", FULLSCREEN = "FULLSCREEN_DIALOG", FULLSCREEN_DIALOG = "TOOLTIP",
}
local STRATA_RANK = {
	BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5,
	FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8,
}

local playerArrow

-- The player arrow is an unnamed model the game creates itself, not WorldMapPlayer.
local function FindPlayerArrow()
	local parents = {WorldMapFrame, WorldMapButton, WorldMapDetailFrame}
	for p = 1, 3 do
		local children = {parents[p]:GetChildren()}
		for i = 1, getn(children) do
			local child = children[i]
			if not child:GetName() and child:GetFrameType() == "Model" then return child end
		end
	end
end

-- Puts the player arrow one strata above the pins, so it is always drawn on top.
local function RaisePlayerArrow(strata)
	playerArrow = playerArrow or FindPlayerArrow()
	local above = playerArrow and STRATA_ABOVE[strata]
	if above and (STRATA_RANK[playerArrow:GetFrameStrata()] or 0) < STRATA_RANK[above] then
		playerArrow:SetFrameStrata(above)
	end
end

local function ClearMarkers()
	for i = 1, activeMarkersCount do
		ReturnMarkerToPool(activeMarkers[i])
		activeMarkers[i] = nil
	end
	activeMarkersCount = 0
	MMM.HideMarkerMenu()
	MMM.HideMarkerInfo()
end

MMM.ClearMarkers = ClearMarkers

UpdateMarkers = function()
	if not db.showMarkers or not WorldMapFrame:IsVisible() then return end

	local mapID = GetViewedMapID()
	if not mapID then
		CancelMarkerUpdate()
		if activeMarkersCount > 0 then ClearMarkers() end
		lastMapID = 0
		return
	end
	if mapID == lastMapID then return end

	-- The map fires several updates per change; draw once.
	local now = GetTime()
	local remaining = UPDATE_THROTTLE - (now - lastUpdateTime)
	if remaining > 0 then
		QueueMarkerUpdate(remaining)
		return
	end

	local mapWidth, mapHeight = WorldMapDetailFrame:GetSize()
	if mapWidth == 0 or mapHeight == 0 then
		-- The map has no size yet; try again next frame.
		if activeMarkersCount > 0 then ClearMarkers() end
		QueueMarkerUpdate(0)
		return
	end

	CancelMarkerUpdate()
	lastUpdateTime = now
	lastMapID = mapID
	ClearMarkers()

	local points = pointsByMapID[mapID]
	if points and (db.showContinentMarkers or not continentByMapID[mapID]) then
		local strata, level = MMM.GetMarkerLayer()
		for i = 1, getn(points) do
			local point = points[i]
			if IsPointShown(point) then
				activeMarkersCount = activeMarkersCount + 1
				activeMarkers[activeMarkersCount] = CreateMapPin(
					point, point.x * mapWidth, point.y * mapHeight, strata, level)
			end
		end
		if activeMarkersCount > 0 then RaisePlayerArrow(strata) end
	end

	-- Pulse the marker picked in the Find Marker panel.
	local target = MMM.pendingHighlight
	if target then
		MMM.pendingHighlight = nil
		for i = 1, activeMarkersCount do
			local pin = activeMarkers[i]
			if pin.point.key == target then
				StartPinHighlight(pin)
				break
			end
		end
	end

	-- Map changes may produce intermediate updates; wait for the destination.
	if pendingTransport and pendingTransport.destination == mapID then
		local journey = pendingTransport
		pendingTransport = nil
		HighlightTransport(journey)
	end
end

MMM.UpdateMarkers = UpdateMarkers

-- Applies the Marker Size option to the pins on screen. Only their size
-- changes: every pin stays anchored by its centre.
function MMM.ApplyMarkerSize()
	for i = 1, activeMarkersCount do
		local pin = activeMarkers[i]
		local size = GetPinSize(pin.point.kind)
		pin.originalSize = size
		local bounds = PIN_BOUNDS[pin.point.kind]
		pin:SetSize(size * bounds[1], size * bounds[2])
		if not pin.findTimer then
			if pin.hovered then size = size * HOVER_SIZE_MULTIPLIER end
			SetPinVisualSize(pin, size)
		end
	end
end

-- Puts the pins on screen back on the right strata and frame level.
function MMM.ApplyMarkerLayer()
	if activeMarkersCount == 0 then return end
	local strata, level = MMM.GetMarkerLayer()
	for i = 1, activeMarkersCount do
		local pin = activeMarkers[i]
		pin:SetFrameStrata(strata)
		pin:SetFrameLevel(level)
	end
	RaisePlayerArrow(strata)
end

-- Cartographer fades the map; keep the pins opaque.
function MMM.RestorePinAlpha()
	for i = 1, activeMarkersCount do
		activeMarkers[i]:SetAlpha(1)
	end
end

-- Refreshes the label of the pin under the cursor.
function MMM.RefreshVisibleTooltip()
	for i = 1, activeMarkersCount do
		local pin = activeMarkers[i]
		if pin:IsVisible() and pin:IsMouseOver() then
			MMM.ShowMarkerInfo(pin.point.label, pin.point.info, GetPinHint(pin))
			return
		end
	end
end

-- ============================================================
-- Saved variables
-- ============================================================

local DEFAULTS = {
	showMarkers		   = true,
	showDungeons	   = true,
	showRaids		   = true,
	showWorldBosses    = true,
	showPointsOfInterest = true,
	showBoats		   = true,
	showZeppelins	   = true,
	showTrams		   = true,
	showPortals		   = false,
	transportFaction   = "all",
	portalFaction	   = "all",
	showTransportHints = true,
	showDropdowns	   = true,
	showContinentMarkers = true,
	markerSize		   = MARKER_SIZE_DEFAULT,
}

MMM.DEFAULTS = DEFAULTS
MMM.TEXTURES = TEXTURES

local function InitializeSavedVariables()
	if type(ModernMapMarkersDB) ~= "table" then ModernMapMarkersDB = {} end
	db = ModernMapMarkersDB
	db.hideUnexplored = nil
	for key, value in pairs(DEFAULTS) do
		if db[key] == nil then db[key] = value end
	end
	local size = db.markerSize
	if type(size) ~= "number" or size < MARKER_SIZE_MIN or size > MARKER_SIZE_MAX then
		db.markerSize = MARKER_SIZE_DEFAULT
	end
end

-- ============================================================
-- Events
-- ============================================================

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("CREATURE_DATA_LOAD_RESULT")

frame:SetScript("OnEvent", function()
	if event == "WORLD_MAP_UPDATE" then
		UpdateMarkers()

	elseif event == "ADDON_LOADED" then
		-- Saved variables are available from here on.
		if arg1 ~= "ModernMapMarkers" then return end
		this:UnregisterEvent("ADDON_LOADED")
		InitializeSavedVariables()
		BuildZoneLookupTables()
		BuildPointIndex()
		MMM.SetUpdateEnabled(db.showMarkers)

	elseif event == "PLAYER_ENTERING_WORLD" then
		lastMapID = 0
		-- arg1: first login, arg2: /reload.
		if arg1 or arg2 then
			WarmCreatureCache()
			MMM.ScheduleAtlasPriming()
		end

	elseif event == "CREATURE_DATA_LOAD_RESULT" then
		-- arg1: NPC ID, arg2: success. Several names can arrive in one frame.
		if arg2 and trackedCreatureIDs[arg1] and not creatureUpdatePending then
			creatureUpdatePending = true
			C_Timer.After(0, function()
				creatureUpdatePending = false
				BuildPointIndex()
				if WorldMapFrame:IsVisible() then
					MMM.ForceRedraw()
					UpdateMarkers()
					MMM.RefreshVisibleTooltip()
				end
				MMM.RefreshFindPanel()
			end)
		end

	end
end)
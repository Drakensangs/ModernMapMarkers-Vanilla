-- ModernMapMarkers_UI.lua
-- Marker label, marker menu, Filter Markers and Find Marker menus, slash
-- command and options. Uses the functions ModernMapMarkers.lua adds to MMM.

local L = MMM.L

local strfind = string.find
local format  = string.format
local tsort   = table.sort
local tinsert = table.insert
local getn	  = table.getn
local min	  = math.min
local max	  = math.max
local floor   = math.floor

-- ============================================================
-- Marker label
-- ============================================================
-- Shown in place of the zone name while the cursor is over a marker.

local markerLabel
local suppressAreaLabel = false
local areaLabelHooked = false

-- The map shows the zone name again on every mouse move; keep it hidden
-- while the marker label is up.
local function HookWorldMapAreaLabel()
	if areaLabelHooked or not WorldMapFrameAreaLabel then return end
	areaLabelHooked = true
	hooksecurefunc(WorldMapFrameAreaLabel, "Show", function(self)
		if suppressAreaLabel then self:Hide() end
	end)
end

local function CreateMarkerLabel()
	markerLabel = CreateFrame("Frame", "MMMMarkerLabelFrame", WorldMapFrame)
	markerLabel:SetFrameStrata("TOOLTIP")
	markerLabel:SetFrameLevel(WorldMapFrame:GetFrameLevel() + 20)
	markerLabel:SetWidth(400)
	markerLabel:SetHeight(60)

	local areaLabel = WorldMapFrameAreaLabel
	local labelFont = (areaLabel and areaLabel:GetFont()) or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
	if areaLabel then
		markerLabel:SetPoint("TOP", areaLabel, "TOP", 0, 0)
	else
		markerLabel:SetPoint("TOP", WorldMapFrame, "TOP", 0, -60)
	end

	markerLabel.name = markerLabel:CreateFontString(nil, "OVERLAY")
	markerLabel.name:SetPoint("TOP", markerLabel, "TOP", 0, 0)
	markerLabel.name:SetJustifyH("CENTER")

	-- Copy the look of the zone name.
	if areaLabel then
		local fontName, fontSize, fontFlags = areaLabel:GetFont()
		markerLabel.name:SetFont(fontName, fontSize, fontFlags)
		local r, g, b, a = areaLabel:GetShadowColor()
		local sx, sy = areaLabel:GetShadowOffset()
		markerLabel.name:SetShadowColor(r, g, b, a)
		markerLabel.name:SetShadowOffset(sx, sy)
		local tr, tg, tb = MMM.GetLabelColorOverride()
		if not tr then tr, tg, tb = areaLabel:GetTextColor() end
		markerLabel.nameColor = {tr, tg, tb}
	else
		markerLabel.name:SetFont(labelFont, 18, "OUTLINE, THICKOUTLINE")
		markerLabel.name:SetShadowColor(0, 0, 0, 1)
		markerLabel.name:SetShadowOffset(1, -1)
		markerLabel.nameColor = {1, 0.82, 0}
	end

	markerLabel.info = markerLabel:CreateFontString(nil, "OVERLAY")
	markerLabel.info:SetPoint("TOP", markerLabel.name, "BOTTOM", 0, -2)
	markerLabel.info:SetJustifyH("CENTER")
	markerLabel.info:SetFont(labelFont, 13, "OUTLINE")
	markerLabel.info:SetShadowColor(0, 0, 0, 1)
	markerLabel.info:SetShadowOffset(1, -1)

	markerLabel.hint = markerLabel:CreateFontString(nil, "OVERLAY")
	markerLabel.hint:SetPoint("TOP", markerLabel.info, "BOTTOM", 0, -2)
	markerLabel.hint:SetJustifyH("CENTER")
	markerLabel.hint:SetFont(labelFont, 11, "OUTLINE")
	markerLabel.hint:SetShadowColor(0, 0, 0, 1)
	markerLabel.hint:SetShadowOffset(1, -1)
	markerLabel.hint:SetTextColor(0.8, 0.8, 0.8)

	markerLabel:Hide()
end

-- Faction values used in MarkerData: colour and translated name.
local FACTION_COLORS = {
	Alliance = {0.15, 0.59, 0.75},
	Horde	 = {0.89, 0.16, 0.10},
	Neutral  = {1,	  0.82, 0	},
}
local FACTION_NAMES = {
	Alliance = FACTION_ALLIANCE,
	Horde	 = FACTION_HORDE,
	Neutral  = L["Neutral"],
}

-- Colours a level the way the game colours mobs: by how it compares to yours.
local function GetLevelColor(level)
	local delta = level - UnitLevel("player")
	if	   delta >= 5  then return 1,	 0.1,  0.1	 -- red
	elseif delta >= 1  then return 1,	 0.5,  0.25  -- orange
	elseif delta >= -4 then return 1,	 1,    0	 -- yellow
	elseif delta >= -9 then return 0.25, 0.75, 0.25  -- green
	else					return 0.6,  0.6,  0.6	 -- grey
	end
end

-- Returns "Level 24-32" coloured by the top of the range, or nil if the
-- text is not a level or level range.
local function FormatLevel(text)
	local _, _, _, maxStr = strfind(text, "^(%d+)-(%d+)$")
	local maxLevel = tonumber(maxStr or text)
	if not maxLevel then return nil end
	local r, g, b = GetLevelColor(maxLevel)
	return format("%s |cFF%02X%02X%02X%s|r", LEVEL, r * 255, g * 255, b * 255, text)
end

-- info: a level ("60"), a level range ("24-32") or a faction.
function MMM.ShowMarkerInfo(name, info, hint)
	if not markerLabel then CreateMarkerLabel() end
	HookWorldMapAreaLabel()
	suppressAreaLabel = true
	if WorldMapFrameAreaLabel then WorldMapFrameAreaLabel:Hide() end

	markerLabel.name:SetTextColor(markerLabel.nameColor[1], markerLabel.nameColor[2], markerLabel.nameColor[3])
	markerLabel.name:SetText(name)

	if info and info ~= "" then
		local color = FACTION_COLORS[info]
		if color then
			markerLabel.info:SetTextColor(color[1], color[2], color[3])
			markerLabel.info:SetText("(" .. (FACTION_NAMES[info] or info) .. ")")
		else
			markerLabel.info:SetTextColor(1, 0.82, 0)
			markerLabel.info:SetText("(" .. (FormatLevel(info) or info) .. ")")
		end
		markerLabel.info:Show()
	else
		markerLabel.info:Hide()
	end

	if hint and hint ~= "" then
		markerLabel.hint:SetText(hint)
		markerLabel.hint:Show()
	else
		markerLabel.hint:Hide()
	end

	markerLabel:SetAlpha(1)
	markerLabel:Show()
end

function MMM.HideMarkerInfo()
	if markerLabel then markerLabel:Hide() end
	if suppressAreaLabel then
		suppressAreaLabel = false
		if WorldMapFrameAreaLabel then WorldMapFrameAreaLabel:Show() end
	end
end

-- ============================================================
-- Marker menu
-- ============================================================
-- The list a menu marker opens: one clickable line per entry.

local MENU_BUTTON_HEIGHT = 22
local MENU_MIN_WIDTH	 = 160
local MENU_PADDING		 = 8
local MENU_ICON_SIZE	 = 26  -- fixed: the Marker Size option does not apply
local MENU_ICON_GAP		 = 4

local markerMenu
local menuPin  -- the pin the menu belongs to while it is open

local function HideMarkerMenu()
	if not menuPin then return end
	menuPin = nil
	markerMenu:UnregisterEvent("GLOBAL_MOUSE_DOWN")
	markerMenu:Hide()
end

MMM.HideMarkerMenu = HideMarkerMenu

-- Level or faction of a menu entry, coloured like the marker label,
-- ready to be added after the entry's name.
local function FormatEntryInfo(info)
	if not info or info == "" then return "" end
	local r, g, b = 1, 0.82, 0
	local text = tostring(info)
	local color = FACTION_COLORS[info]
	if color then
		r, g, b = color[1], color[2], color[3]
		text = FACTION_NAMES[info] or text
	else
		local _, _, _, maxStr = strfind(text, "^(%d+)-(%d+)$")
		local maxLevel = tonumber(maxStr or text)
		if maxLevel then r, g, b = GetLevelColor(maxLevel) end
	end
	return format(" |cFF%02X%02X%02X(%s)|r", r * 255, g * 255, b * 255, text)
end

local function GetMenuEntryText(entry)
	local text = entry.name
	if entry.comment then
		text = text .. " |cFF808080(" .. entry.comment .. ")|r"
	end
	return text .. FormatEntryInfo(entry.info)
end

local function OnMenuEntryClick()
	local entry, pin = this.entry, menuPin
	HideMarkerMenu()
	MMM.ActivateMarker(entry, arg1, pin)
end

local function OnMenuEntryEnter()
	this.label:SetTextColor(1, 1, 1)
end

local function OnMenuEntryLeave()
	this.label:SetTextColor(1, 0.82, 0)
end

local function CreateMarkerMenu()
	markerMenu = CreateFrame("Frame", "MMMMarkerMenu", WorldMapFrame)
	markerMenu:SetFrameStrata("TOOLTIP")
	markerMenu:SetFrameLevel(WorldMapFrame:GetFrameLevel() + 30)
	markerMenu:SetBackdrop({
		bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true, tileSize = 16, edgeSize = 16,
		insets = {left = 4, right = 4, top = 4, bottom = 4},
	})
	markerMenu:SetBackdropColor(0, 0, 0, 0.85)
	markerMenu:EnableMouse(true)
	markerMenu:SetClampedToScreen(true)
	markerMenu.buttons = {}
	markerMenu:Hide()

	-- Closing the map hides the menu with it; make sure it is closed for good.
	markerMenu:SetScript("OnHide", HideMarkerMenu)

	-- Close on a click anywhere else. A click on the pin is left to the pin,
	-- which toggles the menu itself.
	markerMenu:SetScript("OnEvent", function()
		if not this:IsMouseOver() and not (menuPin and menuPin:IsMouseOver()) then
			HideMarkerMenu()
		end
	end)

	MMM.ApplyPfUIMenuSkin(markerMenu)

	-- The map highlights the zone under the cursor even through the menu; undo that while the menu is hovered.
	if WorldMapButton_OnUpdate then
		hooksecurefunc("WorldMapButton_OnUpdate", function()
			if menuPin and markerMenu:IsMouseOver() then
				if WorldMapHighlight then WorldMapHighlight:Hide() end
				if WorldMapFrameAreaLabel then WorldMapFrameAreaLabel:SetText("") end
			end
		end)
	end
end

local function GetMenuButton(index)
	local button = markerMenu.buttons[index]
	if button then return button end

	button = CreateFrame("Button", nil, markerMenu)
	button:SetHeight(MENU_BUTTON_HEIGHT)
	button:SetPoint("TOPLEFT", markerMenu, "TOPLEFT", MENU_PADDING,
		-(MENU_PADDING + (index - 1) * MENU_BUTTON_HEIGHT))
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	local highlight = button:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetAllPoints()
	highlight:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
	highlight:SetBlendMode("ADD")

	-- Marker icon of the entry's type, in line before its name.
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetSize(MENU_ICON_SIZE, MENU_ICON_SIZE)
	button.icon:SetPoint("LEFT", button, "LEFT", 4, 0)

	button.label = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	button.label:SetPoint("LEFT", button.icon, "RIGHT", MENU_ICON_GAP, 0)
	button.label:SetJustifyH("LEFT")

	button:SetScript("OnClick", OnMenuEntryClick)
	button:SetScript("OnEnter", OnMenuEntryEnter)
	button:SetScript("OnLeave", OnMenuEntryLeave)
	markerMenu.buttons[index] = button
	return button
end

local function RefreshMarkerMenu()
	if not markerMenu or not menuPin then return end
	for i = 1, getn(markerMenu.buttons) do
		local button = markerMenu.buttons[i]
		if button.entry then button.label:SetText(GetMenuEntryText(button.entry)) end
	end
end

-- Opens the menu of a menu marker, or closes it if it is already open.
function MMM.ToggleMarkerMenu(pin)
	PlaySound("UChatScrollButton")
	if menuPin == pin then
		HideMarkerMenu()
		return
	end
	if not markerMenu then CreateMarkerMenu() end

	-- List the entries the Filter Markers menu allows.
	local point = pin.point
	local entries = point.menu
	local count, width = 0, MENU_MIN_WIDTH
	for i = 1, getn(entries) do
		local entry = entries[i]
		if MMM.IsKindShown(entry.kind, entry.info) then
			count = count + 1
			local button = GetMenuButton(count)
			-- Icon, name, grey comment, level or faction.
			local text = GetMenuEntryText(entry)
			button.entry = entry
			button.icon:SetTexture(MMM.TEXTURES[entry.kind])
			button.label:SetTextColor(1, 0.82, 0)
			button.label:SetText(text)
			width = max(width, button.label:GetStringWidth() + MENU_ICON_SIZE + MENU_ICON_GAP + 12)
			button:Show()
		end
	end
	for i = 1, getn(markerMenu.buttons) do
		local button = markerMenu.buttons[i]
		if i > count then
			button.entry = nil
			button:Hide()
		else
			button:SetWidth(width)
		end
	end

	menuPin = pin
	markerMenu:SetWidth(width + MENU_PADDING * 2)
	markerMenu:SetHeight(MENU_BUTTON_HEIGHT * count + MENU_PADDING * 2)
	markerMenu:ClearAllPoints()
	local halfSize = pin.originalSize * pin:GetEffectiveScale() / markerMenu:GetEffectiveScale() * 0.5
	markerMenu:SetPoint("BOTTOMLEFT", pin, "CENTER", halfSize + 4, halfSize - 4)
	markerMenu:SetAlpha(1)
	markerMenu:RegisterEvent("GLOBAL_MOUSE_DOWN")
	markerMenu:Show()
end

-- ============================================================
-- Blizzard points of interest
-- ============================================================

-- The default UI uses a pool of numbered buttons and shows the active ones
-- again on every map update. Hide the buttons, not just their textures, so
-- they cannot still receive clicks or show tooltips.
local function ApplyPOIFilter()
	local db = ModernMapMarkersDB
	if not db or db.showPointsOfInterest then return end

	local continent = GetCurrentMapContinent()
	if GetCurrentMapZone() ~= 0 or
		(continent ~= 0 and continent ~= 1 and continent ~= 2) then return end

	for i = 1, (NUM_WORLDMAP_POIS or 0) do
		local poi = getglobal("WorldMapFramePOI" .. i)
		if poi then poi:Hide() end
	end
end

local function RefreshPOIs()
	-- Blizzard's update also restores just the current map's POIs when the
	-- filter is switched off; the hook below hides them again when it is on.
	WorldMapFrame_Update()
end

local function HookPOIs()
	hooksecurefunc("WorldMapFrame_Update", ApplyPOIFilter)
	WorldMapFrame:HookScript("OnShow", ApplyPOIFilter)
end

-- ============================================================
-- Filter Markers menu
-- ============================================================

local function ApplyChange()
	MMM.ForceRedraw()
	MMM.UpdateMarkers()
end

local InitFilterDropdown
InitFilterDropdown = function()
	local db = ModernMapMarkersDB

	local function addToggle(text, key, onChange)
		local info = {}
		info.text			  = text
		info.checked		  = db[key]
		info.keepShownOnClick = 1
		info.func = function()
			db[key] = not db[key]
			if onChange then onChange() end
			ApplyChange()
		end
		UIDropDownMenu_AddButton(info, 1)
	end

	local function addHeader(text)
		local info = {}
		info.text		  = text
		info.isTitle	  = 1
		info.notCheckable = 1
		UIDropDownMenu_AddButton(info, 1)
	end

	local function addFactionRadio(text, key, value)
		local info = {}
		info.text			  = text
		info.checked		  = (db[key] == value)
		info.keepShownOnClick = 1
		info.func = function()
			db[key] = value
			ApplyChange()
			-- Rebuild next frame so the other two choices lose their tick.
			C_Timer.After(0, function()
				UIDropDownMenu_Initialize(MMMFilterDropdown, InitFilterDropdown)
			end)
		end
		UIDropDownMenu_AddButton(info, 1)
	end

	-- Master switch: also stops the addon from following the map.
	local info = {}
	info.text			  = L["All Markers"]
	info.checked		  = db.showMarkers
	info.keepShownOnClick = 1
	info.func = function()
		db.showMarkers = not db.showMarkers
		if not db.showMarkers then MMM.ClearMarkers() end
		MMM.SetUpdateEnabled(db.showMarkers)
		ApplyChange()
	end
	UIDropDownMenu_AddButton(info, 1)

	addToggle(L["Dungeons"],	 "showDungeons")
	addToggle(L["Raids"],		 "showRaids")
	addToggle(L["World Bosses"], "showWorldBosses")
	addToggle(L["Points of Interest"], "showPointsOfInterest", RefreshPOIs)

	addHeader(L["Transport"])
	addToggle(L["Boats"],	  "showBoats")
	addToggle(L["Zeppelins"], "showZeppelins")
	addToggle(L["Trams"],	  "showTrams")
	addToggle(L["Portals"],   "showPortals")

	local alliance = format("|cFF2592C5%s|r", FACTION_ALLIANCE)
	local horde    = format("|cFFE32A19%s|r", FACTION_HORDE)

	addHeader(L["Transport Faction"])
	addFactionRadio(L["Show All"], "transportFaction", "all")
	addFactionRadio(alliance,	   "transportFaction", "Alliance")
	addFactionRadio(horde,		   "transportFaction", "Horde")

	addHeader(L["Portal Faction"])
	addFactionRadio(L["Show All"], "portalFaction", "all")
	addFactionRadio(alliance,	   "portalFaction", "Alliance")
	addFactionRadio(horde,		   "portalFaction", "Horde")
end

-- ============================================================
-- Find Marker panel
-- ============================================================
-- Lists dungeons, raids and world bosses by continent and type. A click
-- shows the marker's map and pulses the marker.

local FIND_PANEL_WIDTH		= 280
local FIND_SCROLLBAR_SPACE	= 16
local FIND_ROW_TEXT_INSET	= 4
local FIND_ROW_TEXT_GAP		= 8
local FIND_SELECTOR_INSET	= 8
local FIND_ROW_HEIGHT		= 16
local FIND_MAX_VISIBLE_ROWS	= 14
local FIND_BUTTON_HEIGHT	= 20
local FIND_BUTTON_SPACING	= 2
local FIND_PANEL_PADDING	= 8
local FIND_LIST_AREA_TOP	= FIND_PANEL_PADDING + FIND_BUTTON_HEIGHT * 2 + FIND_BUTTON_SPACING * 2 + 4

local FIND_TYPES = {
	{id = "dungeon",   label = L["Dungeons"]},
	{id = "raid",	   label = L["Raids"]},
	{id = "worldboss", label = L["World Bosses"]},
}

local refreshFindPanel

-- Rebuilds the open Find Marker panel after its data changed.
function MMM.RefreshFindPanel()
	if refreshFindPanel then refreshFindPanel() end
end

local function CreateFindSelectorButton(name, parent, width, text)
	local btn = CreateFrame("Button", name, parent)
	btn:SetWidth(width)
	btn:SetHeight(FIND_BUTTON_HEIGHT)
	btn:SetBackdrop({
		bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 12,
		insets = {left = 2, right = 2, top = 2, bottom = 2},
	})
	local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetPoint("CENTER", 0, 0)
	label:SetText(text)
	btn.label = label
	btn:SetScript("OnEnter", function()
		if not this.isActive then this:SetBackdropColor(0.3, 0.3, 0.3, 1) end
	end)
	btn:SetScript("OnLeave", function()
		if not this.isActive then this:SetBackdropColor(0.15, 0.15, 0.15, 1) end
	end)
	btn.isActive = false
	btn:SetBackdropColor(0.15, 0.15, 0.15, 1)
	btn:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
	return btn
end

local function SetFindButtonActive(btn, active)
	btn.isActive = active
	if active then
		btn:SetBackdropColor(0.2, 0.4, 0.7, 1)
		btn:SetBackdropBorderColor(0.4, 0.6, 1.0, 1)
		btn.label:SetTextColor(1, 1, 1)
	else
		btn:SetBackdropColor(0.15, 0.15, 0.15, 1)
		btn:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
		btn.label:SetTextColor(0.8, 0.8, 0.8)
	end
end

local function CreateFindPanel(anchorFrame)
	local activeContinent = 1
	local activeType	  = "dungeon"
	local displayList	  = {}

	local findPanel = CreateFrame("Frame", "MMMFindPanel", WorldMapFrame)
	MMM.RaiseAboveMapOverlays(findPanel)
	findPanel:SetWidth(FIND_PANEL_WIDTH)
	findPanel:SetPoint("TOPRIGHT", anchorFrame, "BOTTOMRIGHT", -16, 0)
	findPanel:SetBackdrop({
		bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 16,
		insets = {left = 4, right = 4, top = 4, bottom = 4},
	})
	findPanel:SetBackdropColor(0.1, 0.1, 0.1, 0.95)
	findPanel:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
	findPanel:Hide()

	local measureText = findPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	measureText:Hide()
	local function MeasureFindText(text, fontString)
		if not text or text == "" then return 0 end
		measureText:SetFont(fontString:GetFont())
		measureText:SetText(text)
		return math.ceil(measureText:GetStringWidth()) + 4
	end

	local UpdateFindButtonStates
	local RefreshFindList

	-- Continent buttons, side by side.
	local halfWidth = (FIND_PANEL_WIDTH - FIND_PANEL_PADDING * 2 - FIND_BUTTON_SPACING) / 2

	local btnKalimdor = CreateFindSelectorButton("MMMFind_Kalimdor", findPanel, halfWidth, MMM.GetContinentName(1))
	btnKalimdor:SetPoint("TOPLEFT", findPanel, "TOPLEFT", FIND_PANEL_PADDING, -FIND_PANEL_PADDING)

	local btnEK = CreateFindSelectorButton("MMMFind_EK", findPanel, halfWidth, MMM.GetContinentName(2))
	btnEK:SetPoint("TOPLEFT", btnKalimdor, "TOPRIGHT", FIND_BUTTON_SPACING, 0)

	-- Type buttons. UpdateFindButtonStates places and sizes them.
	local findTypeButtons = {}
	local numTypes = getn(FIND_TYPES)
	for i = 1, numTypes do
		local btn = CreateFindSelectorButton("MMMFind_Type" .. i, findPanel, 1, FIND_TYPES[i].label)
		local id = FIND_TYPES[i].id
		btn:SetScript("OnClick", function()
			activeType = id
			UpdateFindButtonStates()
			RefreshFindList()
		end)
		findTypeButtons[i] = btn
	end

	local listFrame = CreateFrame("Frame", "MMMFindList", findPanel)
	listFrame:SetPoint("TOPLEFT", findPanel, "TOPLEFT", FIND_PANEL_PADDING, -FIND_LIST_AREA_TOP)
	listFrame:SetPoint("BOTTOMRIGHT", findPanel, "BOTTOMRIGHT", -FIND_PANEL_PADDING - FIND_SCROLLBAR_SPACE, FIND_PANEL_PADDING)

	local scrollBar = CreateFrame("EventFrame", "MMMFindScrollBar", findPanel, "MinimalScrollBar")
	scrollBar:SetPoint("TOPRIGHT", findPanel, "TOPRIGHT", -FIND_PANEL_PADDING - 4, -FIND_LIST_AREA_TOP)
	scrollBar:SetPoint("BOTTOMRIGHT", findPanel, "BOTTOMRIGHT", -FIND_PANEL_PADDING - 4, FIND_PANEL_PADDING + 4)
	scrollBar:SetHideIfUnscrollable(true)
	local scrollOffset = 0

	-- A marker with a comment takes two rows: its name, then the comment.
	-- The name row's highlight covers both.
	local rowButtons = {}
	for i = 1, FIND_MAX_VISIBLE_ROWS do
		local row = CreateFrame("Button", "MMMFind_Row" .. i, findPanel)
		row:SetHeight(FIND_ROW_HEIGHT)
		row:SetPoint("TOPLEFT", listFrame, "TOPLEFT", 0, -((i - 1) * FIND_ROW_HEIGHT))
		row:SetPoint("RIGHT",   listFrame, "RIGHT",   0, 0)

		local hlTex = row:CreateTexture(nil, "OVERLAY")
		hlTex:SetAllPoints(row)
		hlTex:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
		hlTex:SetBlendMode("ADD")
		hlTex:SetAlpha(0.7)
		hlTex:Hide()
		row.hlTex = hlTex

		local nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		nameText:SetPoint("LEFT",  row, "LEFT",  4,   0)
		nameText:SetJustifyH("LEFT")
		nameText:SetJustifyV("MIDDLE")
		nameText:SetWordWrap(false)
		row.nameText = nameText

		local lvlText = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		lvlText:SetPoint("TOPRIGHT",	row, "TOPRIGHT",    -4, 0)
		lvlText:SetPoint("BOTTOMRIGHT",	row, "BOTTOMRIGHT", -4, 0)
		lvlText:SetJustifyH("RIGHT")
		lvlText:SetJustifyV("MIDDLE")
		row.lvlText = lvlText

		row:SetScript("OnEnter", function()
			local owner = this.nameRow or this
			owner.hlTex:Show()
		end)
		row:SetScript("OnLeave", function()
			local owner = this.nameRow or this
			owner.hlTex:Hide()
		end)
		row:SetScript("OnClick", function()
			if this.dataZone then
				MMM.FindMarker(this.dataZone, this.dataKey)
			end
		end)
		row:Hide()
		rowButtons[i] = row
	end

	-- Lowest level first, then by name.
	local function sortLvl(a, b)
		local _, _, av = strfind(a.description or "", "^(%d+)")
		local _, _, bv = strfind(b.description or "", "^(%d+)")
		local an, bn = tonumber(av) or 0, tonumber(bv) or 0
		if an == bn then return a.key < b.key end
		return an < bn
	end

	local function BuildDisplayList()
		local flatData = MMM.GetFlatData()
		local sorted = {}
		for i = 1, getn(flatData) do
			local data = flatData[i]
			if data.continent == activeContinent and data.type == activeType then
				tinsert(sorted, data)
			end
		end
		tsort(sorted, sortLvl)

		displayList = {}
		for i = 1, getn(sorted) do
			local data = sorted[i]
			tinsert(displayList, {
				kind	   = "name",
				text	   = data.name,
				lvlText    = data.description and (FormatLevel(data.description)
					or (LEVEL .. " " .. data.description)) or "",
				zone	   = data.zone,
				key		   = data.key,
				hasComment = (data.comment ~= nil),
			})
			if data.comment then
				tinsert(displayList, {kind = "comment", text = "(" .. data.comment .. ")"})
			end
		end
	end

	local function SizeFindPanel()
		local width = FIND_PANEL_WIDTH
		local row = rowButtons[1]
		for i = 1, getn(displayList) do
			local slot = displayList[i]
			local textWidth = MeasureFindText(slot.text, row.nameText)
			if slot.kind == "name" and slot.lvlText ~= "" then
				textWidth = textWidth + MeasureFindText(slot.lvlText, row.lvlText) + FIND_ROW_TEXT_GAP
			end
			width = max(width, textWidth + FIND_ROW_TEXT_INSET * 2 + FIND_PANEL_PADDING * 2 + FIND_SCROLLBAR_SPACE)
		end
		local continentButtons = {btnKalimdor, btnEK}
		for i = 1, getn(continentButtons) do
			local btn = continentButtons[i]
			width = max(width, (MeasureFindText(btn.label:GetText(), btn.label) + FIND_SELECTOR_INSET * 2) * 2
				+ FIND_BUTTON_SPACING + FIND_PANEL_PADDING * 2)
		end
		local visible = 0
		for i = 1, numTypes do
			if findTypeButtons[i]:IsShown() then visible = visible + 1 end
		end
		for i = 1, numTypes do
			local btn = findTypeButtons[i]
			if btn:IsShown() then
				width = max(width, (MeasureFindText(btn.label:GetText(), btn.label) + FIND_SELECTOR_INSET * 2) * visible
					+ FIND_BUTTON_SPACING * (visible - 1) + FIND_PANEL_PADDING * 2)
			end
		end
		findPanel:SetWidth(math.ceil(width))
		local halfWidth = (findPanel:GetWidth() - FIND_PANEL_PADDING * 2 - FIND_BUTTON_SPACING) / 2
		btnKalimdor:SetWidth(halfWidth)
		btnEK:SetWidth(halfWidth)
		UpdateFindButtonStates()
	end

	local function DrawRows()
		-- A row can scroll away from under the cursor without an OnLeave.
		for i = 1, FIND_MAX_VISIBLE_ROWS do
			rowButtons[i].hlTex:Hide()
		end

		for i = 1, FIND_MAX_VISIBLE_ROWS do
			local row = rowButtons[i]
			local slot = displayList[scrollOffset + i]
			row.hlTex:ClearAllPoints()
			row.hlTex:SetAllPoints(row)
			if not slot then
				row.nameRow  = nil
				row.dataZone = nil
				row.dataKey  = nil
				row:Hide()
			elseif slot.kind == "name" then
				row.nameRow = nil
				row.nameText:ClearAllPoints()
				row.nameText:SetPoint("LEFT",  row, "LEFT",  4,   0)
				local rowWidth = findPanel:GetWidth() - FIND_PANEL_PADDING * 2 - FIND_SCROLLBAR_SPACE
				local levelWidth = MeasureFindText(slot.lvlText, row.lvlText)
				row.lvlText:SetWidth(max(levelWidth, 1))
				row.nameText:SetWidth(rowWidth - FIND_ROW_TEXT_INSET * 2
					- (levelWidth > 0 and levelWidth + FIND_ROW_TEXT_GAP or 0))
				row.nameText:SetTextColor(1, 1, 1)
				row.nameText:SetText(slot.text)
				row.lvlText:SetText(slot.lvlText)
				row.dataZone = slot.zone
				row.dataKey  = slot.key
				if slot.hasComment and i < FIND_MAX_VISIBLE_ROWS then
					row.hlTex:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, -FIND_ROW_HEIGHT)
				end
				row:Show()
			else
				-- Comment row: full width, acts as part of the row above.
				local owner = displayList[scrollOffset + i - 1]
				row.nameRow = rowButtons[i - 1]
				row.nameText:ClearAllPoints()
				row.nameText:SetPoint("LEFT",  row, "LEFT",  4, 0)
				row.nameText:SetWidth(findPanel:GetWidth() - FIND_PANEL_PADDING * 2
					- FIND_SCROLLBAR_SPACE - FIND_ROW_TEXT_INSET * 2)
				row.nameText:SetTextColor(0.55, 0.55, 0.55)
				row.nameText:SetText(slot.text)
				row.lvlText:SetText("")
				row.dataZone = owner.zone
				row.dataKey  = owner.key
				row:Show()
			end
		end
	end

	-- Shows the type buttons that have markers on the active continent,
	-- sized to share the row, and moves off a type that has none.
	UpdateFindButtonStates = function(continent)
		if continent then activeContinent = continent end
		SetFindButtonActive(btnKalimdor, activeContinent == 1)
		SetFindButtonActive(btnEK,		 activeContinent == 2)

		local flatData = MMM.GetFlatData()
		local hasType = {}
		for i = 1, getn(flatData) do
			local data = flatData[i]
			if data.continent == activeContinent then hasType[data.type] = true end
		end

		if not hasType[activeType] then
			for i = 1, numTypes do
				if hasType[FIND_TYPES[i].id] then
					activeType = FIND_TYPES[i].id
					break
				end
			end
		end

		local visible = 0
		for i = 1, numTypes do
			if hasType[FIND_TYPES[i].id] then visible = visible + 1 end
		end
		local width = (findPanel:GetWidth() - FIND_PANEL_PADDING * 2 - FIND_BUTTON_SPACING * (visible - 1))
			/ max(visible, 1)
		local previous
		for i = 1, numTypes do
			local btn = findTypeButtons[i]
			if hasType[FIND_TYPES[i].id] then
				btn:SetWidth(width)
				btn:ClearAllPoints()
				if previous then
					btn:SetPoint("TOPLEFT", previous, "TOPRIGHT", FIND_BUTTON_SPACING, 0)
				else
					btn:SetPoint("TOPLEFT", btnKalimdor, "BOTTOMLEFT", 0, -FIND_BUTTON_SPACING)
				end
				SetFindButtonActive(btn, FIND_TYPES[i].id == activeType)
				btn:Show()
				previous = btn
			else
				btn:Hide()
			end
		end
	end

	RefreshFindList = function()
		BuildDisplayList()
		SizeFindPanel()
		local total = getn(displayList)
		local shown = min(total, FIND_MAX_VISIBLE_ROWS)
		local range = total - shown
		findPanel:SetHeight(FIND_LIST_AREA_TOP + shown * FIND_ROW_HEIGHT + FIND_PANEL_PADDING + 4)
		scrollOffset = 0
		scrollBar:Init(total > 0 and shown / total or 1, range > 0 and 1 / range or 0)
		scrollBar:ScrollToBegin(true)
		DrawRows()
	end

	scrollBar:RegisterCallback(ScrollBarMixin.Event.OnScroll, function(_, percentage)
		local range = max(getn(displayList) - FIND_MAX_VISIBLE_ROWS, 0)
		scrollOffset = floor(percentage * range + 0.5)
		DrawRows()
	end, findPanel)

	local function OnFindMouseWheel()
		scrollBar:ScrollStepInDirection(-arg1)
	end
	listFrame:EnableMouseWheel(true)
	listFrame:SetScript("OnMouseWheel", OnFindMouseWheel)
	scrollBar:EnableMouseWheel(true)
	scrollBar:SetScript("OnMouseWheel", OnFindMouseWheel)
	for i = 1, FIND_MAX_VISIBLE_ROWS do
		rowButtons[i]:EnableMouseWheel(true)
		rowButtons[i]:SetScript("OnMouseWheel", OnFindMouseWheel)
	end

	btnKalimdor:SetScript("OnClick", function()
		UpdateFindButtonStates(1)
		RefreshFindList()
	end)
	btnEK:SetScript("OnClick", function()
		UpdateFindButtonStates(2)
		RefreshFindList()
	end)

	UpdateFindButtonStates()

	refreshFindPanel = function()
		if findPanel:IsVisible() then
			UpdateFindButtonStates()
			RefreshFindList()
		end
	end

	return findPanel, UpdateFindButtonStates, RefreshFindList
end

-- Shows the map a marker is on and pulses the marker. key: the marker's
-- full text, as listed by MMM.GetFlatData.
function MMM.FindMarker(mapID, key)
	if not WorldMapFrame:IsVisible() then ShowUIPanel(WorldMapFrame) end
	MMM.pendingHighlight = key
	PlaySoundFile("Sound\\Interface\\MapPing.wav")
	if MMM.GetViewedMapID() == mapID then
		-- Already on that map: redraw so the pulse starts.
		MMM.ForceRedraw()
		MMM.UpdateMarkers()
	elseif not MMM.ZoomToMap(mapID) then
		MMM.pendingHighlight = nil
	end
end

-- ============================================================
-- World map dropdowns
-- ============================================================

local function CreateDropdowns()
	local parent		 = WorldMapFrame
	local filterDropdown = CreateFrame("Frame", "MMMFilterDropdown", parent, "UIDropDownMenuTemplate")
	local findDropdown	 = CreateFrame("Frame", "MMMFindDropdown",   parent, "UIDropDownMenuTemplate")

	local baseLevel = parent:GetFrameLevel() + 10
	filterDropdown:SetFrameStrata(parent:GetFrameStrata())
	filterDropdown:SetFrameLevel(baseLevel)
	findDropdown:SetFrameStrata(parent:GetFrameStrata())
	findDropdown:SetFrameLevel(baseLevel)

	local filterBtn = getglobal("MMMFilterDropdownButton")
	if filterBtn then filterBtn:SetFrameLevel(baseLevel + 2) end
	local findBtn = getglobal("MMMFindDropdownButton")
	if findBtn then findBtn:SetFrameLevel(baseLevel + 2) end

	MMM.PositionDropdowns()

	UIDropDownMenu_SetWidth(120, filterDropdown)
	UIDropDownMenu_SetButtonWidth(125, filterDropdown)
	UIDropDownMenu_SetWidth(120, findDropdown)
	UIDropDownMenu_SetButtonWidth(125, findDropdown)

	UIDropDownMenu_SetText(L["Filter Markers"],	filterDropdown)
	UIDropDownMenu_SetText(L["Find Marker"],	findDropdown)

	-- Find Marker only looks like a dropdown: its button toggles the panel.
	-- It must not be initialized as a menu, which would replace that click.
	local findPanel, updateFindButtonStates, refreshFindList = CreateFindPanel(findDropdown)
	if findBtn then
		findBtn:SetScript("OnClick", function()
			PlaySound("igMainMenuOptionCheckBoxOn")
			if findPanel:IsVisible() then
				findPanel:Hide()
			else
				-- Start on the continent the map is showing.
				local c = GetCurrentMapContinent()
				updateFindButtonStates((c == 1 or c == 2) and c or nil)
				findPanel:Show()
				refreshFindList()
			end
		end)
	end

	-- Closing the map hides the panel with it; keep it closed on reopening.
	findPanel:SetScript("OnHide", function() this:Hide() end)

	MMM.ApplyPfUISkin(filterDropdown, findDropdown, findPanel, getn(FIND_TYPES))
	UIDropDownMenu_Initialize(filterDropdown, InitFilterDropdown)
end

local function ApplyDropdownVisibility()
	if ModernMapMarkersDB.showDropdowns then
		MMMFilterDropdown:Show()
		MMMFindDropdown:Show()
	else
		MMMFilterDropdown:Hide()
		MMMFindDropdown:Hide()
		CloseDropDownMenus()
		MMMFindPanel:Hide()
	end
end

-- ============================================================
-- Slash command
-- ============================================================
local optionsCategory

SLASH_MMM1 = "/mmm"
SlashCmdList["MMM"] = function()
	if not optionsCategory then return end
	if SettingsPanel:IsShown() and SettingsPanel:GetCurrentCategory() == optionsCategory then
		SettingsPanel:Close(true)
	else
		Settings.OpenToCategory(optionsCategory:GetID())
	end
end

-- ============================================================
-- Options
-- ============================================================

local function RegisterOptions()
	local db	   = ModernMapMarkersDB
	local defaults = MMM.DEFAULTS
	local category = Settings.RegisterVerticalLayoutCategory("Modern Map Markers")
	local layout   = SettingsPanel:GetLayout(category)

	local function AddHeader(text)
		layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(text))
	end

	local function AddCheckbox(variable, key, label, tooltip, onChange)
		local setting = Settings.RegisterAddOnSetting(category, variable, key, db,
			Settings.VarType.Boolean, label, defaults[key])
		setting:SetValueChangedCallback(function(_, value) onChange(value) end)
		local initializer = Settings.CreateCheckbox(category, setting, tooltip)

		-- Move the checkbox right so the full option name fits beside it.
		local baseInitFrame = initializer.InitFrame
		initializer.InitFrame = function(self, frame)
			baseInitFrame(self, frame)
			frame.Checkbox:ClearAllPoints()
			frame.Checkbox:SetPoint("LEFT", frame, "CENTER", 20, 0)
			frame.Text:ClearAllPoints()
			frame.Text:SetPoint("LEFT", frame, "LEFT", frame:GetIndent() + 37, 0)
			frame.Text:SetPoint("RIGHT", frame.Checkbox, "LEFT", -10, 0)
		end

		-- Option rows are shared by every addon; hand this one back the way
		-- ClassicAPI made it.
		local baseResetter = initializer.Resetter
		initializer.Resetter = function(self, frame)
			frame.Checkbox:ClearAllPoints()
			frame.Checkbox:SetPoint("LEFT", frame, "CENTER", -80, 0)
			if baseResetter then baseResetter(self, frame) end
		end
	end

	local function AddSlider(variable, key, label, tooltip, minValue, maxValue, step, onChange)
		local setting = Settings.RegisterAddOnSetting(category, variable, key, db,
			Settings.VarType.Number, label, defaults[key])
		setting:SetValueChangedCallback(function(_, value) onChange(value) end)
		local options = Settings.CreateSliderOptions(minValue, maxValue, step)
		-- Current value, shown to the right of the slider.
		options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
			return floor(value + 0.5)
		end)
		Settings.CreateSlider(category, setting, options, tooltip)
	end

	AddHeader(L["World Map"])
	AddCheckbox("MMM_ShowDropdowns", "showDropdowns", L["Show Dropdown Menus"],
		L["Show the Filter Markers and Find Marker menus on the world map."],
		ApplyDropdownVisibility)
	AddCheckbox("MMM_ShowTransportHints", "showTransportHints", L["Show Hints"],
		L["Show click hints when hovering over markers."],
		MMM.RefreshVisibleTooltip)

	AddHeader(L["Markers"])
	AddCheckbox("MMM_ShowContinentMarkers", "showContinentMarkers", L["Show Continent Markers"],
		L["Show markers on the continent maps."],
		ApplyChange)
	AddSlider("MMM_MarkerSize", "markerSize", L["Marker Size"],
		L["Change the size of the markers on the world map."],
		MMM.MARKER_SIZE_MIN, MMM.MARKER_SIZE_MAX, 1,
		MMM.ApplyMarkerSize)

	Settings.RegisterAddOnCategory(category)
	optionsCategory = category
end

-- ============================================================
-- Startup
-- ============================================================

local uiFrame = CreateFrame("Frame")
uiFrame:RegisterEvent("VARIABLES_LOADED")
uiFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
uiFrame:RegisterEvent("PLAYER_LEVEL_CHANGED")

uiFrame:SetScript("OnEvent", function()
	if event == "VARIABLES_LOADED" then
		-- Every addon and its settings are loaded: safe to look at them.
		this:UnregisterEvent("VARIABLES_LOADED")
		MMM.ResolveCompatState()
		HookPOIs()
		CreateDropdowns()
		ApplyDropdownVisibility()
		RegisterOptions()

	elseif event == "PLAYER_ENTERING_WORLD" then
		-- pfUI and ShaguTweaks set up their world map here.
		this:UnregisterEvent("PLAYER_ENTERING_WORLD")
		MMM.ResolveCompatState()
		MMM.DeferDropdownPosition()

	elseif event == "PLAYER_LEVEL_CHANGED" then
		-- Level colours in the Find Marker panel depend on the player's level.
		MMM.RefreshFindPanel()
		MMM.RefreshVisibleTooltip()
		RefreshMarkerMenu()
	end
end)

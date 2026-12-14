-- enUS

MMM = {}

local L = setmetatable({}, { __index = function(_, key) return key end })
MMM.L = L

-- World map menus
L["Filter Markers"]		= "Filter Markers"
L["Find Marker"]		= "Find Marker"
L["All Markers"]		= "All Markers"
L["Dungeons"]			= "Dungeons"
L["Raids"]				= "Raids"
L["World Bosses"]		= "World Bosses"
L["Points of Interest"]	= "Points of Interest"
L["Transport"]			= "Transport"
L["Boats"]				= "Boats"
L["Zeppelins"]			= "Zeppelins"
L["Trams"]				= "Trams"
L["Portals"]			= "Portals"
L["Transport Faction"]	= "Transport Faction"
L["Portal Faction"]		= "Portal Faction"
L["Show All"]			= "Show All"
L["Neutral"]			= "Neutral"

-- Marker names
L["Boat to %s"]			  = "Boat to %s"
L["Zeppelin to %s"]		  = "Zeppelin to %s"
L["Tram to %s"]			  = "Tram to %s"
L["Portal to %s"]		  = "Portal to %s"
L["Boats to %s & %s"]	  = "Boats to %s & %s"
L["Zeppelins to %s & %s"] = "Zeppelins to %s & %s"
L["Tram to %s & %s"]	  = "Tram to %s & %s"
L["Portal to %s & %s"]	  = "Portal to %s & %s"
L["Emerald Dragon"]		  = "Emerald Dragon"

-- Marker hints
L["Left-click:"]   = "Left-click:"
L["Right-click:"]  = "Right-click:"
L["Click:"]		   = "Click:"
L["Show the list"] = "Show the list"

-- Options
L["World Map"] = "World Map"
L["Markers"] = "Markers"
L["Show Dropdown Menus"] = "Show Dropdown Menus"
L["Show the Filter Markers and Find Marker menus on the world map."] = "Show the Filter Markers and Find Marker menus on the world map."
L["Show Hints"] = "Show Hints"
L["Show click hints when hovering over markers."] = "Show click hints when hovering over markers."
L["Show Continent Markers"] = "Show Continent Markers"
L["Show markers on the continent maps."] = "Show markers on the continent maps."
L["Marker Size"] = "Marker Size"
L["Change the size of the markers on the world map."] = "Change the size of the markers on the world map."

-- Chat messages
L["No Atlas data found for \"%s\"."] = "No Atlas data found for \"%s\"."
L["Atlas-CFM map not found for \"%s\"."] = "Atlas-CFM map not found for \"%s\"."
L["Atlas-CFM: no map for this marker."] = "Atlas-CFM: no map for this marker."
L["Atlas-CFM map not found for this marker."] = "Atlas-CFM map not found for this marker."
L["Error loading AtlasLoot data."] = "Error loading AtlasLoot data."
L["Skipped an invalid entry in MarkerData.lua: [%d], line %d of that list."] = "Skipped an invalid entry in MarkerData.lua: [%d], line %d of that list."

-- MarkerData.lua text
L[" - East"]		   = " - East"
L[" - North"]		   = " - North"
L[" - West"]		   = " - West"
L[" - Armory"]		   = " - Armory"
L[" - Cathedral"]	   = " - Cathedral"
L[" - Graveyard"]	   = " - Graveyard"
L[" - Library"]		   = " - Library"
L["Temple of "]		   = "Temple of "
L["Lower "]			   = "Lower "
L["Upper "]			   = "Upper "
L["The Hidden Reach"]  = "The Hidden Reach"
L["Side Entrance"]	   = "Side Entrance"
L["Workshop Entrance"] = "Workshop Entrance"
L["Back Gate"]		   = "Back Gate"
L["Back Entrance"]	   = "Back Entrance"
--
--  ModernMapMarkers - MarkerData.lua
--
--
--  FORMAT
--		{ zone, x, y, name, type, info, atlasID, extra, route },
--
--		zone	 Map ID: zone area ID, or -13 Kalimdor / -14 Eastern Kingdoms.
--		x, y	 Coordinates (39.9, 54.4 -> 0.399, 0.544).
--		name	 Area ID, NPC ID or table. See NAME.
--		type	 "dungeon" "raid" "worldboss" "boat" "zepp" "tram" "portal"
--		info	 "24-32", "60", "Alliance", "Horde", "Neutral", or nil.
--		atlasID  Atlas page opened on click, or nil.
--		extra	 Transport destination, "dropdown", or menu list. Optional.
--		route	 Transport link ID for continent maps. Optional.
--
--
--  NAME
--		717								The Stockade
--		{2017, "Back Gate"}				Stratholme (Back Gate)
--		{1583, 46}						Comment can be an area ID: (Burning Steppes)
--		{796, " - Library", true}		Scarlet Monastery - Library
--		{1583, "Lower ", "before"}		Lower Blackrock Spire
--		{1583, "Lower ", "before", 46}	...plus comment (Burning Steppes)
--
--		Form: {id, text, mode, comment}, mode = true / "inline" (after) or
--		"before". Typed text is shown as is unless translated in Localization:
--		L["Back Gate"] = "Hintertor"
--
--		worldboss	The ID is an NPC ID: 6109 -> Azuregos.
--					{{14888, 14889, 14890, 14887}, 438} -> Emerald Dragon
--					(Bough Shadow). NPC names may need one map open to load.
--		transport	The ID is the destination; the prefix is added:
--					1537 + "tram" -> Tram to Ironforge
--					{85, 117} + "zepp" -> Zeppelins to Tirisfal Glades &
--					Grom'gol Base Camp (needs a two-value extra, see below).
--
--
--  EXTRA
--		1519			Transport: click opens this map (-13/-14 allowed).
--		{85, 33}		Two way transport: left-click / right-click maps.
--		"dropdown"		Hide the comment on hover (multi-entrance instances).
--		{entry, ...}	Menu marker. See MENU MARKERS.
--
--  ROUTE (continent transports)
--		Same string on both ends pulses the matching dock when travelling.
--		Two-way transports take {"left-id", "right-id"}. Optional: without
--		it, a single matching return dock still pulses.
--			{-13, 0.578, 0.564, 35,  "boat", "Neutral", nil, -14, "r-b"},
--			{-14, 0.425, 0.927, 392, "boat", "Neutral", nil, -13, "r-b"},
--
--
--  MENU MARKERS
--		One icon that opens a list on click, for crowded spots.
--			{ zone, x, y, areaID, type, info, nil, { entry, entry, ... } },
--
--		Entry:				{ name, type, info, atlasID }
--		Transport entry:	{ name, type, info, nil, destination, route }
--		type and info default to the marker's own. Entries follow the
--		Filter Markers menu; the marker hides once all entries are hidden.
--
--			{-14, 0.476, 0.196, 796, "dungeon", "26-45", nil, {
--				{{796, " - Graveyard", true}, "dungeon", "26-36", 10},
--				{{796, " - Library",   true}, "dungeon", "29-39", 11},
--			}},
--			{1637, 0.50, 0.50, 1637, "zepp", "Horde", nil, {{85}, {33}}},
--
--
--  EXAMPLES
--		{1519, 0.399, 0.544, 717, "dungeon", "24-32", 14},
--		{139, 0.482, 0.219, {2017, "Back Gate"}, "dungeon", "58-60", 15},
--		{16, 0.535, 0.816, 6109, "worldboss", "60", nil},
--		{1519, 0.627, 0.097, 1537, "tram", "Alliance", nil, 1537},
--		{14, 0.512, 0.135, {85, 117}, "zepp", "Horde", nil, {85, 33}},
--		{-14, 0.427, 0.688, 717, "dungeon", "24-32", 14},
--
--  Continent markers (-13/-14) can be toggled with "Show Continent Markers"
--  and are not listed in Find Marker.
--
--
--  AREA IDS
--
--	 Kalimdor [1]  (continent map: -13)   Eastern Kingdoms [2]	(continent map: -14)
--	   331	 Ashenvale						36	 Alterac Mountains
--		16	 Azshara						45	 Arathi Highlands
--	   148	 Darkshore						 3	 Badlands
--	  1657	 Darnassus						 4	 Blasted Lands
--	   405	 Desolace						46	 Burning Steppes
--		14	 Durotar						41	 Deadwind Pass
--		15	 Dustwallow Marsh				 1	 Dun Morogh
--	   361	 Felwood						10	 Duskwood
--	   357	 Feralas					   139	 Eastern Plaguelands
--	   493	 Moonglade						12	 Elwynn Forest
--	   215	 Mulgore					   267	 Hillsbrad Foothills
--	  1637	 Orgrimmar					  1537	 Ironforge
--	  1377	 Silithus						38	 Loch Modan
--	   406	 Stonetalon Mountains			44	 Redridge Mountains
--	   440	 Tanaris						51	 Searing Gorge
--	   141	 Teldrassil					   130	 Silverpine Forest
--		17	 The Barrens				  1519	 Stormwind City
--	   400	 Thousand Needles				33	 Stranglethorn Vale
--	  1638	 Thunder Bluff					 8	 Swamp of Sorrows
--	   490	 Un'Goro Crater					47	 The Hinterlands
--	   618	 Winterspring					85	 Tirisfal Glades
--										  1497	 Undercity
--											28	 Western Plaguelands
--											40	 Westfall
--											11	 Wetlands

MMM_MarkerData = {

	-- -------------------------------------------------------------------------
	[1] = { -- Kalimdor
	-- -------------------------------------------------------------------------

		-- Dungeons
		{17, 0.423, 0.9, 491, "dungeon", "29-38", 9},
		{17, 0.462, 0.357, 718, "dungeon", "17-24", 12},
		{17, 0.508, 0.94, 722, "dungeon", "37-46", 8},
		{331, 0.141, 0.139, 719, "dungeon", "24-32", 1},
		{357, 0.648, 0.303, {2557, " - East", true}, "dungeon", "55-58", 2},
		{357, 0.771, 0.369, {2557, " - East", true, "The Hidden Reach"}, "dungeon", "55-58", 2},
		{357, 0.671, 0.34, {2557, " - East", true, "Side Entrance"}, "dungeon", "55-58", 2},
		{357, 0.624, 0.249, {2557, " - North", true}, "dungeon", "57-60", 3},
		{357, 0.604, 0.311, {2557, " - West", true}, "dungeon", "57-60", 4},
		{405, 0.291, 0.626, 2100, "dungeon", "46-55", 5},
		{440, 0.387, 0.2, 1176, "dungeon", "44-54", 13},
		{1637, 0.53, 0.486, 2437, "dungeon", "13-18", 7},
		-- Raids
		{15, 0.529, 0.777, 2159, "raid", "60", 6},
		{1377, 0.269, 0.987, {3428, "Temple of ", "before"}, "raid", "60", 11},
		{1377, 0.305, 0.987, 3429, "raid", "60", 10},
		-- World Bosses
		{16, 0.535, 0.816, 6109, "worldboss", "60", nil},
		{331, 0.937, 0.355, {{14888, 14889, 14890, 14887}, 438}, "worldboss", "60", nil},
		{357, 0.512, 0.108, {{14888, 14889, 14890, 14887}, 1111}, "worldboss", "60", nil},
		-- Transport
		-- Durotar zeppelins to Tirisfal Glades & Grom'gol Base Camp
		{14, 0.512, 0.135, {85, 117}, "zepp", "Horde", nil, {85, 33}},
		-- Theramore boat to Menethil Harbor
		{15, 0.718, 0.566, 150, "boat", "Alliance", nil, 11},
		-- Ratchet boat to Booty Bay
		{17, 0.636, 0.389, 35, "boat", "Neutral", nil, 33},
		-- Rut'theran Village boat to Auberdine
		{141, 0.552, 0.949, 442, "boat", "Alliance", nil, 148},
		-- Auberdine boats to Rut'theran Village & Menethil Harbor
		{148, 0.333, 0.399, 702, "boat", "Alliance", nil, 141},
		{148, 0.325, 0.436, 150, "boat", "Alliance", nil, 11},
		-- Feralas boats
		{357, 0.311, 0.395, 1108, "boat", "Alliance", nil, 357},
		{357, 0.431, 0.428, 1120, "boat", "Alliance", nil, 357},
		-- Kalimdor Continent Map (zone -13)
		-- Continent Dungeons
		{-13, 0.509, 0.704, 491, "dungeon", "29-38", 9},
		{-13, 0.52, 0.554, 718, "dungeon", "17-24", 12},
		{-13, 0.44, 0.353, 719, "dungeon", "24-32", 1},
		{-13, 0.533, 0.715, 722, "dungeon", "37-46", 8},
		{-13, 0.542, 0.799, 1176, "dungeon", "44-54", 13},
		{-13, 0.391, 0.579, 2100, "dungeon", "46-55", 5},
		{-13, 0.60, 0.448, 2437, "dungeon", "13-18", 7},
		{-13, 0.434, 0.675, 2557, "dungeon", "55-60", nil, {{{2557, " - North", true}, "dungeon", "57-60", 3}, {{2557, " - East", true}, "dungeon", "55-58", 2}, {{2557, " - West", true}, "dungeon", "57-60", 4}}},
		-- Continent Raids
		{-13, 0.566, 0.715, 2159, "raid", "60", 6},
		{-13, 0.41, 0.858, {3428, "Temple of ", "before"}, "raid", "60", 11},
		{-13, 0.44, 0.858, 3429, "raid", "60", 10},
		-- Continent World Bosses
		{-13, 0.627, 0.418, 6109, "worldboss", "60", nil},
		{-13, 0.565, 0.387, {{14888, 14889, 14890, 14887}, 438}, "worldboss", "60", nil},
		{-13, 0.413, 0.638, {{14888, 14889, 14890, 14887}, 1111}, "worldboss", "60", nil},
		-- Continent Transport
		-- Durotar zeppelins to Tirisfal Glades & Grom'gol Base Camp
		{-13, 0.60, 0.476, {85, 117}, "zepp", "Horde", nil, {-14, -14}, {"d-t", "d-s"}},
		-- Theramore boat to Menethil Harbor
		{-13, 0.598, 0.678, 150, "boat", "Alliance", nil, -14, "t-m"},
		-- Ratchet boat to Booty Bay
		{-13, 0.578, 0.564, 35, "boat", "Neutral", nil, -14, "r-b"},
		-- Rut'theran Village boat to Auberdine
		{-13, 0.436, 0.174, 442, "boat", "Alliance", nil, -13, "a-r"},
		-- Auberdine boats to Rut'theran Village & Menethil Harbor
		{-13, 0.439, 0.255, {702, 150}, "boat", "Alliance", nil, {-13, -14}, {"a-r", "a-m"}},
		-- Feralas boats
		{-13, 0.363, 0.693, 1108, "boat", "Alliance", nil, -13, "f-f"},
		{-13, 0.397, 0.701, 1120, "boat", "Alliance", nil, -13, "f-f"},
	},

	-- -------------------------------------------------------------------------
	[2] = { -- Eastern Kingdoms
	-- -------------------------------------------------------------------------

		-- Dungeons
		{1, 0.178, 0.392, 721, "dungeon", "29-38", 4},
		{1, 0.216, 0.3, {721, "Workshop Entrance"}, "dungeon", "29-38", 4},
		{3, 0.429, 0.13, 1337, "dungeon", "41-51", 17},
		{3, 0.657, 0.438, {1337, "Back Entrance"}, "dungeon", "41-51", 17},
		{8, 0.703, 0.55, 1477, "dungeon", "50-60", 16},
		{28, 0.69, 0.729, 2057, "dungeon", "58-60", 12},
		{40, 0.423, 0.726, 1581, "dungeon", "17-26", 3},
		{46, 0.312, 0.365, {1583, "Upper ", "before", 46}, "dungeon", "55-60", 18, "dropdown"},
		{46, 0.32, 0.39, {1583, "Lower ", "before", 46}, "dungeon", "55-60", 5, "dropdown"},
		{46, 0.328, 0.365, {1584, 46}, "dungeon", "52-60", 1, "dropdown"},
		{51, 0.379, 0.858, {1583, "Lower ", "before", 51}, "dungeon", "55-60", 5, "dropdown"},
		{51, 0.371, 0.833, {1583, "Upper ", "before", 51}, "dungeon", "55-60", 18, "dropdown"},
		{51, 0.387, 0.833, {1584, 51}, "dungeon", "52-60", 1, "dropdown"},
		{85, 0.87, 0.325, {796, " - Armory", true}, "dungeon", "32-42", 8},
		{85, 0.862, 0.295, {796, " - Cathedral", true}, "dungeon", "35-45", 9},
		{85, 0.839, 0.283, {796, " - Graveyard", true}, "dungeon", "26-36", 10},
		{85, 0.85, 0.335, {796, " - Library", true}, "dungeon", "29-39", 11},
		{130, 0.448, 0.678, 209, "dungeon", "22-30", 13},
		{139, 0.31, 0.14, 2017, "dungeon", "58-60", 15},
		{139, 0.482, 0.219, {2017, "Back Gate"}, "dungeon", "58-60", 15},
		{1519, 0.399, 0.544, 717, "dungeon", "24-32", 14},
		-- Raids
		{33, 0.53, 0.172, 1977, "raid", "60", 19},
		{46, 0.273, 0.363, {2677, 46}, "raid", "60", 2, "dropdown"},
		{46, 0.273, 0.39, {2717, 46}, "raid", "60", 6, "dropdown"},
		{51, 0.332, 0.833, {2677, 51}, "raid", "60", 2, "dropdown"},
		{51, 0.332, 0.86, {2717, 51}, "raid", "60", 6, "dropdown"},
		{139, 0.399, 0.259, 3456, "raid", "60", 7},
		-- World Bosses
		{4, 0.36, 0.753, 12397, "worldboss", "60", 7},
		{47, 0.632, 0.217, {{14888, 14889, 14890, 14887}, 356}, "worldboss", "60", nil},
		{10, 0.465, 0.357, {{14888, 14889, 14890, 14887}, 856}, "worldboss", "60", nil},
		-- Transport
		-- Menethil Harbor boats to Theramore Isle & Auberdine
		{11, 0.046, 0.572, 442, "boat", "Alliance", nil, 148},
		{11, 0.051, 0.634, 513, "boat", "Alliance", nil, 15},
		-- Grom'gol zeppelins to Tirisfal Glades & Durotar
		{33, 0.312, 0.298, {85, 14}, "zepp", "Horde", nil, {85, 14}},
		-- Booty Bay boat to Ratchet
		{33, 0.257, 0.73, 392, "boat", "Neutral", nil, 17},
		-- Tirisfal Glades zeppelins to Durotar & Grom'gol Base Camp
		{85, 0.616, 0.571, {14, 117}, "zepp", "Horde", nil, {14, 33}},
		-- Deeprun Tram
		{1519, 0.627, 0.097, 1537, "tram", "Alliance", nil, 1537},
		{1537, 0.762, 0.511, 1519, "tram", "Alliance", nil, 1519},
		-- Eastern Kingdoms Continent Map (zone -14)
		-- Continent Dungeons
		{-14, 0.428, 0.538, 721, "dungeon", "29-38", 4},
		{-14, 0.547, 0.578, 1337, "dungeon", "41-51", 17},
		{-14, 0.564, 0.764, 1477, "dungeon", "50-60", 16},
		{-14, 0.527, 0.264, 2057, "dungeon", "58-60", 12},
		{-14, 0.411, 0.791, 1581, "dungeon", "17-26", 3},
		{-14, 0.487, 0.651, 25, "dungeon", "52-60", nil, {{1584, "dungeon", "52-60", 1}, {{1583, "Lower ", "before"}, "dungeon", "55-60", 5}, {{1583, "Upper ", "before"}, "dungeon", "55-60", 18}, {2717, "raid", "60", 6}, {2677, "raid", "60", 2}}},
		{-14, 0.476, 0.196, 796, "dungeon", "26-45", nil, {{{796, " - Graveyard", true}, "dungeon", "26-36", 10}, {{796, " - Library", true}, "dungeon", "29-39", 11}, {{796, " - Armory", true}, "dungeon", "32-42", 8}, {{796, " - Cathedral", true}, "dungeon", "35-45", 9}}},
		{-14, 0.41, 0.328, 209, "dungeon", "22-30", 13},
		{-14, 0.551, 0.174, 2017, "dungeon", "58-60", 15},
		{-14, 0.427, 0.688, 717, "dungeon", "24-32", 14},
		-- Continent Raids
		{-14, 0.489, 0.826, 1977, "raid", "60", 19},
		{-14, 0.564, 0.187, 3456, "raid", "60", 7},
		-- Continent World Bosses
		{-14, 0.525, 0.84, 12397, "worldboss", "60", 7},
		{-14, 0.569, 0.281, {{14888, 14889, 14890, 14887}, 356}, "worldboss", "60", nil},
		{-14, 0.467, 0.76, {{14888, 14889, 14890, 14887}, 856}, "worldboss", "60", nil},
		-- Continent Transport
		-- Menethil Harbor boats to Theramore Isle & Auberdine
		{-14, 0.467, 0.476, {513, 442}, "boat", "Alliance", nil, {-13, -13}, {"t-m", "a-m"}},
		-- Grom'gol zeppelins to Tirisfal Glades & Durotar
		{-14, 0.436, 0.847, {85, 14}, "zepp", "Horde", nil, {-14, -13}, {"t-s", "d-s"}},
		-- Booty Bay boat to Ratchet
		{-14, 0.425, 0.927, 392, "boat", "Neutral", nil, -13, "r-b"},
		-- Tirisfal Glades zeppelins to Durotar & Grom'gol Base Camp
		{-14, 0.432, 0.222, {14, 117}, "zepp", "Horde", nil, {-13, -14}, {"d-t", "t-s"}},
		-- Deeprun Tram
		{-14, 0.45, 0.674, 1537, "tram", "Alliance", nil, -14, "s-i"},
		{-14, 0.494, 0.524, 1519, "tram", "Alliance", nil, -14, "s-i"},
    },
}
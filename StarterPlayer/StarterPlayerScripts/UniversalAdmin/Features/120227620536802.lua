return function(api)
	local zones = {
		{ title = "Grassland", color = Color3.fromRGB(87, 176, 102) },
		{ title = "Forest", color = Color3.fromRGB(42, 125, 82) },
		{ title = "Desert", color = Color3.fromRGB(206, 157, 75) },
		{ title = "Jungle", color = Color3.fromRGB(26, 147, 111) },
		{ title = "Artic", color = Color3.fromRGB(104, 177, 219) },
		{ title = "DeepOcean", zone = "Deep Ocean", color = Color3.fromRGB(47, 101, 190) },
		{ title = "DinoValley", zone = "Dino Valley", color = Color3.fromRGB(158, 120, 76) },
		{ title = "Volcano", color = Color3.fromRGB(220, 83, 61) },
		{ title = "CosmicRealm", zone = "Cosmic Realm", color = Color3.fromRGB(146, 92, 214) },
		{ title = "BambooForest", zone = "Bamboo Forest", color = Color3.fromRGB(111, 164, 74) },
		{ title = "CherryBlossom", zone = "Cherry Blossom", color = Color3.fromRGB(222, 117, 166) },
	}
	local zoneOptions = {}
	local zoneColors = {}
	for _, zone in ipairs(zones) do
		zoneOptions[#zoneOptions + 1] = zone.title
		zoneColors[zone.title] = zone.color
	end

	local selectedZone = zones[1].zone or zones[1].title
	api.setSelectedEggZone(selectedZone)

	return {
		Title = "Game Feature Preview",
		ActionColors = {
			fly = Color3.fromRGB(116, 105, 255),
			fly_speed = Color3.fromRGB(72, 82, 105),
			eggs = Color3.fromRGB(222, 117, 166),
			egg_logs = Color3.fromRGB(83, 159, 214),
			egg_area = Color3.fromRGB(63, 73, 94),
			egg_go = Color3.fromRGB(222, 117, 166),
			egg_speed = Color3.fromRGB(72, 82, 105),
			egg_return_speed = Color3.fromRGB(83, 159, 214),
			autofarm = Color3.fromRGB(99, 164, 115),
		},
		ZoneColors = zoneColors,
		Pages = {
			{
				id = "player",
				icon = "◉",
				title = "Player",
				description = "Reusable controls for player related features",
				actions = {
					{
						id = "fly",
						title = "Fly",
						description = "WASD to move, Space up, Ctrl down, Shift boost",
						kind = "toggle",
						default = false,
						run = api.setFlightEnabled,
					},
					{
						id = "fly_speed",
						title = "Fly speed",
						description = "Enter a speed from 1 to 5000",
						kind = "number",
						value = 60,
						min = 1,
						max = 5000,
						run = api.setFlySpeed,
					},
					{
						id = "sample_toggle",
						title = "Sample toggle",
						description = "A reusable on or off control",
						kind = "toggle",
						default = false,
						run = function() return true, "Preview toggle changed" end,
					},
					{
						id = "sample_action",
						title = "Sample action",
						description = "A reusable one click action button",
						kind = "button",
						buttonText = "Run",
						run = function() return true, "Preview action ran" end,
					},
				},
			},
			{
				id = "eggs",
				icon = "◎",
				title = "Eggs",
				description = "Find the nearest egg in a selected zone",
				actions = {
					{
						id = "egg_area",
						title = "Farm area",
						description = "Select which zone to search",
						kind = "dropdown",
						options = zoneOptions,
						value = selectedZone,
						onSelect = function(zone)
							selectedZone = zone
							api.setSelectedEggZone(zone)
						end,
					},
					{
						id = "egg_go",
						title = "Go to egg",
						description = "Fly to the nearest egg in this area",
						kind = "button",
						buttonText = "Go",
						run = function() return api.slideToEggInZone(selectedZone, "Go") end,
					},
					{
						id = "egg_speed",
						title = "Travel speed",
						description = "Outbound speed from 1 to 5000 studs per second",
						kind = "number",
						value = 100,
						min = 1,
						max = 5000,
						run = api.setEggTravelSpeed,
					},
					{
						id = "egg_return_speed",
						title = "Return speed",
						description = "Return speed from 1 to 5000 studs per second",
						kind = "number",
						value = 360,
						min = 1,
						max = 5000,
						run = api.setReturnTravelSpeed,
					},
					{
						id = "egg_diagnostics",
						title = "Diagnose eggs",
						description = "Print egg zones, positions, and prompt paths to Output",
						kind = "button",
						buttonText = "Scan",
						run = api.diagnoseActiveEggs,
					},
					{
						id = "autofarm",
						title = "Autofarm",
						description = "Repeat pickup and return to the saved start position",
						kind = "toggle",
						default = false,
						run = api.setAutofarmEnabled,
					},
				},
			},
			{
				id = "egg_logs",
				icon = "LOG",
				title = "Egg Logs",
				description = "Pickup sends, farm attempts, confirmations, and failures",
				actions = {},
			},
		},
	}
end

return function(api)
	return {
		Title = "Universal Admin Preview",
		Pages = {
			{
				id = "player",
				icon = "◉",
				title = "Player",
				description = "Player movement controls",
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
				},
			},
		},
	}
end

-- ModuleScript: StarterPlayerScripts/UniversalAdmin/Features/123456789
-- Replace 123456789 with this Roblox place's ID when adding its local UI actions.
-- This is a UI preview module. Callback changes are local to the testing client.

return {
	Title = "Game Feature Preview",
	Pages = {
		{
			id = "player",
			icon = "◉",
			title = "Player",
			description = "Reusable controls for player related features",
			actions = {
				{
					id = "sample_toggle",
					title = "Sample toggle",
					description = "A reusable on or off control",
					kind = "toggle",
					default = false,
					run = function(_enabled) return true, "Preview toggle changed" end,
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
			id = "world",
			icon = "◇",
			title = "World",
			description = "Put this game's world controls on a page",
			actions = {},
		},
	},
}

# Universal Admin UI prototype

This is the first, **local-only UI pass** for a reusable Roblox admin panel.
There are no `ReplicatedStorage` or server scripts in this prototype. Add the
two Luau files under `StarterPlayer > StarterPlayerScripts` in Studio:

```text
StarterPlayer
└── StarterPlayerScripts
    └── UniversalAdmin (Folder)
        ├── AdminGUI (LocalScript)
        └── Features (Folder)
            └── <placeId> (ModuleScript)
```

The LocalScript loads `Features/<game.PlaceId>`. Each place module returns a
title and pages. Pages contain generic action definitions, so the same panel
renders buttons and toggles for every place. Use RightShift to show or hide it.
The placeholder module demonstrates the schema.

```lua
return {
    Title = "My Game",
    Pages = {
        {
            id = "player",
            icon = "◉",
            title = "Player",
            description = "Player related controls",
            actions = {
                {
                    id = "example",
                    title = "Example",
                    description = "One line about the control",
                    kind = "button", -- or "toggle"
                    buttonText = "Run", -- button only
                    default = false, -- toggle only
                    run = function(enabledOrNil)
                        return true, "Done"
                    end,
                },
            },
        },
    },
}
```

Rename the example ModuleScript to the exact numeric place ID. Its `run`
callbacks are for local UI preview only; server-authoritative gameplay actions
will need a server layer when the UI design is ready.

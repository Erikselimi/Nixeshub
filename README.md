# Universal Admin local UI prototype

For a quick client-only preview, copy all of
`StarterPlayer/StarterPlayerScripts/UniversalAdmin/AdminGUI.lua` and run it in
the Roblox Studio **client** command context while a test session is running.
The script creates the panel in your local `PlayerGui`; it has no server code
and its sample actions only change the preview UI.

The panel has a sidebar, page descriptions, action search, reusable button and
toggle cards, dragging, and a RightShift show/hide shortcut. Its local flight
feature uses WASD to move, Space to rise, LeftCtrl to descend, and LeftShift
for a speed boost. Edit **Fly speed** from 10 to 200. With no movement keys
held, the velocity controller holds the character in place.

For place ID `120227620536802`, the **Eggs** page checks direct child models in
`workspace.ActiveEggs` named `EGG_<digits>` for the `Zone` attribute equal to
one of these zones: Grassland, Forest, Desert, Jungle, Artic, Deep Ocean, Dino
Valley, Volcano, Cosmic Realm, Bamboo Forest, or Cherry Blossom. Each zone has
its own named button color. A button selects the nearest match, raises the
local character 2 studs, and tweens it to 2 studs above the model pivot.

The feature/page data is at the top of the same file, so the whole preview is
one pasteable script. Add pages and actions to `featuresByPlaceId` for the game
you are testing. Later, the feature data can be moved back into separate place
ID modules when you want the full project layout again.

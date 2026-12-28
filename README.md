# Universal Admin local UI prototype

For a quick client-only preview, copy all of
`StarterPlayer/StarterPlayerScripts/UniversalAdmin/AdminGUI.lua` and run it in
the Roblox Studio **client** command context while a test session is running.
The script creates the panel in your local `PlayerGui`; it has no server code
and its sample actions only change the preview UI.

The panel has a sidebar, page descriptions, action search, reusable button and
toggle cards, dragging, and a RightShift show/hide shortcut. Its first feature
is local flight: turn on **Fly**, move with WASD, rise with Space, descend with
LeftCtrl, and hold LeftShift for a speed boost. Edit the **Fly speed** number
from 10 to 200. With no movement keys held, the velocity controller holds the
character in place.

The feature/page data is at the top of the same file, so the whole preview is
one pasteable script. Add pages and actions to `featuresByPlaceId` for the game
you are testing. Later, the feature data can be moved back into separate place
ID modules when you want the full project layout again.

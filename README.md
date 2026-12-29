# Nixeshub

Client-side Roblox UI prototype, synced from this repository into Studio with
Rojo. The project does not download or execute code from GitHub at runtime.

## Studio setup

1. Open a PowerShell terminal in this repository folder.
2. Run `rojo serve`.
3. Open the target Roblox Studio experience and select **Connect** in the Rojo
   plugin. The Rojo CLI is already installed on the development machine; run
   `rojo plugin install` if the Studio plugin needs to be installed again.
4. Start a Play test. `Bootstrap.client.lua` loads the shared `AdminGUI` module
   from `StarterPlayerScripts`.

The Rojo project mapping is in `default.project.json`. All admin UI code is
under `StarterPlayer/StarterPlayerScripts/UniversalAdmin`, so it stays on the
client. GitHub is used for source control and review; it is not the live code
loader.

## Adding a place feature

Add a ModuleScript source file named `<PlaceId>.lua` to
`StarterPlayer/StarterPlayerScripts/UniversalAdmin/Features`. The module should
return a function that accepts the API table and returns a feature definition
with `Title` and `Pages`. The shared GUI chooses the module matching
`game.PlaceId`.

Available shared API callbacks currently include:

- `setFlightEnabled(enabled)`
- `setFlySpeed(speed)`

The reusable UI supports buttons, toggles, dropdowns, number fields, and
sliders. Number fields apply on focus lost and clamp to their configured range.

## Current place features

- `93883679965128`: Player page with Fly and a typed Fly speed field from 1 to
  5000.
- `120227620536802`: existing player and egg preview features, including egg
  attempt logs and configurable travel speeds.

The egg behavior remains a client-side test prototype. Pickup confirmation and
gameplay authorization depend on the experience's server implementation.

# Slow Hub - Animemon

by onetime.999 · v3.9

```lua
getgenv().AnimemonWebhook = "YOUR_WEBHOOK_URL" -- optional
loadstring(game:HttpGet("https://raw.githubusercontent.com/oneTime999/Animemon/main/SlowHub.lua"))()
```

Tabs:

- **Steps**: Auto Walk for daycare steps (pauses by itself in battles, Auto Alpha and Auto Gyomei), anti-AFK, auto reconnect.
- **Battle**: Auto Battle (strongest move against each wild Animon, orb by catch rules, flee list) and Auto Alpha (goes to each picked Alpha's grass, stays inside it, fights the Alpha, then the next one).
- **Gyomei**: Auto Gyomei, the Hashira Stone Pillar trial in a loop (team slot and move are configurable). Start beside Goto or Gyomei; the v3.9 flow follows the recorded menus, waits up to 45 seconds for loading, and uses the repeat menu after rewards.
- **Teleport**: Centers, Shops, Gyms, Raids & Bosses, Hashira, NPCs & Services, Farming, Alphas, Hunt Animemon, EV Training and Maps, with search, Back, Nearest Center and Heal now. Live buttons for the Broly red rift, Garou and the Alpha Swarm. The places are static tables made from the game's map data (`-- TP DATA BEGIN` ... `-- TP DATA END`).
- **Chest Farm**: one toggle loots everything in Items & Chests (198 chests and items): teleports to each one, steps onto it, fires any prompt nearby, waits out battles and comes back when the run is done.
- **Misc**: position (copy), Rejoin, Server hop, Shiny alert.
- **Performance**: low graphics, remove textures, disable 3D, FPS cap.
- **Webhook**: Discord reports (daycare, battles, Gyomei trials) and alerts.

The changelog is in the About section of the Misc tab.

## Gyomei action recorder — diagnostic only

Turn off Auto Gyomei and the other automation before recording a manual trial.
Run the following command in the same client where you run Slow Hub:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/oneTime999/Animemon/main/GyomeiRecorder.lua"))()
```

Play the trial normally, including the menu, team selection, moves and reward screen. Repeat the trial once before stopping if possible.
Stop and save with:

```lua
getgenv().GyomeiRecorderStop()
```

Send the single `Gyomei_Acoes_*.json` file from your executor's workspace.
It saves locally every three seconds and again when stopped. It records visible
game menu panels, button paths/labels, taps, map tile changes and the Slow Hub
Gyomei status. Version 2.1 uses UI events only for trial actions. It removes
the v2.0 network observer because it may interfere with starting the trial.
Restart Roblox once after using v2.0, even if you stopped recording.

Optional: `getgenv().GyomeiRecorderStatus()` checks progress;
`getgenv().GyomeiRecorderMark("stuck here")` marks a problem;
`getgenv().GyomeiRecorderCopy()` copies the JSON if supported by your executor.

The file is limited to around 3 MB or 6,000 events. The recorder can be tested
with the standalone Lua mock in `tests/GyomeiRecorder_test.lua` (run from the
repository root). The mock does not simulate a real Roblox session.

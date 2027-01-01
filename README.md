# Slow Hub - Animemon

by onetime.999 · v3.11

```lua
getgenv().AnimemonWebhook = "YOUR_WEBHOOK_URL" -- optional
loadstring(game:HttpGet("https://raw.githubusercontent.com/oneTime999/Animemon/main/SlowHub.lua"))()
```

PcdFnlBossUI 1.2 adds stacked touch controls, on-demand dropdowns and bounded window dragging.
Open **Performance** (**Perf** on mobile) → **Diagnostics** to check the UI version, window size, preference writes and UI refresh errors. Preferences are written in batches every 350 ms when changed and flushed on unload. Gyomei still uses the visual trial flow.

Run `texlua tests/Preferences_test.lua` and `texlua tests/GyomeiFlow_test.lua` from the repository root for local simulation tests.

Tabs:

- **Steps**: Auto Walk for daycare steps (pauses by itself in battles, Auto Alpha and Auto Gyomei), anti-AFK, auto reconnect.
- **Battle**: Auto Battle (strongest move against each wild Animon, orb by catch rules, flee list) and Auto Alpha (goes to each picked Alpha's grass, stays inside it, fights the Alpha, then the next one).
- **Gyomei**: Auto Gyomei, the Hashira Stone Pillar trial in a loop (team slot and move are configurable). Start beside Goto or Gyomei; the v3.11 flow recognizes nested Talk buttons and individual move rows, follows the recorded menus, waits up to 45 seconds for loading, and uses the repeat menu after rewards.
- **Teleport**: Centers, Shops, Gyms, Raids & Bosses, Hashira, NPCs & Services, Farming, Alphas, Hunt Animemon, EV Training and Maps, with search, Back, Nearest Center and Heal now. Live buttons for the Broly red rift, Garou and the Alpha Swarm. The places are static tables made from the game's map data (`-- TP DATA BEGIN` ... `-- TP DATA END`).
- **Chest Farm**: one toggle loots everything in Items & Chests (198 chests and items): teleports to each one, steps onto it, fires any prompt nearby, waits out battles and comes back when the run is done.
- **Misc**: position (copy), Rejoin, Server hop, Shiny alert.
- **Performance**: low graphics, remove textures, disable 3D, FPS cap.
- **Webhook**: Discord reports (daycare, battles, Gyomei trials) and alerts.

The changelog is in the About section of the Misc tab.

## Gyomei action recorder — diagnostic only

Restart Roblox after using an older recorder. For an isolated test, run only the recorder.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/oneTime999/Animemon/main/GyomeiRecorder.lua"))()
```

Version 2.4 listens only for touch and mouse input over Canvas/Dialog and Canvas/Touch.
At each input it also reads known trial panels, up to 120 UI nodes and 12 buttons. The containsTap flag on each button is a geometric estimate only.\nIt keeps the top hit and up to four possible underlying buttons or labels, plus elapsed time. Candidates may be covered by another layer. A tap does not prove that
the server accepted an action. No remote interception, button listeners, polling or autosaves.
Up to 1,000 records are kept in memory. Stop before leaving to save a single Gyomei_Acoes_*.json file.

```lua
getgenv().GyomeiRecorderStop()
```

Use GyomeiRecorderStatus() to check progress, GyomeiRecorderMark("timeout") to mark a problem
or GyomeiRecorderCopy() to copy the JSON manually. Review the file before sharing.

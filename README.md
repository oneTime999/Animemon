# Slow Hub - Animemon

by onetime.999 · v3.8

```lua
getgenv().AnimemonWebhook = "YOUR_WEBHOOK_URL" -- optional
loadstring(game:HttpGet("https://raw.githubusercontent.com/oneTime999/Animemon/main/SlowHub.lua"))()
```

Tabs:

- **Steps**: Auto Walk for daycare steps (pauses by itself in battles, Auto Alpha and Auto Gyomei), anti-AFK, auto reconnect.
- **Battle**: Auto Battle (strongest move against each wild Animon, orb by catch rules, flee list) and Auto Alpha (goes to each picked Alpha's grass, stays inside it, fights the Alpha, then the next one).
- **Gyomei**: Auto Gyomei, the Hashira Stone Pillar trial in a loop (team slot and move are configurable).
- **Teleport**: Centers, Shops, Gyms, Raids & Bosses, Hashira, NPCs & Services, Farming, Alphas, Hunt Animemon, EV Training and Maps, with search, Back, Nearest Center and Heal now. Live buttons for the Broly red rift, Garou and the Alpha Swarm. The places are static tables made from the game's map data (`-- TP DATA BEGIN` ... `-- TP DATA END`).
- **Chest Farm**: one toggle loots everything in Items & Chests (198 chests and items): teleports to each one, steps onto it, fires any prompt nearby, waits out battles and comes back when the run is done.
- **Misc**: position (copy), Rejoin, Server hop, Shiny alert.
- **Performance**: low graphics, remove textures, disable 3D, FPS cap.
- **Webhook**: Discord reports (daycare, battles, Gyomei trials) and alerts.

The changelog is in the About section of the Misc tab.

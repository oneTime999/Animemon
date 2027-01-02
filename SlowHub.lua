-- Slow Hub | Animemon  -  by onetime.999
-- Chest Farm (loot every chest and item), Auto Walk (daycare steps), Wild battles,
-- Auto Alpha, Auto Gyomei (Hashira trial), anti-AFK, auto reconnect, Discord reports and low graphics.

local VERSION = "v3.12.1"
local CHANGES = table.concat({
	"v3.12.1",
	"• Webhook delivery status and a pause after a missing destination (HTTP 404).",
	"v3.12",
	"• Gyomei: faster menu checks, bounded recovery and live phase timing.",
	"• Compact touch navigation, clearer trial controls and Discord delivery status.",
	"v3.11",
	"• Mobile controls, faster tab changes and on-demand dropdown lists.",
	"• Reduced settings writes, background UI work and added session diagnostics.",
	"v3.10",
	"• Auto Gyomei recognizes nested Talk controls and stable move rows. Waits for the reward button.",
	"v3.9",
	"• Auto Gyomei follows the recorded game menus, waits up to 45 seconds for the trial, and repeats from Gyomei.",
	"• One input loop, visible dialogue buttons and the complete move grid; no direct trial call or move rewrite.",
	"v3.8",
	"• Chest Farm (Teleport tab): one toggle loots everything in Items & Chests — teleports to each",
	"  chest and item, steps onto it, fires any prompt nearby, waits out battles and comes back at the end.",
	"• Auto Walk pauses while the Chest Farm runs. README updated to v3.8.",
	"v3.7",
	"• Webhook: new toggle Gyomei progress. Every report shows your Hashira rank, your merit,",
	"  how much is left for the next rank and about how many trials and how long that takes.",
	"  It also warns on Discord when you reach a new rank. Auto Gyomei itself did not change.",
	"v3.6",
	"• Teleport: new Side Quests (48 places, in front of whoever gives each quest) and Dragon Balls",
	"  (where each ball waits on the first hunt). From your modules dump (21/12).",
	"• Items & Chests now say what is inside (Gold Bar, Senzu Bean x2...) and include the special",
	"  chests (Gyomei's Rosary, Stat Manuals...). Type an item name in Search to find it.",
	"• Live: Legendary raid of the fortnight (Ace / Enel), its storms (3 a day) and Shiny Weekend,",
	"  plus a Legendary storm alert (screen and Discord).",
	"v3.5",
	"• Teleport places rebuilt from your locations dump (21/12): 13 categories, 526 places.",
	"• New: Muzan Quest (spots, gears, daily hunters, Kyogai, targets, flowers, people to ask, letters)",
	"  and Items & Chests (175 chests and items lying on the maps).",
	"• Alpha Swarm reads the game's own schedule: shows the live map and the next one.",
	"• Position also read from the player's attributes if the game data is not found.",
	"v3.4",
	"• New Teleport tab: Centers, Shops, Gyms, Raids & Bosses, Hashira, NPCs & Services, Farming, Alphas,",
	"  Hunt Animemon (best grass for each one), EV Training (best grass per stat) and Maps.",
	"  Everything comes from the game's map data, so nothing is searched while you play.",
	"• Search box, Back to where I was, Nearest Center and Heal now (talks to the counter, comes back).",
	"• Live: Broly red rift, Garou (grass and NPC) and Alpha Swarm, read from the game.",
	"• New Misc tab: your position (copy it), Rejoin, Server hop and Shiny alert.",
	"• Alpha grass spots avoid trainers' sight lines (Hanami and Chad spots moved).",
	"v3.3",
	"• While every picked Alpha is respawning, Auto Walk keeps making daycare steps.",
	"• Discord alert when an Alpha is beaten or caught; Alpha count in the reports.",
	"• Auto reload on the next server happens once per session and only with Auto Reconnect on.",
	"• Goto's talk button is found by its exact place on screen.",
	"v3.2",
	"• Auto Alpha waits the real respawn before going back to an Alpha it beat (30 min, 2 h if caught;",
	"  3 min / 8 min during the Alpha Swarm hours) and hunts the other picked Alphas meanwhile.",
	"v3.1",
	"• Auto Alpha walks only on the encounter tiles of each grass (no more pushing into walls or NPCs).",
	"• Bakugo's spot no longer lands on an NPC; bigger grass patches for Kiba, Greed and Kanao.",
	"v3.0",
	"• Auto Gyomei starts the trial with the same server call the game uses after SIM (no more talking to Goto).",
	"  If the server refuses 3 times, it goes back to the menu route by itself.",
	"• Teleports inside the same map now really move you (Auto Alpha and Gyomei used to get stuck).",
	"• Auto Walk pauses while Auto Alpha or Auto Gyomei are on; Auto Alpha pauses while Auto Gyomei is on.",
	"• Battle text skipper no longer taps during raids (it could hit the wrong button).",
	"• Auto Battle 'Auto' move = strongest move against that wild Animon (power, accuracy, STAB, type).",
	"• Tabs split: Steps, Battle, Gyomei, Performance, Webhook.",
}, "\n")

local genv = (getgenv and getgenv()) or _G
if genv.SlowHubAnimemonStop then
	pcall(genv.SlowHubAnimemonStop)
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local VirtualUser = game:GetService("VirtualUser")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local LocalPlayer = Players.LocalPlayer
local GameFolder = ReplicatedStorage:WaitForChild("AventuraAnime", 20)
if not GameFolder or not GameFolder:WaitForChild("Client", 20) or not GameFolder:WaitForChild("Data", 20) then
	warn("[SlowHub] Game data unavailable. Wait for Animemon to load before starting.")
	return
end

local function normalizeWebhookUrl(v)
	if type(v) ~= "string" then return "" end
	v = v:match("^%s*(.-)%s*$") or ""
	v = v:gsub("[\r\n\t]", "")
	if v == "" or v == "YOUR_WEBHOOK_URL" then return "" end
	-- aceita links completos do Discord webhook
	if not v:match("^https?://") then return "" end
	return v
end
local WEBHOOK_URL = normalizeWebhookUrl(genv.AnimemonWebhook)
local FLUENT_URL = "https://raw.githubusercontent.com/oneTime999/PcdFnlBossUI/main/main.lua"
local CONFIG_FILE = "SlowHub_Animemon.json"
local SCRIPT_URL = "https://raw.githubusercontent.com/oneTime999/Animemon/main/SlowHub.lua"

-- Shared compatibility state from earlier runs.
local Shared = genv.__slowHubShared or {}
genv.__slowHubShared = Shared

local alive = true
local connections = {}
local function track(c)
	connections[#connections + 1] = c
	return c
end

---------------------------------------------------------------- config
local Config = {
	Theme = "Slow",
	AutoWalk = false,
	Axis = "Horizontal",
	HoldTime = 0.1,
	AntiAfk = true,
	WebhookEnabled = true,
	WebhookInterval = 30,
	WebhookAlerts = true,
	WebhookGyomei = true,
	WebhookEachTrial = false,
	WebhookShowName = true,
	NoTextures = false,
	LowGraphics = false,
	No3D = false,
	FpsCap = 30,
	AutoReconnect = true,
	AutoBattle = true,
	OnlyItachi = true,
	AutoFarmItachi = true,
	PPHealMode = "HealCenter", -- "HealCenter" ou "SwapMoves"
	PPPartySlot = 1,
	PPEquipSlot = 2,
	PPLearnedRow = 1,
	PPLearnedCol = 2,
	MoveSlot = "Auto",
	Orb = "orbe",
	CatchIf = { pesos_treino = true },
	FleeFrom = "chad",
	AutoAlpha = false,
	AlphaTargets = {},
	AlphaFleeOthers = true,
	AlphaWaitMin = 5,
	AutoGyomei = false,
	GyomeiSlot = 1,
	GyomeiMove = 2,
	HealBack = true,
	AutoChests = false,
	ShinyAlert = true,
	StormAlert = false,
}
pcall(function()
	if isfile and isfile(CONFIG_FILE) then
		for k, v in pairs(HttpService:JSONDecode(readfile(CONFIG_FILE))) do
			if Config[k] ~= nil and type(v) == type(Config[k]) then
				Config[k] = v
			end
		end
	end
end)
-- SETTINGS CHECK BEGIN
Config.HoldTime = math.clamp(Config.HoldTime, 0.1, 5)
Config.WebhookInterval = math.clamp(math.floor(Config.WebhookInterval), 5, 180)
Config.FpsCap = math.clamp(math.floor(Config.FpsCap), 10, 60)
Config.AlphaWaitMin = math.clamp(math.floor(Config.AlphaWaitMin), 1, 30)
if Config.Axis ~= "Horizontal" and Config.Axis ~= "Vertical" then Config.Axis = "Horizontal" end
if Config.GyomeiSlot%1 ~= 0 or Config.GyomeiSlot < 1 or Config.GyomeiSlot > 6 then Config.GyomeiSlot = 1 end
if Config.GyomeiMove%1 ~= 0 or Config.GyomeiMove < 1 or Config.GyomeiMove > 4 then Config.GyomeiMove = 2 end
if Config.AutoAlpha or Config.AutoGyomei then Config.AutoChests = false end
-- SETTINGS CHECK END
local Saved = {}
for k, v in pairs(Config) do
	Saved[k] = v
end
local loading = true
-- SETTINGS WRITE BEGIN
local prefs = {pending = false, status = "Unchanged", writes = 0, uiErrors = 0}
function prefs.flush()
	if not prefs.pending then return end
	prefs.pending = false
	if type(writefile) ~= "function" then prefs.status = "Session only"; return end
	local ok = pcall(function()
		writefile(CONFIG_FILE, HttpService:JSONEncode(Config))
	end)
	if ok then
		prefs.status = "Saved"
		prefs.writes = prefs.writes + 1
	else
		prefs.status = "Save failed"
		warn("[SlowHub] Could not save preferences")
	end
end
local function saveConfig()
	if loading or not alive or prefs.pending then return end
	prefs.pending = true
	task.delay(0.35, function()
		if alive then prefs.flush() end
	end)
end
-- SETTINGS WRITE END

---------------------------------------------------------------- game data
local function safeRequire(module)
	if not module then
		return nil
	end
	local result, done = nil, false
	task.spawn(function()
		local ok, value = pcall(require, module)
		if ok then
			result = value
		end
		done = true
	end)
	local waited = 0
	while not done and waited < 15 do
		waited = waited + task.wait(0.1)
	end
	return result
end

local GameData = safeRequire(GameFolder:WaitForChild("Data")) or {}
local Species = GameData.Species or {}
local Moves = GameData.Moves or {}

-- the game's live save/state table (location, party, daycare, inBattle...)
local State
pcall(function()
	local chapter = safeRequire(GameFolder.Client:FindFirstChild("Capitulo1"))
	local getUpvalues = (debug and debug.getupvalues) or getupvalues
	for _, value in pairs(getUpvalues(chapter.A3.crecheStep)) do
		if typeof(value) == "table" and typeof(rawget(value, "flags")) == "table" then
			State = value
		end
	end
end)

local function location()
	if State and State.location then
		return State.location
	end
	-- fallback: the game also mirrors your position on the player's attributes
	local map = LocalPlayer:GetAttribute("AA_Map")
	if type(map) == "string" then
		return { map = map, x = LocalPlayer:GetAttribute("AA_X"), y = LocalPlayer:GetAttribute("AA_Y"), dir = LocalPlayer:GetAttribute("AA_Dir") }
	end
end

local function inBattle()
	return State and State.inBattle and true or false
end

-- raid state (filled by the RaidBattle hook further down)
local raid = { on = false, id = nil, startedAt = 0, endedAt = 0 }

local function daycareMons()
	local daycare = State and State.flags and State.flags.a3_creche
	if typeof(daycare) == "table" and typeof(daycare.mons) == "table" then
		return daycare.mons
	end
	return {}
end

local Growth = {
	medium_slow = function(n) return 1.2 * n ^ 3 - 15 * n ^ 2 + 100 * n - 140 end,
	medium_fast = function(n) return n ^ 3 end,
	slow = function(n) return 1.25 * n ^ 3 end,
	fast = function(n) return 0.8 * n ^ 3 end,
}
local MAX_LEVEL = 150

local function expFor(growth, level)
	if level <= 1 then
		return 0
	end
	return math.max(0, math.floor((Growth[growth] or Growth.medium_fast)(level)))
end

local function speciesName(id)
	local entry = Species[id]
	return (entry and entry.name) or (tostring(id or "?"):gsub("_", " "):gsub("^%l", string.upper))
end

local function monInfo(slot)
	local mon = slot.mon or {}
	local growth = (Species[mon.species] or {}).growth or "medium_fast"
	local level = tonumber(mon.level) or 1
	local exp = tonumber(mon.exp) or 0
	if exp < expFor(growth, level) then
		exp = expFor(growth, level) + exp
	end
	local steps = tonumber(slot.steps) or 0
	local total = exp + steps
	local projected = level
	while projected < MAX_LEVEL and expFor(growth, projected + 1) <= total do
		projected = projected + 1
	end
	local missing = projected < MAX_LEVEL and (expFor(growth, projected + 1) - total) or 0
	return {
		name = speciesName(mon.species),
		level = level,
		projected = projected,
		steps = steps,
		missing = missing,
	}
end

local function fmt(n)
	n = math.floor(tonumber(n) or 0)
	local s = tostring(math.abs(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return (n < 0 and "-" or "") .. s
end

local function duration(seconds)
	seconds = math.max(0, math.floor(seconds))
	local h, m = math.floor(seconds / 3600), math.floor(seconds % 3600 / 60)
	if h >= 24 then
		return ("%dd %dh"):format(math.floor(h / 24), h % 24)
	end
	if h > 0 then
		return ("%dh %02dm"):format(h, m)
	end
	return ("%dm %02ds"):format(m, seconds % 60)
end

---------------------------------------------------------------- input helpers
local Fluent
for attempt = 1, 3 do
	local ok, result = pcall(function()
		return loadstring(game:HttpGet(FLUENT_URL))()
	end)
	if ok and type(result) == "table" and type(result.CreateWindow) == "function" then
		Fluent = result
		break
	end
	if attempt < 3 then task.wait(attempt) end
end
if not Fluent then
	warn("[SlowHub] could not load the UI library")
	return
end

local notify = function() end -- on-screen message; set once the UI is loaded
local function press(key, down)
	pcall(function()
		VirtualInputManager:SendKeyEvent(down, key, false, game)
	end)
end

local function tapKey(key, hold)
	press(key, true)
	task.wait(hold or 0.06)
	press(key, false)
end

local function releaseAll()
	for _, key in ipairs({ Enum.KeyCode.A, Enum.KeyCode.D, Enum.KeyCode.W, Enum.KeyCode.S }) do
		press(key, false)
	end
end

local function tapScreen(fx, fy)
	local cam = workspace.CurrentCamera
	local size = cam and cam.ViewportSize or Vector2.new(800, 600)
	local x, y = size.X * fx, size.Y * fy
	pcall(function()
		VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 0)
		VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 0)
	end)
end

---------------------------------------------------------------- teleport
-- Uses the game's own warp. Inside the same map the game's warp does nothing,
-- so in that case the character is moved straight to the tile (same as the tp scripts).
local Overworld = safeRequire(GameFolder.Client:FindFirstChild("Overworld", true))
local Overworld3D = safeRequire(GameFolder.Client:FindFirstChild("Overworld3D", true))

local function warpTo(map, x, y, dir)
	local loc = location()
	if not loc then
		return false
	end
	if loc.map == map and loc.x == x and loc.y == y then
		return true
	end
	if Overworld and Overworld.warp then
		pcall(Overworld.warp, map, x, y, dir or "down")
	end
	local waited = 0
	while alive and waited < 8 do
		loc = location()
		if loc and loc.map == map and (loc.x ~= nil) then
			break
		end
		waited = waited + task.wait(0.2)
	end
	task.wait(0.4)
	loc = location()
	if not loc or loc.map ~= map then
		return false
	end
	if loc.x == x and loc.y == y then
		return true
	end
	-- same map: move the character to the tile ourselves
	local origin = Overworld3D and Overworld3D.ORIGIN and Overworld3D.ORIGIN[map]
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if origin and hrp then
		loc.x, loc.y = x, y
		if dir then
			loc.dir = dir
		end
		hrp.CFrame = CFrame.new(origin.X + x * 4 + 2, hrp.Position.Y, origin.Z + y * 4 + 2)
		return true
	end
	return false
end

---------------------------------------------------------------- auto walk
local walkStart, walkAccumulated = nil, 0
local pauseUntil = 0
local stepsPerSecond = 0
local sessionSteps = 0
local antiAfkCount = 0
local startSteps = {}

local function walkTime()
	return walkAccumulated + (walkStart and (os.clock() - walkStart) or 0)
end

local function keys()
	if Config.Axis == "Horizontal" then
		return Enum.KeyCode.D, Enum.KeyCode.A
	end
	return Enum.KeyCode.S, Enum.KeyCode.W
end

local function setWalking(on)
	if on and not walkStart then
		walkStart = os.clock()
	elseif not on and walkStart then
		walkAccumulated = walkTime()
		walkStart = nil
		releaseAll()
	end
end

-- Auto Walk only runs when nothing else is driving the character
local alphaWaiting = false -- Auto Alpha is only waiting for respawns: walking is free again
local farm = { running = false } -- Chest Farm state; running keeps Auto Walk off while it loots
local function walkAllowed()
	return Config.AutoWalk and (not Config.AutoAlpha or alphaWaiting) and not Config.AutoGyomei and not raid.on
		and not farm.running and os.clock() >= pauseUntil and not inBattle()
end

task.spawn(function()
	local side = true
	while alive do
		if walkAllowed() then
			local a, b = keys()
			local key = side and a or b
			press(key, true)
			local held, target = 0, Config.HoldTime * (0.9 + math.random() * 0.2)
			while held < target and alive and walkAllowed() do
				held = held + task.wait(0.05)
			end
			press(key, false)
			side = not side
			task.wait(0.05)
		else
			task.wait(0.2)
		end
	end
	releaseAll()
end)

---------------------------------------------------------------- anti-afk
track(LocalPlayer.Idled:Connect(function()
	if not Config.AntiAfk then
		return
	end
	antiAfkCount = antiAfkCount + 1
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new())
	end)
end))

task.spawn(function()
	while alive do
		for _ = 1, 600 do
			if not alive then
				return
			end
			task.wait(1)
		end
		if Config.AntiAfk then
			pcall(function()
				VirtualUser:CaptureController()
				VirtualUser:ClickButton2(Vector2.new())
			end)
		end
	end
end)

---------------------------------------------------------------- counters (shown in the UI and in the webhook)
local battleStats = { won = 0, caught = 0, fled = 0, threw = false, lastFoe = "", alphaWon = 0, alphaCaught = 0 }
local gy = { phase = "idle", since = os.clock(), resets = 0, status = "Off", runs = 0, bp = nil, merit = 0 }

---------------------------------------------------------------- Gyomei progress (for the webhook)
-- Read only. The same question the game's training screens ask the server (Arco53 _info):
-- AventuraAnimeStore.Call:InvokeServer("treinoInfo") -> { ok = true, htp = { m = merit, r = rank, p = BP, ... } }
-- Ranks and the merit each one needs come from the game's own TreinoHashiraData.
local HTData
local gyTrack = { meritStart = nil, runsStart = nil, times = {}, lastRuns = 0, rank = nil }
local function readTrainingInfo()
	local store = ReplicatedStorage:FindFirstChild("AventuraAnimeStore")
	local call = store and store:FindFirstChild("Call")
	if not call then
		return nil
	end
	local ok, r = pcall(function()
		return call:InvokeServer("treinoInfo")
	end)
	if ok and type(r) == "table" and r.ok and type(r.htp) == "table" then
		return r.htp
	end
end
local function trainingInfo()
	-- A delayed optional progress lookup must not hold the Discord queue.
	if not gyTrack.busy and os.clock() >= (gyTrack.nextRead or 0) then
		gyTrack.busy = true
		task.spawn(function()
			local ok, data = pcall(readTrainingInfo)
			if ok and data then gyTrack.latest, gyTrack.updated = data, os.clock() end
			gyTrack.nextRead, gyTrack.busy = os.clock()+4, false
		end)
	end
	local untilTime = os.clock()+1.2
	while alive and gyTrack.busy and os.clock()<untilTime do task.wait(0.1) end
	if gyTrack.updated and os.clock()-gyTrack.updated < 20 then return gyTrack.latest end
end
local function trainingRanks()
	if HTData == nil then
		HTData = safeRequire(GameFolder:FindFirstChild("TreinoHashiraData")) or false
	end
	return HTData and type(HTData.RANKS) == "table" and HTData.RANKS or nil
end
local function gyomeiProgress()
	local info = trainingInfo()
	if not info then
		return nil
	end
	local merit = math.floor(tonumber(info.m) or 0)
	local p = { merit = merit }
	local ranks = trainingRanks()
	if ranks then
		local idx = tonumber(info.r)
		if not (idx and ranks[idx]) then
			idx = 1
			for i, r in ipairs(ranks) do
				if merit >= (tonumber(r.merito) or 0) then
					idx = i
				end
			end
		end
		p.rankIndex, p.rank = idx, ranks[idx] and ranks[idx].nome
		local nextRank = ranks[idx + 1]
		if nextRank then
			p.nextName, p.nextMerit = nextRank.nome, tonumber(nextRank.merito)
			p.missing = p.nextMerit and math.max(0, p.nextMerit - merit)
		end
	end
	if gyTrack.meritStart == nil then
		gyTrack.meritStart, gyTrack.runsStart = merit, gy.runs
		gyTrack.rank = p.rankIndex
	end
	p.gained = merit - gyTrack.meritStart
	p.runs = gy.runs - gyTrack.runsStart
	local times = gyTrack.times
	if #times >= 2 then
		p.perRun = (times[#times] - times[1]) / (#times - 1)
	end
	if p.runs > 0 and p.gained > 0 then
		p.meritPerRun = p.gained / p.runs
	else
		-- nothing measured yet: what the game's own table gives for clearing the Stone Pillar
		local prize = HTData and type(HTData.PREMIO_PROVA) == "table" and HTData.PREMIO_PROVA.gyomei
		p.tableMerit = type(prize) == "table" and tonumber(prize.meritoFim) or nil
	end
	return p
end
local function gyomeiField()
	local p = gyomeiProgress()
	if not p then
		return { name = "🪨 Gyomei", value = "No training data (the server did not answer).", inline = false }
	end
	local lines = {
		("Rank: **%s** • Merit **%s**%s"):format(p.rank or "?", fmt(p.merit), p.nextMerit and (" / " .. fmt(p.nextMerit)) or ""),
	}
	if p.missing then
		local each = p.meritPerRun or p.tableMerit
		local trials = (each and each > 0) and math.ceil(p.missing / each) or nil
		local eta = (trials and p.perRun) and duration(trials * p.perRun) or nil
		lines[#lines + 1] = ("**%s** merit to %s%s%s"):format(fmt(p.missing), p.nextName or "?",
			trials and (" • ~" .. fmt(trials) .. " trials") or "", eta and (" • ~" .. eta) or (trials and " • time shows after 2 trials" or ""))
	elseif p.rankIndex and not p.nextName then
		lines[#lines + 1] = "Highest rank!"
	end
	if p.runs > 0 then
		lines[#lines + 1] = ("This session: %d trials • %s%s merit%s"):format(p.runs, p.gained > 0 and "+" or "", fmt(p.gained),
			p.perRun and (" • " .. duration(p.perRun) .. " per trial") or "")
		if p.gained <= 0 and p.runs >= 2 then
			lines[#lines + 1] = "⚠ No merit from these trials: the game only gives merit when you fight at your own rank."
		end
	end
	return { name = "🪨 Gyomei", value = table.concat(lines, "\n"), inline = false }
end

---------------------------------------------------------------- webhook
local httpRequest = (syn and syn.request) or (http and http.request) or http_request or request
local lastWebhook = WEBHOOK_URL=="" and "Not configured" or "Ready"

-- REPORT BEGIN
local function reportBody(title, color, warning)
	local fields = {}
	for i, slot in ipairs(daycareMons()) do
		local info = monInfo(slot)
		local gained = math.max(0, info.steps - (startSteps[i] or info.steps))
		local eta = (info.projected < MAX_LEVEL and stepsPerSecond > 0) and duration(info.missing / stepsPerSecond) or "-"
		fields[#fields + 1] = {
			name = ("%s - Lv %d%s"):format(info.name, info.level, info.projected > info.level and (" → %d"):format(info.projected) or ""),
			value = ("Steps: **%s** (+%s this session)\nTo next level: **%s XP** • ~%s"):format(
				fmt(info.steps), fmt(gained), fmt(info.missing), eta),
			inline = true,
		}
	end
	if #fields == 0 then
		fields[1] = { name = "Daycare", value = "No Animon in the daycare." }
	end
	local extra = {}
	if battleStats.won + battleStats.caught + battleStats.fled > 0 then
		extra[#extra + 1] = ("⚔ Battles: %d won • %d caught • %d fled"):format(battleStats.won, battleStats.caught, battleStats.fled)
	end
	if battleStats.alphaWon + battleStats.alphaCaught > 0 then
		extra[#extra + 1] = ("🦖 Alphas: %d beaten • %d caught"):format(battleStats.alphaWon, battleStats.alphaCaught)
	end
	if Config.WebhookGyomei and gy.runs > 0 then
		extra[#extra + 1] = ("🪨 Gyomei: %d trials%s"):format(gy.runs, gy.bp and (" • BP " .. fmt(gy.bp)) or "")
	end
	fields[#fields + 1] = {
		name = "Session",
		inline = false,
		value = ("⏱ **%s** walking • 👣 **%s** steps • ⚡ **%.1f**/s (~%s/h)\n%s • anti-AFK triggered %dx%s"):format(
			duration(walkTime()), fmt(sessionSteps), stepsPerSecond, fmt(stepsPerSecond * 3600),
			walkAllowed() and "🟢 walking" or (Config.AutoWalk and "⏸ paused" or "🔴 stopped"), antiAfkCount,
			#extra > 0 and ("\n" .. table.concat(extra, "\n")) or ""),
	}
	if Config.WebhookGyomei then
		local ok, field = pcall(gyomeiField)
		if ok and field then
			fields[#fields + 1] = field
		end
	end
	if warning then
		local msg = tostring(warning):gsub("https?://%S+", "[link]")
		if #msg>900 then
			msg=msg:sub(1,900)
			while #msg>0 and not utf8.len(msg) do msg=msg:sub(1,-2) end
		end
		table.insert(fields, 1, { name = "⚠ Alert", value = msg~="" and msg or "Check Slow Hub" })
	end
	return HttpService:JSONEncode({
		username = "Slow Hub • Animemon",
		allowed_mentions = {parse = {}},
		embeds = { {
			title = title, color = color or 10852863, fields = fields,
			footer = { text = (Config.WebhookShowName and (LocalPlayer.Name .. "  •  ") or "") .. VERSION },
			timestamp = DateTime.now():ToIsoDate(),
		} },
	})
end

-- REPORT END
-- DELIVERY BEGIN
local delivery = {queue={}, sent=0, failed=0, skipped=0, cooldown=0, recent={}, kind="Info"}
local function setWebhookUrl(url, announce)
	WEBHOOK_URL = normalizeWebhookUrl(url)
	if WEBHOOK_URL ~= "" then
		genv.AnimemonWebhook = WEBHOOK_URL
	end
	delivery.blocked = (WEBHOOK_URL == "") or (type(httpRequest)~="function")
	delivery.kind = (type(httpRequest)~="function") and "Warning" or ((WEBHOOK_URL ~= "") and "Success" or "Warning")
	delivery.cooldown = 0
	delivery.queue = {}
	delivery.running = false
	if type(httpRequest)~="function" then
		lastWebhook = "HTTP indisponível neste executor (sem request/http_request)."
	elseif WEBHOOK_URL == "" then
		lastWebhook = "Cole um link de webhook (Discord) e clique Aplicar."
	else
		lastWebhook = announce or "Webhook pronto. Use 'Send report now' para testar."
	end
end
if WEBHOOK_URL == "" then
	delivery.blocked=true
	delivery.kind="Warning"
	lastWebhook="Cole um link de webhook (Discord) e clique Aplicar."
elseif type(httpRequest)~="function" then
	delivery.blocked=true
	delivery.kind="Warning"
	lastWebhook="HTTP indisponível neste executor (sem request/http_request)."
end

-- Do not keep posting to a missing destination, including reports already queued.
-- The local loader owns the URL. Never display or persist it in the status panel.
function delivery.notFound()
	delivery.blocked=true
	delivery.kind="Error"
	delivery.failed=delivery.failed+1
	delivery.skipped=delivery.skipped+#delivery.queue
	delivery.queue={}
	WEBHOOK_URL=""
	lastWebhook="HTTP 404 · webhook não encontrado. Cole um link novo e clique Aplicar."
end
function delivery.result(response)
	if type(response)~="table" then return nil end
	local code=tonumber(response.StatusCode or response.status_code or response.Status)
	if code~=429 then return code end
	local headers=response.Headers or response.headers or {}
	local waitFor=type(headers)=="table" and tonumber(headers["Retry-After"] or headers["retry-after"])
	if not waitFor then
		local ok, body=pcall(function() return HttpService:JSONDecode(response.Body or response.body or "") end)
		if ok and type(body)=="table" then waitFor=tonumber(body.retry_after) end
	end
	return code, math.max(1,waitFor or 5)
end
function delivery.enabled(item)
	return alive and not delivery.blocked and (item.manual or Config.WebhookEnabled)
end
function delivery.send(item)
	if not delivery.enabled(item) then return end
	if WEBHOOK_URL == "" then
		delivery.blocked=true
		delivery.kind="Warning"
		lastWebhook="Cole um link de webhook (Discord) e clique Aplicar."
		return
	end
	local payload=reportBody(item.title,item.color,item.warning)
	for attempt=1,2 do
		while delivery.enabled(item) and os.clock()<delivery.cooldown do
			task.wait(math.clamp(delivery.cooldown-os.clock(),0.05,1))
		end
		if not delivery.enabled(item) then return end
		delivery.kind="Loading"
		lastWebhook="Sending…"
		local ok,response,done
		local deadline=os.clock()+12
		task.spawn(function()
			ok,response=pcall(httpRequest,{Url=WEBHOOK_URL,Method="POST",
				Headers={["Content-Type"]="application/json"},Body=payload})
			done=true
		end)
		while alive and not done and os.clock()<deadline do task.wait(0.1) end
		if not alive then return end
		if not done then
			delivery.failed=delivery.failed+1
			delivery.kind="Warning"
			lastWebhook="Timeout · delivery unconfirmed"
			return
		end
		local code, delay=delivery.result(ok and response or nil)
		if code==404 then
			delivery.notFound()
			return
		end
		if code and code>=200 and code<300 then
			delivery.kind="Success"
			delivery.sent=delivery.sent+1
			lastWebhook="Sent at "..os.date("%H:%M:%S")
			return
		end
		if code==429 then
			delivery.cooldown=os.clock()+delay+0.15
			delivery.kind="Warning"
			lastWebhook="Rate limited · waiting "..math.ceil(delay).."s"
		end
		if code~=429 or attempt==2 then
			delivery.failed=delivery.failed+1
			delivery.kind="Error"
			lastWebhook=code and ("Failed · HTTP "..code) or "Delivery unconfirmed"
			return
		end
	end
end
local function sendWebhook(title,color,warning,manual)
	if not alive or not (manual or Config.WebhookEnabled) then return end
	if type(httpRequest)~="function" then
		delivery.blocked=true
		delivery.kind="Warning"
		lastWebhook="HTTP indisponível neste executor (sem request/http_request)."
		return
	end
	if WEBHOOK_URL == "" then
		delivery.blocked=true
		delivery.kind="Warning"
		lastWebhook="Cole um link de webhook (Discord) e clique Aplicar."
		return
	end
	if delivery.blocked and WEBHOOK_URL ~= "" and type(httpRequest)=="function" then
		delivery.blocked=false
	end
	if delivery.blocked then return end
	local now=os.clock()
	for key,expires in pairs(delivery.recent) do if expires<=now then delivery.recent[key]=nil end end
	if delivery.recent[title] or #delivery.queue>=10 then
		delivery.skipped=delivery.skipped+1
		return
	end
	delivery.recent[title]=now+(manual and 3 or 8)
	table.insert(delivery.queue,{title=title,color=color,warning=warning,manual=manual})
	if delivery.running then return end
	delivery.running=true
	task.spawn(function()
		while alive and #delivery.queue>0 do
			local item=table.remove(delivery.queue,1)
			local ok=pcall(delivery.send,item)
			if not ok then
				delivery.failed=delivery.failed+1
				delivery.kind="Error"
				lastWebhook="Could not prepare or send report"
			end
			if #delivery.queue>0 then task.wait(0.5) end
		end
		delivery.running=false
	end)
end
-- DELIVERY END

-- Gyomei: time of each finished trial (for the estimate) and a Discord message on a new rank
task.spawn(function()
	while alive do
		task.wait(2)
		if gy.runs ~= gyTrack.lastRuns then
			gyTrack.lastRuns = gy.runs
			local times = gyTrack.times
			times[#times + 1] = os.clock()
			if #times > 11 then
				table.remove(times, 1)
			end
			if WEBHOOK_URL~="" and Config.WebhookGyomei and Config.WebhookEnabled then
				task.wait(3) -- let the server count the prize first
				local ok, p = pcall(gyomeiProgress)
				if Config.WebhookEachTrial and Config.WebhookGyomei and Config.WebhookEnabled then
					sendWebhook(("Gyomei · Trial #%d complete"):format(gy.runs), 10137855)
				end
				if ok and p and p.rankIndex then
					if gyTrack.rank and p.rankIndex > gyTrack.rank then
						sendWebhook("🎖 New Hashira rank: " .. tostring(p.rank), 15844367)
					end
					gyTrack.rank = p.rankIndex
				end
			end
		end
	end
end)

task.spawn(function()
	task.wait(3)
	if Config.WebhookEnabled then
		sendWebhook("🌸 Hub started (" .. VERSION .. ")", 3066993)
	end
	while alive do
		local elapsed = 0
		while alive and elapsed < Config.WebhookInterval * 60 do
			elapsed = elapsed + task.wait(1)
		end
		if alive and Config.WebhookEnabled then
			sendWebhook("📊 " .. Config.WebhookInterval .. " min report", 9206006)
		end
	end
end)

---------------------------------------------------------------- auto battle
-- Answers the wild battle menu by itself: attacks with the strongest move, or throws an orb
-- when the wild Animon matches a catch rule (holding the Training Weights, shiny, alpha...).
local ORBS = { "orbe", "orbe_ninja", "orbe_haki", "orbe_glicinia", "orbe_comemorativa", "orbe_suprema" }
local CATCH_RULES = { "pesos_treino", "any item", "shiny", "alpha", "garou" }

-- type chart (attacking type -> defending type -> multiplier), same as the wiki
local TYPE_CHART = {
	["Aço"] = { ["Aço"] = 0.5, ["Elétrico"] = 0.5, ["Fada"] = 2, ["Fogo"] = 0.5, ["Gelo"] = 2, ["Pedra"] = 2, ["Água"] = 0.5 },
	["Dragão"] = { ["Aço"] = 0.5, ["Dragão"] = 2, ["Fada"] = 0 },
	["Elétrico"] = { ["Dragão"] = 0.5, ["Elétrico"] = 0.5, ["Planta"] = 0.5, ["Terra"] = 0, ["Voador"] = 2, ["Água"] = 2 },
	["Fada"] = { ["Aço"] = 0.5, ["Dragão"] = 2, ["Fogo"] = 0.5, ["Lutador"] = 2, ["Sombrio"] = 2, ["Veneno"] = 0.5 },
	["Fantasma"] = { ["Fantasma"] = 2, ["Normal"] = 0, ["Psíquico"] = 2, ["Sombrio"] = 0.5 },
	["Fogo"] = { ["Aço"] = 2, ["Dragão"] = 0.5, ["Fogo"] = 0.5, ["Gelo"] = 2, ["Inseto"] = 2, ["Pedra"] = 0.5, ["Planta"] = 2, ["Vento"] = 0.5, ["Água"] = 0.5 },
	["Gelo"] = { ["Aço"] = 0.5, ["Dragão"] = 2, ["Fogo"] = 0.5, ["Gelo"] = 0.5, ["Planta"] = 2, ["Terra"] = 2, ["Vento"] = 2, ["Voador"] = 2, ["Água"] = 0.5 },
	["Inseto"] = { ["Aço"] = 0.5, ["Fada"] = 0.5, ["Fantasma"] = 0.5, ["Fogo"] = 0.5, ["Lutador"] = 0.5, ["Planta"] = 2, ["Psíquico"] = 2, ["Sombrio"] = 2, ["Veneno"] = 0.5, ["Vento"] = 2, ["Voador"] = 0.5 },
	["Lutador"] = { ["Aço"] = 2, ["Fada"] = 0.5, ["Fantasma"] = 0, ["Gelo"] = 2, ["Inseto"] = 0.5, ["Normal"] = 2, ["Pedra"] = 2, ["Psíquico"] = 0.5, ["Sombrio"] = 2, ["Veneno"] = 0.5, ["Vento"] = 0.5, ["Voador"] = 0.5 },
	["Normal"] = { ["Aço"] = 0.5, ["Fantasma"] = 0, ["Pedra"] = 0.5 },
	["Pedra"] = { ["Aço"] = 0.5, ["Fogo"] = 2, ["Gelo"] = 2, ["Inseto"] = 2, ["Lutador"] = 0.5, ["Terra"] = 0.5, ["Vento"] = 2, ["Voador"] = 2 },
	["Planta"] = { ["Aço"] = 0.5, ["Dragão"] = 0.5, ["Fogo"] = 0.5, ["Inseto"] = 0.5, ["Pedra"] = 2, ["Planta"] = 0.5, ["Terra"] = 2, ["Veneno"] = 0.5, ["Voador"] = 0.5, ["Água"] = 2 },
	["Psíquico"] = { ["Aço"] = 0.5, ["Lutador"] = 2, ["Psíquico"] = 0.5, ["Sombrio"] = 0, ["Veneno"] = 2 },
	["Sombrio"] = { ["Fada"] = 0.5, ["Fantasma"] = 2, ["Lutador"] = 0.5, ["Psíquico"] = 2, ["Sombrio"] = 0.5 },
	["Terra"] = { ["Aço"] = 2, ["Elétrico"] = 2, ["Fogo"] = 2, ["Inseto"] = 0.5, ["Pedra"] = 2, ["Planta"] = 0.5, ["Veneno"] = 2, ["Voador"] = 0 },
	["Veneno"] = { ["Aço"] = 0, ["Fada"] = 2, ["Fantasma"] = 0.5, ["Pedra"] = 0.5, ["Planta"] = 2, ["Terra"] = 0.5, ["Veneno"] = 0.5, ["Vento"] = 0.5 },
	["Vento"] = { ["Aço"] = 2, ["Fogo"] = 2, ["Pedra"] = 0.5, ["Terra"] = 0.5, ["Veneno"] = 2, ["Vento"] = 0.5 },
	["Voador"] = { ["Aço"] = 0.5, ["Elétrico"] = 0.5, ["Inseto"] = 2, ["Lutador"] = 2, ["Pedra"] = 0.5, ["Planta"] = 2 },
	["Água"] = { ["Dragão"] = 0.5, ["Fogo"] = 2, ["Pedra"] = 2, ["Planta"] = 0.5, ["Terra"] = 2, ["Água"] = 0.5 },
}

local function typesOf(mon)
	local sp = Species[mon and mon.species] or {}
	local form = mon and (mon.forma or mon.formaHold)
	if type(sp.forms) == "table" and form and type(sp.forms[form]) == "table" and sp.forms[form].types then
		return sp.forms[form].types
	end
	return sp.types or {}
end

local function moveScore(id, attacker, foe)
	local mv = Moves[id]
	if type(mv) ~= "table" or mv.cat == "sta" then
		return 0
	end
	local power = tonumber(mv.power) or 0
	if power <= 0 and type(mv.hitPowers) == "table" then
		for _, p in pairs(mv.hitPowers) do
			power = power + (tonumber(p) or 0)
		end
	end
	if power <= 0 then
		return 0
	end
	local acc = tonumber(mv.acc) or 100
	if acc <= 0 or acc > 100 then
		acc = 100
	end
	local score = power * acc / 100
	for _, t in pairs(typesOf(attacker)) do
		if t == mv.type then
			score = score * 1.5
			break
		end
	end
	local row = TYPE_CHART[mv.type]
	if row and foe then
		for _, t in pairs(typesOf(foe)) do
			local m = row[t]
			if m ~= nil then
				score = score * m
			end
		end
	end
	return score
end

local function foeOf(battle)
	local party = battle and battle.foeParty
	if type(party) ~= "table" then
		return nil
	end
	local idx = 1
	pcall(function()
		idx = battle.battleState.E.idx or 1
	end)
	return party[idx] or party[1]
end

local function isSpecialFoe(foe)
	if not foe then return false end
	local shiny = foe.shiny and foe.shiny ~= 0 and foe.shiny ~= false
	local rainbow = foe.rainbow and foe.rainbow ~= 0 and foe.rainbow ~= false
	local diamond = foe.diamond and foe.diamond ~= 0 and foe.diamond ~= false
	local crystal = foe.crystal and foe.crystal ~= 0 and foe.crystal ~= false
	return shiny or rainbow or diamond or crystal
end

local function shouldCatch(foe)
	if not foe then
		return false
	end
	if isSpecialFoe(foe) then
		return true
	end
	local rules = Config.CatchIf or {}
	if rules[tostring(foe.species)] then
		return true
	end
	if foe.held and (rules["any item"] or rules[foe.held]) then
		return true
	end
	if rules.shiny and foe.shiny and foe.shiny ~= 0 and foe.shiny ~= false then
		return true
	end
	if rules.alpha and foe.alpha then
		return true
	end
	return false
end

local function shouldFlee(foe)
	if not foe or type(Config.FleeFrom) ~= "string" then
		return false
	end
	local sp = string.lower(tostring(foe.species))
	for name in string.gmatch(string.lower(Config.FleeFrom), "[^,%s]+") do
		if sp == name then
			return true
		end
	end
	return false
end

local function pickOrb(bag, allowSupreme)
	local preferred = Config.Orb
	if bag and (tonumber(bag[preferred]) or 0) > 0 and not (preferred == "orbe_suprema" and not allowSupreme) then
		return preferred
	end
	-- fallback só orbes comuns; Suprema só quando explicitamente permitida (kill/farm)
	for _, id in ipairs({ "orbe", "orbe_ninja", "orbe_haki", "orbe_glicinia", "orbe_comemorativa" }) do
		if bag and (tonumber(bag[id]) or 0) > 0 then
			return id
		end
	end
	if allowSupreme and bag and (tonumber(bag["orbe_suprema"]) or 0) > 0 then
		return "orbe_suprema"
	end
end

local function usable(moves, blocked, slot)
	return moves[slot] and (tonumber(moves[slot].pp) or 0) > 0 and not blocked[slot]
end

local function pickMove(mon, battle, foe)
	local blocked = (battle and battle.blocked) or {}
	local moves = (mon and mon.moves) or {}
	local wanted = tonumber(Config.MoveSlot)
	if wanted then
		if usable(moves, blocked, wanted) then
			return wanted
		end
		return nil -- slot fixo sem PP: não usa outros golpes; caller foge/cura/troca
	end
	local best, bestScore = nil, -math.huge
	for slot = 1, 4 do
		if usable(moves, blocked, slot) then
			local pp = tonumber(moves[slot].pp) or 0
			local score = moveScore(moves[slot].id, mon, foe) + (pp * 0.01)
			if score > bestScore then
				best, bestScore = slot, score
			end
		end
	end
	if best then
		return best
	end
	for slot = 1, 4 do
		if usable(moves, blocked, slot) then
			return slot
		end
	end
end

-- skip wild battle text + auto box-full prompt: quando equipe cheia, manda pra Caixa (igual print)
task.spawn(function()
	while alive do
		local did = false
		if (Config.AutoBattle or Config.AutoAlpha or Config.AutoFarmItachi) and not raid.on and not Config.AutoGyomei then
			pcall(function()
				local root = LocalPlayer:FindFirstChild("PlayerGui")
				local gui = root and root:FindFirstChild("AventuraAnimeGui")
				local dialog = gui and gui:FindFirstChild("Canvas") and gui.Canvas:FindFirstChild("Dialog")
				local box = dialog and dialog:FindFirstChild("Caixa")
				if box and box.Visible then
					local best
					for _,b in ipairs(box:GetDescendants()) do
						if b:IsA("GuiButton") and b.Visible and b.AbsoluteSize.X > 10 then
							best = b
							-- preferir botão "Caixa/Box" se tiver texto/descendants (fallback: primeiro)
						end
					end
					if best then
						pcall(function() if typeof(firesignal)=="function" and best.Activated then firesignal(best.Activated) end end)
						pcall(function() best:Activate() end)
						did = true
					end
				end
			end)
			if inBattle() and not did then tapScreen(0.5, 0.82) end
			task.wait(inBattle() and 0.12 or 0.35)
		else
			task.wait(0.5)
		end
	end
end)

local alphaBattle, alphaDone, alphaFoe = false, nil, "?"
local BattleUI = safeRequire(GameFolder.Client:FindFirstChild("BattleUI"))
if type(BattleUI) == "table" then
	-- keep the game's own functions, so running the hub again never stacks wrappers
	BattleUI.__slowHubOriginal = BattleUI.__slowHubOriginal
		or { ChooseAction = BattleUI.ChooseAction, Finish = BattleUI.Finish }
	local originalChoose = BattleUI.__slowHubOriginal.ChooseAction
	local originalFinish = BattleUI.__slowHubOriginal.Finish
	local shinySeen = setmetatable({}, { __mode = "k" })
	BattleUI.ChooseAction = function(self, mon, bag, battle, ...)
		if alive and battle and battle.wild and Config.ShinyAlert and not shinySeen[battle] then
			local foe = foeOf(battle)
			if foe and (isSpecialFoe(foe) or (foe.alpha and foe.alpha ~= 0 and foe.alpha ~= false)) then
				local tag = (foe.shiny and foe.shiny ~= 0 and foe.shiny ~= false and "Shiny")
					or (foe.rainbow and foe.rainbow ~= 0 and foe.rainbow ~= false and "Rainbow")
					or (foe.diamond and foe.diamond ~= 0 and foe.diamond ~= false and "Diamond")
					or (foe.crystal and foe.crystal ~= 0 and foe.crystal ~= false and "Crystal")
					or "Special"
				shinySeen[battle] = true
				local name = speciesName(foe.species)
				notify("✨ " .. tag .. "!", tag .. " " .. name .. " in this battle")
				if Config.WebhookEnabled and Config.WebhookAlerts then
					task.spawn(sendWebhook, "✨ " .. tag .. " " .. name .. " appeared", 16776960)
				end
			end
		end
		if alive and battle and battle.wild and (Config.AutoBattle or Config.AutoAlpha) then
			local foe = foeOf(battle)
			local foeId = string.lower(tostring((foe and (foe.species or foe.id or foe.name)) or ""))
			local special = isSpecialFoe(foe)
			if Config.OnlyItachi and Config.AutoBattle and foeId ~= "itachi" and not special then
				battleStats.fled = battleStats.fled + 1
				return { kind = "run" }
			end
			if Config.AutoAlpha then
				if foe and foe.alpha then
					alphaBattle = true
					alphaFoe = speciesName(foe.species)
				elseif Config.AlphaFleeOthers and not shouldCatch(foe) and not special then
					battleStats.fled = battleStats.fled + 1
					return { kind = "run" }
				end
			end
			if shouldCatch(foe) then
				local orb = pickOrb(bag, Config.OnlyItachi and foeId == "itachi")
				if orb then
					battleStats.threw = true
					battleStats.lastFoe = tostring(foe.species) .. (foe.held and (" holding " .. tostring(foe.held)) or "") .. (special and " [SPECIAL]" or "")
					return { kind = "item", item = orb }
				end
				-- especial/itachi sem orbe comum: nunca fugir; mata se não sobrou nada além da suprema (ou nenhuma)
				if special or (Config.OnlyItachi and foeId == "itachi") then
					local slot = pickMove(mon, battle, foe)
					if slot then return { kind = "fight", slot = slot } end
					battleStats.fled = battleStats.fled + 1
					needPPHeal = true
					return { kind = "run" }
				end
			elseif shouldFlee(foe) and not (foe and foe.alpha and Config.AutoAlpha) and not special then
				battleStats.fled = battleStats.fled + 1
				return { kind = "run" }
			end
			local slot = pickMove(mon, battle, foe)
			if slot then
				return { kind = "fight", slot = slot }
			end
			-- sem PP em nenhum golpe: foge e marca para curar no Center (evita Struggle)
			battleStats.fled = battleStats.fled + 1
			needPPHeal = true
			return { kind = "run" }
		end
		return originalChoose(self, mon, bag, battle, ...)
	end
	BattleUI.Finish = function(self, result, ...)
		if alphaBattle then
			alphaBattle = false
			alphaDone = result or "done"
			if result == "win" or result == "caught" then
				if result == "win" then
					battleStats.alphaWon = battleStats.alphaWon + 1
				else
					battleStats.alphaCaught = battleStats.alphaCaught + 1
				end
				if Config.WebhookEnabled and Config.WebhookAlerts then
					task.spawn(sendWebhook, ("🦖 Alpha %s %s"):format(alphaFoe, result == "win" and "beaten" or "caught"), 15844367)
				end
			end
		end
		if alive and (Config.AutoBattle or Config.AutoAlpha) then
			if result == "win" then
				battleStats.won = battleStats.won + 1
			elseif result == "caught" then
				battleStats.caught = battleStats.caught + 1
				if battleStats.threw and Config.WebhookEnabled then
					task.spawn(sendWebhook, "🎯 Caught " .. battleStats.lastFoe, 5763719)
				end
			end
			battleStats.threw = false
		end
		return originalFinish(self, result, ...)
	end
end

---------------------------------------------------------------- PP recovery (sem Struggle)
-- Modo padrão: cura no Center (restaura PP/HP). Modo SwapMoves: troca golpes pela UI (Gyomei-style).
local function findBtn(name, parent, minW)
	local src = parent or canvas()
	return (buttons(src, name, minW or 0)[1])
end
local function clickPath(name, parent, minW, index)
	local list = buttons(parent or canvas(), name, minW or 0)
	local b = list[index or 1]
	if b then return click(b) end
	return false
end
local function waitVisible(fn, timeout)
	local t0 = os.clock()
	while alive and os.clock()-t0 < (timeout or 6) do
		local ok,v = pcall(fn)
		if ok and v then return v end
		task.wait(0.2)
	end
	return nil
end
local function openPartyMenu()
	local c = canvas(); if not c then return false end
	local touch = c:FindFirstChild("Touch")
	local toque = touch and touch:FindFirstChild("Toque")
	local menuBtn = toque and toque:FindFirstChild("Menu")
	if menuBtn and visible(menuBtn) then click(menuBtn); task.wait(0.35) end
	local ms = c:FindFirstChild("Menu") and c.Menu:FindFirstChild("MenuStart")
	local painel = ms and ms:FindFirstChild("Painel")
	local lista = painel and painel:FindFirstChild("Lista")
	local party = lista and lista:FindFirstChild("Op_party")
	if party and visible(party) then click(party); task.wait(0.35); return true end
	return false
end
local function swapMoveByIndex(partySlot, equippedSlot, learnedRow, learnedCol)
	-- Abre Menu>Equipe>CardN>Resumo>Golpes(tab3)>Reaprender(aba5)>clica aprendido>clica equipado>fecha
	partySlot = partySlot or 1
	equippedSlot = math.clamp(equippedSlot or 2, 1, 4)
	learnedRow = math.clamp(learnedRow or 1, 1, 20)
	learnedCol = math.clamp(learnedCol or 1, 1, 2)
	local learnedIndex = (learnedRow - 1) * 2 + learnedCol
	local c = canvas(); if not c then return false, "sem canvas" end
	openPartyMenu()
	local menu = c:FindFirstChild("Menu")
	local prancha = menu and menu:FindFirstChild("Equipe") and menu.Equipe:FindFirstChild("Prancha")
	if not prancha then return false, "sem equipe" end
	local cards = buttons(prancha:FindFirstChild("Equipe"), "Card_"..tostring(partySlot), 0)
	if #cards == 0 then
		-- fallback: qualquer Card_1..6 por nome
		for _,o in ipairs((prancha:FindFirstChild("Equipe") or prancha):GetDescendants()) do
			if o:IsA("GuiButton") and o.Name == "Card_"..tostring(partySlot) and visible(o) then cards={o} break end
		end
	end
	if cards[1] then click(cards[1]); task.wait(0.35) end
	local detalhe = prancha:FindFirstChild("Detalhe")
	local escolhido = detalhe and detalhe:FindFirstChild("Escolhido")
	local detBtns = buttons(escolhido, "Botao", 40)
	if detBtns[1] then click(detBtns[1]); task.wait(0.35) end -- Resumo
	local resumo = menu and menu:FindFirstChild("Resumo")
	local conteudo = resumo and resumo:FindFirstChild("Prancha") and resumo.Prancha:FindFirstChild("Conteudo")
	local topBtns = buttons(conteudo, "Botao", 40)
	if topBtns[3] then click(topBtns[3]); task.wait(0.35) end -- aba Golpes
	local abas = buttons(conteudo and conteudo:FindFirstChild("Aba"), "Botao", 40)
	if abas[5] then click(abas[5]); task.wait(0.45) end -- Reaprender Golpes
	local reap = menu and menu:FindFirstChild("Reaprender")
	local reapPr = reap and reap:FindFirstChild("Prancha")
	local equip = reapPr and reapPr:FindFirstChild("Equipados")
	local linhas = equip and equip:FindFirstChild("Linhas")
	local eBtns = buttons(linhas, "Botao", 40)
	local aprend = reapPr and reapPr:FindFirstChild("Aprendidos")
	local lista = aprend and (aprend:FindFirstChild("inset") and aprend.inset:FindFirstChild("Lista") or aprend:FindFirstChild("Lista"))
	local aBtns = buttons(lista, "Botao", 40)
	if aBtns[learnedIndex] then click(aBtns[learnedIndex]); task.wait(0.25) end
	if eBtns[equippedSlot] then click(eBtns[equippedSlot]); task.wait(0.25) end
	-- fechar reaprender + resumo
	local closeR = aprend and aprend:FindFirstChild("Fechar")
	if closeR and visible(closeR) then click(closeR); task.wait(0.2) end
	local closeS = conteudo and conteudo:FindFirstChild("Fechar")
	if closeS and visible(closeS) then click(closeS); task.wait(0.2) end
	return true, "swap ok"
end

---------------------------------------------------------------- auto farm itachi (wild)
local ITACHI_MAP, ITACHI_X, ITACHI_Y, ITACHI_DIR = "route07", 14, 12, "down"
local ITACHI_SPOT = { map = ITACHI_MAP, x1 = 10, y1 = 8, x2 = 18, y2 = 18, cx = 14, cy = 12 }
local itachiStatus = "Off"
local needPPHeal = false
local function itachiTiles()
	if ITACHI_SPOT.tiles then return ITACHI_SPOT.tiles end
	local list,set={},{}
	for y=ITACHI_SPOT.y1,ITACHI_SPOT.y2 do
		for x=ITACHI_SPOT.x1,ITACHI_SPOT.x2 do list[#list+1]={x,y} set[x..","..y]=true end
	end
	ITACHI_SPOT.tiles,ITACHI_SPOT.tileSet=list,set
	return list
end
local function itachiPath(sx,sy,tx,ty)
	local set=ITACHI_SPOT.tileSet or (function() itachiTiles() return ITACHI_SPOT.tileSet end)()
	local start,goal=sx..","..sy,tx..","..ty
	if not set[start] or not set[goal] then return nil end
	local prev,queue,head={[start]=false},{{sx,sy}},1
	while head<=#queue do
		local cur=queue[head]; head=head+1
		local key=cur[1]..","..cur[2]
		if key==goal then
			local path={}
			while prev[key] do local p=prev[key]; table.insert(path,1,{cur[1]-p[1],cur[2]-p[2]}); cur=p; key=p[1]..","..p[2] end
			return path
		end
		for _,d in ipairs({{1,0},{-1,0},{0,1},{0,-1}}) do
			local nx,ny=cur[1]+d[1],cur[2]+d[2]; local nk=nx..","..ny
			if set[nk] and prev[nk]==nil then prev[nk]=cur; queue[#queue+1]={nx,ny} end
		end
	end
	return nil
end
local function stepInItachiGrass()
	itachiTiles()
	local loc=location()
	if not loc or not loc.x then task.wait(0.2) return end
	local tiles=ITACHI_SPOT.tiles
	local target=tiles[math.random(1,#tiles)]
	local path=itachiPath(loc.x,loc.y,target[1],target[2])
	if not path then
		local dx,dy=target[1]-loc.x,target[2]-loc.y
		if math.abs(dx)>=math.abs(dy) and dx~=0 then stepDir(dx,0) elseif dy~=0 then stepDir(0,dy) end
		return
	end
	for _,d in ipairs(path) do
		if not alive or not Config.AutoFarmItachi or inBattle() or Config.AutoAlpha or Config.AutoGyomei then return end
		if not stepDir(d[1],d[2]) then return end
	end
	task.wait(0.03)
end
task.spawn(function()
	while alive do
		if not Config.AutoFarmItachi then
			itachiStatus = "Off"
			task.wait(1)
		elseif Config.AutoAlpha or Config.AutoGyomei then
			itachiStatus = "Paused (Auto Alpha/Gyomei ligado)"
			task.wait(1)
		elseif inBattle() or raid.on then
			itachiStatus = "Em batalha"
			task.wait(0.5)
		elseif needPPHeal then
			itachiStatus = "Sem PP: recuperando..."
			if Config.PPHealMode == "SwapMoves" then
				local okS, why = pcall(swapMoveByIndex, Config.PPPartySlot or 1, Config.PPEquipSlot or 2, Config.PPLearnedRow or 1, Config.PPLearnedCol or 2)
				if not okS then warn("[PP] swap falhou: " .. tostring(why)) end
				task.wait(0.5)
			else
				local okH = pcall(healNow, false)
				if not okH then
					pcall(function()
						local c = nearestCenter()
						if c then tpTo(c[2], c[3], c[4], c[5]) end
					end)
				end
				local t0 = os.clock()
				while alive and healing and os.clock() - t0 < 25 do task.wait(0.3) end
			end
			needPPHeal = false
			task.wait(0.5)
		else
			local loc = location()
			if not loc then
				itachiStatus = "Aguardando mapa..."
				task.wait(0.5)
			elseif loc.map ~= ITACHI_MAP then
				itachiStatus = "Indo para Route 07 (matinho do Itachi)..."
				warpTo(ITACHI_MAP, ITACHI_X, ITACHI_Y, ITACHI_DIR)
				task.wait(0.8)
			else
				local x, y = loc.x or ITACHI_X, loc.y or ITACHI_Y
				if x < ITACHI_SPOT.x1-1 or x > ITACHI_SPOT.x2+1 or y < ITACHI_SPOT.y1-1 or y > ITACHI_SPOT.y2+1 then
					itachiStatus = "Voltando pro matinho da Route 07..."
					warpTo(ITACHI_MAP, ITACHI_X, ITACHI_Y, ITACHI_DIR)
					task.wait(0.5)
				else
					itachiStatus = ("Farm Itachi Route 07 (matinho) • (%s,%s)"):format(tostring(x), tostring(y))
					stepInItachiGrass()
				end
			end
		end
	end
end)

---------------------------------------------------------------- auto alpha
-- Goes to the grass of each picked Alpha, walks only inside it (if it leaves, it comes back),
-- fights the Alpha when it shows up and then goes to the next grass.
-- Each box is a patch of the map where the game rolls encounters (zone A); "mask" marks the
-- walkable encounter tiles of the box row by row (1 = walk here), taken from the game's map data.
local ALPHA_SPOTS = {
	{ id = "rocklee", map = "route01", lv = 6, x1 = 5, y1 = 25, x2 = 13, y2 = 28, cx = 9, cy = 27,
		mask = "111100011/111111111/111111111/111111111" },
	{ id = "nezuko", map = "route03", lv = 7, x1 = 19, y1 = 9, x2 = 27, y2 = 12, cx = 23, cy = 11,
		mask = "111111111/000111111/111111111/111111111" },
	{ id = "koby", map = "route02", lv = 8, x1 = 10, y1 = 18, x2 = 12, y2 = 22, cx = 11, cy = 20,
		mask = "111/111/111/111/111" },
	{ id = "gaara", map = "route05", lv = 14, x1 = 8, y1 = 15, x2 = 16, y2 = 16, cx = 12, cy = 16,
		mask = "111111111/111111111" },
	{ id = "kisame", map = "sab_mangue", lv = 20, x1 = 10, y1 = 13, x2 = 18, y2 = 19, cx = 14, cy = 16,
		mask = "111111111/111111111/111111111/111111111/111111111/111111111/111111111" },
	{ id = "kiba", map = "mata_sul", lv = 32, x1 = 20, y1 = 33, x2 = 28, y2 = 41, cx = 23, cy = 37,
		mask = "001111110/001111110/001111110/111111111/111111111/110100000/111100000/111111111/111111111" },
	{ id = "bakugo", map = "hosu", lv = 33, x1 = 32, y1 = 14, x2 = 40, y2 = 16, cx = 38, cy = 15,
		mask = "111111111/111101111/111111111" },
	{ id = "greed", map = "gruta_b1f", lv = 34, x1 = 2, y1 = 2, x2 = 10, y2 = 10, cx = 6, cy = 5,
		mask = "111111111/110111110/111111111/111111111/111111111/111111111/111111111/000000111/000000111" },
	{ id = "hanami", map = "bosque_bruxas", lv = 36, x1 = 3, y1 = 25, x2 = 6, y2 = 27, cx = 4, cy = 26,
		mask = "1111/1111/1111" },
	{ id = "levi", map = "route09", lv = 45, x1 = 3, y1 = 28, x2 = 6, y2 = 30, cx = 4, cy = 29,
		mask = "1111/1111/1110" },
	{ id = "chad", map = "karakura", lv = 53, x1 = 9, y1 = 25, x2 = 14, y2 = 26, cx = 11, cy = 26,
		mask = "111111/111111" },
	{ id = "kanao", map = "rukongai", lv = 56, x1 = 2, y1 = 29, x2 = 10, y2 = 35, cx = 6, cy = 32,
		mask = "111111111/111111111/111111111/111111111/111111111/111111111/111111111" },
	{ id = "reiner", map = "hm_dunas", lv = 61, x1 = 47, y1 = 9, x2 = 51, y2 = 12, cx = 49, cy = 11,
		mask = "00011/11111/01110/00110" },
	{ id = "grimmjow", map = "menos_2", lv = 63, x1 = 29, y1 = 22, x2 = 37, y2 = 30, cx = 34, cy = 26,
		mask = "100000000/111110000/000111000/000011000/000011111/000001100/000001100/000001100/000000111" },
	{ id = "broly", map = "menos_fundo", lv = 90, x1 = 15, y1 = 6, x2 = 18, y2 = 12, cx = 17, cy = 9,
		mask = "0010/0110/1110/0111/0011/0111/0001" },
	{ id = "garp", map = "pz_trilha", lv = 82, x1 = 13, y1 = 31, x2 = 19, y2 = 35, cx = 16, cy = 33,
		mask = "1111111/1111111/1111111/1111111/1111111" },
}
local alphaStatus = "Off"

local function inGrass(spot)
	local loc = location()
	if not loc or loc.map ~= spot.map or not loc.x then
		return false
	end
	return loc.x >= spot.x1 - 1 and loc.x <= spot.x2 + 1 and loc.y >= spot.y1 - 1 and loc.y <= spot.y2 + 1
end

local function tilesOf(spot)
	if spot.tiles then
		return spot.tiles
	end
	local list, set = {}, {}
	local y = spot.y1
	for row in string.gmatch(spot.mask or "", "[01]+") do
		for i = 1, #row do
			if string.sub(row, i, i) == "1" then
				local x = spot.x1 + i - 1
				list[#list + 1] = { x, y }
				set[x .. "," .. y] = true
			end
		end
		y = y + 1
	end
	if #list == 0 then
		for ty = spot.y1, spot.y2 do
			for tx = spot.x1, spot.x2 do
				list[#list + 1] = { tx, ty }
				set[tx .. "," .. ty] = true
			end
		end
	end
	spot.tiles, spot.tileSet = list, set
	return list
end

-- shortest path over the encounter tiles of the patch (so it never walks into walls or NPCs)
local function pathTo(spot, sx, sy, tx, ty)
	local set = spot.tileSet
	local start, goal = sx .. "," .. sy, tx .. "," .. ty
	if not set[start] or not set[goal] then
		return nil
	end
	local prev, queue, head = { [start] = false }, { { sx, sy } }, 1
	while head <= #queue do
		local cur = queue[head]
		head = head + 1
		local key = cur[1] .. "," .. cur[2]
		if key == goal then
			local path = {}
			while prev[key] do
				local p = prev[key]
				table.insert(path, 1, { cur[1] - p[1], cur[2] - p[2] })
				cur = p
				key = p[1] .. "," .. p[2]
			end
			return path
		end
		for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
			local nx, ny = cur[1] + d[1], cur[2] + d[2]
			local nk = nx .. "," .. ny
			if set[nk] and prev[nk] == nil then
				prev[nk] = cur
				queue[#queue + 1] = { nx, ny }
			end
		end
	end
	return nil
end

-- holds the key until the character changes tile (turning counts as the first press)
local function stepDir(dx, dy)
	local key
	if dx > 0 then
		key = Enum.KeyCode.D
	elseif dx < 0 then
		key = Enum.KeyCode.A
	elseif dy > 0 then
		key = Enum.KeyCode.S
	else
		key = Enum.KeyCode.W
	end
	local loc = location()
	if not loc then
		return false
	end
	local sx, sy = loc.x, loc.y
	press(key, true)
	local t0 = os.clock()
	local moved = false
	while alive and os.clock() - t0 < 0.8 do
		task.wait(0.03)
		local l = location()
		if not l or inBattle() then
			break
		end
		if l.x ~= sx or l.y ~= sy then
			moved = true
			break
		end
	end
	press(key, false)
	return moved
end

local function stepInGrass(spot)
	local tiles = tilesOf(spot)
	local loc = location()
	if not loc or not loc.x then
		task.wait(0.2)
		return
	end
	local target = tiles[math.random(1, #tiles)]
	local path = pathTo(spot, loc.x, loc.y, target[1], target[2])
	if not path then
		-- not on a patch tile: one greedy step toward the target
		local dx, dy = target[1] - loc.x, target[2] - loc.y
		if math.abs(dx) >= math.abs(dy) and dx ~= 0 then
			stepDir(dx, 0)
		elseif dy ~= 0 then
			stepDir(0, dy)
		end
		return
	end
	for _, d in ipairs(path) do
		if not alive or not Config.AutoAlpha or inBattle() then
			return
		end
		if not stepDir(d[1], d[2]) then
			return
		end
		if alphaDone then
			return
		end
	end
	task.wait(0.03)
end

task.spawn(function()
	local idx, cooldown = 0, {}
	while alive do
		local list = {}
		for _, s in ipairs(ALPHA_SPOTS) do
			if (Config.AlphaTargets or {})[s.id] then
				list[#list + 1] = s
			end
		end
		if not (Config.AutoAlpha and alphaWaiting) then
			alphaWaiting = false
		end
		if not Config.AutoAlpha then
			alphaStatus = "Off"
			task.wait(1)
		elseif #list == 0 then
			alphaStatus = "Pick at least one Alpha"
			task.wait(2)
		elseif Config.AutoGyomei then
			alphaStatus = "Paused while Auto Gyomei is on"
			task.wait(1)
		elseif inBattle() or raid.on then
			alphaStatus = "In a battle"
			task.wait(0.5)
		else
			idx = idx % #list + 1
			local spot = list[idx]
			local waitLeft = (cooldown[spot.id] or 0) - os.time()
			if waitLeft > 0 then
				-- every picked Alpha is respawning: say so instead of spinning
				local soonest = math.huge
				for _, s in ipairs(list) do
					soonest = math.min(soonest, (cooldown[s.id] or 0) - os.time())
				end
				if soonest > 0 then
					alphaStatus = ("Respawning • next in %s"):format(duration(soonest))
						.. (Config.AutoWalk and " • walking for steps meanwhile" or "")
					alphaWaiting = true
					task.wait(1)
				end
			else
				alphaWaiting = false
				releaseAll()
				alphaStatus = "Going to " .. spot.id .. " (" .. spot.map .. ")"
				warpTo(spot.map, spot.cx, spot.cy, "down")
				alphaDone = nil
				local finish = os.clock() + (tonumber(Config.AlphaWaitMin) or 5) * 60
				local misses = 0
				while alive and Config.AutoAlpha and os.clock() < finish and not alphaDone do
					if inBattle() then
						alphaStatus = ("Battling at %s"):format(spot.id)
						task.wait(0.5)
					elseif not inGrass(spot) then
						misses = misses + 1
						if misses > 5 then
							alphaStatus = "Can't reach " .. spot.id .. "'s grass, skipping"
							task.wait(1)
							break
						end
						alphaStatus = "Back to the grass: " .. spot.id
						warpTo(spot.map, spot.cx, spot.cy, "down")
					else
						misses = 0
						alphaStatus = ("Hunting %s (%s) • %s left"):format(spot.id, spot.map, duration(finish - os.clock()))
						stepInGrass(spot)
					end
				end
				if alphaDone then
					-- respawn per account: 30 min after a win/run, 2 h after a catch.
					-- During the Alpha Swarm hours (15:00 and 23:00 UTC, 1 hour) it is 3 min / 8 min.
					local hour = os.date("!*t").hour
					local swarm = hour == 15 or hour == 23
					local wait
					if alphaDone == "caught" then
						wait = swarm and 480 or 7200
					else
						wait = swarm and 180 or 1800
					end
					cooldown[spot.id] = os.time() + wait
					alphaDone = nil
				end
				releaseAll()
			end
		end
	end
end)

---------------------------------------------------------------- auto gyomei
-- The recorded client sequence: Goto > PROVAS > Gyomei > SIM > team,
-- wait for the battle, close reward, then use the repeat menu beside Gyomei.
-- No direct trial call or outgoing move rewrite.
local talkButton
-- Disable any old session's move replacement hook without installing a new one.
genv.__slowHubGyMove = nil
Shared.gyMove = nil

local RaidBattle = safeRequire(GameFolder.Client:FindFirstChild("RaidBattle"))
if type(RaidBattle) == "table" then
	RaidBattle.__slowHubOriginal = RaidBattle.__slowHubOriginal or { run = RaidBattle.run, onEvent = RaidBattle.onEvent }
	local originalRun = RaidBattle.__slowHubOriginal.run
	local originalEvent = RaidBattle.__slowHubOriginal.onEvent
	RaidBattle.run = function(st, ev, ...)
		raid.on = true
		raid.id = type(ev) == "table" and ev.raid or nil
		raid.startedAt = os.clock()
		local results = table.pack(pcall(originalRun, st, ev, ...))
		raid.on = false
		raid.endedAt = os.clock()
		if not results[1] then
			error(results[2], 0)
		end
		return table.unpack(results, 2, results.n)
	end
	RaidBattle.onEvent = function(ev, ...)
		pcall(function()
			if type(ev) == "table" and ev.t == "reward" then
				raid.endedAt = os.clock()
				if ev.raid == "ht_gyomei" then
					gy.runs = gy.runs + 1
					if type(ev.treino) == "table" then
						gy.bp = ev.treino.p or gy.bp
						gy.merit = gy.merit + (tonumber(ev.treino.mer) or 0)
					end
				end
			end
		end)
		return originalEvent(ev, ...)
	end
end

local function canvas()
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	local aa = pg and pg:FindFirstChild("AventuraAnime")
	return aa and aa:FindFirstChild("Canvas")
end

local function visible(o)
	local x = o
	while x and not x:IsA("PlayerGui") do
		if x:IsA("GuiObject") and not x.Visible then
			return false
		end
		if x:IsA("LayerCollector") and not x.Enabled then
			return false
		end
		x = x.Parent
	end
	return x ~= nil
end

local function realClick(b)
	local p = b.AbsolutePosition + b.AbsoluteSize / 2 + GuiService:GetGuiInset()
	return pcall(function()
		VirtualInputManager:SendMouseButtonEvent(p.X, p.Y, 0, true, game, 0)
		VirtualInputManager:SendMouseButtonEvent(p.X, p.Y, 0, false, game, 0)
	end)
end

-- fires the button's own handler; if the button is still on screen after a moment, clicks it for real
local function click(b)
	if not b then
		return false
	end
	local fired = false
	if firesignal and getconnections then
		for _, sig in ipairs({ b.Activated, b.MouseButton1Click }) do
			local ok, cons = pcall(getconnections, sig)
			if ok and cons and #cons > 0 then
				pcall(firesignal, sig)
				fired = true
				break
			end
		end
	end
	if not fired then
		realClick(b)
	else
		local pos = b.AbsolutePosition
		task.delay(0.6, function()
			if b.Parent and visible(b) and b.AbsolutePosition == pos then
				realClick(b)
			end
		end)
	end
	return true
end

-- visible buttons with that name inside "parent", in reading order (row, then column)
local function buttons(parent, name, minWidth)
	local out = {}
	if not parent then
		return out
	end
	for _, o in ipairs(parent:GetDescendants()) do
		if o:IsA("GuiButton") and o.Name == name and visible(o) and o.AbsoluteSize.X >= (minWidth or 0) then
			out[#out + 1] = o
		end
	end
	table.sort(out, function(a, b)
		if math.abs(a.AbsolutePosition.Y - b.AbsolutePosition.Y) > 8 then
			return a.AbsolutePosition.Y < b.AbsolutePosition.Y
		end
		return a.AbsolutePosition.X < b.AbsolutePosition.X
	end)
	return out
end

local function panel(name)
	local c = canvas()
	local dialog = c and c:FindFirstChild("Dialog")
	local p = dialog and dialog:FindFirstChild(name)
	return (p and visible(p)) and p or nil
end

-- The exact Talk button in the current game's UI.
talkButton = function()
	local c = canvas()
	local touch = c and c:FindFirstChild("Touch")
	local talk = touch and touch:FindFirstChild("Toque") and touch.Toque:FindFirstChild("Acao")
	talk = talk or (c and c:FindFirstChild("Acao", true)) -- legacy Heal helper fallback
	if talk and talk:IsA("GuiButton") and visible(talk) then return talk end
end

-- GYOMEI DECISION BEGIN
-- Decision-only state machine, shared with the local regression tests below.
local function gyNewFlow()
	return { phase = "idle", deadline = 0, mode = nil, clickedAt = nil, battleAt = nil }
end

local function gyDecision(f, s, now)
	-- A tap can fail without the client reporting an error. Recover only on
	-- unambiguous screens, never submit a second start from an expired load.
	if s.mode ~= f.mode then
		f.mode, f.clickedAt = s.mode, nil
	end
	if s.otherRaid then return nil, "Paused: another raid is running" end
	if s.wild then return nil, "Paused: wild battle" end

	local mode = s.mode
	if not s.raidGyomei and not s.timer and s.ready and s.near then
		local menu = mode=="training" and ((s.near=="gyomei" and s.count==2) or (s.near=="goto" and s.count==5))
		local expired = f.deadline>0 and now>f.deadline
		if (f.phase=="opening" or f.phase=="trials" or f.phase=="travel" or f.phase=="team") and expired and (mode=="talk" or menu) then
			if not f.recovered then
				f.phase, f.recovered = "idle", true
			end
		elseif f.phase=="loading" and expired then
			if menu and s.near=="gyomei" then
				return nil, "Load timeout. Confirm the trial manually or resync."
			end
		elseif f.phase=="fighting" and menu and s.near=="gyomei" and f.lastFight and now-f.lastFight>=4 then
			-- A missed reward frame can leave the client on the repeat menu.
			if not f.returnAt then f.returnAt=now end
			if now-f.returnAt>=0.6 then f.phase="after_reward" end
		end
	end
	if mode~="training" or s.timer or s.raidGyomei then f.returnAt=nil end
	local active = f.phase ~= "idle" and f.phase ~= "paused"
	local battle = s.raidGyomei or f.phase == "fighting" or (f.phase == "loading" and s.timer)
		or (s.near == "gyomei" and s.timer)
	if battle and (f.phase == "loading" or f.phase == "idle") then
		f.phase, f.battleAt = "fighting", now
	end

	-- The visible dialog container exists even when there is no text to advance.
	-- Only the actual visible buttons are actionable.
	if mode == "reward" then
		if f.phase == "after_reward" then return nil, "Waiting for reward screen to close" end
		if not s.ready then return nil, "Waiting for the reward button" end
		if battle or f.phase == "loading" then
			return "reward", "Closing the reward screen"
		end
		return nil, "Waiting for the Gyomei trial"
	elseif mode == "moves" or mode == "actions" then
		if not battle then return nil, "Waiting for the Gyomei trial" end
		if f.clickedAt and now - f.clickedAt < 4 then return nil, "Waiting for battle response" end
		if not s.ready then return nil, mode == "moves" and "Waiting for the selected move" or "Waiting for battle actions" end
		return mode, mode == "moves" and "Choosing configured move" or "Choosing LUTAR"
	elseif mode == "team" then
		if f.phase == "loading" or f.phase == "fighting" then return nil, "Waiting for the trial to open" end
		if (active or s.near == "gyomei") and s.ready then
			return "team", "Selecting configured team slot"
		end
		return nil, "Waiting for team selection"
	elseif mode == "choice" then
		if f.phase == "team" or f.phase == "loading" or f.phase == "fighting" then
			return nil, "Waiting for team selection"
		end
		if (active or s.near == "gyomei") and s.ready then return "choice", "Confirming SIM" end
		return nil, "Waiting for the confirmation dialog"
	elseif mode == "trials" then
		if f.phase == "travel" or f.phase == "team" or f.phase == "loading" or f.phase == "fighting" then
			return nil, "Waiting for the selected trial"
		end
		if (active or s.near == "goto") and s.ready then return "trials", "Opening the Gyomei trial" end
		return nil, "Waiting for the Gyomei trial button"
	elseif mode == "training" then
		if f.phase == "loading" or f.phase == "fighting" or f.phase == "team" or f.phase == "travel" or f.phase == "trials" then
			return nil, "Waiting for the next screen"
		end
		-- Manual trace: five buttons at Goto, two at Gyomei after the reward.
		-- Do not guess the first button's meaning on a different menu.
		if s.near == "goto" and s.count == 5 and s.ready then return "open", "Opening PROVAS" end
		if s.near == "gyomei" and s.count == 2 and s.ready then return "repeat", "Repeating the Gyomei trial" end
		return nil, "Waiting for the known training menu"
	elseif mode == "dialogue" then
		if (active or s.near or s.raidGyomei) and s.ready and (not f.clickedAt or now-f.clickedAt >= 0.20) then
			return "dialogue", "Advancing visible dialogue"
		end
		return nil, "Waiting for dialogue"
	end

	-- After slot selection or Repeat, the recorded trial was blank for ~19 s.
	-- Never click Talk or leave this location while a trial is loading or fighting.
	if f.phase == "loading" then
		if now <= f.deadline then return nil, "Waiting for the trial to load (up to 45 s)" end
		return nil, "Trial did not open after 45 s; check the screen and resync"
	elseif f.phase == "fighting" then
		if f.battleAt and now-f.battleAt > 300 then
			return nil, "Trial running for 5+ min; waiting for the battle screen"
		end
		return nil, "Waiting for battle animation"
	elseif f.phase == "after_reward" then
		if now <= f.deadline then return nil, "Waiting for the repeat menu" end
		-- If the game returned to its normal map screen, only talk to the trial NPC.
		if s.near == "gyomei" and mode == "talk" and s.ready then return "talk", "Opening Gyomei's menu" end
		return nil, "Waiting beside Gyomei"
	elseif active then
		if now <= f.deadline then return nil, "Waiting for the next trial screen" end
		-- A stuck menu isn't a reason to warp or invoke a second trial.
		return nil, "Menu did not advance; check the screen and resync"
	end

	if mode == "talk" and s.near and s.ready then return "talk", "Talking to " .. (s.near == "goto" and "Goto" or "Gyomei") end
	return nil, "Stand beside Goto or Gyomei to begin"
end

local function gyCommitted(f, action, now)
	f.clickedAt = now
	if action=="moves" or action=="actions" then f.lastFight=now end
	if action=="team" or action=="repeat" or action=="reward" then
		f.recovered, f.returnAt, f.lastFight = nil, nil, nil
	end
	if action == "talk" then f.phase, f.deadline = "opening", now+25
	elseif action == "open" then f.phase, f.deadline = "trials", now+25
	elseif action == "trials" then f.phase, f.deadline = "travel", now+30
	elseif action == "choice" then f.phase, f.deadline = "team", now+25
	elseif action == "team" or action == "repeat" then f.phase, f.deadline, f.battleAt = "loading", now+45, nil
	elseif action == "actions" or action == "moves" then f.phase, f.battleAt = "fighting", f.battleAt or now
	elseif action == "reward" then f.phase, f.deadline, f.battleAt = "after_reward", now+25, nil
	end
end
local function gySample(f, s, now)
	if s.signature~=f.signature or s.button~=f.candidate then
		f.signature, f.candidate, f.stableSince = s.signature, s.button, now
		f.failed, f.retryAt = 0, nil
	end
	if s.mode~="dialogue" and now-f.stableSince<0.10 then s.ready=false end
	if f.retryAt and now<f.retryAt then return nil, "Input unavailable. Waiting to retry." end
	if (f.failed or 0)>=2 then return nil, "Input unavailable. Tap manually or resync." end
	return gyDecision(f,s,now)
end

local function gyFailure(f, now)
	f.failed = (f.failed or 0)+1
	f.retryAt = now + 0.8
end
-- GYOMEI DECISION END

-- GYOMEI VIEW BEGIN
do
	-- The actual recorded map coordinates, not a guessed location or server call.
	local function gyNear()
		local map = LocalPlayer:GetAttribute("AA_Map")
		local x, y = LocalPlayer:GetAttribute("AA_X"), LocalPlayer:GetAttribute("AA_Y")
		if type(map) ~= "string" or type(x) ~= "number" or type(y) ~= "number" then
			local loc = location() or {}
			map, x, y = loc.map, loc.x, loc.y
		end
		if map ~= "hashira_campo" then return nil end
		if x == 56 and y == 21 then return "goto" end
		if x == 11 and y == 28 then return "gyomei" end
	end

	local function selectable(b)
		return b and b:IsA("GuiButton") and visible(b) and b.AbsoluteSize.X > 1 and b.AbsoluteSize.Y > 1
	end

	local function descendant(p, name)
		local b = p and p:FindFirstChild(name, true)
		return selectable(b) and b or nil
	end

	local function configuredSlot(value, lo, hi, default)
		local n = tonumber(value)
		if n and n % 1 == 0 and n >= lo and n <= hi then return n end
		return default
	end

	-- Match move cards by row and exclude the narrow Back control. The narrow fifth
	-- button is Back. Never fall back to another move if the chosen card is absent.
	local function moveButtons(p)
		local all = buttons(p, "Botao")
		local widest = 0
		for _, b in ipairs(all) do widest = math.max(widest, b.AbsoluteSize.X) end
		local wide = {}
		if widest <= 0 then return wide end
		for _, b in ipairs(all) do
			if selectable(b) and b.AbsoluteSize.X >= widest * 0.65 then wide[#wide+1] = b end
		end
		return wide
	end

	local function chosenMove(list, slot)
		if #list < 2 or #list > 4 then return end
		local left, right = list[1], list[2]
		local a, b = left.AbsolutePosition, right.AbsolutePosition
		if math.abs(a.Y-b.Y)>8 or b.X-a.X < left.AbsoluteSize.X*0.8 then return end
		if slot <= 2 then return list[slot] end
		local col = slot==3 and a.X or b.X
		for i=3,#list do
			local pos = list[i].AbsolutePosition
			if pos.Y-a.Y >= left.AbsoluteSize.Y*0.8 and math.abs(pos.X-col)<=8 then
				return list[i]
			end
		end
	end

	local function dialogButton(p)
		local box = p and p:FindFirstChild("Caixa")
		local inside = box and descendant(box, "TextButton")
		return inside or descendant(p, "ToqueAvanca")
	end

	local function view(f)
		local root = canvas()
		local dialog = root and root:FindFirstChild("Dialog")
		local function currentPanel(name)
			local p = dialog and dialog:FindFirstChild(name)
			return p and visible(p) and p or nil
		end
		local panel = dialog and currentPanel or panel
		local s = { near = gyNear(), timer = panel("RaidPrazo") ~= nil, mode = "none", ready = false }
		s.raidGyomei = raid.on and raid.id == "ht_gyomei"
		s.otherRaid = raid.on and raid.id ~= nil and raid.id ~= "ht_gyomei"
		s.wild = inBattle() and not s.raidGyomei and not s.timer
			and f.phase ~= "loading" and f.phase ~= "fighting" and f.phase ~= "after_reward"
		local p, b, list
		p = panel("RaidPremio")
		if p then
			s.mode, list = "reward", buttons(p, "Botao")
			if #list == 1 then b = list[1] end
		else
			p = panel("Golpes")
			if p then
				s.mode, list = "moves", moveButtons(p)
				b = chosenMove(list,configuredSlot(Config.GyomeiMove,1,4,2))
			else
				p = panel("Acoes")
				if p then
					s.mode, list = "actions", buttons(p,"Botao")
					if #list == 3 then b = list[1] end
				else
					p = panel("ALUGUELUZUI")
					if p then
						s.mode = "team"
						b = descendant(p, "Aluguel" .. configuredSlot(Config.GyomeiSlot,1,6,1))
					else
						p = panel("Escolha")
						if p then
							s.mode, list = "choice", buttons(p,"Botao")
							if #list == 2 then b = list[1] end
						else
							p = panel("ProvasTreino")
							if p then
								s.mode = "trials"
								b = descendant(p:FindFirstChild("Prova_gyomei", true),"Jogar")
							else
								p = panel("TREINOHASHIRA")
								if p then
									s.mode, list = "training", buttons(p,"Botao")
									s.count = #list
									if (s.near == "goto" and #list == 5) or (s.near == "gyomei" and #list == 2) then
										b = list[1]
									end
								else
									b = dialogButton(panel("Dialogo"))
									if b then s.mode = "dialogue"
									elseif s.timer then s.mode = "timer"
									else
										local c = canvas()
										local touch = c and c:FindFirstChild("Touch")
										local toque = touch and touch:FindFirstChild("Toque")
										b = toque and toque:FindFirstChild("Acao")
										local body = b and b:FindFirstChild("Corpo")
										local nested = body and body:FindFirstChild("button")
										if selectable(nested) then b = nested end
										if selectable(b) then s.mode = "talk" end
									end
								end
							end
						end
					end
				end
			end
		end
		s.button = selectable(b) and b or nil
		s.ready = s.button ~= nil
		-- Geometry changes during menu animations. Wait for the same candidate
		-- and same layout on consecutive samples instead of guessing from a partial list.
		local parts = {s.mode, tostring(s.button), tostring(s.count)}
		if list then
			for _, o in ipairs(list) do
				parts[#parts+1] = tostring(o.AbsolutePosition) .. "/" .. tostring(o.AbsoluteSize)
			end
		elseif s.button then
			parts[#parts+1] = tostring(s.button.AbsolutePosition).."/"..tostring(s.button.AbsoluteSize)
		end
		s.signature = table.concat(parts, "|")
		return s
	end

	-- GYOMEI VIEW END
	local f, lastPrint = gyNewFlow(), nil
	local function reset()
		f = gyNewFlow()
		gy.phase, gy.since = "idle", os.clock()
	end
	function gy.resync()
		if not Config.AutoGyomei then return end
		if raid.on or f.phase=="loading" and os.clock()<=f.deadline then
			notify("Gyomei", "Trial active or loading. Waiting for the current screen.")
			return
		end
		reset()
		gy.resets = gy.resets+1
		gy.status = "Reading the visible menu"
	end
	function gy.reset() reset() end
	local function tickUI()
		local s = view(f)
		local now = os.clock()
		local action, status = gySample(f,s,now)
		gy.status = status
		if action and s.ready and s.button and selectable(s.button) then
			local ok, sent = pcall(realClick,s.button)
			if ok and sent then
				gyCommitted(f,action,now)
			else
				gyFailure(f,now)
				gy.status = "Input unavailable. Check the selected button."
			end
		end
		if gy.phase~=f.phase then gy.phase, gy.since=f.phase,now end
		if s.mode=="dialogue" then return 0.10 end
		if s.button and not (s.mode=="talk" and f.phase=="loading") then return 0.11 end
		return 0.24
	end
	task.spawn(function()
		while alive do
			if not Config.AutoGyomei then
				if f.signature or f.phase~="idle" then reset() end
				gy.status = "Off"
				task.wait(0.25)
			else
				local ok, delay = pcall(tickUI)
				if not ok then
					f.signature, f.candidate = nil, nil
					if gy.status~="Could not read the trial UI; waiting" then prefs.uiErrors=prefs.uiErrors+1 end
					gy.status="Could not read the trial UI; waiting"
				end
				task.wait(ok and delay or 0.5)
			end
			if gy.status~=lastPrint then
				lastPrint=gy.status
				print("[SlowHub Gyomei] "..gy.status)
			end
		end
	end)
end

---------------------------------------------------------------- teleport menu
-- Every place below comes from the game's own map data (taken from a dump), so the hub never
-- searches the game for anything: picking a place is just a table lookup and the game's warp.
-- TP DATA BEGIN (generated by gen_tp.py from the game data dump AMH_locais.json; do not edit by hand)
local TP_ORDER = { "Centers", "Shops", "Gyms", "Raids & Bosses", "Hashira", "NPCs & Services", "Muzan Quest", "Items & Chests", "Side Quests", "Dragon Balls", "Farming", "Alphas", "Hunt Animemon", "EV Training", "Maps" }
local TP = {
	["Centers"] = {
		{ "Diablo Oasis", "center_diablo", 5, 5, "up" },
		{ "Wisteria Village", "center_glicinias", 5, 5, "up" },
		{ "Fish-Man Island", "center_gyojin", 5, 5, "up" },
		{ "Hashira Training Field", "center_hashira", 5, 5, "up" },
		{ "Hosu", "center_hosu", 5, 5, "up" },
		{ "Jingle Village", "center_jingle", 5, 5, "up" },
		{ "Karakura Town", "center_karakura", 5, 5, "up" },
		{ "Konoha", "center_konoha", 5, 5, "up" },
		{ "Musutafu", "center_musu", 5, 5, "up" },
		{ "Wave Village", "center_ondas", 5, 5, "up" },
		{ "Paozu Clearing", "center_paozu", 5, 5, "up" },
		{ "Sabaody Archipelago", "center_sabaody", 5, 5, "up" },
		{ "Petal Tower", "center_torre", 5, 5, "up" },
		{ "Mountain Center", "center_tsukimi", 5, 5, "up" },
		{ "West City", "center_westcity", 5, 5, "up" },
	},
	["Shops"] = {
		{ "Wisteria Village", "shop_glicinias", 1, 5, "up" },
		{ "Fish-Man Island", "shop_gyojin", 1, 5, "up" },
		{ "Hosu", "shop_hosu", 1, 5, "up" },
		{ "Karakura Town", "shop_karakura", 1, 5, "up" },
		{ "Konoha", "shop_konoha", 1, 5, "up" },
		{ "Musutafu", "shop_musu", 1, 5, "up" },
		{ "Wave Village", "shop_ondas", 1, 5, "up" },
		{ "Sabaody Archipelago", "shop_sabaody", 1, 5, "up" },
		{ "West City", "shop_westcity", 1, 5, "up" },
		{ "Capsule Shop · West City", "wc_loja_capsulas", 1, 5, "up" },
		{ "Hashira Training Shop (BP) · Goto", "hashira_campo", 56, 21, "up" },
		{ "Crafting Room · Edison", "sala_crafting", 9, 4, "up" },
	},
	["Gyms"] = {
		{ "Gym 1 · Kakashi", "gym_konoha", 10, 5, "up" },
		{ "Gym 2 · Jinbe", "dojo_gyojin", 11, 11, "up" },
		{ "Gym 3 · Endeavor", "agencia_treino", 7, 2, "up" },
		{ "Gym 4 · Byakuya (rematch)", "torre_salao", 7, 6, "up" },
		{ "Gym 5 · Shinobu", "ginasio_borboleta", 7, 3, "up" },
		{ "Gym 6 · Vegeta", "wc_gravidade_3", 9, 5, "up" },
	},
	["Raids & Bosses"] = {
		{ "Raid Machine · The Lookout", "hub_link", 9, 18, "up" },
		{ "Legendary Raid Altar · The Lookout", "hub_link", 30, 24, "up" },
		{ "Ace Fire Monument · Paozu Valley", "pz_vale", 42, 5, "up" },
		{ "Yoriichi / Kokushibo Raid · Natagumo Cave", "natagumo_caverna", 28, 2, "up" },
		{ "Garganta · Grimmjow (Diablo Dunes)", "rr_dunas", 32, 5, "up" },
		{ "Garganta · Nelliel (Diablo Canyon)", "rr_canion", 14, 11, "up" },
		{ "Nakime's Rift · Infinity Castle", "castelo_infinito", 3, 11, "left" },
		{ "Garganta · Route 10", "route10", 25, 3, "up" },
		{ "Garganta · Route 11", "route11", 21, 20, "up" },
		{ "Poseidon · Throne of the Sea", "polvo_trono", 17, 7, "up" },
		{ "Portal · Throne of the Sea", "polvo_trono", 10, 22, "left" },
		{ "Altar · Dragon's Peak", "pk_topo", 14, 7, "up" },
		{ "DIO · DIO's Mansion", "dio_hall", 8, 5, "up" },
		{ "Gotenks · West City", "westcity", 25, 27, "up" },
		{ "Hashira Trials · Goto", "hashira_campo", 56, 21, "up" },
	},
	["Hashira"] = {
		{ "Goto (trials and BP shop)", "hashira_campo", 56, 21, "up" },
		{ "Gyomei", "hashira_campo", 11, 28, "right" },
		{ "Uzui", "hashira_campo", 54, 34, "up" },
		{ "Obanai", "hashira_campo", 34, 33, "up" },
		{ "Sanemi", "hashira_campo", 36, 10, "up" },
		{ "Genya", "hashira_campo", 48, 15, "right" },
		{ "Kagaya", "hashira_treino", 23, 17, "down" },
		{ "Shinobu (Route 03)", "route03", 4, 10, "up" },
		{ "Hashira Board", "hashira_campo", 55, 20, "up" },
	},
	["NPCs & Services"] = {
		{ "Daycare · Fuji", "r07_hospedaria", 6, 4, "up" },
		{ "Crafting · Edison", "sala_crafting", 9, 4, "up" },
		{ "Crafting Machine", "sala_crafting", 5, 3, "up" },
		{ "Alpha Swarm Board · The Lookout", "hub_link", 24, 24, "up" },
		{ "Lookout Portal", "hub_link", 18, 20, "up" },
		{ "Training Weights · Zoro", "torre_patio", 24, 14, "right" },
		{ "Zabuza", "casa_zabuza", 3, 3, "left" },
		{ "Endeavor", "agencia_treino", 7, 2, "up" },
		{ "Garou (Hashira Center)", "center_hashira", 8, 6, "right" },
		{ "Arcade · Musutafu", "musu_fliperama", 5, 3, "up" },
		{ "Temple guards · Route 02 (South)", "route02s", 2, 12, "left" },
		{ "Tartarus entrance · Route 08", "route08", 5, 10, "up" },
		{ "Serpent Hideout · stairs", "esc_escada", 3, 8, "up" },
		{ "Submerged Springs · entrance", "nas_entrada", 6, 8, "up" },
	},
	["Muzan Quest"] = {
		{ "Muzan spot 1 · Wisteria Forest", "route02", 7, 10, "up" },
		{ "Muzan spot 2 · Wisteria Forest", "route02", 42, 24, "up" },
		{ "Muzan spot 3 · Wisteria Forest", "route02", 15, 31, "up" },
		{ "Muzan spot 4 · Wisteria Forest", "route02", 26, 51, "up" },
		{ "Muzan spot 5 · Witches' Forest", "bosque_bruxas", 11, 5, "right" },
		{ "Muzan spot 6 · Witches' Forest", "bosque_bruxas", 11, 23, "up" },
		{ "Muzan · Infinity Castle", "castelo_infinito", 4, 3, "up" },
		{ "Gear 1 · Wisteria Forest", "route02", 43, 29, "down" },
		{ "Gear 2 · Witches' Forest", "bosque_bruxas", 31, 25, "down" },
		{ "Gear 3 · Route 11", "route11", 1, 32, "down" },
		{ "Daily · Slayer Haru · Wisteria Forest", "route02", 25, 30, "right" },
		{ "Daily · Slayer Mitsu · Wisteria Forest", "route02", 37, 31, "right" },
		{ "Daily · Captain Gen · Route 11", "route11", 19, 22, "right" },
		{ "Daily · Kyogai · Infinity Castle", "castelo_infinito", 5, 8, "right" },
		{ "Daily · hunt target · Witches' Forest", "bosque_bruxas", 5, 26, "down" },
		{ "Daily · shadow target · Wisteria Forest", "route02", 11, 29, "down" },
		{ "Daily · raid target · Garganta", "r10_garganta", 4, 2, "up" },
		{ "Daily · flower 1.1 · Wisteria Forest", "route02", 9, 4, "down" },
		{ "Daily · flower 1.2 · Wisteria Forest", "route02", 30, 14, "down" },
		{ "Daily · flower 1.3 · Wisteria Forest", "route02", 43, 26, "down" },
		{ "Daily · flower 1.4 · Wisteria Forest", "route02", 32, 48, "down" },
		{ "Daily · flower 2.1 · Witches' Forest", "bosque_bruxas", 22, 3, "down" },
		{ "Daily · flower 2.2 · Witches' Forest", "bosque_bruxas", 31, 15, "down" },
		{ "Daily · flower 2.3 · Witches' Forest", "bosque_bruxas", 9, 27, "down" },
		{ "Daily · flower 3.1 · Route 11", "route11", 10, 9, "down" },
		{ "Daily · flower 3.2 · Route 11", "route11", 9, 54, "down" },
		{ "Daily · ask Kid · Konoha", "konoha", 33, 20, "down" },
		{ "Daily · ask Villager · Wisteria Village", "glicinias", 26, 22, "down" },
		{ "Daily · ask Officer · Hosu", "hosu", 29, 7, "up" },
		{ "Daily · ask Kid · Wisteria Village", "glicinias", 10, 23, "left" },
		{ "Daily · ask Guard · Wisteria Village", "glicinias", 16, 4, "right" },
		{ "Daily · letter · Hosu shop", "shop_hosu", 1, 5, "up" },
		{ "Daily · letter · Sabaody shop", "shop_sabaody", 1, 5, "up" },
		{ "Daily · letter · Karakura Town shop", "shop_karakura", 1, 5, "up" },
		{ "Daily · letter · Wisteria Village shop", "shop_glicinias", 1, 5, "up" },
		{ "Daily · letter · Wave Village shop", "shop_ondas", 1, 5, "up" },
		{ "Daily · letter · Musutafu shop", "shop_musu", 1, 5, "up" },
	},
	["Items & Chests"] = {
		{ "Chest · Ashido's Hut · 10,6", "hmn_cabana", 10, 7, "up" },
		{ "Chest · Focus Scroll · Beast Forest (North)", "mata_norte", 37, 37, "right" },
		{ "Item · Full Heal x2 · Beast Forest (North)", "mata_norte", 47, 33, "right" },
		{ "Item · Burn Gel x2 · Beast Forest (North)", "mata_norte", 45, 4, "up" },
		{ "Chest · Super Potion · Beast Forest (North)", "mata_norte", 6, 27, "up" },
		{ "Chest · Senzu Bean x2 · Beast Forest (North)", "mata_norte", 50, 33, "up" },
		{ "Chest · Fire Stone · Beast Forest (North)", "mata_norte", 16, 5, "up" },
		{ "Chest · Haki Orb x2 · Beast Forest (South)", "mata_sul", 51, 37, "up" },
		{ "Chest · Hyper Potion x2 · Beast Forest (South)", "mata_sul", 45, 10, "up" },
		{ "Chest · Training Diary · Beast Forest (South)", "mata_sul", 10, 35, "right" },
		{ "Item · Full Heal · Beast Forest (South)", "mata_sul", 44, 9, "up" },
		{ "Chest · Haki Orb · Beast Forest (South)", "mata_sul", 14, 13, "up" },
		{ "Item · Super Potion x2 · Beast Forest (South)", "mata_sul", 10, 35, "up" },
		{ "Chest · Cairo Street · 22,5", "dio_rua", 22, 6, "up" },
		{ "Chest · Cirucci's Hall · 13,3", "ln_arena_cirucci", 13, 4, "up" },
		{ "Item · Big Pearl · Coral Hill", "gyo_coral", 31, 18, "right" },
		{ "Item · Big Pearl · Dagoba Beach", "dagoba", 2, 11, "left" },
		{ "Chest · Haki Orb · Dagoba Beach", "dagoba", 21, 9, "down" },
		{ "Chest · Dark Room · 2,3", "ln_escuro", 2, 4, "up" },
		{ "Chest · Dark Room · 11,4", "ln_escuro", 11, 5, "up" },
		{ "Chest · Dark Room · 4,8", "ln_escuro", 4, 9, "up" },
		{ "Chest · Dordoni's Arena · 2,3", "ln_arena_dordoni", 2, 4, "up" },
		{ "Chest · Dune Sea · 46,27", "hm_dunas", 46, 28, "up" },
		{ "Chest · Dune Sea · 9,4", "hm_dunas", 9, 5, "up" },
		{ "Chest · Empty Tower · 9,3", "ln_torre_vazia", 9, 4, "up" },
		{ "Item · Strong Incense · Endeavor Agency", "agencia_andar2", 13, 15, "right" },
		{ "Chest · Fake Karakura · 5,26", "karakura_falsa", 5, 27, "up" },
		{ "Chest · Fake Karakura · 41,17", "karakura_falsa", 41, 18, "up" },
		{ "Chest · Fake Karakura · 11,38", "karakura_falsa", 11, 39, "up" },
		{ "Item · Burn Gel x2 · Fire Zone", "usj_incendio", 16, 3, "up" },
		{ "Item · Spare Part · Fire Zone", "usj_incendio", 6, 20, "left" },
		{ "Item · Pearl · Fish-Man Island", "gyojin", 3, 11, "up" },
		{ "Item · Pearl · Fish-Man Island · 40,21", "gyojin", 39, 21, "right" },
		{ "Item · Pearl · Fish-Man Island · 31,33", "gyojin", 31, 34, "up" },
		{ "Item · Pearl · Fish-Man Island · 8,35", "gyojin", 10, 35, "left" },
		{ "Item · Fish-Man Island · 2,9", "gyojin", 2, 10, "up" },
		{ "Chest · Super Potion · Flood Zone", "usj_inundacao", 3, 2, "up" },
		{ "Item · Spare Part · Flood Zone", "usj_inundacao", 2, 2, "left" },
		{ "Chest · Forest of Menos (1) · 9,34", "menos_1", 9, 35, "up" },
		{ "Chest · Forest of Menos (1) · 39,26", "menos_1", 38, 26, "right" },
		{ "Chest · Forest of Menos (1) · 20,37", "menos_1", 20, 36, "down" },
		{ "Chest · Forest of Menos (1) · 38,15", "menos_1", 38, 16, "up" },
		{ "Chest · Forest of Menos (1) · 7,10", "menos_1", 7, 11, "up" },
		{ "Chest · Forest of Menos (2) · 5,32", "menos_2", 4, 32, "right" },
		{ "Chest · Forest of Menos (2) · 3,14", "menos_2", 3, 15, "up" },
		{ "Chest · Forest of Menos (2) · 37,28", "menos_2", 37, 29, "up" },
		{ "Chest · Fossil Cave · 9,9", "natagumo_caverna", 8, 9, "right" },
		{ "Chest · Fossil Cave · 45,5", "natagumo_caverna", 44, 5, "right" },
		{ "Chest · Fossil Cave · 24,27", "natagumo_caverna", 24, 28, "up" },
		{ "Chest · Gantenbainne's Ring · 13,11", "ln_arena_gantenbainne", 13, 12, "up" },
		{ "Chest · Gate of Las Noches · 26,19", "hm_portao", 26, 20, "up" },
		{ "Chest · Gate of Las Noches · 4,9", "hm_portao", 4, 10, "up" },
		{ "Chest · Zabuza's Sword · Gato's Vault", "arm_cofre", 5, 2, "up" },
		{ "Chest · Zabuza's Sword · Gato's Vault · 6,1", "arm_cofre", 6, 2, "up" },
		{ "Item · Strength Scroll · Ground Beta", "gb", 38, 12, "down" },
		{ "Chest · Gyomei's Rosary · Hashira Training Field", "hashira_campo", 17, 11, "down" },
		{ "Chest · Attack Manual · Hashira Training Field", "hashira_campo", 48, 11, "right" },
		{ "Chest · Speed Manual · Hashira Training Field", "hashira_campo", 57, 31, "up" },
		{ "Item · Chakra Scroll · Hosu", "hosu", 39, 1, "left" },
		{ "Item · Super Potion · Hosu", "hosu", 19, 31, "right" },
		{ "Item · Fire Stone · Hosu", "hosu", 41, 15, "up" },
		{ "Chest · Hueco Mundo · 4,5", "hm_chegada", 4, 6, "up" },
		{ "Chest · Karakura Docks · 5,18", "karakura_doca", 4, 18, "right" },
		{ "Chest · Senzu Bean · Karakura Town", "karakura", 13, 30, "right" },
		{ "Chest · Hyper Potion x2 · Karakura Town", "karakura", 44, 11, "down" },
		{ "Chest · Hyper Potion · Karakura Town", "karakura", 3, 36, "up" },
		{ "Chest · Burn Gel x2 · Karakura Town", "karakura", 14, 27, "right" },
		{ "Chest · Iron Scroll · Kota's Cave", "gruta_1f", 6, 17, "up" },
		{ "Item · Super Potion · Kota's Cave", "gruta_1f", 30, 17, "up" },
		{ "Chest · Haki Orb · Kota's Cave B1F", "gruta_b1f", 12, 3, "up" },
		{ "Item · Spirit Scroll · Kota's Cave B1F", "gruta_b1f", 30, 21, "up" },
		{ "Item · Strong Incense · Kota's Cave B1F", "gruta_b1f", 3, 21, "up" },
		{ "Chest · Thunder Stone · Kota's Hideout", "kota_cabana", 3, 3, "up" },
		{ "Chest · Strong Incense · Landslide Zone", "usj_deslizamento", 19, 8, "up" },
		{ "Item · Dense Bone · Landslide Zone", "usj_deslizamento", 19, 4, "up" },
		{ "Item · Spare Part · Landslide Zone", "usj_deslizamento", 2, 7, "up" },
		{ "Chest · Las Noches · 5,22", "ln_ceu_falso", 5, 23, "up" },
		{ "Chest · Las Noches · 47,33", "ln_ceu_falso", 46, 33, "right" },
		{ "Chest · Las Noches · 13,9", "ln_ceu_falso", 13, 10, "up" },
		{ "Chest · Las Noches · 9,27", "ln_ceu_falso", 8, 27, "right" },
		{ "Item · Kakashi's Bell · Leaf Arena", "gym_konoha", 6, 14, "down" },
		{ "Chest · Iron Scroll · Mountain Zone", "usj_montanha", 20, 16, "up" },
		{ "Item · Spare Part · Mountain Zone", "usj_montanha", 1, 2, "up" },
		{ "Chest · Mt. Natagumo · 24,9", "natagumo", 24, 10, "up" },
		{ "Chest · Mt. Natagumo · 9,37", "natagumo", 9, 38, "up" },
		{ "Chest · Mt. Natagumo · 45,24", "natagumo", 44, 24, "right" },
		{ "Chest · Mt. Natagumo · 23,43", "natagumo", 23, 44, "up" },
		{ "Item · Super Potion · Mt. Tsukimi 1F", "tsukimi_1f", 29, 21, "up" },
		{ "Item · Mt. Tsukimi 1F · 3,3", "tsukimi_1f", 3, 4, "up" },
		{ "Item · Mt. Tsukimi 1F · 2,1", "tsukimi_sala", 2, 2, "up" },
		{ "Item · Mt. Tsukimi B1F · 19,2", "tsukimi_b1f", 19, 3, "up" },
		{ "Item · Super Potion · Mt. Tsukimi B2F", "tsukimi_b2f", 3, 24, "left" },
		{ "Item · Senzu Bean · Mt. Tsukimi B2F", "tsukimi_b2f", 28, 12, "right" },
		{ "Item · Gold Bar · Musutafu", "musutafu", 42, 2, "up" },
		{ "Item · Big Pearl · Musutafu", "musutafu", 5, 0, "down" },
		{ "Item · Obstacle Race · 19,41", "estadio_corrida", 19, 42, "up" },
		{ "Item · Focus Scroll · Obstacle Race", "estadio_corrida", 17, 21, "down" },
		{ "Chest · Octopus Grotto · 9,28", "polvo_1f", 9, 29, "up" },
		{ "Chest · Octopus Grotto · 36,20", "polvo_1f", 36, 21, "up" },
		{ "Chest · Quartz Grove · 5,16", "hm_quartzo", 5, 17, "up" },
		{ "Chest · Quartz Grove · 9,28", "hm_quartzo", 9, 29, "up" },
		{ "Chest · Quartz Grove · 26,7", "hm_quartzo", 25, 7, "right" },
		{ "Item · Route 01 · 2,16", "route01", 2, 17, "up" },
		{ "Item · Route 02 (South) · 19,22", "route02s", 19, 23, "up" },
		{ "Item · Route 03 · 27,3", "route03", 27, 4, "up" },
		{ "Item · Route 04 · 25,3", "route04", 24, 3, "right" },
		{ "Item · Route 04 · 28,15", "route04", 28, 16, "up" },
		{ "Item · Route 05 · 26,9", "route05", 26, 10, "up" },
		{ "Item · Route 06 · 21,2", "route06", 21, 3, "up" },
		{ "Item · Senzu Bean · Route 07", "route07", 2, 42, "left" },
		{ "Item · Full Heal · Route 07", "route07", 21, 38, "up" },
		{ "Item · Ninja Orb · Route 07", "route07", 21, 14, "up" },
		{ "Chest · Gourd Sand · Route 08", "route08", 1, 18, "up" },
		{ "Chest · Gold Bar · Route 08", "route08", 33, 39, "left" },
		{ "Chest · Spirit Scroll · Route 08", "route08", 11, 2, "up" },
		{ "Chest · Full Heal x2 · Route 08", "route08", 38, 6, "up" },
		{ "Chest · Wind Scroll · Route 08", "route08", 29, 10, "up" },
		{ "Item · Strong Incense · Route 08", "route08", 36, 21, "right" },
		{ "Chest · Super Potion · Route 08", "route08", 37, 32, "up" },
		{ "Item · Hyper Potion · Route 09", "route09", 3, 10, "up" },
		{ "Chest · Water Stone · Route 09", "route09", 10, 11, "up" },
		{ "Chest · Orb x3 · Route 09", "route09", 18, 49, "up" },
		{ "Chest · Super Potion · Route 09", "route09", 10, 32, "up" },
		{ "Chest · Hyper Potion x2 · Route 10", "route10", 22, 3, "up" },
		{ "Item · Senzu Bean · Route 10", "route10", 3, 40, "up" },
		{ "Chest · Moon Orb x3 · Route 10", "route10", 44, 22, "up" },
		{ "Chest · Full Heal · Ruins Zone", "usj_ruinas", 20, 3, "up" },
		{ "Item · Super Potion x2 · Ruins Zone", "usj_ruinas", 5, 11, "up" },
		{ "Item · Spare Part · Ruins Zone", "usj_ruinas", 22, 2, "up" },
		{ "Chest · Ruins of Negal · 6,26", "hm_negal", 6, 27, "up" },
		{ "Chest · Ruins of Negal · 31,22", "hm_negal", 30, 22, "right" },
		{ "Chest · Ruins of Negal · 5,16", "hm_negal", 6, 16, "left" },
		{ "Chest · Ruins of Negal · 28,13", "hm_negal", 28, 14, "up" },
		{ "Chest · Ruins of Negal · 18,3", "hm_negal", 18, 4, "up" },
		{ "Chest · Rukongai · 12,33", "rukongai", 12, 34, "up" },
		{ "Chest · Rukongai · 4,25", "rukongai", 4, 26, "up" },
		{ "Chest · Rukongai · 6,7", "rukongai", 6, 8, "up" },
		{ "Item · Chopper's Medicine · Sabaody Archipelago", "sabaody", 1, 18, "down" },
		{ "Item · Sea Forest · 37,32", "mar_floresta", 37, 33, "up" },
		{ "Chest · Seireitei · 14,42", "seireitei", 14, 43, "up" },
		{ "Chest · Seireitei Sewers · 20,21", "esgoto_seireitei", 20, 22, "up" },
		{ "Item · Servants' Passage · 2,4", "ryugu_tunel", 2, 5, "up" },
		{ "Chest · Sky over Karakura · 24,18", "kf_ceu", 24, 19, "up" },
		{ "Chest · Sluice Chamber · 5,1", "esgoto_camara", 5, 2, "up" },
		{ "Chest · Squad 4 Garden · 12,12", "jardim_4div", 12, 13, "up" },
		{ "Chest · Squad 4 Garden · 38,19", "jardim_4div", 38, 20, "up" },
		{ "Chest · Squad 4 Garden · 34,5", "jardim_4div", 34, 6, "up" },
		{ "Chest · Squad 9 Barracks · 2,3", "ss_quartel3", 2, 4, "up" },
		{ "Chest · Storeroom · 4,2", "ln_deposito", 4, 3, "up" },
		{ "Chest · Storeroom · 9,2", "ln_deposito", 9, 3, "up" },
		{ "Chest · Storeroom · 1,8", "ln_deposito", 1, 9, "up" },
		{ "Chest · Haki Orb · Storm Zone", "usj_tempestade", 2, 16, "left" },
		{ "Item · Thunder Stone · Storm Zone", "usj_tempestade", 4, 15, "up" },
		{ "Item · Spare Part · Storm Zone", "usj_tempestade", 7, 2, "up" },
		{ "Chest · Water Hose Emblem · Sunken Springs", "nas_terraco", 8, 5, "up" },
		{ "Chest · Gold Bar · Sunken Springs - Hidden Valley", "nas_vale", 30, 16, "up" },
		{ "Chest · Ninja Ration x2 · Sunken Springs - Hidden Valley", "nas_vale", 8, 34, "up" },
		{ "Chest · Big Pearl · Sunken Springs - Hidden Valley", "nas_vale", 36, 12, "left" },
		{ "Chest · Senzu Bean · Sunken Springs - Hidden Valley", "nas_vale", 44, 14, "up" },
		{ "Chest · Water Stone · Sunken Springs - Mural Grotto", "nas_gruta_lore", 2, 2, "left" },
		{ "Chest · Orb x5 · Sunken Springs - Root Basin", "nas_raizes_b", 5, 9, "right" },
		{ "Chest · Hyper Potion · Sunken Springs - Root Hall", "nas_raizes_a", 7, 9, "up" },
		{ "Chest · Hyper Potion x2 · Sunken Springs - Spring Well", "nas_poco", 13, 14, "up" },
		{ "Chest · Sunken Temple · 34,31", "polvo_2f", 34, 32, "up" },
		{ "Chest · Szayel's Lab · 6,2", "ln_lab", 6, 3, "up" },
		{ "Chest · Tower · 13,3", "ln_torre_2", 13, 4, "up" },
		{ "Chest · Tower of Repentance · 13,3", "torre_sala2", 13, 4, "up" },
		{ "Chest · Tres Cifras · 31,25", "ln_tres_cifras", 31, 26, "up" },
		{ "Chest · Tres Cifras · 8,13", "ln_tres_cifras", 8, 14, "up" },
		{ "Item · Wind Scroll · U.A. Stadium", "estadio_fora", 25, 14, "right" },
		{ "Chest · Full Heal x2 · U.S.J. Central Plaza", "usj_praca", 52, 17, "up" },
		{ "Item · Chopper's Medicine · Undersea Route", "undersea", 2, 34, "up" },
		{ "Item · Gold Bar · Undersea Route", "undersea", 31, 3, "up" },
		{ "Item · Undersea Route · 3,36", "undersea", 3, 37, "up" },
		{ "Item · Undersea Route · 32,15", "undersea", 32, 16, "up" },
		{ "Item · Underwater Temple · 11,8", "templo_p1", 12, 8, "left" },
		{ "Item · Wave Road · 21,11", "estrada_ondas", 20, 11, "right" },
		{ "Chest · White Desert · 6,37", "deserto_branco", 6, 38, "up" },
		{ "Chest · White Desert · 18,35", "deserto_branco", 18, 36, "up" },
		{ "Chest · White Desert · 11,9", "deserto_branco", 11, 10, "up" },
		{ "Chest · White Desert · 42,8", "deserto_branco", 42, 9, "up" },
		{ "Chest · White Desert · 56,34", "deserto_branco", 56, 35, "up" },
		{ "Chest · White Desert · 54,46", "deserto_branco", 53, 46, "right" },
		{ "Chest · White Desert · 56,11", "deserto_branco", 56, 12, "up" },
		{ "Chest · White Desert · 59,39", "deserto_branco", 59, 40, "up" },
		{ "Chest · Super Potion · Wild Cats' Lodge", "mata_alojamento", 27, 5, "up" },
		{ "Chest · Wind Canyon · 10,30", "hm_canion", 10, 31, "up" },
		{ "Chest · Wind Canyon · 19,23", "hm_canion", 19, 24, "up" },
		{ "Chest · Wind Canyon · 11,17", "hm_canion", 11, 18, "up" },
		{ "Chest · Wind Canyon · 3,11", "hm_canion", 2, 11, "right" },
		{ "Chest · Wind Canyon · 22,3", "hm_canion", 22, 4, "up" },
		{ "Item · Wisteria Forest · 21,40", "route02", 20, 40, "right" },
		{ "Item · Wisteria Forest · 20,26", "route02", 21, 26, "left" },
		{ "Item · Wisteria Forest · 5,3", "route02", 5, 4, "up" },
		{ "Item · Wisteria Forest · 43,44", "route02", 42, 44, "right" },
		{ "Item · Witches' Forest · 29,4", "bosque_bruxas", 29, 5, "up" },
		{ "Item · Witches' Forest · 4,23", "bosque_bruxas", 4, 24, "up" },
		{ "Item · Witches' Forest · 30,27", "bosque_bruxas", 30, 28, "up" },
	},
	["Side Quests"] = {
		{ "Become the Monster · Hashira Training Field Center", "center_hashira", 8, 6, "right" },
		{ "Bubble Mail · Fish-Man Island", "gyojin", 13, 34, "up" },
		{ "Mermaid Cafe Orders · Mermaid Cafe", "cafe_sereia", 6, 3, "right" },
		{ "The Army Recruit · Fish-Man District", "gyo_distrito", 15, 27, "right" },
		{ "The Candy Order · Candy Factory", "gyo_fabrica", 5, 5, "up" },
		{ "The Karate from the Deep · Fish-Man Karate Dojo", "dojo_gyojin", 11, 11, "up" },
		{ "The Queen's Petition · Ryugu Palace", "ryugu_2f", 7, 10, "up" },
		{ "The Sleeping Guardian · Sea Forest", "mar_floresta", 20, 14, "up" },
		{ "A Letter for Sanemi · Hashira Training Field", "hashira_campo", 48, 15, "right" },
		{ "Hunt the Hunter · Hashira Training Field Center", "center_hashira", 8, 6, "right" },
		{ "King of the Mountain · Hashira Training Field", "hashira_campo", 26, 20, "up" },
		{ "The Missing Kunoichi · Hashira Training Grounds", "hashira_treino", 34, 17, "right" },
		{ "Where's Zenitsu? · Hashira Training Field", "hashira_campo", 35, 22, "up" },
		{ "The World · DIO's Mansion", "dio_hall", 8, 5, "up" },
		{ "Clones on the Loose · Hokage Office", "k_gabinete", 3, 2, "right" },
		{ "D-Rank Missions · Hokage Office", "k_gabinete", 7, 4, "right" },
		{ "Gate Duty · Konoha", "konoha", 2, 17, "up" },
		{ "Ichiraku Express · Ichiraku Ramen", "k_ichiraku", 2, 2, "right" },
		{ "Shadow Shogi · Konoha", "konoha", 14, 27, "left" },
		{ "Tenten's Forge · Konoha Shop", "shop_konoha", 0, 3, "right" },
		{ "The Academy Exam · Ninja Academy", "k_academia", 4, 3, "up" },
		{ "Dragon Ball Hunt · Capsule Corp.", "wc_capsule", 15, 6, "up" },
		{ "Lunch for Goku · Goku's House", "pz_casa_goku", 2, 5, "up" },
		{ "Oolong's Disguises · Paozu Clearing", "pz_clareira", 25, 13, "up" },
		{ "Desert Treasure Map · Diablo Dunes", "rr_dunas", 23, 5, "up" },
		{ "Dr. Gero's Lab · Capsule Corp.", "wc_capsule", 15, 6, "up" },
		{ "Eighter's Bomb · Jingle Village", "rr_jingle", 21, 19, "right" },
		{ "Red Rifts · Capsule Corp.", "wc_capsule", 15, 6, "up" },
		{ "Warm Scarves · Jingle Village", "rr_jingle", 19, 31, "up" },
		{ "The Substitute Badge · Route 04", "route04", 33, 13, "down" },
		{ "Anchor Arm-Wrestle · Anchor Forge", "sab_int_pedra", 3, 5, "up" },
		{ "Bon Chari Runaway · Bubble House", "sab_int_rosa", 4, 5, "up" },
		{ "Ferris Wheel Postcard · Souvenir Shop", "sab_int_parque", 1, 2, "right" },
		{ "Handsome Problems · East Mangrove", "sab_mangue", 35, 13, "right" },
		{ "House Call · Clinic", "sab_int_lilas", 4, 4, "up" },
		{ "Pop Before Delivery · Sabaody Archipelago", "sabaody", 26, 15, "up" },
		{ "Rumor Mill · Informant's House", "sab_int_branca2", 4, 5, "up" },
		{ "Shambles Shell Game · Lawless Area", "sab_semlei", 12, 13, "right" },
		{ "Snack for the Sentry · Sabaody Archipelago", "sabaody", 23, 23, "right" },
		{ "Sticky Situation · Resin Collector's House", "sab_int_creme", 4, 5, "up" },
		{ "Taste Test · Sabaody Park", "sab_parque", 11, 15, "up" },
		{ "Which Way Is the Ship? · Sabaody Archipelago", "sabaody", 11, 23, "right" },
		{ "Edison's Workshop · Crafting Room", "sala_crafting", 9, 4, "up" },
		{ "Lost Yamcha · West City", "westcity", 22, 21, "left" },
		{ "Scoop of the Day · West City", "westcity", 41, 23, "down" },
		{ "The Eight-Handled Wheel · West City", "westcity", 18, 38, "right" },
		{ "The Silent Hashira · Wisteria Village", "glicinias", 14, 16, "left" },
		{ "Time Stands Still · Wisteria Village House", "k_glic_casa", 6, 3, "up" },
	},
	["Dragon Balls"] = {
		{ "1-Star Ball · Muscle Tower (first hunt)", "rr_torre_5", 10, 3, "up" },
		{ "2-Star Ball · Paozu Gorge (first hunt)", "pz_desfiladeiro", 21, 18, "up" },
		{ "3-Star Ball · Red Ribbon HQ (first hunt)", "rr_qg_red", 11, 9, "up" },
		{ "5-Star Ball · Yamcha's Cave (first hunt)", "rr_yamcha_toca", 7, 3, "up" },
		{ "6-Star Ball · Pilaf's Castle (first hunt)", "rr_pilaf_torre", 7, 3, "up" },
		{ "7-Star Ball · Ice Cave (first hunt)", "rr_gelo_2", 34, 20, "up" },
	},
	["Farming"] = {
		{ "Gyojin Pearl · Sea Forest", "mar_floresta", 18, 28, "down" },
		{ "Cave Crystal · Kota's Cave", "gruta_1f", 23, 8, "down" },
		{ "Forest Moss · Beast Forest (North)", "mata_norte", 28, 29, "down" },
		{ "Hosu Soot · Hosu", "hosu", 38, 15, "down" },
		{ "Moon Dust · Mt. Tsukimi 1F", "tsukimi_1f", 16, 13, "down" },
		{ "Musutafu Leaf · Route 06", "route06", 16, 17, "down" },
		{ "Rukongai Tile · Rukongai", "rukongai", 8, 32, "down" },
		{ "Sabaody Bubble · East Mangrove", "sab_mangue", 14, 16, "down" },
		{ "Seireitei Seal · Seireitei Sewers", "esgoto_seireitei", 15, 11, "down" },
		{ "Spirit Dust · Karakura Town", "karakura", 12, 26, "down" },
		{ "U.S.J. Gear · Landslide Zone", "usj_deslizamento", 11, 8, "down" },
		{ "Wave Salt · Wave Road", "estrada_ondas", 8, 19, "down" },
		{ "White Sand · White Desert", "deserto_branco", 28, 25, "down" },
		{ "Wisteria Pollen · Route 01", "route01", 9, 27, "down" },
	},
	["Alphas"] = {
		{ "Rock Lee · Route 01 · Lv 6", "route01", 9, 27, "down" },
		{ "Nezuko · Route 03 · Lv 7", "route03", 23, 11, "down" },
		{ "Koby · Wisteria Forest · Lv 8", "route02", 11, 20, "down" },
		{ "Gaara · Route 05 · Lv 14", "route05", 12, 16, "down" },
		{ "Kisame · East Mangrove · Lv 20", "sab_mangue", 14, 16, "down" },
		{ "Itachi · Route 07 · Lv 31-32", "route07", 10, 12, "down" },
		{ "Bakugo · Hosu · Lv 33", "hosu", 38, 15, "down" },
		{ "Greed · Kota's Cave B1F · Lv 34", "gruta_b1f", 6, 5, "down" },
		{ "Hanami · Witches' Forest · Lv 36", "bosque_bruxas", 4, 26, "down" },
		{ "Levi Ackerman · Route 09 · Lv 45", "route09", 4, 29, "down" },
		{ "Chad · Karakura Town · Lv 53", "karakura", 11, 26, "down" },
		{ "Kanao · Rukongai · Lv 56", "rukongai", 6, 32, "down" },
		{ "Reiner Braun · Dune Sea · Lv 61", "hm_dunas", 49, 11, "down" },
		{ "Grimmjow · Forest of Menos (2) · Lv 63", "menos_2", 34, 26, "down" },
		{ "Broly · Forest Depths · Lv 90", "menos_fundo", 17, 9, "down" },
		{ "Monkey D. Garp · Paozu Trail · Lv 82", "pz_trilha", 16, 33, "down" },
	},
	["Hunt Animemon"] = {
		{ "All Might · Paozu Trail · 12% · Lv 78-79", "pz_trilha", 16, 33, "down" },
		{ "Android 18 · Snowy Forest · 11% · Lv 88-90", "rr_neve_floresta", 6, 21, "down" },
		{ "Anya · Squad 4 Garden · 28% · Lv 52-54", "jardim_4div", 14, 25, "down" },
		{ "Arlong · Octopus Grotto · 25% · Lv 50-50", "polvo_1f", 20, 19, "down" },
		{ "Arthur Boyle · Route 10 · 30% · Lv 44-46", "route10", 18, 17, "down" },
		{ "Askeladd · Beast Forest Lookout · 14% · Lv 26-28", "mata_mirante", 4, 12, "down" },
		{ "Bakugo · Fire Zone · 47% · Lv 25-28", "usj_incendio", 4, 11, "down" },
		{ "Broly · Diablo Canyon · 10% · Lv 86-89", "rr_canion", 29, 27, "down" },
		{ "Buggy · East Mangrove · 25% · Lv 14-17", "sab_mangue", 14, 16, "down" },
		{ "Chad · Dagoba Beach · 45% · Lv 43-44", "dagoba", 20, 6, "down" },
		{ "Charmy · Karakura Town · 7% · Lv 48-50", "karakura", 12, 26, "down" },
		{ "Dabi · Diablo Canyon · 10% · Lv 86-89", "rr_canion", 29, 27, "down" },
		{ "Dio Brando · Route 10 · 50% · Lv 45-47", "route10", 27, 8, "down" },
		{ "Doflamingo · Diablo Canyon · 9% · Lv 86-89", "rr_canion", 29, 27, "down" },
		{ "Erza · Squad 4 Garden · 5% · Lv 52-54", "jardim_4div", 14, 25, "down" },
		{ "Esdeath · Snowfield · 16% · Lv 87-90", "rr_neve_campo", 32, 6, "down" },
		{ "Frost · Sunken Temple · 23% · Lv 50-50", "polvo_2f", 26, 25, "down" },
		{ "Gaara · Landslide Zone · 35% · Lv 31-34", "usj_deslizamento", 11, 8, "down" },
		{ "Gajeel · Dr. Gero's Lab · 20% · Lv 104-108", "rr_lab_1", 15, 12, "down" },
		{ "Genos · Dr. Gero's Lab · 25% · Lv 104-108", "rr_lab_1", 15, 12, "down" },
		{ "Gloxinia · Paozu Woods · 12% · Lv 80-81", "pz_bosque", 27, 29, "down" },
		{ "Gotenks · Paozu Valley · 12% · Lv 79-80", "pz_vale", 31, 30, "down" },
		{ "Greed · Mountain Zone · 50% · Lv 31-34", "usj_montanha", 12, 12, "down" },
		{ "Grimmjow · Diablo Dunes · 10% · Lv 86-89", "rr_dunas", 15, 33, "down" },
		{ "Gyomei · Kota's Cave B1F · 30% · Lv 29-31", "gruta_b1f", 17, 16, "down" },
		{ "Hanami · Rukongai · 11% · Lv 51-53", "rukongai", 8, 32, "down" },
		{ "Hidan · Lunar Crater · 30% · Lv 9-12", "tsukimi_cratera", 9, 4, "down" },
		{ "Hisoka · Ice Cave · 21% · Lv 89-91", "rr_gelo_1", 16, 16, "down" },
		{ "Ichigo · Karakura Town · 17% · Lv 47-50", "karakura", 12, 26, "down" },
		{ "Inosuke · Beast Forest (North) · 35% · Lv 30-30", "mata_norte", 12, 8, "down" },
		{ "Iruka · Beast Forest Lookout · 30% · Lv 26-28", "mata_mirante", 4, 12, "down" },
		{ "Itachi · Route 07 · 5% · Lv 31-32", "route07", 14, 19, "down" },
		{ "Jinbe · Octopus Grotto · 15% · Lv 50-50", "polvo_1f", 20, 19, "down" },
		{ "Juvia · Octopus Grotto · 10% · Lv 50-50", "polvo_1f", 20, 19, "down" },
		{ "Kabuto · Route 05 · 20% · Lv 8-11", "route05", 12, 16, "down" },
		{ "Kanao · Beast Forest (North) · 35% · Lv 30-30", "mata_norte", 12, 8, "down" },
		{ "Kashimo · Snowfield · 13% · Lv 87-90", "rr_neve_campo", 32, 6, "down" },
		{ "Katakuri · Paozu Gorge · 9% · Lv 80-81", "pz_desfiladeiro", 26, 23, "down" },
		{ "Kiba · Mountain Zone · 40% · Lv 31-31", "usj_montanha", 12, 12, "down" },
		{ "Killua · Dr. Gero's Lab · 15% · Lv 104-108", "rr_lab_1", 15, 12, "down" },
		{ "Kimimaro · Mt. Tsukimi 1F · 21% · Lv 8-9", "tsukimi_1f", 16, 13, "down" },
		{ "Kirishima · Hosu · 15% · Lv 27-28", "hosu", 38, 15, "down" },
		{ "Kisame · Wave Coast · 45% · Lv 12-14", "costa_ondas", 25, 19, "down" },
		{ "Koby · Route 02 (South) · 20% · Lv 2-3", "route02s", 16, 10, "down" },
		{ "Kurapika · Hashira Training Grounds · 3% · Lv 77-79", "hashira_treino", 30, 20, "down" },
		{ "Levi Ackerman · Route 09 · 8% · Lv 43-43", "route09", 5, 16, "down" },
		{ "Maki Zenin · Beast Forest (North) · 20% · Lv 30-30", "mata_norte", 12, 8, "down" },
		{ "Megumi Fushiguro · Karakura Town (Night) · 25% · Lv 48-51", "karakura_noite", 42, 15, "down" },
		{ "Mereoleona · Route 07 · 39% · Lv 30-33", "route07", 14, 19, "down" },
		{ "Mikasa Ackerman · Snowy Forest · 15% · Lv 88-90", "rr_neve_floresta", 6, 21, "down" },
		{ "Nami · Route 04 · 40% · Lv 6-8", "route04", 22, 15, "down" },
		{ "Neito Monoma · Hosu · 12% · Lv 27-29", "hosu", 38, 15, "down" },
		{ "Nel · Forest of Menos (1) · 13% · Lv 58-60", "menos_1", 21, 19, "down" },
		{ "Nezuko · Wisteria Forest · 23% · Lv 2-5", "route02", 11, 20, "down" },
		{ "Noelle · Route 06 · 40% · Lv 22-25", "route06", 16, 17, "down" },
		{ "Okarun · Seireitei Sewers · 19% · Lv 51-54", "esgoto_seireitei", 15, 11, "down" },
		{ "Orihime · Lunar Crater · 15% · Lv 10-12", "tsukimi_cratera", 9, 4, "down" },
		{ "Page One · Paozu Valley · 14% · Lv 79-80", "pz_vale", 31, 30, "down" },
		{ "Piccolo · Beast Forest (South) · 13% · Lv 33-35", "mata_sul", 27, 36, "down" },
		{ "Reiner Braun · Route 10 · 35% · Lv 43-45", "route10", 9, 27, "down" },
		{ "Rengoku · Hashira Training Grounds · 12% · Lv 78-81", "hashira_treino", 30, 20, "down" },
		{ "Reze · Route 07 · 45% · Lv 30-32", "route07", 14, 19, "down" },
		{ "Rimuru · Sunken Temple · 2% · Lv 50-50", "polvo_2f", 26, 25, "down" },
		{ "Rock Lee · Route 01 · 55% · Lv 1-3", "route01", 9, 27, "down" },
		{ "Rui · Mt. Natagumo · 7% · Lv 73-75", "natagumo", 13, 38, "down" },
		{ "Rukia · Route 10 · 45% · Lv 45-47", "route10", 27, 8, "down" },
		{ "Sakura · Squad 4 Garden · 10% · Lv 53-55", "jardim_4div", 32, 7, "down" },
		{ "Sanemi · Squad 4 Garden · 19% · Lv 52-54", "jardim_4div", 14, 25, "down" },
		{ "Sanji · Route 06 · 15% · Lv 23-25", "route06", 16, 17, "down" },
		{ "Sesshomaru · Hashira Training Grounds · 17% · Lv 77-80", "hashira_treino", 30, 20, "down" },
		{ "Shigaraki · Landslide Zone · 55% · Lv 31-34", "usj_deslizamento", 11, 8, "down" },
		{ "Shino · Paozu Woods · 16% · Lv 80-81", "pz_bosque", 27, 29, "down" },
		{ "Shinobu · Route 11 · 5% · Lv 69-71", "route11", 5, 45, "down" },
		{ "Swamp Demon · Sunken Temple · 30% · Lv 50-50", "polvo_2f", 26, 25, "down" },
		{ "Tanjiro · Wisteria Forest · 23% · Lv 2-5", "route02", 11, 20, "down" },
		{ "Tsuyu · Wave Coast · 52% · Lv 12-14", "costa_ondas", 25, 19, "down" },
		{ "Twice · Karakura Town · 8% · Lv 48-50", "karakura", 12, 26, "down" },
		{ "Ulquiorra · Lunar Crater · 40% · Lv 9-11", "tsukimi_cratera", 9, 4, "down" },
		{ "Uraume · Ice Cave · 25% · Lv 89-91", "rr_gelo_1", 16, 16, "down" },
		{ "Usopp · Wave Road · 30% · Lv 11-13", "estrada_ondas", 8, 19, "down" },
		{ "Uta · Squad 4 Garden · 29% · Lv 52-54", "jardim_4div", 14, 25, "down" },
		{ "Vegeta · Mt. Tsukimi 1F · 17% · Lv 7-9", "tsukimi_1f", 16, 13, "down" },
		{ "Yamcha · Route 03 · 60% · Lv 2-4", "route03", 23, 11, "down" },
		{ "Zabuza · Route 10 · 25% · Lv 44-46", "route10", 18, 17, "down" },
		{ "Zenitsu · Storm Zone · 55% · Lv 31-34", "usj_tempestade", 12, 12, "down" },
	},
	["EV Training"] = {
		{ "HP · Witches' Forest · +0.31 per battle · Lv 29+", "bosque_bruxas", 4, 26, "down" },
		{ "Attack · Route 10 · +1.25 per battle · Lv 44+", "route10", 18, 17, "down" },
		{ "Defense · Kota's Cave B1F · +0.50 per battle · Lv 29+", "gruta_b1f", 17, 16, "down" },
		{ "Sp. Atk · Ice Cave · +0.90 per battle · Lv 89+", "rr_gelo_1", 16, 16, "down" },
		{ "Sp. Def · Wave Coast · +0.45 per battle · Lv 12+", "costa_ondas", 25, 19, "down" },
		{ "Speed · Beast Forest (South) · +1.10 per battle · Lv 27+", "mata_sul", 42, 16, "down" },
	},
	["Maps"] = {
		{ "Above the Dome", "ln_cupula", 13, 19, "down" },
		{ "Akari Hamlet", "akari", 14, 9, "down" },
		{ "Beast Forest (North)", "mata_norte", 46, 22, "down" },
		{ "Beast Forest (South)", "mata_sul", 54, 14, "down" },
		{ "Beast Forest Lookout", "mata_mirante", 11, 14, "down" },
		{ "CP0 Iron Ship", "edi4_conves", 20, 3, "down" },
		{ "Cairo Street", "dio_rua", 12, 7, "down" },
		{ "Coral Hill", "gyo_coral", 6, 24, "down" },
		{ "Dagoba Beach", "dagoba", 1, 2, "down" },
		{ "Diablo Canyon", "rr_canion", 7, 38, "down" },
		{ "Diablo Dunes", "rr_dunas", 33, 38, "down" },
		{ "Diablo Oasis", "rr_oasis", 8, 9, "down" },
		{ "Dr. Gero's Lab", "rr_lab_1", 14, 22, "down" },
		{ "Dragon's Peak", "pk_escadaria", 11, 108, "down" },
		{ "Dragon's Peak (2)", "pk_topo", 14, 24, "down" },
		{ "Dune Sea", "hm_dunas", 54, 13, "down" },
		{ "East Mangrove", "sab_mangue", 1, 16, "down" },
		{ "Fake Karakura", "karakura_falsa", 36, 20, "down" },
		{ "Fire Zone", "usj_incendio", 1, 1, "down" },
		{ "Fish-Man District", "gyo_distrito", 24, 10, "down" },
		{ "Fish-Man Island", "gyojin", 28, 30, "down" },
		{ "Flood Zone", "usj_inundacao", 21, 16, "down" },
		{ "Forest Depths", "menos_fundo", 13, 18, "down" },
		{ "Forest of Menos (1)", "menos_1", 34, 32, "down" },
		{ "Forest of Menos (2)", "menos_2", 7, 22, "down" },
		{ "Fossil Cave", "natagumo_caverna", 28, 2, "down" },
		{ "Gate of Las Noches", "hm_portao", 1, 13, "down" },
		{ "Great Bridge", "ponte_ondas", 1, 5, "down" },
		{ "Ground Beta", "gb", 21, 32, "down" },
		{ "Hashira Training Field", "hashira_campo", 42, 7, "down" },
		{ "Hashira Training Grounds", "hashira_treino", 11, 21, "down" },
		{ "Hosu", "hosu", 11, 21, "down" },
		{ "Hueco Mundo", "hm_chegada", 10, 1, "down" },
		{ "Ice Cave", "rr_gelo_1", 14, 22, "down" },
		{ "Ice Cave (2)", "rr_gelo_2", 3, 2, "down" },
		{ "Jingle Village", "rr_jingle", 14, 25, "down" },
		{ "Karakura Docks", "karakura_doca", 15, 2, "down" },
		{ "Karakura Town", "karakura", 13, 8, "down" },
		{ "Karakura Town (Night)", "karakura_noite", 40, 10, "down" },
		{ "Konoha", "konoha", 23, 26, "down" },
		{ "Kota's Cave", "gruta_1f", 19, 18, "down" },
		{ "Kota's Cave B1F", "gruta_b1f", 5, 3, "down" },
		{ "Kota's Secret Base", "gruta_topo", 14, 11, "down" },
		{ "Landslide Zone", "usj_deslizamento", 1, 9, "down" },
		{ "Las Noches", "ln_ceu_falso", 7, 10, "down" },
		{ "Lawless Area", "sab_semlei", 29, 7, "down" },
		{ "Lunar Crater", "tsukimi_cratera", 10, 13, "down" },
		{ "Monument Terrace", "monumento", 13, 9, "down" },
		{ "Mountain Zone", "usj_montanha", 1, 8, "down" },
		{ "Mt. Natagumo", "natagumo", 13, 8, "down" },
		{ "Mt. Tsukimi 1F", "tsukimi_1f", 16, 12, "down" },
		{ "Mt. Tsukimi 1F (2)", "tsukimi_sala", 4, 6, "down" },
		{ "Mt. Tsukimi B1F", "tsukimi_b1f", 3, 4, "down" },
		{ "Mt. Tsukimi B2F", "tsukimi_b2f", 21, 2, "down" },
		{ "Muscle Tower", "rr_torre_base", 15, 7, "down" },
		{ "Musutafu", "musutafu", 35, 17, "down" },
		{ "Obstacle Race", "cor_minas", 4, 54, "down" },
		{ "Obstacle Race (2)", "cor_queda", 16, 1, "down" },
		{ "Obstacle Race (3)", "cor_robos", 8, 54, "down" },
		{ "Octopus Grotto", "polvo_1f", 19, 4, "down" },
		{ "Paozu Clearing", "pz_clareira", 30, 19, "down" },
		{ "Paozu Gorge", "pz_desfiladeiro", 17, 1, "down" },
		{ "Paozu Trail", "pz_trilha", 1, 33, "down" },
		{ "Paozu Valley", "pz_vale", 23, 38, "down" },
		{ "Paozu Woods", "pz_bosque", 21, 42, "down" },
		{ "Pilaf's Castle", "rr_pilaf_portao", 26, 12, "down" },
		{ "Quartz Grove", "hm_quartzo", 38, 20, "down" },
		{ "Red Ribbon HQ", "rr_qg_patio", 21, 5, "down" },
		{ "Red Ribbon Outpost", "rr_posto", 16, 8, "down" },
		{ "Repentance Bridge", "ponte_renji", 6, 1, "down" },
		{ "Route 01", "route01", 9, 1, "down" },
		{ "Route 02 (North)", "route02n", 9, 1, "down" },
		{ "Route 02 (South)", "route02s", 15, 16, "down" },
		{ "Route 03", "route03", 6, 5, "down" },
		{ "Route 04", "route04", 38, 8, "down" },
		{ "Route 05", "route05", 38, 14, "down" },
		{ "Route 06", "route06", 10, 1, "down" },
		{ "Route 07", "route07", 4, 10, "down" },
		{ "Route 08", "route08", 23, 1, "down" },
		{ "Route 09", "route09", 20, 16, "down" },
		{ "Route 10", "route10", 46, 19, "down" },
		{ "Route 11", "route11", 15, 2, "down" },
		{ "Ruins Zone", "usj_ruinas", 1, 16, "down" },
		{ "Ruins of Negal", "hm_negal", 14, 30, "down" },
		{ "Rukongai", "rukongai", 12, 16, "down" },
		{ "Sabaody Archipelago", "sabaody", 39, 14, "down" },
		{ "Sabaody Park", "sab_parque", 11, 6, "down" },
		{ "Sabaody Shipyards", "sab_estaleiro", 8, 15, "down" },
		{ "Sacred Lake", "r02_lago", 10, 10, "down" },
		{ "Sea Forest", "mar_floresta", 24, 6, "down" },
		{ "Sea of Sand", "rr_mar_areia", 24, 23, "down" },
		{ "Seireitei", "seireitei", 40, 45, "down" },
		{ "Seireitei Sewers", "esgoto_seireitei", 27, 2, "down" },
		{ "Snowfield", "rr_neve_campo", 8, 22, "down" },
		{ "Snowy Forest", "rr_neve_floresta", 10, 9, "down" },
		{ "Sokyoku Hill", "sokyoku", 14, 24, "down" },
		{ "Sokyoku Hill (2)", "sokyoku_subida", 11, 38, "down" },
		{ "Squad 4 Garden", "jardim_4div", 9, 7, "down" },
		{ "Storm Zone", "usj_tempestade", 22, 16, "down" },
		{ "Suna Ruins", "rr_ruina_suna", 14, 26, "down" },
		{ "Sunken Springs - Hidden Valley", "nas_vale", 30, 1, "down" },
		{ "Sunken Temple", "polvo_2f", 21, 3, "down" },
		{ "Throne of the Sea", "polvo_trono", 17, 42, "down" },
		{ "Tower Courtyard", "torre_patio", 23, 8, "down" },
		{ "Tres Cifras", "ln_tres_cifras", 20, 11, "down" },
		{ "U.A. High School", "ua", 32, 15, "down" },
		{ "U.A. Stadium", "estadio_arena", 1, 17, "down" },
		{ "U.A. Stadium (2)", "estadio_fora", 13, 14, "down" },
		{ "U.S.J.", "usj_fora", 11, 5, "down" },
		{ "U.S.J. Central Plaza", "usj_praca", 43, 44, "down" },
		{ "Undersea Route", "undersea", 5, 1, "down" },
		{ "Vizard Training Ground", "vz_subsolo", 12, 2, "down" },
		{ "Wave Coast", "costa_ondas", 1, 7, "down" },
		{ "Wave Road", "estrada_ondas", 22, 33, "down" },
		{ "Wave Village", "vila_ondas", 32, 13, "down" },
		{ "West City", "westcity", 10, 9, "down" },
		{ "White Desert", "deserto_branco", 3, 47, "down" },
		{ "Wild Cats' Lodge", "mata_alojamento", 21, 4, "down" },
		{ "Wind Canyon", "hm_canion", 15, 5, "down" },
		{ "Wisteria Forest", "route02", 37, 1, "down" },
		{ "Wisteria Village", "glicinias", 26, 10, "down" },
		{ "Witches' Forest", "bosque_bruxas", 32, 15, "down" },
	},
}
local TP_NEAR = {
	agencia_andar1 = "Musutafu", agencia_andar2 = "Musutafu", agencia_andar3 = "Musutafu", agencia_treino = "Musutafu", akari = "Wisteria Village", apto_orihime = "Karakura Town",
	arm_balancas = "Wave Village", arm_barris = "Wave Village", arm_cofre = "Wave Village", arm_docas = "Wave Village", arm_escritorio = "Wave Village", arm_escuro = "Wave Village",
	arm_quarto = "Wave Village", arm_vigias = "Wave Village", armazem_gato = "Wave Village", bar_shakky = "Sabaody Archipelago", bol_abismo = "Fish-Man Island", bol_arena = "Fish-Man Island",
	bol_atrio = "Fish-Man Island", bol_canal = "Fish-Man Island", bol_coracao = "Fish-Man Island", bol_ouricos = "Fish-Man Island", bol_vestibulo = "Fish-Man Island", bosque_bruxas = "Wisteria Village",
	cafe_sereia = "Fish-Man Island", campo_treino = "Karakura Town", casa = "Wisteria Village", casa_asano = "Karakura Town", casa_kukaku = "Karakura Town", casa_ondas_a = "Wave Village",
	casa_ondas_b = "Wave Village", casa_tazuna = "Konoha", casa_zabuza = "Wave Village", center_diablo = "Diablo Oasis", center_glicinias = "Wisteria Village", center_gyojin = "Fish-Man Island",
	center_hashira = "Hashira Training Field", center_hosu = "Hosu", center_jingle = "Jingle Village", center_karakura = "Karakura Town", center_konoha = "Konoha", center_musu = "Musutafu",
	center_ondas = "Wave Village", center_paozu = "Paozu Clearing", center_sabaody = "Sabaody Archipelago", center_torre = "Petal Tower", center_tsukimi = "Mountain Center", center_westcity = "West City",
	cli_kurosaki = "Karakura Town", cli_kurosaki_2f = "Karakura Town", cor_minas = "Musutafu", cor_queda = "Musutafu", cor_robos = "Musutafu", costa_ondas = "Konoha",
	dagoba = "Musutafu", dangai = "Karakura Town", db6_garganta = "Diablo Oasis", deserto_branco = "Karakura Town", dio_garganta = "Karakura Town", dio_hall = "Karakura Town",
	dio_rua = "Karakura Town", dojo_coral = "Fish-Man Island", dojo_gyojin = "Fish-Man Island", edi4_conves = "Sabaody Archipelago", edi4_lab = "Sabaody Archipelago", esc_biblioteca = "Konoha",
	esc_cela41 = "Konoha", esc_celas = "Konoha", esc_cupula = "Konoha", esc_duto = "Konoha", esc_escada = "Konoha", esc_lab_fim = "Konoha",
	esc_labirinto = "Konoha", esc_laboratorio = "Konoha", esc_laminas = "Konoha", esc_ossos = "Konoha", esc_ritual = "Konoha", esc_templo = "Konoha",
	esc_velas = "Konoha", escola_corredor = "Karakura Town", escola_hall = "Karakura Town", escola_sala = "Karakura Town", esgoto_camara = "Karakura Town", esgoto_seireitei = "Karakura Town",
	estadio_arena = "Musutafu", estadio_corrida = "Musutafu", estadio_fora = "Musutafu", estadio_vestiario = "Musutafu", estrada_ondas = "Konoha", gate_bosque_n = "Konoha",
	gate_bosque_s = "Wisteria Village", gb = "Musutafu", ginasio_borboleta = "Wisteria Village", glicinias = "Wisteria Village", gruta = "Wisteria Village", gruta_1f = "Musutafu",
	gruta_b1f = "Musutafu", gruta_topo = "Musutafu", gym_konoha = "Konoha", gyo_coral = "Fish-Man Island", gyo_dist_barraco = "Fish-Man Island", gyo_dist_casa = "Fish-Man Island",
	gyo_distrito = "Fish-Man Island", gyo_fabrica = "Fish-Man Island", gyo_int_amarela = "Fish-Man Island", gyo_int_azul = "Fish-Man Island", gyo_int_coral = "Fish-Man Island", gyo_int_laranja = "Fish-Man Island",
	gyo_int_lilas = "Fish-Man Island", gyo_int_verde = "Fish-Man Island", gyo_mansao = "Fish-Man Island", gyo_mansao_2f = "Fish-Man Island", gyo_mansao_b = "Fish-Man Island", gyo_prisao_int = "Fish-Man Island",
	gyojin = "Fish-Man Island", hashira_campo = "Hashira Training Field", hashira_treino = "Hashira Training Field", hm_canion = "Karakura Town", hm_chegada = "Karakura Town", hm_dunas = "Karakura Town",
	hm_negal = "Karakura Town", hm_portao = "Karakura Town", hm_quartzo = "Karakura Town", hmn_cabana = "Karakura Town", hosu = "Hosu", hosu_hospital = "Hosu",
	hosu_idaten = "Hosu", hosu_manual = "Hosu", ht_casa_sanemi = "Hashira Training Field", ht_casa_uzui = "Hashira Training Field", ht_dojo_obanai = "Hashira Training Field", ht_templo_gyomei = "Hashira Training Field",
	itachi_garganta = "Wisteria Village", jardim_4div = "Karakura Town", jd_enfermaria = "Karakura Town", k_academia = "Konoha", k_cartografo = "Konoha", k_casa_haru = "Karakura Town",
	k_casa_hiro = "Karakura Town", k_casa_kenta = "Karakura Town", k_casa_kunieda = "Karakura Town", k_casa_n = "Konoha", k_casa_ogawa = "Karakura Town", k_casa_ryohei = "Karakura Town",
	k_casa_tanaka = "Karakura Town", k_gabinete = "Konoha", k_glic_casa = "Wisteria Village", k_glicinia = "Wisteria Village", k_hashira = "Wisteria Village", k_ichiraku = "Konoha",
	karakura = "Karakura Town", karakura_doca = "Karakura Town", karakura_falsa = "Karakura Town", karakura_noite = "Karakura Town", kf_ceu = "Karakura Town", konoha = "Konoha",
	kota_cabana = "Musutafu", kukaku_porao = "Karakura Town", lab = "Wisteria Village", ln_arena_cirucci = "Karakura Town", ln_arena_dordoni = "Karakura Town", ln_arena_gantenbainne = "Karakura Town",
	ln_ceu_falso = "Karakura Town", ln_cupula = "Karakura Town", ln_deposito = "Karakura Town", ln_escuro = "Karakura Town", ln_lab = "Karakura Town", ln_torre_1 = "Karakura Town",
	ln_torre_2 = "Karakura Town", ln_torre_3 = "Karakura Town", ln_torre_vazia = "Karakura Town", ln_tres_cifras = "Karakura Town", lua_garganta = "Wisteria Village", mar_floresta = "Fish-Man Island",
	mata_alojamento = "Musutafu", mata_lodge_in = "Musutafu", mata_mirante = "Musutafu", mata_norte = "Musutafu", mata_sul = "Musutafu", menos_1 = "Karakura Town",
	menos_2 = "Karakura Town", menos_fundo = "Karakura Town", monumento = "Konoha", musu_agencia = "Musutafu", musu_casa = "Musutafu", musu_estacao = "Hosu",
	musu_fliperama = "Musutafu", musu_flores = "Musutafu", musu_kiyashi = "Musutafu", musu_lab = "Musutafu", musu_link = "Musutafu", musu_sobrado = "Musutafu",
	musu_sobrado_2f = "Musutafu", musutafu = "Musutafu", nas_casa_pescador = "Musutafu", nas_entrada = "Musutafu", nas_funda_a = "Musutafu", nas_funda_b = "Musutafu",
	nas_funda_c = "Musutafu", nas_gruta_lore = "Musutafu", nas_poco = "Musutafu", nas_raizes_a = "Musutafu", nas_raizes_b = "Musutafu", nas_secreta = "Musutafu",
	nas_terraco = "Musutafu", nas_vale = "Musutafu", natagumo = "Wisteria Village", natagumo_caverna = "Wisteria Village", pk_escadaria = "Paozu Clearing", pk_topo = "Paozu Clearing",
	polvo_1f = "Fish-Man Island", polvo_2f = "Fish-Man Island", polvo_trono = "Fish-Man Island", ponte_ondas = "Wave Village", ponte_renji = "Petal Tower", pz_bosque = "Paozu Clearing",
	pz_casa_cupula = "Paozu Clearing", pz_casa_gohan = "Paozu Clearing", pz_casa_goku = "Paozu Clearing", pz_clareira = "Paozu Clearing", pz_desfiladeiro = "West City", pz_trilha = "Wisteria Village",
	pz_vale = "Paozu Clearing", quarto = "Wisteria Village", r02_lago = "Wisteria Village", r02s_casa = "Wisteria Village", r07_hospedaria = "Musutafu", r09_cabana = "Hosu",
	r10_garganta = "Karakura Town", rk_casa_anciao = "Karakura Town", rk_casa_cha = "Karakura Town", rk_casa_familia = "Karakura Town", rota1 = "Wisteria Village", route01 = "Wisteria Village",
	route02 = "Wisteria Village", route02n = "Konoha", route02s = "Wisteria Village", route03 = "Wisteria Village", route04 = "Mountain Center", route05 = "Sabaody Archipelago",
	route06 = "Fish-Man Island", route07 = "Musutafu", route08 = "Musutafu", route09 = "Hosu", route10 = "Karakura Town", route11 = "Wisteria Village",
	rr_barraca_lab = "Diablo Oasis", rr_barraca_m1 = "Diablo Oasis", rr_barraca_m2 = "Diablo Oasis", rr_canion = "Diablo Oasis", rr_dunas = "Diablo Oasis", rr_gelo_1 = "Jingle Village",
	rr_gelo_2 = "Jingle Village", rr_jingle = "Jingle Village", rr_jingle_casa_1 = "Jingle Village", rr_jingle_casa_2 = "Jingle Village", rr_jingle_casa_3 = "Jingle Village", rr_jingle_casa_4 = "Jingle Village",
	rr_jingle_casa_5 = "Jingle Village", rr_lab_1 = "Jingle Village", rr_lab_2 = "Jingle Village", rr_mar_areia = "Diablo Oasis", rr_neve_campo = "Diablo Oasis", rr_neve_floresta = "Jingle Village",
	rr_oasis = "Diablo Oasis", rr_pilaf_porao = "Diablo Oasis", rr_pilaf_portao = "Diablo Oasis", rr_pilaf_salao = "Diablo Oasis", rr_pilaf_torre = "Diablo Oasis", rr_posto = "Diablo Oasis",
	rr_qg_fabrica = "Diablo Oasis", rr_qg_patio = "Diablo Oasis", rr_qg_red = "Diablo Oasis", rr_ruina_suna = "Diablo Oasis", rr_torre_1 = "Jingle Village", rr_torre_2 = "Jingle Village",
	rr_torre_3 = "Jingle Village", rr_torre_4 = "Jingle Village", rr_torre_5 = "Jingle Village", rr_torre_base = "Jingle Village", rr_torre_porao = "Jingle Village", rr_yamcha_toca = "Diablo Oasis",
	rukongai = "Karakura Town", ryugu = "Fish-Man Island", ryugu_2f = "Fish-Man Island", ryugu_cofre = "Fish-Man Island", ryugu_oeste = "Fish-Man Island", ryugu_trono = "Fish-Man Island",
	ryugu_tunel = "Fish-Man Island", sab_estaleiro = "Sabaody Archipelago", sab_int_branca = "Sabaody Archipelago", sab_int_branca2 = "Sabaody Archipelago", sab_int_creme = "Sabaody Archipelago", sab_int_lilas = "Sabaody Archipelago",
	sab_int_oficina = "Sabaody Archipelago", sab_int_parque = "Sabaody Archipelago", sab_int_pedra = "Sabaody Archipelago", sab_int_rosa = "Sabaody Archipelago", sab_int_verde = "Sabaody Archipelago", sab_leilao = "Sabaody Archipelago",
	sab_mangue = "Sabaody Archipelago", sab_parque = "Sabaody Archipelago", sab_semlei = "Sabaody Archipelago", sabaody = "Sabaody Archipelago", sala_crafting = "Diablo Oasis", seireitei = "Karakura Town",
	shop_glicinias = "Wisteria Village", shop_gyojin = "Fish-Man Island", shop_hosu = "Hosu", shop_karakura = "Karakura Town", shop_konoha = "Konoha", shop_musu = "Musutafu",
	shop_ondas = "Wave Village", shop_sabaody = "Sabaody Archipelago", shop_westcity = "West City", sokyoku = "Petal Tower", sokyoku_subida = "Petal Tower", ss_quartel1 = "Karakura Town",
	ss_quartel2 = "Karakura Town", ss_quartel3 = "Karakura Town", tar_atrio = "Musutafu", tar_controle = "Musutafu", tar_corredor_cameras = "Musutafu", tar_lavanderia = "Musutafu",
	tar_portaria = "Musutafu", tar_provas = "Musutafu", tar_refeitorio = "Musutafu", tar_visitas = "Musutafu", templo_salao = "Wisteria Village", torre_patio = "Petal Tower",
	torre_sala1 = "Petal Tower", torre_sala2 = "Petal Tower", torre_sala3 = "Petal Tower", torre_sala4 = "Petal Tower", torre_salao = "Petal Tower", tsukimi_1f = "Mountain Center",
	tsukimi_b1f = "Mountain Center", tsukimi_b2f = "Sabaody Archipelago", tsukimi_cratera = "Sabaody Archipelago", tsukimi_sala = "Mountain Center", ua = "Musutafu", ua_1a = "Musutafu",
	ua_gama = "Musutafu", ua_hall = "Musutafu", ua_oficina = "Musutafu", ua_prof = "Musutafu", undersea = "Fish-Man Island", urahara_loja = "Karakura Town",
	vila = "Wisteria Village", vila_ondas = "Wave Village", vizinha = "Wisteria Village", vz_dentro = "Karakura Town", vz_subsolo = "Karakura Town", wc_capsule = "West City",
	wc_casa_1 = "West City", wc_casa_2 = "West City", wc_gravidade_1 = "West City", wc_gravidade_2 = "West City", wc_gravidade_3 = "West City", wc_loja_capsulas = "West City",
	westcity = "West City",
}
local TP_FENDAS = { pz_bosque = { 24, 40, "up" }, pz_desfiladeiro = { 9, 22, "up" }, pz_vale = { 10, 31, "up" }, rr_canion = { 17, 25, "up" }, rr_dunas = { 27, 34, "up" }, rr_neve_campo = { 8, 22, "up" } }
local TP_GAROU_GRASS = { deserto_branco = { 28, 25, "down" }, hashira_campo = { 8, 35, "down" }, hashira_treino = { 30, 20, "down" }, hm_canion = { 15, 23, "down" }, hm_dunas = { 49, 11, "down" }, menos_1 = { 21, 19, "down" }, natagumo = { 13, 38, "down" }, route11 = { 5, 45, "down" } }
local TP_GAROU_NPC = { deserto_branco = { 28, 29, "up" }, glicinias = { 17, 16, "up" }, hashira_campo = { 28, 25, "up" }, hashira_treino = { 24, 17, "up" }, hm_canion = { 15, 20, "up" }, hm_dunas = { 11, 20, "up" }, hosu = { 28, 20, "up" }, karakura = { 34, 17, "up" }, menos_1 = { 23, 22, "up" }, natagumo = { 27, 27, "up" }, route11 = { 18, 35, "up" }, rukongai = { 18, 24, "up" } }
local TP_SWARM = { bosque_bruxas = { 4, 26, "down" }, gruta_b1f = { 17, 16, "down" }, hm_dunas = { 49, 11, "down" }, hosu = { 38, 15, "down" }, karakura = { 12, 26, "down" }, mata_sul = { 27, 36, "down" }, menos_2 = { 33, 24, "down" }, menos_fundo = { 17, 9, "down" }, route01 = { 9, 27, "down" }, route02 = { 11, 20, "down" }, route03 = { 23, 11, "down" }, route05 = { 12, 16, "down" }, route09 = { 5, 33, "down" }, rukongai = { 8, 32, "down" }, sab_mangue = { 14, 16, "down" } }
local TP_SWARM_HOURS = { 15, 23 }
local TP_TITLE = {
	agencia_andar1 = "Endeavor Agency", agencia_andar2 = "Endeavor Agency", agencia_andar3 = "Endeavor Agency", agencia_treino = "Endeavor Agency - Training Room",
	akari = "Akari Hamlet", apto_orihime = "Karakura Town", arm_balancas = "Gato's Warehouse", arm_barris = "Gato's Warehouse",
	arm_cofre = "Gato's Vault", arm_docas = "Gato's Warehouse", arm_escritorio = "Gato's Office", arm_escuro = "Gato's Warehouse",
	arm_quarto = "Gato's Hideout", arm_vigias = "Gato's Warehouse", armazem_gato = "Gato's Warehouse", bar_shakky = "Shakky's Rip-off Café",
	bol_abismo = "Bubble Sanctum", bol_arena = "Bubble Sanctum", bol_atrio = "Bubble Sanctum", bol_canal = "Bubble Sanctum",
	bol_coracao = "Bubble Sanctum", bol_ouricos = "Bubble Sanctum", bol_vestibulo = "Bubble Sanctum", bosque_bruxas = "Witches' Forest",
	cafe_sereia = "Mermaid Cafe", campo_treino = "Urahara's Training Ground", casa = "casa", casa_asano = "Karakura Town",
	casa_kukaku = "Kukaku's House", casa_ondas_a = "Fisherman's House", casa_ondas_b = "Wave Village House", casa_tazuna = "Tazuna's House",
	casa_zabuza = "Zabuza and Haku's House", castelo_infinito = "Infinity Castle", center_diablo = "Center", center_glicinias = "Center",
	center_gyojin = "Center", center_hashira = "Center", center_hosu = "Center", center_jingle = "Center",
	center_karakura = "Karakura Town", center_konoha = "Center", center_musu = "Center", center_ondas = "Center",
	center_paozu = "Center", center_sabaody = "Center", center_torre = "Petal Tower", center_tsukimi = "Mountain Center",
	center_westcity = "Center", cli_kurosaki = "Kurosaki Clinic", cli_kurosaki_2f = "Kurosaki Clinic", cor_minas = "Obstacle Race",
	cor_queda = "Obstacle Race", cor_robos = "Obstacle Race", costa_ondas = "Wave Coast", dagoba = "Dagoba Beach",
	dangai = "Dangai", db6_garganta = "Garganta", deserto_branco = "White Desert", dio_garganta = "Garganta",
	dio_hall = "DIO's Mansion", dio_rua = "Cairo Street", dojo_coral = "Fish-Man Karate Dojo", dojo_gyojin = "Fish-Man Karate Dojo",
	edi4_conves = "CP0 Iron Ship", edi4_lab = "CP0 Secret Lab", esc_biblioteca = "Forbidden Library", esc_cela41 = "Experiment Cells",
	esc_celas = "Experiment Cells", esc_cupula = "Jirobo's Dome", esc_duto = "Serpent's Hideout", esc_escada = "Serpent's Hideout",
	esc_lab_fim = "Winding Halls", esc_labirinto = "Winding Halls", esc_laboratorio = "Kabuto's Laboratory", esc_laminas = "Blade Corridor",
	esc_ossos = "Garden of Bones", esc_ritual = "Ritual Chamber", esc_templo = "Flute Temple", esc_velas = "Serpent's Hideout",
	escola_corredor = "Karakura High", escola_hall = "Karakura High", escola_sala = "Karakura High", esgoto_camara = "Sluice Chamber",
	esgoto_seireitei = "Seireitei Sewers", estadio_arena = "U.A. Stadium", estadio_corrida = "Obstacle Race", estadio_fora = "U.A. Stadium",
	estadio_vestiario = "U.A. Stadium", estrada_ondas = "Wave Road", gate_bosque_n = "Forest Gatehouse", gate_bosque_s = "Forest Gatehouse",
	gb = "Ground Beta", ginasio_borboleta = "Butterfly Mansion Gym", glicinias = "Wisteria Village", gruta = "Cave of Marks",
	gruta_1f = "Kota's Cave", gruta_b1f = "Kota's Cave B1F", gruta_topo = "Kota's Secret Base", gym_konoha = "Leaf Arena",
	gyo_coral = "Coral Hill", gyo_dist_barraco = "Fish-Man District", gyo_dist_casa = "Fish-Man District", gyo_distrito = "Fish-Man District",
	gyo_fabrica = "Candy Factory", gyo_int_amarela = "Shell House", gyo_int_azul = "Shell House", gyo_int_coral = "Shell House",
	gyo_int_laranja = "Shell House", gyo_int_lilas = "Shell House", gyo_int_verde = "Shell House", gyo_mansao = "Water Coral Mansion",
	gyo_mansao_2f = "Water Coral Mansion", gyo_mansao_b = "Water Coral Mansion", gyo_prisao_int = "Old Prison", gyojin = "Fish-Man Island",
	hashira_campo = "Hashira Training Field", hashira_treino = "Hashira Training Grounds", hm_canion = "Wind Canyon", hm_chegada = "Hueco Mundo",
	hm_dunas = "Dune Sea", hm_negal = "Ruins of Negal", hm_portao = "Gate of Las Noches", hm_quartzo = "Quartz Grove",
	hmn_cabana = "Ashido's Hut", hosu = "Hosu", hosu_hospital = "Hosu General Hospital", hosu_idaten = "Team Idaten",
	hosu_manual = "Manual Hero Agency", ht_casa_sanemi = "Sanemi's House", ht_casa_uzui = "Uzui's House", ht_dojo_obanai = "Obanai's Dojo",
	ht_templo_gyomei = "Gyomei's Temple", hub_link = "The Lookout", itachi_garganta = "Garganta", jardim_4div = "Squad 4 Garden",
	jd_enfermaria = "Squad 4 Infirmary", k_academia = "Ninja Academy", k_cartografo = "Cartographer's House", k_casa_haru = "Karakura Town",
	k_casa_hiro = "Karakura Town", k_casa_kenta = "Karakura Town", k_casa_kunieda = "Karakura Town", k_casa_n = "Konoha House",
	k_casa_ogawa = "Karakura Town", k_casa_ryohei = "Karakura Town", k_casa_tanaka = "Karakura Town", k_gabinete = "Hokage Office",
	k_glic_casa = "Wisteria Village House", k_glicinia = "Wisteria Crest House", k_hashira = "Hashira Pavilion", k_ichiraku = "Ichiraku Ramen",
	karakura = "Karakura Town", karakura_doca = "Karakura Docks", karakura_falsa = "Fake Karakura", karakura_noite = "Karakura Town (Night)",
	kf_ceu = "Sky over Karakura", konoha = "Konoha", kota_cabana = "Kota's Hideout", kukaku_porao = "Cannon Cellar",
	lab = "lab", ln_arena_cirucci = "Cirucci's Hall", ln_arena_dordoni = "Dordoni's Arena", ln_arena_gantenbainne = "Gantenbainne's Ring",
	ln_ceu_falso = "Las Noches", ln_cupula = "Above the Dome", ln_deposito = "Storeroom", ln_escuro = "Dark Room",
	ln_lab = "Szayel's Lab", ln_torre_1 = "Tower", ln_torre_2 = "Tower", ln_torre_3 = "Tower Cell",
	ln_torre_vazia = "Empty Tower", ln_tres_cifras = "Tres Cifras", lua_garganta = "Garganta", mar_floresta = "Sea Forest",
	mata_alojamento = "Wild Cats' Lodge", mata_lodge_in = "Wild Cats' Lodge", mata_mirante = "Beast Forest Lookout", mata_norte = "Beast Forest (North)",
	mata_sul = "Beast Forest (South)", menos_1 = "Forest of Menos (1)", menos_2 = "Forest of Menos (2)", menos_fundo = "Forest Depths",
	monumento = "Monument Terrace", musu_agencia = "Endeavor Agency", musu_casa = "House", musu_estacao = "Musutafu Station",
	musu_fliperama = "Arcade", musu_flores = "Yamanaka Flowers", musu_kiyashi = "Kiyashi Mall", musu_lab = "Vegapunk Lab",
	musu_link = "Link Center", musu_sobrado = "House", musu_sobrado_2f = "House 2F", musutafu = "Musutafu",
	nas_casa_pescador = "Old Angler's Cabin", nas_entrada = "Sunken Springs - Entrance", nas_funda_a = "Sunken Springs", nas_funda_b = "Sunken Springs",
	nas_funda_c = "Sunken Springs", nas_gruta_lore = "Sunken Springs - Mural Grotto", nas_poco = "Sunken Springs - Spring Well", nas_raizes_a = "Sunken Springs - Root Hall",
	nas_raizes_b = "Sunken Springs - Root Basin", nas_secreta = "Sunken Springs - Secret Grotto", nas_terraco = "Sunken Springs", nas_vale = "Sunken Springs - Hidden Valley",
	natagumo = "Mt. Natagumo", natagumo_caverna = "Fossil Cave", pk_escadaria = "Dragon's Peak", pk_topo = "Dragon's Peak",
	polvo_1f = "Octopus Grotto", polvo_2f = "Sunken Temple", polvo_trono = "Throne of the Sea", ponte_ondas = "Great Bridge",
	ponte_renji = "Repentance Bridge", pz_bosque = "Paozu Woods", pz_casa_cupula = "Goku's House", pz_casa_gohan = "Grandpa Gohan's House",
	pz_casa_goku = "Goku's House", pz_clareira = "Paozu Clearing", pz_desfiladeiro = "Paozu Gorge", pz_trilha = "Paozu Trail",
	pz_vale = "Paozu Valley", quarto = "quarto", r02_lago = "Sacred Lake", r02s_casa = "Route 02 House",
	r07_hospedaria = "Wisteria Inn", r09_cabana = "Snowfield Cabin", r10_garganta = "Garganta", rk_casa_anciao = "Elder's House",
	rk_casa_cha = "Tea House", rk_casa_familia = "Family House", rota1 = "rota1", route01 = "Route 01",
	route02 = "Wisteria Forest", route02n = "Route 02 (North)", route02s = "Route 02 (South)", route03 = "Route 03",
	route04 = "Route 04", route05 = "Route 05", route06 = "Route 06", route07 = "Route 07",
	route08 = "Route 08", route09 = "Route 09", route10 = "Route 10", route11 = "Route 11",
	rr_barraca_lab = "Field Lab", rr_barraca_m1 = "Army Tent", rr_barraca_m2 = "Army Tent", rr_canion = "Diablo Canyon",
	rr_dunas = "Diablo Dunes", rr_gelo_1 = "Ice Cave", rr_gelo_2 = "Ice Cave", rr_jingle = "Jingle Village",
	rr_jingle_casa_1 = "House", rr_jingle_casa_2 = "House", rr_jingle_casa_3 = "House", rr_jingle_casa_4 = "House",
	rr_jingle_casa_5 = "House", rr_lab_1 = "Dr. Gero's Lab", rr_lab_2 = "Dr. Gero's Lab", rr_mar_areia = "Sea of Sand",
	rr_neve_campo = "Snowfield", rr_neve_floresta = "Snowy Forest", rr_oasis = "Diablo Oasis", rr_pilaf_porao = "Pilaf's Castle",
	rr_pilaf_portao = "Pilaf's Castle", rr_pilaf_salao = "Pilaf's Castle", rr_pilaf_torre = "Pilaf's Castle", rr_posto = "Red Ribbon Outpost",
	rr_qg_fabrica = "Red Ribbon HQ", rr_qg_patio = "Red Ribbon HQ", rr_qg_red = "Red Ribbon HQ", rr_ruina_suna = "Suna Ruins",
	rr_torre_1 = "Muscle Tower", rr_torre_2 = "Muscle Tower", rr_torre_3 = "Muscle Tower", rr_torre_4 = "Muscle Tower",
	rr_torre_5 = "Muscle Tower", rr_torre_base = "Muscle Tower", rr_torre_porao = "Muscle Tower", rr_yamcha_toca = "Yamcha's Cave",
	rukongai = "Rukongai", ryugu = "Ryugu Palace", ryugu_2f = "Ryugu Palace", ryugu_cofre = "Ryugu Palace",
	ryugu_oeste = "Ryugu Palace", ryugu_trono = "Ryugu Palace", ryugu_tunel = "Servants' Passage", sab_estaleiro = "Sabaody Shipyards",
	sab_int_branca = "Old Lady's House", sab_int_branca2 = "Informant's House", sab_int_creme = "Resin Collector's House", sab_int_lilas = "Clinic",
	sab_int_oficina = "Shipwright's Workshop", sab_int_parque = "Souvenir Shop", sab_int_pedra = "Anchor Forge", sab_int_rosa = "Bubble House",
	sab_int_verde = "Tourist Inn", sab_leilao = "Auction House", sab_mangue = "East Mangrove", sab_parque = "Sabaody Park",
	sab_semlei = "Lawless Area", sabaody = "Sabaody Archipelago", sala_crafting = "Crafting Room", seireitei = "Seireitei",
	shop_glicinias = "Shop", shop_gyojin = "Shop", shop_hosu = "Shop", shop_karakura = "Karakura Town",
	shop_konoha = "Shop", shop_musu = "Shop", shop_ondas = "Shop", shop_sabaody = "Shop",
	shop_westcity = "Shop", sokyoku = "Sokyoku Hill", sokyoku_subida = "Sokyoku Hill", ss_quartel1 = "Squad 11 Barracks",
	ss_quartel2 = "Squad 4 Barracks", ss_quartel3 = "Squad 9 Barracks", tar_atrio = "Tartarus - Atrium", tar_controle = "Tartarus - Control Room",
	tar_corredor_cameras = "Tartarus - Camera Hall", tar_lavanderia = "Tartarus - Laundry", tar_portaria = "Tartarus - Gatehouse", tar_provas = "Tartarus - Evidence Vault",
	tar_refeitorio = "Tartarus - Mess Hall", tar_visitas = "Tartarus - Visiting Room", templo_p1 = "Underwater Temple", templo_salao = "Underwater Temple",
	torre_patio = "Tower Courtyard", torre_sala1 = "Tower of Repentance", torre_sala2 = "Tower of Repentance", torre_sala3 = "Tower of Repentance",
	torre_sala4 = "Tower of Repentance", torre_salao = "Tower of Repentance", tsukimi_1f = "Mt. Tsukimi 1F", tsukimi_b1f = "Mt. Tsukimi B1F",
	tsukimi_b2f = "Mt. Tsukimi B2F", tsukimi_cratera = "Lunar Crater", tsukimi_sala = "Mt. Tsukimi 1F", ua = "U.A. High School",
	ua_1a = "Class 1-A", ua_gama = "Gym Gamma", ua_hall = "U.A. Main Hall", ua_oficina = "Development Studio",
	ua_prof = "Teachers' Lounge", undersea = "Undersea Route", urahara_loja = "Urahara Shop", usj_deslizamento = "Landslide Zone",
	usj_fora = "U.S.J.", usj_incendio = "Fire Zone", usj_inundacao = "Flood Zone", usj_montanha = "Mountain Zone",
	usj_praca = "U.S.J. Central Plaza", usj_ruinas = "Ruins Zone", usj_tempestade = "Storm Zone", vila = "vila",
	vila_ondas = "Wave Village", vizinha = "vizinha", vz_dentro = "Vizard Hideout", vz_subsolo = "Vizard Training Ground",
	wc_capsule = "Capsule Corp.", wc_casa_1 = "House", wc_casa_2 = "House", wc_gravidade_1 = "Gravity Room",
	wc_gravidade_2 = "Gravity Room", wc_gravidade_3 = "Gravity Room", wc_loja_capsulas = "Capsule Shop", westcity = "West City",
}
-- TP DATA END

local lastSpot -- where you stood before the last teleport of the hub

local function mapTitle(map)
	return TP_TITLE[map] or tostring(map)
end

local function tpTo(map, x, y, dir)
	if inBattle() or raid.on then
		notify("Teleport", "Finish the battle first")
		return false
	end
	local loc = location()
	if loc and loc.map and loc.x then
		lastSpot = { loc.map, loc.x, loc.y, loc.dir }
	end
	local ok = warpTo(map, x, y, dir)
	if not ok then
		notify("Teleport", "Could not reach " .. mapTitle(map))
	end
	return ok
end

local function tpFind(category, label)
	for _, e in ipairs(TP[category] or {}) do
		if e[1] == label then
			return e
		end
	end
end

local function nearestCenter()
	local loc = location()
	local want = loc and TP_NEAR[loc.map]
	local first
	for _, e in ipairs(TP.Centers or {}) do
		if e[1] == want then
			return e
		end
		first = first or e
	end
	return first
end

-- live spots: the game keeps them in workspace attributes
local function riftNow()
	local map = workspace:GetAttribute("AA_DB6Fenda")
	local spot = type(map) == "string" and TP_FENDAS[map] or nil
	local left
	local fim = tonumber(workspace:GetAttribute("AA_DB6FendaFim"))
	if fim then
		for _, now in ipairs({ workspace:GetServerTimeNow(), os.time() }) do
			local r = fim - now
			if r > 0 and r <= 7200 then
				left = r
				break
			end
		end
	end
	return map, spot, left
end

local function garouNow(kind)
	local map = workspace:GetAttribute(kind == "grass" and "AA_GarouCaca" or "AA_GarouVisto")
	local list = kind == "grass" and TP_GAROU_GRASS or TP_GAROU_NPC
	return map, type(map) == "string" and list[map] or nil
end

-- Alpha Swarm: the game's own schedule (AlphaEnxameAgenda.atual / .proximo with the current time)
-- returns { map, ini, fim } of the swarm going on now and of the next one
local Agenda
local function swarmInfo()
	local now = os.time()
	local cur, nxt
	pcall(function()
		if Agenda == nil then
			Agenda = safeRequire(GameFolder:FindFirstChild("AlphaEnxameAgenda")) or false
		end
		if Agenda then
			if type(Agenda.atual) == "function" then
				cur = Agenda.atual(now)
			end
			if type(Agenda.proximo) == "function" then
				nxt = Agenda.proximo(now)
			end
		end
	end)
	if type(cur) ~= "table" or type(cur.map) ~= "string" then
		cur = nil
	end
	if type(nxt) ~= "table" or type(nxt.map) ~= "string" then
		nxt = nil
	end
	return cur, nxt, now
end

-- Legendary raid: whose fortnight it is and its storms, from the game's own module
-- (RaidLendaria.Config.idAtual and RaidLendaria.Agenda: ANCORA, QUINZENA, ROTACAO, TEMPESTADES, BRT, DURACAO, DURACAO_FDS).
-- The game says: "3 storms a day: 1h each (2h on weekends)".
local LegendAgenda, LegendConfig
local function legendInfo()
	if LegendAgenda == nil then
		local folder = GameFolder:FindFirstChild("RaidLendaria")
		LegendAgenda = folder and safeRequire(folder:FindFirstChild("Agenda")) or false
		LegendConfig = folder and safeRequire(folder:FindFirstChild("Config")) or false
	end
	local A = LegendAgenda
	if not A or type(A.ROTACAO) ~= "table" then
		return nil
	end
	local now = os.time()
	pcall(function()
		now = math.floor(workspace:GetServerTimeNow())
	end)
	local info = {}
	local id
	if LegendConfig and type(LegendConfig.idAtual) == "function" then
		local ok, r = pcall(LegendConfig.idAtual, now)
		if not ok or r == nil then
			ok, r = pcall(LegendConfig.idAtual)
		end
		if ok and type(r) == "table" then
			r = r.id or r.species
		end
		if ok and type(r) == "string" then
			id = r
		end
	end
	local anchor, fortnight = tonumber(A.ANCORA), tonumber(A.QUINZENA)
	local count = #A.ROTACAO
	if anchor and fortnight and fortnight > 0 and count > 0 then
		local k = math.floor((now - anchor) / fortnight)
		info.changesIn = anchor + (k + 1) * fortnight - now
		if not id then
			local entry = A.ROTACAO[(k % count) + 1]
			id = type(entry) == "table" and entry.id or nil
		end
	end
	for _, entry in ipairs(A.ROTACAO) do
		if type(entry) == "table" and entry.id == id then
			info.name = entry.nome or entry.species
		end
	end
	info.name = info.name or (type(id) == "string" and (id:gsub("^%l", string.upper)) or nil)
	-- storms (Brasilia time; longer on Saturday and Sunday)
	local hours = type(A.TEMPESTADES) == "table" and A.TEMPESTADES or nil
	local offset = tonumber(A.BRT) or -10800
	if hours then
		local lt = now + offset
		local t = os.date("!*t", lt)
		local secs = t.hour * 3600 + t.min * 60 + t.sec
		local weekend = t.wday == 1 or t.wday == 7
		local dur = (weekend and tonumber(A.DURACAO_FDS) or tonumber(A.DURACAO)) or 3600
		local nextIn = math.huge
		for _, h in ipairs(hours) do
			local start = h * 3600
			if secs >= start and secs < start + dur then
				info.stormLeft = start + dur - secs
			end
			local d = start - secs
			if d <= 0 then
				d = d + 86400
			end
			nextIn = math.min(nextIn, d)
		end
		info.stormNext = nextIn < math.huge and nextIn or nil
	end
	return info
end

-- Shiny Weekend: the game's own ShinyWeekend.ativo, plus the schedule the game announces
-- ("2x shiny odds from Fri 6 PM to Sun 11:59 PM, Brasilia time")
local ShinyWeek
local function shinyWeekend()
	if ShinyWeek == nil then
		ShinyWeek = safeRequire(GameFolder:FindFirstChild("ShinyWeekend")) or false
	end
	local now = os.time()
	local t = os.date("!*t", now - 10800)
	local sinceMonday = ((t.wday + 5) % 7) * 86400 + t.hour * 3600 + t.min * 60 + t.sec
	local startAt, week = 4 * 86400 + 18 * 3600, 7 * 86400
	local inWindow = sinceMonday >= startAt
	local on
	if ShinyWeek and type(ShinyWeek.ativo) == "function" then
		local ok, r = pcall(ShinyWeek.ativo, now)
		if not ok or type(r) ~= "boolean" then
			ok, r = pcall(ShinyWeek.ativo)
		end
		if ok and type(r) == "boolean" then
			on = r
		end
	end
	if on == nil then
		on = inWindow
	end
	if on then
		return true, inWindow and (week - sinceMonday) or nil
	end
	return false, nil, (startAt - sinceMonday) % week
end

local function untilHour(hours)
	local t = os.date("!*t")
	local nowS = t.hour * 3600 + t.min * 60 + t.sec
	local best = math.huge
	for _, h in ipairs(hours) do
		local d = h * 3600 - nowS
		if d <= 0 then
			d = d + 86400
		end
		best = math.min(best, d)
	end
	return best
end

-- heal at the nearest Center: warp in front of the counter, talk, skip the lines, say yes
local healing = false
local function healNow(goBack)
	if healing then
		return
	end
	healing = true
	task.spawn(function()
		local loc = location()
		local from = loc and loc.x and { loc.map, loc.x, loc.y, loc.dir }
		local c = nearestCenter()
		if not c or not tpTo(c[2], c[3], c[4], c[5]) then
			healing = false
			return
		end
		task.wait(0.8)
		tapKey(Enum.KeyCode.W, 0.06) -- face the counter
		task.wait(0.4)
		local talk = talkButton()
		if not talk then
			notify("Heal", "The talk button did not show up")
			healing = false
			return
		end
		realClick(talk)
		local t0, quiet = os.clock(), os.clock()
		while alive and os.clock() - t0 < 15 do
			if panel("Escolha") then
				click(buttons(panel("Escolha"), "Botao")[1])
				quiet = os.clock()
				task.wait(0.8)
			elseif panel("Dialogo") then
				tapScreen(0.5, 0.25)
				quiet = os.clock()
				task.wait(0.25)
			elseif os.clock() - quiet > 2 then
				break
			else
				task.wait(0.2)
			end
		end
		notify("Heal", "Healed at " .. c[1])
		if goBack and from then
			tpTo(from[1], from[2], from[3], from[4])
		end
		healing = false
	end)
end

local function serverHop()
	local ok, body = pcall(function()
		return game:HttpGet(("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Desc&limit=100"):format(game.PlaceId))
	end)
	local list = {}
	if ok then
		pcall(function()
			for _, srv in ipairs(HttpService:JSONDecode(body).data or {}) do
				if srv.id ~= game.JobId and (tonumber(srv.playing) or 0) < (tonumber(srv.maxPlayers) or 0) then
					list[#list + 1] = srv.id
				end
			end
		end)
	end
	if #list > 0 then
		TeleportService:TeleportToPlaceInstance(game.PlaceId, list[math.random(1, #list)], LocalPlayer)
	else
		TeleportService:Teleport(game.PlaceId, LocalPlayer)
	end
end

---------------------------------------------------------------- auto reconnect
local reconnecting = false
local function queueSelf()
	local queue = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
	if not queue or genv.__slowHubQueued then
		return
	end
	genv.__slowHubQueued = true
	local hook = WEBHOOK_URL ~= "" and ("getgenv().AnimemonWebhook = %q\n"):format(WEBHOOK_URL) or ""
	pcall(queue, hook .. ("loadstring(game:HttpGet(%q))()"):format(SCRIPT_URL))
end

local function reconnect()
	if reconnecting or not alive or not Config.AutoReconnect then
		return
	end
	reconnecting = true
	task.spawn(function()
		task.wait(5)
		while alive and Config.AutoReconnect do
			queueSelf()
			pcall(function()
				if #Players:GetPlayers() <= 1 then
					TeleportService:Teleport(game.PlaceId, LocalPlayer)
				else
					TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
				end
			end)
			task.wait(20)
			pcall(function()
				TeleportService:Teleport(game.PlaceId, LocalPlayer)
			end)
			task.wait(20)
		end
		reconnecting = false
	end)
end

track(GuiService.ErrorMessageChanged:Connect(function(message)
	if not alive or not message or message == "" then
		return
	end
	if Config.WebhookEnabled and Config.WebhookAlerts then
		task.spawn(sendWebhook, "🔌 Disconnected", 15158332, message .. (Config.AutoReconnect and "\nReconnecting..." or ""))
	end
	reconnect()
end))
task.spawn(pcall, function()
	local prompt = game:GetService("CoreGui"):WaitForChild("RobloxPromptGui", 5)
	local overlay = prompt and prompt:WaitForChild("promptOverlay", 5)
	if overlay then
		track(overlay.ChildAdded:Connect(function(child)
			if child.Name == "ErrorPrompt" then
				reconnect()
			end
		end))
	end
end)

---------------------------------------------------------------- no textures
local saved = setmetatable({}, { __mode = "k" })
local texturesRemoved = false

local function stripInstance(object)
	if saved[object] then
		return
	end
	if object:IsA("Decal") or object:IsA("Texture") then
		saved[object] = { Transparency = object.Transparency }
		object.Transparency = 1
	elseif object:IsA("SurfaceAppearance") then
		saved[object] = { Parent = object.Parent }
		object.Parent = nil
	elseif object:IsA("MeshPart") then
		saved[object] = { TextureID = object.TextureID, Material = object.Material }
		object.TextureID = ""
		object.Material = Enum.Material.SmoothPlastic
	elseif object:IsA("BasePart") then
		saved[object] = { Material = object.Material }
		object.Material = Enum.Material.SmoothPlastic
	elseif object:IsA("ParticleEmitter") or object:IsA("Trail") or object:IsA("Beam") then
		saved[object] = { Enabled = object.Enabled }
		object.Enabled = false
	end
end

local savedLighting
local function setNoTextures(on)
	if on then
		if texturesRemoved then
			return
		end
		texturesRemoved = true
		savedLighting = { GlobalShadows = Lighting.GlobalShadows }
		Lighting.GlobalShadows = false
		for _, effect in ipairs(Lighting:GetChildren()) do
			if effect:IsA("PostEffect") then
				saved[effect] = { Enabled = effect.Enabled }
				effect.Enabled = false
			end
		end
		pcall(function()
			settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
		end)
		-- one pass over what is loaded right now; new maps are left alone
		local all = workspace:GetDescendants()
		for i, object in ipairs(all) do
			if not texturesRemoved then
				break
			end
			pcall(stripInstance, object)
			if i % 400 == 0 then
				task.wait()
			end
		end
	else
		if not texturesRemoved then
			return
		end
		texturesRemoved = false
		local i = 0
		for object, props in pairs(saved) do
			pcall(function()
				for prop, value in pairs(props) do
					object[prop] = value
				end
			end)
			i = i + 1
			if i % 400 == 0 and alive then
				task.wait()
			end
		end
		saved = setmetatable({}, { __mode = "k" })
		if savedLighting then
			Lighting.GlobalShadows = savedLighting.GlobalShadows
			savedLighting = nil
		end
	end
end

---------------------------------------------------------------- low graphics
local lowSaved
local function setLowGraphics(on)
	if on and not lowSaved then
		lowSaved = {
			GlobalShadows = Lighting.GlobalShadows,
			FogEnd = Lighting.FogEnd,
			Decoration = workspace.Terrain.Decoration,
			WaterWaveSize = workspace.Terrain.WaterWaveSize,
			effects = {},
		}
		Lighting.GlobalShadows = false
		Lighting.FogEnd = 1e9
		pcall(function() workspace.Terrain.Decoration = false end)
		workspace.Terrain.WaterWaveSize = 0
		for _, effect in ipairs(Lighting:GetChildren()) do
			if effect:IsA("PostEffect") or effect:IsA("Atmosphere") or effect:IsA("Clouds") then
				lowSaved.effects[effect] = effect.Parent
				effect.Parent = nil
			end
		end
		pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
	elseif not on and lowSaved then
		Lighting.GlobalShadows = lowSaved.GlobalShadows
		Lighting.FogEnd = lowSaved.FogEnd
		pcall(function() workspace.Terrain.Decoration = lowSaved.Decoration end)
		workspace.Terrain.WaterWaveSize = lowSaved.WaterWaveSize
		for effect, parent in pairs(lowSaved.effects) do
			pcall(function() effect.Parent = parent end)
		end
		pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Automatic end)
		lowSaved = nil
	end
end

local function set3D(on)
	pcall(function() RunService:Set3dRenderingEnabled(on) end)
end

local function applyFpsCap()
	if setfpscap then
		pcall(setfpscap, Config.FpsCap)
	end
end

---------------------------------------------------------------- UI
notify = function(title, text)
	pcall(function()
		Fluent:Notify({ Title = title, Content = text, Duration = 4 })
	end)
end

---------------------------------------------------------------- shutdown
local function stop()
	if not alive then
		return
	end
	prefs.flush()
	alive = false
	Config.AutoWalk = false
	Config.AutoAlpha = false
	Config.AutoGyomei = false
	Shared.gyMove = nil
	setWalking(false)
	releaseAll()
	setNoTextures(false)
	setLowGraphics(false)
	set3D(true)
	if type(RaidBattle) == "table" and RaidBattle.__slowHubOriginal then
		RaidBattle.run = RaidBattle.__slowHubOriginal.run
		RaidBattle.onEvent = RaidBattle.__slowHubOriginal.onEvent
	end
	if type(BattleUI) == "table" and BattleUI.__slowHubOriginal then
		BattleUI.ChooseAction = BattleUI.__slowHubOriginal.ChooseAction
		BattleUI.Finish = BattleUI.__slowHubOriginal.Finish
	end
	for _, c in ipairs(connections) do
		pcall(function()
			c:Disconnect()
		end)
	end
	pcall(function()
		if not Fluent.Unloaded then Fluent:Destroy() end
	end)
end
genv.SlowHubAnimemonStop = stop

Fluent.OnUnload = stop
if not table.find(Fluent.Themes, Config.Theme) then Config.Theme, Saved.Theme = "Slow", "Slow" end
local isMobile = UserInputService.TouchEnabled
local windowOK, Window = pcall(Fluent.CreateWindow, Fluent, {
	Title = "Slow Hub",
	SubTitle = isMobile and VERSION or ("Animemon  ·  " .. VERSION .. "  ·  by onetime.999"),
	AccentTabs = true,
	TabWidth = isMobile and 128 or 152,
	Size = isMobile and UDim2.fromOffset(600, 420) or UDim2.fromOffset(690, 504),
	Acrylic = false,
	Theme = Config.Theme,
	MinimizeKey = Enum.KeyCode.LeftControl,
})

if not windowOK or not Window then
	warn("[SlowHub] Window startup failed: " .. tostring(Window))
	stop()
	if Fluent.GUI then pcall(function() Fluent.GUI:Destroy() end) end
	return
end

local function multiDefault(map)
	local list = {}
	for key, on in pairs(map or {}) do
		if on then
			list[#list + 1] = key
		end
	end
	return list
end

local function liveParagraph(paragraph, getText, every)
	task.spawn(function()
		local last, failed
		while alive and not Fluent.Unloaded do
			local frame = paragraph.Frame
			local visibleTab = not Window.Minimized
			while visibleTab and frame and frame ~= Window.Root do
				if frame:IsA("GuiObject") and not frame.Visible then visibleTab = false end
				frame = frame.Parent
			end
			if visibleTab then
				local ok, text = pcall(getText)
				if ok and text ~= last and alive then
					ok = pcall(function() paragraph:SetDesc(text) end)
					if ok then last = text end
				end
				if not ok and not failed then prefs.uiErrors = prefs.uiErrors + 1 end
				failed = not ok
			end
			task.wait(visibleTab and (every or 1) or 0.8)
		end
	end)
end

-- Steps -------------------------------------------------------------------------------
local stepsTab = Window:AddTab({ Title = "Steps", Icon = "activity" })
local walkSection = stepsTab:AddSection("Daycare Walk")
walkSection:AddToggle("AutoWalk", {
	Title = "Auto Walk",
	Description = "Walks back and forth for daycare steps. Pauses by itself in battles, Auto Alpha and Auto Gyomei",
	Default = false,
}):OnChanged(function(value)
	Config.AutoWalk = value
	setWalking(value)
	saveConfig()
end)
walkSection:AddDropdown("Axis", {
	Title = "Direction",
	Values = { "Horizontal", "Vertical" },
	Default = Config.Axis,
}):OnChanged(function(value)
	Config.Axis = value
	releaseAll()
	saveConfig()
end)
walkSection:AddSlider("HoldTime", {
	Title = "Hold key (seconds)",
	Min = 0.1,
	Max = 5,
	Default = Config.HoldTime,
	Rounding = 1,
}):OnChanged(function(value)
	Config.HoldTime = value
	saveConfig()
end)
local statusParagraph = stepsTab:AddSection("Status"):AddParagraph({ Title = "Stopped", Content = "-" })
local monParagraphs = {}
local daycareSection = stepsTab:AddSection("Daycare")
for i = 1, 2 do
	monParagraphs[i] = daycareSection:AddParagraph({ Title = "Empty slot", Content = "-" })
end
local settingsSection = stepsTab:AddSection("Session")
settingsSection:AddToggle("AntiAfk", { Title = "Anti-AFK", Default = Config.AntiAfk }):OnChanged(function(value)
	Config.AntiAfk = value
	saveConfig()
end)
settingsSection:AddToggle("AutoReconnect", {
	Title = "Auto Reconnect",
	Description = "Rejoins after a disconnect and loads the hub again with your options",
	Default = Saved.AutoReconnect,
}):OnChanged(function(value)
	Config.AutoReconnect = value
	saveConfig()
end)

-- Battle ------------------------------------------------------------------------------
local battleTab = Window:AddTab({ Title = "Battle", Icon = "swords" })
local battleSection = battleTab:AddSection("Wild battles")
battleSection:AddToggle("AutoBattle", {
	Title = "Auto Battle",
	Description = "Fights wild Animon by itself; throws an orb when a catch rule matches",
	Default = Saved.AutoBattle,
}):OnChanged(function(value)
	Config.AutoBattle = value
	saveConfig()
end)
battleSection:AddToggle("OnlyItachi", {
	Title = "Only Itachi (flee others)",
	Description = "In Auto Battle, runs from every wild Animon that is not Itachi",
	Default = Saved.OnlyItachi,
}):OnChanged(function(value)
	Config.OnlyItachi = value
	saveConfig()
end)
battleSection:AddToggle("AutoFarmItachi", {
	Title = "Auto Farm Itachi (Route 07)",
	Description = "Warps to Route 07 (5% Itachi) and walks in grass automatically",
	Default = Saved.AutoFarmItachi,
}):OnChanged(function(value)
	Config.AutoFarmItachi = value
	saveConfig()
end)
battleSection:AddDropdown("PPHealMode", {
	Title = "Sem PP (Gojo)",
	Description = "HealCenter = foge e cura no Center (seguro). SwapMoves = troca golpe pela UI (Gojo slot 1).",
	Values = { "HealCenter", "SwapMoves" },
	Default = Saved.PPHealMode or "HealCenter",
}):OnChanged(function(value)
	Config.PPHealMode = value
	saveConfig()
end)
battleSection:AddDropdown("PPEquipSlot", {
	Title = "Slot equipado (swap)",
	Description = "Qual slot do Gojo (1-4, de cima pra baixo) será trocado",
	Values = { "1", "2", "3", "4" },
	Default = tostring(Saved.PPEquipSlot or 2),
}):OnChanged(function(value)
	Config.PPEquipSlot = tonumber(value) or 2
	saveConfig()
end)
battleSection:AddDropdown("PPLearnedRow", {
	Title = "Aprendido: linha",
	Description = "Linha do golpe aprendido (1=topo).",
	Values = { "1","2","3","4","5","6","7","8" },
	Default = tostring(Saved.PPLearnedRow or 1),
}):OnChanged(function(value)
	Config.PPLearnedRow = tonumber(value) or 1
	saveConfig()
end)
battleSection:AddDropdown("PPLearnedCol", {
	Title = "Aprendido: coluna",
	Description = "1=esquerda, 2=direita",
	Values = { "1", "2" },
	Default = tostring(Saved.PPLearnedCol or 2),
}):OnChanged(function(value)
	Config.PPLearnedCol = tonumber(value) or 2
	saveConfig()
end)
liveParagraph(battleSection:AddParagraph({ Title = "Itachi farm", Content = "-" }), function()
	return itachiStatus .. " | PP: " .. tostring(Config.PPHealMode)
end, 1)
battleSection:AddDropdown("MoveSlot", {
	Title = "Move",
	Description = "Auto = strongest move against that Animon (power, accuracy, STAB, type)",
	Values = { "Auto", "1", "2", "3", "4" },
	Default = tostring(Saved.MoveSlot),
}):OnChanged(function(value)
	Config.MoveSlot = value
	saveConfig()
end)
battleSection:AddDropdown("Orb", {
	Title = "Orb",
	Description = "Usa orbe comum; nunca usa Suprema em especiais. No farm Itachi (kill), pode usar Suprema só se faltar as outras.",
	Values = ORBS,
	Default = Saved.Orb,
}):OnChanged(function(value)
	Config.Orb = value
	saveConfig()
end)
battleSection:AddDropdown("CatchIf", {
	Title = "Catch when",
	Values = CATCH_RULES,
	Multi = true,
	Default = multiDefault(Saved.CatchIf),
}):OnChanged(function(value)
	if not loading then
		Config.CatchIf = value
	end
	saveConfig()
end)
battleSection:AddInput("FleeFrom", {
	Title = "Flee from",
	Description = "Animon ids separated by commas, e.g. chad, dio",
	Default = Saved.FleeFrom or "",
	Finished = true,
}):OnChanged(function(value)
	Config.FleeFrom = value
	saveConfig()
end)
local battleInfo = battleSection:AddParagraph({ Title = "Battles", Content = "-" })
liveParagraph(battleInfo, function()
	return ("Won: %d • Caught: %d • Fled: %d%s"):format(battleStats.won, battleStats.caught, battleStats.fled,
		battleStats.lastFoe ~= "" and ("\nLast catch target: " .. battleStats.lastFoe) or "")
end, 2)

local alphaSection = battleTab:AddSection("Auto Alpha")
alphaSection:AddToggle("AutoAlpha", {
	Title = "Auto Alpha",
	Description = "Warps to each picked Alpha's grass, walks only inside it, fights the Alpha, then goes to the next one",
	Default = Saved.AutoAlpha,
}):OnChanged(function(value)
	Config.AutoAlpha = value
	if not value then
		releaseAll()
	end
	saveConfig()
end)
alphaSection:AddDropdown("AlphaTargets", {
	Title = "Alphas",
	Values = (function()
		local v = {}
		for _, s in ipairs(ALPHA_SPOTS) do
			v[#v + 1] = s.id
		end
		return v
	end)(),
	Multi = true,
	Default = multiDefault(Saved.AlphaTargets),
}):OnChanged(function(value)
	if not loading then
		Config.AlphaTargets = value
	end
	saveConfig()
end)
alphaSection:AddToggle("AlphaFleeOthers", {
	Title = "Flee from non-Alphas",
	Description = "Runs from every wild Animon that isn't an Alpha (unless a catch rule matches)",
	Default = Saved.AlphaFleeOthers,
}):OnChanged(function(value)
	Config.AlphaFleeOthers = value
	saveConfig()
end)
alphaSection:AddSlider("AlphaWaitMin", {
	Title = "Minutes per grass",
	Description = "How long to wait in each grass before trying the next one",
	Default = Saved.AlphaWaitMin or 5,
	Min = 1,
	Max = 30,
	Rounding = 0,
}):OnChanged(function(value)
	Config.AlphaWaitMin = value
	saveConfig()
end)
liveParagraph(alphaSection:AddParagraph({ Title = "Alpha", Content = "-" }), function()
	return alphaStatus
end, 1)

-- Gyomei ------------------------------------------------------------------------------
local gyTab = Window:AddTab({ Title = "Gyomei", Icon = "mountain" })
local gySection = gyTab:AddSection("Stone Pillar")
gySection:AddToggle("AutoGyomei", {
	Title = "Auto Gyomei",
	Description = "Start beside Goto or Gyomei.",
	Default = Saved.AutoGyomei,
}):OnChanged(function(value)
	if Config.AutoGyomei ~= value then gy.reset() end
	Config.AutoGyomei = value
	saveConfig()
end)
liveParagraph(gySection:AddParagraph({ Title = "Session", Content = "Off" }), function()
	local elapsed = Config.AutoGyomei and ("  ·  " .. duration(os.clock()-gy.since)) or ""
	return ("%s%s\n%d trials    +%s merit%s"):format(gy.status,elapsed,gy.runs,fmt(gy.merit),gy.bp and ("    "..fmt(gy.bp).." BP") or "")
end, 0.5)
gySection:AddButton({
	Title = "Resync menu",
	Description = "Recheck the visible screen after a timeout.",
	Callback = gy.resync,
})
gySection = gyTab:AddSection("Battle setup")
gySection:AddDropdown("GyomeiSlot", {
	Title = "Team slot",
	Values = { "1", "2", "3", "4", "5", "6" },
	Default = tostring(Saved.GyomeiSlot or 1),
}):OnChanged(function(value)
	Config.GyomeiSlot = tonumber(value) or 1
	saveConfig()
end)
gySection:AddDropdown("GyomeiMove", {
	Title = "Move",
	Description = "Move position each turn. Top row 1–2, bottom row 3–4.",
	Values = { "1", "2", "3", "4" },
	Default = tostring(Saved.GyomeiMove or 2),
}):OnChanged(function(value)
	Config.GyomeiMove = tonumber(value) or 2
	saveConfig()
end)
-- Teleport ----------------------------------------------------------------------------
local tpTab = Window:AddTab({ Title = "Teleport", Icon = "map-pin" })
local tpSection = tpTab:AddSection("Places")
local tpCat, tpFilter, tpPick = TP_ORDER[1], "", nil
local tpPlace
local function tpLabels()
	local out, f = {}, string.lower(tpFilter or "")
	for _, e in ipairs(TP[tpCat] or {}) do
		if f == "" or string.find(string.lower(e[1]), f, 1, true) then
			out[#out + 1] = e[1]
		end
	end
	return out
end
local function tpRefresh()
	if not tpPlace then
		return
	end
	local values = tpLabels()
	pcall(function()
		tpPlace:SetValues(values)
		tpPlace:SetValue(values[1])
	end)
	tpPick = values[1]
end
tpSection:AddDropdown("TpCategory", {
	Title = "Category",
	Values = TP_ORDER,
	Default = TP_ORDER[1],
}):OnChanged(function(value)
	tpCat = value
	tpRefresh()
end)
tpSection:AddInput("TpSearch", {
	Title = "Search",
	Description = "Filters the list below (e.g. kakashi, raid, route 10)",
	Default = "",
	Placeholder = "type a name...",
	Finished = false,
}):OnChanged(function(value)
	tpFilter = value or ""
	tpRefresh()
end)
tpPlace = tpSection:AddDropdown("TpPlace", {
	Title = "Place",
	Values = tpLabels(),
	Default = tpLabels()[1],
})
tpPlace:OnChanged(function(value)
	tpPick = value
end)
tpSection:AddButton({
	Title = "Teleport",
	Description = "Goes to the place picked above",
	Callback = function()
		local e = tpPick and tpFind(tpCat, tpPick)
		if e then
			task.spawn(tpTo, e[2], e[3], e[4], e[5])
		else
			notify("Teleport", "Pick a place first")
		end
	end,
})
tpSection:AddButton({
	Title = "Back to where I was",
	Description = "Returns to the spot you were before the last teleport",
	Callback = function()
		if lastSpot then
			local s = lastSpot
			task.spawn(tpTo, s[1], s[2], s[3], s[4])
		else
			notify("Teleport", "No teleport yet")
		end
	end,
})
-- Chest Farm ---------------------------------------------------------------------------
farm.section = tpTab:AddSection("Chest Farm")
farm.total = #(TP["Items & Chests"] or {})
farm.note = "off — toggle to loot every chest and item on the maps"

-- one pass over Items & Chests: warp to the tile the list gives (in front of the chest, facing it),
-- then step onto the chest itself so walk-over pickups fire, then try any prompt nearby
function farm.pass()
	if farm.run then
		return
	end
	farm.run = true
	farm.running = true
	farm.done = 0
	local list = TP["Items & Chests"] or {}
	farm.total = #list
	local loc = location()
	local home = loc and loc.x and { loc.map, loc.x, loc.y, loc.dir }
	local spotBefore = lastSpot
	local offs = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }
	-- fires any ProximityPrompt within 9 studs (chests that need the interact key)
	local function fireNearbyPrompts()
		local char = LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not hrp then
			return
		end
		local op = OverlapParams.new()
		op.MaxParts = 50
		local parts = workspace:GetPartBoundsInRadius(hrp.Position, 9, op)
		for _, part in ipairs(parts) do
			local pr = part:FindFirstChildWhichIsA("ProximityPrompt", true)
			if not pr and part.Parent and part.Parent ~= workspace then
				pr = part.Parent:FindFirstChildWhichIsA("ProximityPrompt", false)
			end
			if pr then
				pcall(function()
					pr:InputHoldBegin()
					task.wait(0.2 + (pr.HoldDuration or 0))
					pr:InputHoldEnd()
				end)
			end
		end
	end
	notify("Chest Farm", "Looting " .. farm.total .. " chests and items")
	for i, e in ipairs(list) do
		if not (alive and Config.AutoChests) then
			break
		end
		farm.idx = i
		farm.label = e[1]
		while alive and Config.AutoChests and (inBattle() or raid.on) do
			farm.note = "waiting out a battle..."
			task.wait(1)
		end
		if not (alive and Config.AutoChests) then
			break
		end
		farm.note = ""
		local map, x, y, dir = e[2], e[3], e[4], e[5] or "up"
		if warpTo(map, x, y, dir) then
			task.wait(0.35)
			fireNearbyPrompts()
			local o = offs[dir] or offs.up
			warpTo(map, x + o[1], y + o[2], dir)
			task.wait(0.35)
			fireNearbyPrompts()
			task.wait(0.3)
			farm.done = farm.done + 1
		else
			farm.note = " — could not reach, skipped"
		end
	end
	if alive and home and not inBattle() then
		warpTo(home[1], home[2], home[3], home[4])
		lastSpot = spotBefore
	end
	farm.run = false
	farm.running = false
	if Config.AutoChests then
		Config.AutoChests = false
		saveConfig()
		pcall(function()
			if farm.toggle then
				farm.toggle:SetValue(false)
			end
		end)
	end
	farm.note = ("done: %d/%d looted"):format(farm.done, farm.total)
	notify("Chest Farm", farm.note)
end

farm.toggle = farm.section:AddToggle("AutoChests", {
	Title = "Loot all chests",
	Description = "Teleports to every chest and item in Items & Chests, takes what is there and comes back. Best with Auto Battle on.",
	Default = Saved.AutoChests,
})
farm.toggle:OnChanged(function(value)
	Config.AutoChests = value
	saveConfig()
	if value then
		if Config.AutoAlpha or Config.AutoGyomei then
			Config.AutoChests = false
			saveConfig()
			pcall(function()
				farm.toggle:SetValue(false)
			end)
			notify("Chest Farm", "Turn off Auto Alpha and Auto Gyomei first")
			return
		end
		task.spawn(farm.pass)
	end
end)
farm.info = farm.section:AddParagraph({ Title = "Chest Farm", Content = "-" })
liveParagraph(farm.info, function()
	if farm.run then
		return ("looting %d/%d • %s%s"):format(farm.idx, farm.total, farm.label or "", farm.note or "")
	end
	return farm.note or "off"
end, 1)
local healSection = tpTab:AddSection("Center")
healSection:AddButton({
	Title = "Nearest Center",
	Callback = function()
		local c = nearestCenter()
		if c then
			task.spawn(tpTo, c[2], c[3], c[4], c[5])
		end
	end,
})
healSection:AddToggle("HealBack", { Title = "Come back after healing", Default = Saved.HealBack })
	:OnChanged(function(value)
		Config.HealBack = value
		saveConfig()
	end)
healSection:AddButton({
	Title = "Heal now",
	Description = "Nearest Center: talks to the counter, skips the lines and answers yes",
	Callback = function()
		healNow(Config.HealBack)
	end,
})
local liveSection = tpTab:AddSection("Live events")
local liveInfo = liveSection:AddParagraph({ Title = "Now", Content = "-" })
liveParagraph(liveInfo, function()
	local lines = {}
	local rmap, _, left = riftNow()
	if type(rmap) == "string" and rmap ~= "" then
		lines[#lines + 1] = ("Broly red rift: %s%s"):format(mapTitle(rmap), left and (" • closes in " .. duration(left)) or "")
	else
		lines[#lines + 1] = "Broly red rift: none open (a new one opens every hour)"
	end
	local g1 = garouNow("grass")
	local g2 = garouNow("npc")
	lines[#lines + 1] = "Garou hunting in: " .. (type(g1) == "string" and mapTitle(g1) or "-")
		.. " • Garou NPC at: " .. (type(g2) == "string" and mapTitle(g2) or "-")
	local cur, nxt, now = swarmInfo()
	if cur then
		lines[#lines + 1] = ("Alpha Swarm: LIVE in %s • ends in %s"):format(mapTitle(cur.map), duration((tonumber(cur.fim) or now) - now))
	elseif nxt then
		lines[#lines + 1] = ("Alpha Swarm: next in %s • %s"):format(duration((tonumber(nxt.ini) or now) - now), mapTitle(nxt.map))
	else
		lines[#lines + 1] = "Alpha Swarm: next in " .. duration(untilHour(TP_SWARM_HOURS))
	end
	local legend = legendInfo()
	if legend and legend.name then
		local storm
		if legend.stormLeft then
			storm = "storm ON • ends in " .. duration(legend.stormLeft)
		elseif legend.stormNext then
			storm = "next storm in " .. duration(legend.stormNext)
		end
		lines[#lines + 1] = ("Legendary raid: %s%s%s"):format(legend.name,
			legend.changesIn and (" (changes in " .. duration(legend.changesIn) .. ")") or "", storm and (" • " .. storm) or "")
	end
	local swOn, swLeft, swNext = shinyWeekend()
	if swOn then
		lines[#lines + 1] = "Shiny Weekend: ON (2x shiny)" .. (swLeft and (" • ends in " .. duration(swLeft)) or "")
	elseif swNext then
		lines[#lines + 1] = "Shiny Weekend: starts in " .. duration(swNext) .. " (Fri 6 PM Brasilia)"
	end
	return table.concat(lines, "\n")
end, 5)
liveSection:AddToggle("StormAlert", {
	Title = "Legendary storm alert",
	Description = "Warns on screen and on Discord when the legendary raid storm starts",
	Default = Saved.StormAlert,
}):OnChanged(function(value)
	Config.StormAlert = value
	saveConfig()
end)
task.spawn(function()
	local wasOn
	while alive do
		local ok, legend = pcall(legendInfo)
		local on = ok and legend and legend.stormLeft ~= nil or false
		if Config.StormAlert and on and wasOn == false then
			local text = ("%s storm started • open for %s"):format(legend.name or "Legendary", duration(legend.stormLeft))
			notify("⚡ Legendary raid", text)
			if Config.WebhookEnabled and Config.WebhookAlerts then
				task.spawn(sendWebhook, "⚡ " .. text, 15105570)
			end
		end
		wasOn = on
		task.wait(20)
	end
end)
liveSection:AddButton({
	Title = "Broly red rift",
	Callback = function()
		local map, spot = riftNow()
		if spot then
			task.spawn(tpTo, map, spot[1], spot[2], spot[3])
		else
			notify("Broly rift", "No rift open right now")
		end
	end,
})
liveSection:AddButton({
	Title = "Garou hunting grass",
	Description = "Turn on Auto Battle with 'garou' in Catch when to catch him",
	Callback = function()
		local map, spot = garouNow("grass")
		if spot then
			task.spawn(tpTo, map, spot[1], spot[2], spot[3])
		else
			notify("Garou", "He is not hunting right now (or the map is unknown)")
		end
	end,
})
liveSection:AddButton({
	Title = "Garou NPC",
	Callback = function()
		local map, spot = garouNow("npc")
		if spot then
			task.spawn(tpTo, map, spot[1], spot[2], spot[3])
		else
			notify("Garou", "The Garou NPC is not out right now (or the map is unknown)")
		end
	end,
})
liveSection:AddButton({
	Title = "Alpha Swarm map",
	Description = "Goes to the swarm map while it is live",
	Callback = function()
		local cur, nxt, now = swarmInfo()
		local spot = cur and TP_SWARM[cur.map]
		if spot then
			task.spawn(tpTo, cur.map, spot[1], spot[2], spot[3])
		elseif nxt then
			notify("Alpha Swarm", ("Next one in %s at %s"):format(duration((tonumber(nxt.ini) or now) - now), mapTitle(nxt.map)))
		else
			notify("Alpha Swarm", "Next one in " .. duration(untilHour(TP_SWARM_HOURS)))
		end
	end,
})

-- Misc --------------------------------------------------------------------------------
local miscTab = Window:AddTab({ Title = "Misc", Icon = "settings" })
local posSection = miscTab:AddSection("Position")
local posInfo = posSection:AddParagraph({ Title = "You are at", Content = "-" })
liveParagraph(posInfo, function()
	local loc = location()
	if not loc or not loc.map then
		return "-"
	end
	return ("%s (%s) • %s,%s • facing %s"):format(mapTitle(loc.map), tostring(loc.map), tostring(loc.x), tostring(loc.y), tostring(loc.dir))
end, 1)
posSection:AddButton({
	Title = "Copy my position",
	Description = "Copies map, x, y and facing (send it to me to add a place)",
	Callback = function()
		local loc = location()
		if loc and loc.map then
			local text = ("%s %s,%s %s"):format(tostring(loc.map), tostring(loc.x), tostring(loc.y), tostring(loc.dir))
			if setclipboard then
				pcall(setclipboard, text)
				notify("Position", "Copied: " .. text)
			else
				notify("Position", text)
			end
		end
	end,
})
local serverSection = miscTab:AddSection("Server")
serverSection:AddButton({
	Title = "Rejoin",
	Description = "Same server, the hub loads again",
	Callback = function()
		queueSelf()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
	end,
})
serverSection:AddButton({
	Title = "Server hop",
	Description = "Another server with free slots, the hub loads again",
	Callback = function()
		queueSelf()
		task.spawn(serverHop)
	end,
})
serverSection:AddToggle("ShinyAlert", {
	Title = "Shiny alert",
	Description = "Warns on screen and on Discord when a shiny wild Animon shows up",
	Default = Saved.ShinyAlert,
}):OnChanged(function(value)
	Config.ShinyAlert = value
	saveConfig()
end)
miscTab:AddSection("About"):AddParagraph({ Title = "Slow Hub " .. VERSION, Content = CHANGES })

-- Performance -------------------------------------------------------------------------
local perfTab = Window:AddTab({ Title = isMobile and "Perf" or "Performance", Icon = "gauge" })
local appearance = perfTab:AddSection("Appearance")
appearance:AddDropdown("Theme", {
	Title = "Color theme", Values = Fluent.Themes, Default = Config.Theme,
}):OnChanged(function(value)
	if value and value ~= Config.Theme and table.find(Fluent.Themes, value) then
		Fluent:SetTheme(value)
		Config.Theme = value
		saveConfig()
	end
end)
local perfSection = perfTab:AddSection("Graphics")
perfSection:AddToggle("LowGraphics", {
	Title = "Low Graphics",
	Description = "Lowest quality, no shadows, fog, grass or post effects. Light and instant",
	Default = false,
}):OnChanged(function(value)
	Config.LowGraphics = value
	setLowGraphics(value)
	saveConfig()
end)
perfSection:AddToggle("NoTextures", {
	Title = "Remove Textures",
	Description = "One pass over the current map. Heavier, turn it on once after loading",
	Default = false,
}):OnChanged(function(value)
	Config.NoTextures = value
	task.spawn(setNoTextures, value)
	saveConfig()
end)
perfSection:AddToggle("No3D", {
	Title = "Disable 3D Rendering",
	Description = "Black screen while AFK. Biggest CPU/GPU saving, walking keeps working",
	Default = false,
}):OnChanged(function(value)
	Config.No3D = value
	set3D(not value)
	saveConfig()
end)
perfSection:AddSlider("FpsCap", {
	Title = "FPS Cap",
	Default = Config.FpsCap,
	Min = 10,
	Max = 60,
	Rounding = 0,
}):OnChanged(function(value)
	Config.FpsCap = value
	applyFpsCap()
	saveConfig()
end)

-- Diagnostics
liveParagraph(perfTab:AddSection("Diagnostics"):AddParagraph({Title = "Session", Content = "Reading status…"}), function()
	local size = Window.Root.AbsoluteSize
	return ("Slow Hub %s  •  UI %s\nWindow %d × %d  •  %s\nSettings %s  •  %d writes\nUI update errors %d"):format(
		VERSION, tostring(Fluent.Version or "?"), math.floor(size.X), math.floor(size.Y),
		isMobile and "Touch" or "Desktop", prefs.status, prefs.writes, prefs.uiErrors)
end, 2)
-- Webhook
local hookTab = Window:AddTab({ Title = "Webhook", Icon = "bell" })
local hookSection = hookTab:AddSection("Discord")
-- DELIVERY PANEL BEGIN
do
	local statusOptions={Title="Delivery",Content=lastWebhook,Kind=delivery.kind}
	local status=hookSection.AddStatus and hookSection:AddStatus(statusOptions) or hookSection:AddParagraph(statusOptions)
	local webhookInput = hookSection:AddInput("WebhookURL", {
		Title = "Webhook URL",
		Description = "Cole o link do Discord aqui (https://discord.com/api/webhooks/...)",
		Default = WEBHOOK_URL,
		Placeholder = "https://discord.com/api/webhooks/...",
		Numeric = false,
		Finished = true,
		Callback = function(value)
			setWebhookUrl(value, "Webhook aplicado. Use 'Send report now' para testar.")
			if WEBHOOK_URL ~= "" then
				pcall(saveConfig)
			end
		end,
	})
	hookSection:AddButton({
		Title = "Aplicar webhook",
		Callback = function()
			local v = WEBHOOK_URL
			pcall(function()
				local opt = Fluent.Options and Fluent.Options.WebhookURL
				if opt and opt.Value ~= nil then v = tostring(opt.Value) end
			end)
			setWebhookUrl(v, "Webhook aplicado. Use 'Send report now' para testar.")
		end,
	})
	hookSection:AddButton({
		Title = "Limpar webhook",
		Callback = function()
			genv.AnimemonWebhook = ""
			setWebhookUrl("", "Webhook removido.")
			pcall(function()
				local opt = Fluent.Options and Fluent.Options.WebhookURL
				if opt and opt.SetValue then opt:SetValue("") end
			end)
		end,
	})
	local send=hookSection:AddButton({
		Title = "Send report now",
		Disabled = delivery.blocked or delivery.running,
		Callback = function() sendWebhook("📋 Manual report", 9206006, nil, true) end,
	})
	local previousKind,previousDisabled
	liveParagraph(status,function()
		local disabled=not not (delivery.blocked or delivery.running)
		if disabled~=previousDisabled and send and send.SetDisabled then
			send:SetDisabled(disabled)
			previousDisabled=disabled
		end
		if previousKind~=delivery.kind and status.SetStatus then
			status:SetStatus(delivery.kind)
			previousKind=delivery.kind
		end
		return ("%s\n%d sent   %d failed   %d skipped   %d queued"):format(lastWebhook,delivery.sent,delivery.failed,delivery.skipped,#delivery.queue)
	end,0.5)
end
-- DELIVERY PANEL END
hookSection = hookTab:AddSection("Schedule")
hookSection:AddToggle("WebhookEnabled", { Title = "Send reports", Default = Config.WebhookEnabled }):OnChanged(function(value)
	Config.WebhookEnabled = value
	saveConfig()
end)
hookSection:AddSlider("WebhookInterval", {
	Title = "Interval (minutes)",
	Min = 5,
	Max = 180,
	Default = Config.WebhookInterval,
	Rounding = 0,
}):OnChanged(function(value)
	Config.WebhookInterval = math.floor(value)
	saveConfig()
end)
hookSection = hookTab:AddSection("Notifications")
hookSection:AddToggle("WebhookAlerts", {
	Title = "Alerts",
	Description = "Stuck walking, disconnects and Alphas beaten or caught",
	Default = Config.WebhookAlerts,
}):OnChanged(function(value)
	Config.WebhookAlerts = value
	saveConfig()
end)
hookSection:AddToggle("WebhookGyomei", {
	Title = "Gyomei progress",
	Description = "Include rank, merit, estimated time and rank-up alerts.",
	Default = Config.WebhookGyomei,
}):OnChanged(function(value)
	Config.WebhookGyomei = value
	saveConfig()
end)
hookSection:AddToggle("WebhookEachTrial", {
	Title = "Report each trial",
	Description = "Requires reports and Gyomei progress.",
	Default = Config.WebhookEachTrial,
}):OnChanged(function(value)
	Config.WebhookEachTrial = value
	saveConfig()
end)
hookSection:AddToggle("WebhookShowName", {
	Title = "Show player name in footer",
	Default = Config.WebhookShowName,
}):OnChanged(function(value)
	Config.WebhookShowName = value
	saveConfig()
end)
Window:SelectTab(1)

-- restore everything that was on last time
loading = false
for key, value in pairs(Saved) do
	Config[key] = value
end
applyFpsCap()
for _, key in ipairs({ "LowGraphics", "No3D", "AutoWalk" }) do
	if Saved[key] then
		pcall(function()
			Fluent.Options[key]:SetValue(true)
		end)
	end
end
Config.NoTextures = false -- textures are never removed by themselves on load (heavy), keep the saved option honest
saveConfig()
if Config.AutoReconnect then
	queueSelf()
end

Fluent:Notify({ Title = "Slow Hub " .. VERSION, Content = "Animemon loaded!", Duration = 4 })
print("[SlowHub] " .. VERSION .. " loaded")

---------------------------------------------------------------- live status + stuck watcher
local shown = {}
local function show(element, title, desc)
	local last = shown[element]
	if last and last[1] == title and last[2] == desc then
		return
	end
	shown[element] = { title, desc }
	if title then
		element:SetTitle(title)
	end
	if desc then
		element:SetDesc(desc)
	end
end

task.spawn(function()
	local samples = {}
	local lastTotal, idleSeconds, attempts, alerted = nil, 0, 0, false
	while alive do
		local mons = daycareMons()
		local total = 0
		for i, slot in ipairs(mons) do
			local steps = tonumber(slot.steps) or 0
			if startSteps[i] == nil or steps < startSteps[i] then
				startSteps[i] = steps
			end
			total = math.max(total, steps)
		end
		local moved = lastTotal and total > lastTotal
		if moved then
			sessionSteps = sessionSteps + (total - lastTotal)
		end
		lastTotal = total

		if #mons > 0 then
			table.insert(samples, { os.clock(), total })
			while #samples > 61 do
				table.remove(samples, 1)
			end
		else
			samples = {}
		end
		stepsPerSecond = 0
		if #samples >= 2 then
			local first, last = samples[1], samples[#samples]
			if last[1] > first[1] then
				stepsPerSecond = math.max(0, (last[2] - first[2]) / (last[1] - first[1]))
			end
		end

		if walkAllowed() and #mons > 0 then
			if moved then
				idleSeconds, attempts, alerted = 0, 0, false
			else
				idleSeconds = idleSeconds + 3
				if idleSeconds >= 10 then
					idleSeconds = 0
					attempts = attempts + 1
					if attempts <= 2 then
						local nextAxis = Config.Axis == "Horizontal" and "Vertical" or "Horizontal"
						pcall(function()
							Fluent.Options.Axis:SetValue(nextAxis)
						end)
					else
						pauseUntil = os.clock() + 15
						if not alerted and Config.WebhookEnabled and Config.WebhookAlerts then
							alerted = true
							task.spawn(sendWebhook, "⚠ Steps stopped counting", 15105570,
								"No steps for over 30 s. Probably stuck on a wall or in a menu.")
						end
					end
				end
			end
		else
			idleSeconds, attempts = 0, 0
		end

		pcall(function()
			for i = 1, 2 do
				local slot = mons[i]
				if slot then
					local info = monInfo(slot)
					local eta = (info.projected < MAX_LEVEL and stepsPerSecond > 0) and (" • ~" .. duration(info.missing / stepsPerSecond)) or ""
					show(monParagraphs[i],
						("%s • Lv %d%s"):format(info.name, info.level,
							info.projected > info.level and ("  →  %d"):format(info.projected) or ""),
						info.projected >= MAX_LEVEL and (fmt(info.steps) .. " steps • max level")
							or ("%s steps • %s XP to next level%s"):format(fmt(info.steps), fmt(info.missing), eta))
				else
					show(monParagraphs[i], "Empty slot", "-")
				end
			end
			local title
			if not State then
				title = "⚠ Game data not found (rejoin and run again)"
			elseif Config.AutoWalk and (Config.AutoAlpha or Config.AutoGyomei) then
				title = "⏸ Walk paused (Auto Alpha / Auto Gyomei is on)"
			elseif #mons == 0 then
				title = "No Animon in the daycare"
			elseif Config.AutoWalk and os.clock() < pauseUntil then
				title = "⏸ Paused: no steps (wall or menu?)"
			elseif Config.AutoWalk then
				title = "🟢 Walking"
			else
				title = "🔴 Stopped"
			end
			show(statusParagraph, title, ("%.1f steps/s • ~%s XP/h\nSession: %s steps • walking %s"):format(
				stepsPerSecond, fmt(stepsPerSecond * 3600), fmt(sessionSteps), duration(walkTime())))
		end)
		if Fluent.Unloaded and alive then stop() end
		task.wait(3)
	end
end)

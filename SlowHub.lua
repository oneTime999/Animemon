-- Slow Hub | Animemon  -  by onetime.999
-- Auto Walk (daycare steps), Auto Battle (EV farm), Auto Alpha, Auto Gyomei (Hashira trial),
-- anti-AFK, auto reconnect, Discord reports and low graphics.

local VERSION = "v3.3"
local CHANGES = table.concat({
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
local GameFolder = ReplicatedStorage:WaitForChild("AventuraAnime")

local WEBHOOK_URL = genv.AnimemonWebhook or ""
local FLUENT_URL = "https://raw.githubusercontent.com/oneTime999/PcdFnlBossUI/main/main.lua"
local CONFIG_FILE = "SlowHub_Animemon.json"
local SCRIPT_URL = "https://raw.githubusercontent.com/oneTime999/Animemon/main/SlowHub.lua"

-- shared between hub runs (the raid hook is installed only once per game session)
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
	AutoWalk = false,
	Axis = "Horizontal",
	HoldTime = 0.1,
	AntiAfk = true,
	WebhookEnabled = true,
	WebhookInterval = 30,
	WebhookAlerts = true,
	NoTextures = false,
	LowGraphics = false,
	No3D = false,
	FpsCap = 30,
	AutoReconnect = true,
	AutoBattle = false,
	MoveSlot = "Auto",
	Orb = "orbe",
	CatchIf = { pesos_treino = true },
	FleeFrom = "chad",
	AutoAlpha = false,
	AlphaTargets = {},
	AlphaFleeOthers = true,
	AlphaWaitMin = 5,
	AutoGyomei = false,
	GyomeiSlot = 2,
	GyomeiMove = 2,
	GyomeiMenus = false,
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
local Saved = {}
for k, v in pairs(Config) do
	Saved[k] = v
end
local loading = true
local function saveConfig()
	if loading then
		return
	end
	pcall(function()
		if writefile then
			writefile(CONFIG_FILE, HttpService:JSONEncode(Config))
		end
	end)
end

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
	return State and State.location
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
local function walkAllowed()
	return Config.AutoWalk and (not Config.AutoAlpha or alphaWaiting) and not Config.AutoGyomei and not raid.on
		and os.clock() >= pauseUntil and not inBattle()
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
local gy = { status = "Off", runs = 0, bp = nil, merit = 0, startAt = -1e9, fails = 0, menus = false, pending = false, reason = "" }

---------------------------------------------------------------- webhook
local httpRequest = (syn and syn.request) or (http and http.request) or http_request or request
local lastWebhook = "Waiting"

local function sendWebhook(title, color, warning)
	if WEBHOOK_URL == "" then
		lastWebhook = "No webhook URL (set it in your loader)"
		return
	end
	if not httpRequest then
		lastWebhook = "Executor has no request()"
		return
	end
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
	if gy.runs > 0 then
		extra[#extra + 1] = ("🪨 Gyomei: %d trials%s"):format(gy.runs, gy.bp and (" • BP " .. fmt(gy.bp)) or "")
	end
	fields[#fields + 1] = {
		name = "Session",
		inline = false,
		value = ("⏱ **%s** walking • 👣 **%s** steps • ⚡ **%.1f**/s (~%s/h)\n%s • anti-AFK triggered %dx%s"):format(
			duration(walkTime()), fmt(sessionSteps), stepsPerSecond, fmt(stepsPerSecond * 3600),
			Config.AutoWalk and "🟢 walking" or "🔴 stopped", antiAfkCount,
			#extra > 0 and ("\n" .. table.concat(extra, "\n")) or ""),
	}
	if warning then
		table.insert(fields, 1, { name = "⚠ Alert", value = warning })
	end
	local ok, response = pcall(httpRequest, {
		Url = WEBHOOK_URL,
		Method = "POST",
		Headers = { ["Content-Type"] = "application/json" },
		Body = HttpService:JSONEncode({
			username = "Slow Hub • Animemon",
			embeds = { {
				title = title,
				color = color or 9206006,
				fields = fields,
				footer = { text = LocalPlayer.Name .. " • " .. VERSION .. " • next report in " .. Config.WebhookInterval .. " min" },
				timestamp = DateTime.now():ToIsoDate(),
			} },
		}),
	})
	local code = ok and type(response) == "table" and (response.StatusCode or response.status_code)
	if ok and (not code or (code >= 200 and code < 300)) then
		lastWebhook = "Sent at " .. os.date("%H:%M")
	else
		lastWebhook = "Failed at " .. os.date("%H:%M") .. (code and (" (" .. code .. ")") or "")
	end
end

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

local function shouldCatch(foe)
	if not foe then
		return false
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

local function pickOrb(bag)
	if bag and (tonumber(bag[Config.Orb]) or 0) > 0 then
		return Config.Orb
	end
	-- fallback only to common orbs; Supreme/Commemorative are used only if picked
	for _, id in ipairs({ "orbe", "orbe_ninja", "orbe_haki", "orbe_glicinia" }) do
		if bag and (tonumber(bag[id]) or 0) > 0 then
			return id
		end
	end
end

local function usable(moves, blocked, slot)
	return moves[slot] and (tonumber(moves[slot].pp) or 0) > 0 and not blocked[slot]
end

local function pickMove(mon, battle, foe)
	local blocked = (battle and battle.blocked) or {}
	local moves = (mon and mon.moves) or {}
	local wanted = tonumber(Config.MoveSlot)
	if wanted and usable(moves, blocked, wanted) then
		return wanted
	end
	local best, bestScore = nil, 0
	for slot = 1, 4 do
		if usable(moves, blocked, slot) then
			local score = moveScore(moves[slot].id, mon, foe)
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

-- skip wild battle text: tap the dialog area quickly (never during raids: raid buttons sit there)
task.spawn(function()
	while alive do
		if (Config.AutoBattle or Config.AutoAlpha) and inBattle() and not raid.on then
			tapScreen(0.5, 0.82)
			task.wait(0.12)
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
	BattleUI.ChooseAction = function(self, mon, bag, battle, ...)
		if alive and battle and battle.wild and (Config.AutoBattle or Config.AutoAlpha) then
			local foe = foeOf(battle)
			if Config.AutoAlpha then
				if foe and foe.alpha then
					alphaBattle = true
					alphaFoe = speciesName(foe.species)
				elseif Config.AlphaFleeOthers and not shouldCatch(foe) then
					battleStats.fled = battleStats.fled + 1
					return { kind = "run" }
				end
			end
			if shouldCatch(foe) then
				local orb = pickOrb(bag)
				if orb then
					battleStats.threw = true
					battleStats.lastFoe = tostring(foe.species) .. (foe.held and (" holding " .. tostring(foe.held)) or "")
					return { kind = "item", item = orb }
				end
			elseif shouldFlee(foe) and not (foe and foe.alpha and Config.AutoAlpha) then
				battleStats.fled = battleStats.fled + 1
				return { kind = "run" }
			end
			local slot = pickMove(mon, battle, foe)
			if slot then
				return { kind = "fight", slot = slot }
			end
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

---------------------------------------------------------------- auto alpha
-- Goes to the grass of each picked Alpha, walks only inside it (if it leaves, it comes back),
-- fights the Alpha when it shows up and then goes to the next grass.
-- Each box is a patch of the map where the game rolls encounters (zone A); "mask" marks the
-- walkable encounter tiles of the box row by row (1 = walk here), taken from the game's map data.
local ALPHA_SPOTS = {
	{ id = "rocklee", map = "route01", lv = 6, x1 = 5, y1 = 25, x2 = 13, y2 = 28, cx = 9, cy = 27,
		mask = "111111011/111111111/111111111/111111111" },
	{ id = "nezuko", map = "route03", lv = 7, x1 = 19, y1 = 9, x2 = 27, y2 = 12, cx = 23, cy = 11,
		mask = "111111111/111111111/111111111/111111111" },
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
		mask = "111111111/111111110/111111111/111111111/111111111/111111111/111111111/000000111/000000111" },
	{ id = "hanami", map = "bosque_bruxas", lv = 36, x1 = 18, y1 = 6, x2 = 23, y2 = 7, cx = 21, cy = 6,
		mask = "111111/111111" },
	{ id = "levi", map = "route09", lv = 45, x1 = 3, y1 = 28, x2 = 6, y2 = 30, cx = 4, cy = 29,
		mask = "1111/1111/1110" },
	{ id = "chad", map = "karakura", lv = 53, x1 = 40, y1 = 13, x2 = 44, y2 = 16, cx = 42, cy = 15,
		mask = "11110/11111/11110/11111" },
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
-- Hashira trial "Stone Pillar" in a loop.
-- Start: the same server call the game makes after "Are you ready? -> SIM":
--        AA_Raid:InvokeServer("solo", "ht_gyomei", <team slot>, "easy")
-- Fight: presses LUTAR and a move; the move sent to the server is swapped for the chosen one.
-- End:   closes the prize screen, skips the dialog and starts again.
-- If the server refuses the direct start 3 times, it uses the menus (Goto > PROVAS > Gyomei > Jogar > SIM).
local RaidRemote = ReplicatedStorage:FindFirstChild("AA_Raid")
local GOTO = { map = "hashira_campo", x = 56, y = 20, standX = 56, standY = 21, face = "up" }

local RaidBattle = safeRequire(GameFolder.Client:FindFirstChild("RaidBattle"))
if type(RaidBattle) == "table" then
	RaidBattle.__slowHubOriginal = RaidBattle.__slowHubOriginal or { run = RaidBattle.run, onEvent = RaidBattle.onEvent }
	local originalRun = RaidBattle.__slowHubOriginal.run
	local originalEvent = RaidBattle.__slowHubOriginal.onEvent
	RaidBattle.run = function(st, ev, ...)
		raid.on = true
		raid.id = type(ev) == "table" and ev.raid or nil
		raid.startedAt = os.clock()
		if raid.id == "ht_gyomei" then
			gy.pending, gy.fails = false, 0
			if Config.AutoGyomei then
				Shared.gyMove = tonumber(Config.GyomeiMove) or 2
			end
		end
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

-- move swap: when the game sends the raid move to the server, the move slot becomes the chosen one.
-- Installed once per game session; it only acts while Auto Gyomei is on and the raid is the Gyomei trial.
pcall(function()
	genv.__slowHubGyMove = nil -- turns off the hook of older hub versions (v2.6 - v2.9)
	if not hookmetamethod or Shared.raidHook or not RaidRemote then
		return
	end
	Shared.raidHook = true
	local wrap = newcclosure or function(f) return f end
	local old
	old = hookmetamethod(game, "__namecall", wrap(function(self, ...)
		if self == RaidRemote and Shared.gyMove and getnamecallmethod() == "InvokeServer" then
			local action, _, _, choice = ...
			if action == "act" and type(choice) == "table" and choice.kind == "fight" then
				choice.slot = Shared.gyMove
			end
		end
		return old(self, ...)
	end))
end)

task.spawn(function()
	while alive do
		Shared.gyMove = (Config.AutoGyomei and raid.on and raid.id == "ht_gyomei") and (tonumber(Config.GyomeiMove) or 2) or nil
		task.wait(0.25)
	end
	Shared.gyMove = nil
end)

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
	return o ~= nil
end

local function realClick(b)
	local p = b.AbsolutePosition + b.AbsoluteSize / 2 + GuiService:GetGuiInset()
	pcall(function()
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

local MENU_PANELS = { "Escolha", "ALUGUELUZUI", "RaidPremio", "ProvasTreino", "TREINOHASHIRA" }
local function menuOpen()
	for _, name in ipairs(MENU_PANELS) do
		if panel(name) then
			return true
		end
	end
	return false
end

-- the raid counts as running until the game's raid screen closes; if it never closes,
-- 8 seconds after the prize it is treated as finished
local function raidBusy()
	if not raid.on then
		return false
	end
	if raid.endedAt > raid.startedAt and os.clock() - raid.endedAt > 8 then
		return false
	end
	return true
end

-- fast taps during the trial: LUTAR, the move button, and the dialog (top of the screen, far from buttons)
task.spawn(function()
	while alive do
		if Config.AutoGyomei and not menuOpen() then
			local moves = panel("Golpes")
			local actions = panel("Acoes")
			local target
			if moves then
				local list = buttons(moves, "Botao", 100)
				target = list[tonumber(Config.GyomeiMove) or 2] or list[1]
			elseif actions then
				target = buttons(actions, "Botao")[1] -- LUTAR
			end
			if target then
				click(target)
				task.wait(0.7)
			elseif panel("Dialogo") then
				tapScreen(0.5, 0.25)
				task.wait(0.15)
			else
				task.wait(0.2)
			end
		else
			task.wait(0.25)
		end
	end
end)

local function besideGoto()
	local loc = location()
	return loc and loc.map == GOTO.map and loc.x and math.abs(loc.x - GOTO.x) + math.abs(loc.y - GOTO.y) == 1
end

local function goToGoto()
	if besideGoto() then
		return true
	end
	gy.status = "Going to Goto"
	return warpTo(GOTO.map, GOTO.standX, GOTO.standY, GOTO.face)
end

local function startDirect()
	if not RaidRemote then
		return false, "AA_Raid remote not found"
	end
	goToGoto()
	local ok, res = pcall(function()
		return RaidRemote:InvokeServer("solo", "ht_gyomei", tonumber(Config.GyomeiSlot) or 2, "easy")
	end)
	if ok and type(res) == "table" and res.ok then
		return true
	end
	if not ok then
		return false, tostring(res)
	end
	if type(res) == "table" then
		return false, tostring(res.err or res.erro or res.msg or res.reason or res.motivo or "refused")
	end
	return false, tostring(res)
end

local function talkToGoto()
	goToGoto()
	-- face Goto (he is right above the standing tile): a short tap only turns the character
	local loc = location()
	if loc and loc.x == GOTO.standX and loc.y == GOTO.standY then
		tapKey(Enum.KeyCode.W, 0.06)
		task.wait(0.3)
	end
	local c = canvas()
	local touch = c and c:FindFirstChild("Touch")
	local talk = touch and touch:FindFirstChild("Toque") and touch.Toque:FindFirstChild("Acao")
	talk = talk or (c and c:FindFirstChild("Acao", true))
	if talk and talk:IsA("GuiButton") and visible(talk) then
		gy.status = "Talking to Goto"
		realClick(talk)
		return true
	end
	gy.status = "Talk button not visible (stand next to Goto)"
	return false
end

task.spawn(function()
	local lastPrint, dialogSince
	while alive do
		if gy.status ~= lastPrint then
			lastPrint = gy.status
			print("[SlowHub Gyomei] " .. gy.status)
		end
		if panel("Dialogo") then
			dialogSince = dialogSince or os.clock()
		else
			dialogSince = nil
		end
		local useMenus = Config.GyomeiMenus or gy.menus
		if not Config.AutoGyomei then
			gy.status = "Off"
			gy.fails, gy.menus, gy.pending = 0, false, false
			task.wait(1)
		elseif panel("RaidPremio") then
			gy.status = "Prize"
			click(buttons(panel("RaidPremio"), "Botao")[1])
			raid.endedAt = os.clock()
			task.wait(1.2)
		elseif panel("Golpes") or panel("Acoes") or raidBusy() then
			gy.status = ("Fighting (move %s)"):format(tostring(Config.GyomeiMove))
			if raid.on and os.clock() - raid.startedAt > 300 then
				gy.status = "Trial running for 5+ min: something is stuck on screen"
			end
			task.wait(0.4)
		elseif panel("ALUGUELUZUI") then
			gy.status = "Picking team slot " .. tostring(Config.GyomeiSlot)
			click(panel("ALUGUELUZUI"):FindFirstChild("Aluguel" .. tostring(Config.GyomeiSlot), true))
			gy.startAt = os.clock()
			task.wait(1.5)
		elseif panel("Escolha") then
			gy.status = "Answering SIM"
			click(buttons(panel("Escolha"), "Botao")[1])
			task.wait(1.2)
		elseif panel("ProvasTreino") then
			gy.status = "Opening the Gyomei trial"
			local row = panel("ProvasTreino"):FindFirstChild("Prova_gyomei", true)
			click(row and row:FindFirstChild("Jogar"))
			task.wait(1.2)
		elseif panel("TREINOHASHIRA") then
			gy.status = "Opening PROVAS"
			click(buttons(panel("TREINOHASHIRA"), "Botao")[1])
			task.wait(1.2)
		elseif dialogSince and os.clock() - dialogSince < 12 then
			gy.status = "Dialog"
			task.wait(0.3)
		elseif inBattle() then
			gy.status = "In a wild battle"
			task.wait(0.5)
		elseif os.clock() - gy.startAt < 10 then
			gy.status = "Waiting for the trial to open"
			task.wait(0.5)
		else
			if gy.pending then
				-- the server said yes last time but the trial never opened on screen
				gy.pending = false
				gy.fails = gy.fails + 1
				gy.reason = "the trial did not open"
			end
			if gy.fails >= 3 and not gy.menus then
				gy.menus = true
				useMenus = true
				print("[SlowHub Gyomei] direct start failed 3x (" .. gy.reason .. "), switching to the menus")
			end
			if useMenus then
				talkToGoto()
				gy.startAt = os.clock() - 6 -- give the menu 4 s to open before trying again
				task.wait(1)
			else
				gy.status = "Starting the trial"
				local ok, why = startDirect()
				gy.startAt = os.clock()
				if ok then
					gy.pending = true
					gy.status = "Trial started"
				else
					gy.fails = gy.fails + 1
					gy.reason = why or "?"
					gy.status = ("Server refused (%d/3): %s"):format(gy.fails, gy.reason)
				end
				task.wait(0.5)
			end
		end
	end
end)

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
local Fluent
for attempt = 1, 3 do
	local ok, result = pcall(function()
		return loadstring(game:HttpGet(FLUENT_URL))()
	end)
	if ok and result then
		Fluent = result
		break
	end
	task.wait(attempt)
end
if not Fluent then
	warn("[SlowHub] could not load the UI library")
	return
end

local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local Window = Fluent:CreateWindow({
	Title = 'Slow <font color="#8B7CF6">Hub</font>',
	SubTitle = "Animemon  ·  " .. VERSION .. "  ·  by onetime.999",
	TabWidth = isMobile and 120 or 160,
	Size = isMobile and UDim2.fromOffset(470, 300) or UDim2.fromOffset(560, 420),
	Acrylic = false,
	Theme = "Slow",
	MinimizeKey = Enum.KeyCode.LeftControl,
})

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
		local last
		while alive do
			local ok, text = pcall(getText)
			if ok and text ~= last then
				last = text
				pcall(function() paragraph:SetDesc(text) end)
			end
			task.wait(every or 1)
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
local battleSection = battleTab:AddSection("Auto Battle (EV farm)")
battleSection:AddToggle("AutoBattle", {
	Title = "Auto Battle",
	Description = "Fights wild Animon by itself; throws an orb when a catch rule matches",
	Default = Saved.AutoBattle,
}):OnChanged(function(value)
	Config.AutoBattle = value
	saveConfig()
end)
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
	Description = "Falls back to a common orb if this one runs out (never Supreme/Commemorative)",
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
local gySection = gyTab:AddSection("Auto Gyomei (Hashira trial)")
gySection:AddToggle("AutoGyomei", {
	Title = "Auto Gyomei",
	Description = "Starts the Stone Pillar trial, fights with your Animon and the chosen move, repeats",
	Default = Saved.AutoGyomei,
}):OnChanged(function(value)
	Config.AutoGyomei = value
	saveConfig()
end)
gySection:AddDropdown("GyomeiSlot", {
	Title = "Team slot to send",
	Description = "Position of the Animon in your team (1 to 6)",
	Values = { "1", "2", "3", "4", "5", "6" },
	Default = tostring(Saved.GyomeiSlot or 2),
}):OnChanged(function(value)
	Config.GyomeiSlot = tonumber(value) or 2
	saveConfig()
end)
gySection:AddDropdown("GyomeiMove", {
	Title = "Move",
	Description = "Move used every turn (1-2 top row, 3-4 bottom row). Hollow Purple = 2",
	Values = { "1", "2", "3", "4" },
	Default = tostring(Saved.GyomeiMove or 2),
}):OnChanged(function(value)
	Config.GyomeiMove = tonumber(value) or 2
	saveConfig()
end)
gySection:AddToggle("GyomeiMenus", {
	Title = "Start through the menus",
	Description = "Off (recommended): starts with the game's own server call. On: talks to Goto and goes through PROVAS > Gyomei > SIM",
	Default = Saved.GyomeiMenus,
}):OnChanged(function(value)
	Config.GyomeiMenus = value
	gy.menus = false
	gy.fails = 0
	saveConfig()
end)
liveParagraph(gySection:AddParagraph({ Title = "Gyomei", Content = "-" }), function()
	return ("%s\nTrials: %d • Merit: +%d%s"):format(gy.status, gy.runs, gy.merit, gy.bp and (" • BP: " .. fmt(gy.bp)) or "")
end, 1)

-- Performance -------------------------------------------------------------------------
local perfTab = Window:AddTab({ Title = "Performance", Icon = "gauge" })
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

-- Webhook -----------------------------------------------------------------------------
local hookTab = Window:AddTab({ Title = "Webhook", Icon = "bell" })
local hookSection = hookTab:AddSection("Discord")
hookSection:AddToggle("WebhookEnabled", { Title = "Send reports", Default = Config.WebhookEnabled }):OnChanged(function(value)
	Config.WebhookEnabled = value
	saveConfig()
end)
hookSection:AddSlider("WebhookInterval", {
	Title = "Report every (minutes)",
	Min = 5,
	Max = 180,
	Default = Config.WebhookInterval,
	Rounding = 0,
}):OnChanged(function(value)
	Config.WebhookInterval = math.floor(value)
	saveConfig()
end)
hookSection:AddToggle("WebhookAlerts", {
	Title = "Alerts",
	Description = "Stuck walking, disconnects and Alphas beaten or caught",
	Default = Config.WebhookAlerts,
}):OnChanged(function(value)
	Config.WebhookAlerts = value
	saveConfig()
end)
local hookStatus = hookSection:AddParagraph({ Title = "Webhook", Content = lastWebhook })
hookSection:AddButton({
	Title = "Send report now",
	Callback = function()
		task.spawn(sendWebhook, "📋 Manual report", 9206006)
	end,
})
hookTab:AddSection("About"):AddParagraph({ Title = "Slow Hub " .. VERSION, Content = CHANGES })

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
			show(hookStatus, nil, lastWebhook)
		end)
		if Fluent.Unloaded and alive then
			task.spawn(function()
				if genv.SlowHubAnimemonStop then
					genv.SlowHubAnimemonStop()
				end
			end)
		end
		task.wait(3)
	end
end)

---------------------------------------------------------------- shutdown
local function stop()
	if not alive then
		return
	end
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
		Fluent:Destroy()
	end)
end
genv.SlowHubAnimemonStop = stop

-- Slow Hub | Animemon  -  by onetime.999
-- Auto steps (daycare) with anti-AFK, Discord reports and low graphics.

if getgenv and getgenv().SlowHubAnimemonStop then
	pcall(getgenv().SlowHubAnimemonStop)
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

local VERSION = "v2.9"
local LocalPlayer = Players.LocalPlayer
local GameFolder = ReplicatedStorage:WaitForChild("AventuraAnime")

local WEBHOOK_URL = (getgenv and getgenv().AnimemonWebhook) or ""
local FLUENT_URL = "https://raw.githubusercontent.com/oneTime999/PcdFnlBossUI/main/main.lua"
local CONFIG_FILE = "SlowHub_Animemon.json"
local SCRIPT_URL = "https://raw.githubusercontent.com/oneTime999/Animemon/main/SlowHub.lua"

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
	GyomeiWarp = false,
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
		waited += task.wait(0.1)
	end
	return result
end

local GameData = safeRequire(GameFolder:WaitForChild("Data")) or {}
local Species = GameData.Species or {}

local State
pcall(function()
	local chapter = safeRequire(GameFolder.Client.Capitulo1)
	local getUpvalues = (debug and debug.getupvalues) or getupvalues
	for _, value in pairs(getUpvalues(chapter.A3.crecheStep)) do
		if typeof(value) == "table" and typeof(rawget(value, "flags")) == "table" then
			State = value
		end
	end
end)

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
		projected += 1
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

local function press(key, down)
	pcall(function()
		VirtualInputManager:SendKeyEvent(down, key, false, game)
	end)
end

local function releaseAll()
	for _, key in ipairs({ Enum.KeyCode.A, Enum.KeyCode.D, Enum.KeyCode.W, Enum.KeyCode.S }) do
		press(key, false)
	end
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

task.spawn(function()
	local side = true
	while alive do
		if Config.AutoWalk and not Config.AutoAlpha and os.clock() >= pauseUntil and not (State and State.inBattle) then
			local a, b = keys()
			local key = side and a or b
			press(key, true)
			local held, target = 0, Config.HoldTime * (0.9 + math.random() * 0.2)
			while held < target and alive and Config.AutoWalk and os.clock() >= pauseUntil and not (State and State.inBattle) do
				held += task.wait(0.05)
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
	antiAfkCount += 1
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

---------------------------------------------------------------- webhook
local httpRequest = (syn and syn.request) or (http and http.request) or http_request or request
local lastWebhook = "Waiting"

local function progressBar(fraction)
	local filled = math.floor(math.clamp(fraction, 0, 1) * 12 + 0.5)
	return string.rep("▰", filled) .. string.rep("▱", 12 - filled)
end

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
	fields[#fields + 1] = {
		name = "Session",
		inline = false,
		value = ("⏱ **%s** walking • 👣 **%s** steps • ⚡ **%.1f**/s (~%s/h)\n%s • anti-AFK triggered %dx"):format(
			duration(walkTime()), fmt(sessionSteps), stepsPerSecond, fmt(stepsPerSecond * 3600),
			Config.AutoWalk and "🟢 walking" or "🔴 stopped", antiAfkCount),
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
				footer = { text = LocalPlayer.Name .. " • next report in " .. Config.WebhookInterval .. " min" },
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
		sendWebhook("🌸 Hub started", 3066993)
	end
	while alive do
		local elapsed = 0
		while alive and elapsed < Config.WebhookInterval * 60 do
			elapsed += task.wait(1)
		end
		if alive and Config.WebhookEnabled then
			sendWebhook("📊 " .. Config.WebhookInterval .. " min report", 9206006)
		end
	end
end)


---------------------------------------------------------------- auto battle
-- Answers the battle menu by itself: attacks, or throws an orb when the wild Animon
-- matches one of the catch rules (holding the Training Weights, shiny, alpha...).
local ORBS = { "orbe", "orbe_ninja", "orbe_haki", "orbe_glicinia", "orbe_comemorativa", "orbe_suprema" }
local CATCH_RULES = { "pesos_treino", "any item", "shiny", "alpha", "garou" }
local battleStats = { won = 0, caught = 0, threw = false, lastFoe = "" }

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

local function pickMove(mon, battle)
	local blocked = (battle and battle.blocked) or {}
	local moves = (mon and mon.moves) or {}
	local wanted = tonumber(Config.MoveSlot)
	if wanted and moves[wanted] and (moves[wanted].pp or 0) > 0 and not blocked[wanted] then
		return wanted
	end
	for slot = 1, 4 do
		if moves[slot] and (moves[slot].pp or 0) > 0 and not blocked[slot] then
			return slot
		end
	end
end

local function inBattle()
	return State and State.inBattle and true or false
end

-- skip battle text: tap the dialog area quickly while a battle is running
task.spawn(function()
	while alive do
		if (Config.AutoBattle or Config.AutoAlpha) and inBattle() then
			local cam = workspace.CurrentCamera
			local size = cam and cam.ViewportSize or Vector2.new(800, 600)
			local x, y = size.X * 0.5, size.Y * 0.82
			pcall(function()
				VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 0)
				VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 0)
			end)
			task.wait(0.12)
		else
			task.wait(0.5)
		end
	end
end)

local alphaBattle, alphaDone = false, nil
local BattleUI = safeRequire(GameFolder.Client:FindFirstChild("BattleUI"))
local originalChoose, originalFinish
if type(BattleUI) == "table" then
	-- keep the game's own functions, so running the hub again never stacks wrappers
	BattleUI.__slowHubOriginal = BattleUI.__slowHubOriginal
		or { ChooseAction = BattleUI.ChooseAction, Finish = BattleUI.Finish }
	originalChoose = BattleUI.__slowHubOriginal.ChooseAction
	originalFinish = BattleUI.__slowHubOriginal.Finish
	BattleUI.ChooseAction = function(self, mon, bag, battle, ...)
		if alive and Config.AutoAlpha and battle and battle.wild then
			local foe = foeOf(battle)
			if foe and foe.alpha then
				alphaBattle = true
			elseif Config.AlphaFleeOthers and not shouldCatch(foe) then
				return { kind = "run" }
			end
		end
		if alive and (Config.AutoBattle or Config.AutoAlpha) and battle and battle.wild then
			local foe = foeOf(battle)
			if shouldFlee(foe) and not shouldCatch(foe) then
				battleStats.fled = (battleStats.fled or 0) + 1
				return { kind = "run" }
			elseif shouldCatch(foe) then
				local orb = pickOrb(bag)
				if orb then
					battleStats.threw = true
					battleStats.lastFoe = tostring(foe.species) .. (foe.held and (" holding " .. tostring(foe.held)) or "")
					return { kind = "item", item = orb }
				end
			else
				local slot = pickMove(mon, battle)
				if slot then
					return { kind = "fight", slot = slot }
				end
			end
		end
		return originalChoose(self, mon, bag, battle, ...)
	end
	BattleUI.Finish = function(self, result, ...)
		if alphaBattle then
			alphaBattle = false
			alphaDone = result
		end
		if alive and Config.AutoBattle then
			if result == "win" then
				battleStats.won += 1
			elseif result == "caught" then
				battleStats.caught += 1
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
-- Vai até o mato de cada Alpha, anda só dentro dele (se sair, volta), luta quando o Alpha aparece
-- e, quando a luta acaba, passa pro próximo mato. Anda só nas casas onde o jogo sorteia encontro (zona A).
local ALPHA_SPOTS = {
	{ id = "rocklee", map = "route01", lv = 6, x1 = 5, y1 = 25, x2 = 13, y2 = 28, cx = 9, cy = 26 },
	{ id = "nezuko", map = "route03", lv = 7, x1 = 19, y1 = 9, x2 = 27, y2 = 12, cx = 23, cy = 10 },
	{ id = "koby", map = "route02", lv = 8, x1 = 10, y1 = 18, x2 = 12, y2 = 22, cx = 11, cy = 20 },
	{ id = "gaara", map = "route05", lv = 14, x1 = 8, y1 = 15, x2 = 16, y2 = 16, cx = 12, cy = 16 },
	{ id = "kisame", map = "sab_mangue", lv = 20, x1 = 10, y1 = 13, x2 = 18, y2 = 19, cx = 14, cy = 16 },
	{ id = "kiba", map = "mata_sul", lv = 32, x1 = 28, y1 = 33, x2 = 36, y2 = 41, cx = 32, cy = 37 },
	{ id = "bakugo", map = "hosu", lv = 33, x1 = 32, y1 = 14, x2 = 40, y2 = 16, cx = 36, cy = 15 },
	{ id = "greed", map = "gruta_b1f", lv = 34, x1 = 10, y1 = 8, x2 = 18, y2 = 16, cx = 14, cy = 12 },
	{ id = "hanami", map = "bosque_bruxas", lv = 36, x1 = 18, y1 = 6, x2 = 23, y2 = 7, cx = 20, cy = 7 },
	{ id = "levi", map = "route09", lv = 45, x1 = 3, y1 = 28, x2 = 6, y2 = 30, cx = 4, cy = 29 },
	{ id = "chad", map = "karakura", lv = 53, x1 = 40, y1 = 13, x2 = 44, y2 = 16, cx = 42, cy = 15 },
	{ id = "kanao", map = "rukongai", lv = 56, x1 = 4, y1 = 29, x2 = 12, y2 = 35, cx = 8, cy = 32 },
	{ id = "reiner", map = "hm_dunas", lv = 61, x1 = 47, y1 = 9, x2 = 51, y2 = 12, cx = 49, cy = 10 },
	{ id = "grimmjow", map = "menos_2", lv = 63, x1 = 29, y1 = 22, x2 = 37, y2 = 30, cx = 33, cy = 25 },
	{ id = "broly", map = "menos_fundo", lv = 90, x1 = 15, y1 = 6, x2 = 18, y2 = 12, cx = 17, cy = 9 },
	{ id = "garp", map = "pz_trilha", lv = 82, x1 = 13, y1 = 31, x2 = 19, y2 = 35, cx = 16, cy = 33 },
}
local Overworld = safeRequire(GameFolder.Client:FindFirstChild("Overworld", true))
local Agenda = safeRequire(GameFolder:FindFirstChild("AlphaEnxameAgenda")) or {}
local alphaStatus = "Off"
local SEMPRE = { garp = true } -- Alphas que o jogo não põe na agenda de horário

local function janelaAberta()
	local horas = Agenda.HORAS_UTC or { 15, 23 }
	local dur = tonumber(Agenda.DURACAO) or 3600
	local now = os.time()
	local h = tonumber(os.date("!%H", now)) * 3600 + tonumber(os.date("!%M", now)) * 60
	for _, hh in pairs(horas) do
		local ini = tonumber(hh) * 3600
		if h >= ini and h < ini + dur then return true end
	end
	return false
end

local function warpTo(spot)
	if not (Overworld and Overworld.warp) then return false end
	return pcall(Overworld.warp, spot.map, spot.cx, spot.cy, "down")
end

local function noMato(spot)
	local loc = State and State.location
	if not loc or loc.map ~= spot.map then return false end
	return loc.x >= spot.x1 - 1 and loc.x <= spot.x2 + 1 and loc.y >= spot.y1 - 1 and loc.y <= spot.y2 + 1
end

local function passo(spot)
	local loc = State and State.location
	if not loc then return end
	local tx, ty = math.random(spot.x1, spot.x2), math.random(spot.y1, spot.y2)
	local t0 = os.clock()
	while alive and Config.AutoAlpha and not inBattle() and os.clock() - t0 < 2.5 do
		loc = State.location
		local dx, dy = tx - loc.x, ty - loc.y
		if dx == 0 and dy == 0 then break end
		local key
		if math.abs(dx) >= math.abs(dy) then
			key = dx > 0 and Enum.KeyCode.D or Enum.KeyCode.A
		else
			key = dy > 0 and Enum.KeyCode.S or Enum.KeyCode.W
		end
		press(key, true)
		task.wait(Config.HoldTime or 0.1)
		press(key, false)
		task.wait(0.03)
		if not noMato(spot) then break end
	end
end

local function alvos()
	local list = {}
	for _, s in ipairs(ALPHA_SPOTS) do
		if (Config.AlphaTargets or {})[s.id] then list[#list + 1] = s end
	end
	return list
end

task.spawn(function()
	local idx, cooldown = 0, {}
	while alive do
		if not Config.AutoAlpha then
			alphaStatus = "Off"
			task.wait(1)
		else
			local list = alvos()
			if #list == 0 then
				alphaStatus = "Pick at least one Alpha"
				task.wait(5)
			else
				idx = idx % #list + 1
				local spot = list[idx]
				if (cooldown[spot.id] or 0) > os.time() then
					task.wait(0.5)
				else
					while inBattle() and alive do task.wait(0.5) end
					warpTo(spot)
					task.wait(1)
					alphaDone = nil
					local fim = os.clock() + (tonumber(Config.AlphaWaitMin) or 5) * 60
					while alive and Config.AutoAlpha and os.clock() < fim and not alphaDone do
						if inBattle() then
							alphaStatus = ("Battling at %s"):format(spot.id)
							task.wait(0.5)
						elseif not noMato(spot) then
							alphaStatus = "Back to the grass: " .. spot.id
							warpTo(spot)
							task.wait(1)
						else
							alphaStatus = ("Hunting %s (%s) • %ds left"):format(spot.id, spot.map, math.floor(fim - os.clock()))
							passo(spot)
						end
					end
					if alphaDone then
						-- respawn do jogo: 3 min se derrotado/fugiu, 8 min se capturado
						cooldown[spot.id] = os.time() + (alphaDone == "caught" and 480 or 180)
						alphaDone = nil
					end
					releaseAll()
				end
			end
		end
	end
end)


---------------------------------------------------------------- auto gyomei
-- Prova do Gyomei em loop: fala com o Goto, PROVAS > Gyomei > Jogar > SIM, escolhe o Animon
-- da posição escolhida do time, aperta LUTAR e o golpe escolhido, fecha o prêmio e repete.
-- Aperta os botões da própria tela (não manda nada direto pro servidor).
local gyStatus, gyRuns, gyBP = "Off", 0, nil
local raidOn = false
local gyReset = false
local gyEnd = 0
local gyWarps = 0
pcall(function()
	local RB = safeRequire(GameFolder.Client:FindFirstChild("RaidBattle"))
	if type(RB) ~= "table" then return end
	RB.__slowHubOriginal = RB.__slowHubOriginal or { run = RB.run, onEvent = RB.onEvent }
	local oRun, oEv = RB.__slowHubOriginal.run, RB.__slowHubOriginal.onEvent
	RB.run = function(...)
		raidOn = true
		local r = table.pack(pcall(oRun, ...))
		raidOn = false
		if not r[1] then error(r[2], 0) end
		return table.unpack(r, 2, r.n)
	end
	RB.onEvent = function(ev, ...)
		pcall(function()
			if type(ev) == "table" and ev.t == "reward" and ev.raid == "ht_gyomei" then
				gyRuns += 1
				gyReset = true
				gyEnd = os.clock()
				if ev.treino and ev.treino.p then gyBP = ev.treino.p end
			end
		end)
		return oEv(ev, ...)
	end
end)

local function canvas()
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	local aa = pg and pg:FindFirstChild("AventuraAnime")
	return aa and aa:FindFirstChild("Canvas")
end
local function vis(o)
	local x = o
	while x and not x:IsA("PlayerGui") do
		if x:IsA("GuiObject") and not x.Visible then return false end
		if x:IsA("LayerCollector") and not x.Enabled then return false end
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
local function click(b)
	if not b then return false end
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
		-- se o botão continuar na tela, o sinal não bastou: clique de verdade
		task.delay(0.35, function()
			if b.Parent and vis(b) then realClick(b) end
		end)
	end
	return true
end
-- botões visíveis com o nome pedido dentro de "pai", em ordem de leitura (linha, depois coluna)
local function botoes(pai, nome, minW)
	local out = {}
	if not pai then return out end
	for _, o in ipairs(pai:GetDescendants()) do
		if o:IsA("GuiButton") and o.Name == nome and vis(o) and o.AbsoluteSize.X >= (minW or 0) then out[#out + 1] = o end
	end
	table.sort(out, function(a, b)
		if math.abs(a.AbsolutePosition.Y - b.AbsolutePosition.Y) > 8 then return a.AbsolutePosition.Y < b.AbsolutePosition.Y end
		return a.AbsolutePosition.X < b.AbsolutePosition.X
	end)
	return out
end
local function painel(nome)
	local c = canvas()
	local dlg = c and c:FindFirstChild("Dialog")
	local p = dlg and dlg:FindFirstChild(nome)
	return (p and vis(p)) and p or nil
end

-- Golpe pelo remote: quando o jogo manda a jogada da raid pro servidor, troca o golpe pelo escolhido
-- (Roxo = 2). O resto da mensagem é o do próprio jogo. Assim qualquer golpe apertado vira o Roxo.
pcall(function()
	if not hookmetamethod or getgenv().__slowHubRaidHook then return end
	getgenv().__slowHubRaidHook = true -- o gancho fica um só; o golpe vem de getgenv().__slowHubGyMove (atualizado pelo hub ativo)
	local old
	old = hookmetamethod(game, "__namecall", function(self, ...)
		local mv = getgenv().__slowHubGyMove
		if mv and getnamecallmethod() == "InvokeServer" and typeof(self) == "Instance" and self.Name == "AA_Raid" then
			local args = { ... }
			if args[1] == "act" and type(args[4]) == "table" and args[4].kind == "fight" then
				args[4].slot = mv
				return old(self, table.unpack(args))
			end
		end
		return old(self, ...)
	end)
end)

-- Toques: só quando tem fala, LUTAR ou golpes na tela. Falas: toque no alto; LUTAR e golpe: no próprio botão.
task.spawn(function()
	while alive do
		if Config.AutoGyomei and not (painel("Escolha") or painel("ALUGUELUZUI") or painel("RaidPremio")
			or painel("ProvasTreino") or painel("TREINOHASHIRA")) then
			local alvo
			local g = painel("Golpes")
			local a = painel("Acoes")
			if g then
				alvo = botoes(g, "Botao", 100)[tonumber(Config.GyomeiMove) or 2] or botoes(g, "Botao", 100)[1]
			elseif a then
				alvo = botoes(a, "Botao")[1]
			end
			if alvo then
				click(alvo)
				task.wait(0.35)
			elseif painel("Dialogo") then
				local cam = workspace.CurrentCamera
				local size = cam and cam.ViewportSize or Vector2.new(800, 600)
				pcall(function()
					VirtualInputManager:SendMouseButtonEvent(size.X * 0.5, size.Y * 0.25, 0, true, game, 0)
					VirtualInputManager:SendMouseButtonEvent(size.X * 0.5, size.Y * 0.25, 0, false, game, 0)
				end)
				task.wait(0.15)
			else
				task.wait(0.2)
			end
		else
			task.wait(0.25)
		end
	end
end)

task.spawn(function()
	while alive do
		getgenv().__slowHubGyMove = Config.AutoGyomei and (tonumber(Config.GyomeiMove) or 2) or nil
		task.wait(0.5)
	end
	getgenv().__slowHubGyMove = nil
end)

task.spawn(function()
	local lastAct = 0
	local lastStatus
	while alive do
		if gyStatus ~= lastStatus then lastStatus = gyStatus; print("[SlowHub Gyomei] " .. gyStatus) end
		if not Config.AutoGyomei then
			gyStatus = "Off"
			task.wait(1)
		else
			local c = canvas()
			local acted = true
			local p
			if painel("RaidPremio") then
				gyStatus = "Prize"
				click(botoes(painel("RaidPremio"), "Botao")[1])
				gyReset = true
				gyEnd = os.clock()
			elseif painel("Golpes") or painel("Acoes") then
				gyStatus = "Fighting (move " .. tostring(Config.GyomeiMove) .. ")"
				acted = false
			elseif painel("ALUGUELUZUI") then
				p = painel("ALUGUELUZUI")
				local pk = p:FindFirstChild("Aluguel" .. tostring(Config.GyomeiSlot), true)
				gyStatus = "Picking team slot " .. tostring(Config.GyomeiSlot)
				click(pk)
				task.wait(1)
			elseif painel("Escolha") then
				click(botoes(painel("Escolha"), "Botao")[1]) -- SIM
			elseif painel("ProvasTreino") then
				p = painel("ProvasTreino")
				local j = p:FindFirstChild("Prova_gyomei", true)
				j = j and j:FindFirstChild("Jogar")
				gyStatus = "Starting Gyomei"
				click(j)
			elseif painel("TREINOHASHIRA") then
				click(botoes(painel("TREINOHASHIRA"), "Botao")[1]) -- PROVAS
			elseif painel("Dialogo") then
				acted = false -- o toque rápido acima cuida das falas
			elseif (raidOn and not (gyReset and os.clock() - gyEnd > 6)) or inBattle() then
				acted = false
			else
				acted = false
				-- fora da raid: ir até o Goto e falar com ele
				if os.clock() - lastAct > 3 then
					local loc = State and State.location
					local longe = not loc or loc.map ~= "hashira_campo" or math.abs(loc.x - 56) + math.abs(loc.y - 21) > 0
					if (gyReset or Config.GyomeiWarp) and longe and gyWarps < 2 then
						gyWarps += 1
						gyStatus = "Going to Goto"
						pcall(function()
							local OW = safeRequire(GameFolder.Client:FindFirstChild("Overworld", true))
							OW.warp("hashira_campo", 56, 21, "up")
						end)
						task.wait(1.5)
					else
						gyReset = false
						gyWarps = 0
						-- vira pro Goto (ele fica logo acima): um toque curto pra cima só gira o boneco
						press(Enum.KeyCode.W, true); task.wait(0.06); press(Enum.KeyCode.W, false)
						task.wait(0.3)
						gyStatus = "Talking to Goto"
						local acao = c and c:FindFirstChild("Acao", true)
						if acao and acao:IsA("GuiButton") and vis(acao) then
							local p = acao.AbsolutePosition + acao.AbsoluteSize / 2 + GuiService:GetGuiInset()
							pcall(function()
								VirtualInputManager:SendMouseButtonEvent(p.X, p.Y, 0, true, game, 0)
								VirtualInputManager:SendMouseButtonEvent(p.X, p.Y, 0, false, game, 0)
							end)
						else
							gyStatus = "Talk button not visible (stand next to Goto)"
						end
					end
					lastAct = os.clock()
					task.wait(1)
				end
			end
			task.wait(acted and 0.25 or 0.4)
		end
	end
end)

---------------------------------------------------------------- auto reconnect
local reconnecting = false
local function queueSelf()
	local queue = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
	if not queue then
		return
	end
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
			i += 1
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

-- Auto Steps
local stepsTab = Window:AddTab({ Title = "Auto Steps", Icon = "activity" })
local walkSection = stepsTab:AddSection("Daycare Walk")
walkSection:AddToggle("AutoWalk", { Title = "Auto Walk", Default = false }):OnChanged(function(value)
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
walkSection:AddToggle("AutoReconnect", {
	Title = "Auto Reconnect",
	Description = "Rejoins after a disconnect and loads the hub again with your options",
	Default = Saved.AutoReconnect,
}):OnChanged(function(value)
	Config.AutoReconnect = value
	saveConfig()
end)
local battleSection = stepsTab:AddSection("Auto Battle (EV farm)")
battleSection:AddToggle("AutoBattle", {
	Title = "Auto Battle",
	Description = "Attacks wild Animon by itself; throws an orb when a catch rule matches",
	Default = Saved.AutoBattle,
}):OnChanged(function(value)
	Config.AutoBattle = value
	saveConfig()
end)
battleSection:AddDropdown("MoveSlot", {
	Title = "Move",
	Description = "Auto = first move with PP",
	Values = { "Auto", "1", "2", "3", "4" },
	Default = tostring(Saved.MoveSlot),
}):OnChanged(function(value)
	Config.MoveSlot = value
	saveConfig()
end)
battleSection:AddDropdown("Orb", {
	Title = "Orb",
	Description = "Falls back to any orb you have if this one runs out",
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
	Default = (function()
		local list = {}
		for key, on in pairs(Saved.CatchIf or {}) do
			if on then
				list[#list + 1] = key
			end
		end
		return list
	end)(),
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
task.spawn(function()
	local lastText
	while alive do
		local text = ("%d/%d/%d/%s"):format(battleStats.won, battleStats.caught, battleStats.fled or 0, battleStats.lastFoe)
		if text ~= lastText then
			lastText = text
			pcall(function()
				battleInfo:SetDesc(("Won: %d • Caught: %d • Fled: %d%s"):format(battleStats.won, battleStats.caught, battleStats.fled or 0,
				battleStats.lastFoe ~= "" and ("\nLast catch target: " .. battleStats.lastFoe) or ""))
			end)
		end
		task.wait(3)
	end
end)

local alphaSection = stepsTab:AddSection("Auto Alpha")
alphaSection:AddToggle("AutoAlpha", {
	Title = "Auto Alpha",
	Description = "Warps to each picked Alpha's grass, walks only inside it, fights the Alpha, then goes to the next one",
	Default = Saved.AutoAlpha,
}):OnChanged(function(value)
	Config.AutoAlpha = value
	if not value then releaseAll() end
	saveConfig()
end)
alphaSection:AddDropdown("AlphaTargets", {
	Title = "Alphas",
	Values = (function()
		local v = {}
		for _, s in ipairs(ALPHA_SPOTS) do v[#v + 1] = s.id end
		return v
	end)(),
	Multi = true,
	Default = (function()
		local list = {}
		for key, on in pairs(Saved.AlphaTargets or {}) do
			if on then list[#list + 1] = key end
		end
		return list
	end)(),
}):OnChanged(function(value)
	if not loading then Config.AlphaTargets = value end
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
	Default = Saved.AlphaWaitMin or 5, Min = 1, Max = 30, Rounding = 0,
}):OnChanged(function(value)
	Config.AlphaWaitMin = value
	saveConfig()
end)
local alphaInfo = alphaSection:AddParagraph({ Title = "Alpha", Content = "-" })
task.spawn(function()
	local last
	while alive do
		if alphaStatus ~= last then
			last = alphaStatus
			pcall(function() alphaInfo:SetDesc(alphaStatus) end)
		end
		task.wait(1)
	end
end)

local gySection = stepsTab:AddSection("Auto Gyomei (Hashira trial)")
gySection:AddToggle("AutoGyomei", {
	Title = "Auto Gyomei",
	Description = "Talks to Goto, starts the Gyomei trial, picks your Animon, uses the chosen move, repeats",
	Default = Saved.AutoGyomei,
}):OnChanged(function(value)
	Config.AutoGyomei = value
	saveConfig()
end)
gySection:AddDropdown("GyomeiSlot", {
	Title = "Team slot to send",
	Description = "Position in your team (Gojo = 2 in your team)",
	Values = { "1", "2", "3", "4", "5", "6" },
	Default = tostring(Saved.GyomeiSlot or 2),
}):OnChanged(function(value)
	Config.GyomeiSlot = tonumber(value) or 2
	saveConfig()
end)
gySection:AddDropdown("GyomeiMove", {
	Title = "Move",
	Description = "Move button to press every turn (Hollow Purple = 2)",
	Values = { "1", "2", "3", "4" },
	Default = tostring(Saved.GyomeiMove or 2),
}):OnChanged(function(value)
	Config.GyomeiMove = tonumber(value) or 2
	saveConfig()
end)
gySection:AddToggle("GyomeiWarp", {
	Title = "Teleport to Goto",
	Description = "Off = talks to Goto from where you stand (stand facing him once). On = warps next to him first",
	Default = Saved.GyomeiWarp,
}):OnChanged(function(value)
	Config.GyomeiWarp = value
	saveConfig()
end)
local gyInfo = gySection:AddParagraph({ Title = "Gyomei", Content = "-" })
task.spawn(function()
	local last
	while alive do
		local t = ("%s • Trials: %d%s"):format(gyStatus, gyRuns, gyBP and (" • BP: " .. tostring(gyBP)) or "")
		if t ~= last then
			last = t
			pcall(function() gyInfo:SetDesc(t) end)
		end
		task.wait(1)
	end
end)

walkSection:AddToggle("AntiAfk", { Title = "Anti-AFK", Default = Config.AntiAfk }):OnChanged(function(value)
	Config.AntiAfk = value
	saveConfig()
end)
local statusParagraph = stepsTab:AddSection("Status"):AddParagraph({ Title = "Stopped", Content = "-" })
local monParagraphs = {}
local daycareSection = stepsTab:AddSection("Daycare")
for i = 1, 2 do
	monParagraphs[i] = daycareSection:AddParagraph({ Title = "Empty slot", Content = "-" })
end

-- Performance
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

-- Webhook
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
	Description = "Stuck walking and disconnects",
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
saveConfig()
queueSelf()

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
			sessionSteps += total - lastTotal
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

		if Config.AutoWalk and #mons > 0 and not (State and State.inBattle) then
			if moved then
				idleSeconds, attempts, alerted = 0, 0, false
			else
				idleSeconds += 3
				if idleSeconds >= 10 then
					idleSeconds = 0
					attempts += 1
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
								"No steps for over 30 s. Probably in a battle, stuck on a wall or in a menu.")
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
				title = "⚠ Daycare data not found"
			elseif #mons == 0 then
				title = "No Animon in the daycare"
			elseif Config.AutoWalk and os.clock() < pauseUntil then
				title = "⏸ Paused: no steps (battle or wall?)"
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
			task.spawn(function() if getgenv and getgenv().SlowHubAnimemonStop then getgenv().SlowHubAnimemonStop() end end)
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
	setWalking(false)
	releaseAll()
	setNoTextures(false)
	setLowGraphics(false)
	set3D(true)
	pcall(function()
		local RB = require(GameFolder.Client.RaidBattle)
		if RB.__slowHubOriginal then RB.run = RB.__slowHubOriginal.run; RB.onEvent = RB.__slowHubOriginal.onEvent end
	end)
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
if getgenv then
	getgenv().SlowHubAnimemonStop = stop
end

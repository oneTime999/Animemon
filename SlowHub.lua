-- Slow Hub | Animemon  -  by onetime.999
-- Auto steps (daycare) with anti-AFK, Discord reports, teleports and a no-textures mode.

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

local LocalPlayer = Players.LocalPlayer
local GameFolder = ReplicatedStorage:WaitForChild("AventuraAnime")

local WEBHOOK_URL = (getgenv and getgenv().AnimemonWebhook) or ""
local FLUENT_URL = "https://raw.githubusercontent.com/oneTime999/PcdFnlBossUI/main/main.lua"
local CONFIG_FILE = "SlowHub_Animemon.json"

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
	HoldTime = 1.5,
	AntiAfk = true,
	WebhookEnabled = true,
	WebhookInterval = 30,
	WebhookAlerts = true,
	NoTextures = false,
	NoTexturesOnStart = false,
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
local function saveConfig()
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
local Overworld = safeRequire(GameFolder.Client:FindFirstChild("Overworld", true))
local Overworld3D = safeRequire(GameFolder.Client:FindFirstChild("Overworld3D"))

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

---------------------------------------------------------------- teleport
local DESTINATIONS = {
	{ Group = "NPCs & Quests", List = {
		{ "Daycare - Granny Fuji", "r07_hospedaria", 6, 4, "up" },
		{ "Gym - Shinobu", "ginasio_borboleta", 7, 3, "up" },
		{ "Gym - Endeavor", "agencia_treino", 7, 2, "up" },
		{ "Gym - Byakuya", "torre_salao", 7, 6, "up" },
		{ "Jinbe (Fishman Dojo)", "dojo_gyojin", 11, 11, "up" },
		{ "Zabuza (Cat Warehouse quest)", "casa_zabuza", 3, 3, "left" },
		{ "DIO (The World quest)", "dio_hall", 8, 5, "up" },
		{ "Edison (Workshop quest)", "sala_crafting", 9, 4, "up" },
		{ "Temple guard (Undersea Temple)", "route02s", 2, 12, "left" },
		{ "Serpent's Hideout entrance", "esc_escada", 3, 8, "up" },
		{ "Submerged Springs entrance", "nas_entrada", 6, 8, "up" },
		{ "Tartarus gate", "route08", 5, 10, "up" },
		{ "Moon Brothers raid rift", "natagumo_caverna", 28, 2, "up" },
		{ "Fossil Cave", "natagumo_caverna", 9, 7, "down" },
		{ "Wild DIO spot (Route 10 C)", "route10", 27, 8, "down" },
		{ "Sabaody Shop", "shop_sabaody", 1, 5, "up" },
	} },
	{ Group = "Wild: Wisteria", List = {
		{ "Route 01", "route01", 9, 1, "down" },
		{ "Route 02 North", "route02n", 9, 1, "down" },
		{ "Route 02 South", "route02s", 10, 28, "up" },
		{ "Route 03", "route03", 3, 10, "right" },
		{ "Sacred Lake", "r02_lago", 26, 14, "left" },
		{ "Wisteria Forest", "route02", 37, 1, "down" },
		{ "Witches' Forest", "bosque_bruxas", 32, 16, "left" },
	} },
	{ Group = "Wild: Sabaody Archipelago", List = {
		{ "East Mangrove", "sab_mangue", 1, 16, "right" },
		{ "Route 05", "route05", 3, 4, "right" },
	} },
	{ Group = "Wild: Gyojin", List = {
		{ "Sea Forest", "mar_floresta", 38, 17, "left" },
		{ "Undersea Route", "undersea", 37, 1, "down" },
	} },
	{ Group = "Wild: Musutafu Outskirts", List = {
		{ "Dagoba Beach", "dagoba", 1, 2, "right" },
		{ "Route 06", "route06", 10, 1, "down" },
		{ "Route 07", "route07", 11, 46, "up" },
		{ "Route 08", "route08", 37, 37, "left" },
	} },
	{ Group = "Wild: Hosu", List = {
		{ "Hosu", "hosu", 45, 6, "down" },
		{ "Route 09", "route09", 20, 16, "down" },
	} },
	{ Group = "Wild: Land of Waves", List = {
		{ "Wave Coast", "costa_ondas", 17, 13, "down" },
		{ "Wave Road", "estrada_ondas", 22, 33, "left" },
	} },
	{ Group = "Wild: Kota's Cave", List = {
		{ "Kota's Cave", "gruta_1f", 19, 18, "up" },
		{ "Kota's Cave B1F", "gruta_b1f", 5, 3, "down" },
	} },
	{ Group = "Wild: Beast Forest", List = {
		{ "Beast Forest (Norte)", "mata_norte", 28, 1, "down" },
		{ "Beast Forest (Sul)", "mata_sul", 54, 14, "left" },
		{ "Beast Forest Lookout", "mata_mirante", 11, 14, "up" },
	} },
	{ Group = "Wild: Mt. Tsukimi", List = {
		{ "Lunar Crater", "tsukimi_cratera", 10, 13, "up" },
		{ "Route 04", "route04", 1, 9, "right" },
	} },
	{ Group = "Wild: U.S.J.", List = {
		{ "Fire Zone", "usj_incendio", 22, 19, "left" },
		{ "Flood Zone", "usj_inundacao", 21, 16, "up" },
		{ "Landslide Zone", "usj_deslizamento", 1, 9, "right" },
		{ "Mountain Zone", "usj_montanha", 1, 8, "right" },
		{ "Ruins Zone", "usj_ruinas", 1, 16, "up" },
		{ "Storm Zone", "usj_tempestade", 22, 16, "up" },
	} },
	{ Group = "Wild: Seireitei", List = {
		{ "Seireitei Sewers", "esgoto_seireitei", 16, 4, "down" },
		{ "Squad 4 Garden", "jardim_4div", 22, 1, "down" },
	} },
	{ Group = "Wild: Rukongai", List = {
		{ "Rukongai", "rukongai", 12, 16, "down" },
	} },
	{ Group = "Wild: Karakura Town", List = {
		{ "Karakura Town (Noite)", "karakura_noite", 40, 10, "down" },
		{ "Karakura Town (karakura)", "karakura", 13, 8, "down" },
		{ "Route 10", "route10", 46, 22, "left" },
	} },
	{ Group = "Wild: Hueco Mundo", List = {
		{ "Dune Sea", "hm_dunas", 54, 13, "left" },
		{ "Forest Depths", "menos_fundo", 13, 18, "down" },
		{ "Forest of Menos (1)", "menos_1", 34, 32, "up" },
		{ "Forest of Menos (2)", "menos_2", 21, 30, "down" },
		{ "Las Noches", "ln_ceu_falso", 26, 42, "up" },
		{ "Quartz Grove", "hm_quartzo", 38, 21, "left" },
		{ "White Desert", "deserto_branco", 9, 1, "down" },
		{ "Wind Canyon", "hm_canion", 15, 5, "right" },
	} },
	{ Group = "Wild: Other", List = {
		{ "Fake Karakura", "karakura_falsa", 36, 20, "down" },
	} },
	{ Group = "Towns & Places", List = {
		{ "Above the Dome", "ln_cupula", 13, 19, "up" },
		{ "Akari Hamlet", "akari", 5, 8, "down" },
		{ "Cairo Street", "dio_rua", 12, 7, "down" },
		{ "Coral Hill", "gyo_coral", 4, 9, "down" },
		{ "Fish-Man District (Distrito)", "gyo_distrito", 13, 24, "down" },
		{ "Fish-Man Island", "gyojin", 5, 8, "down" },
		{ "Gate of Las Noches", "hm_portao", 14, 6, "down" },
		{ "Great Bridge", "ponte_ondas", 1, 5, "right" },
		{ "Ground Beta", "gb", 21, 32, "left" },
		{ "Hashira Training Grounds", "hashira_treino", 44, 20, "left" },
		{ "Hueco Mundo", "hm_chegada", 11, 11, "up" },
		{ "Karakura Docks", "karakura_doca", 15, 1, "right" },
		{ "Konoha", "konoha", 34, 19, "left" },
		{ "Kota's Secret Base", "gruta_topo", 4, 6, "down" },
		{ "Lawless Area", "sab_semlei", 5, 11, "down" },
		{ "Monument Terrace", "monumento", 13, 14, "up" },
		{ "Mt. Natagumo", "natagumo", 18, 48, "up" },
		{ "Mt. Tsukimi 1F (1F)", "tsukimi_1f", 3, 23, "up" },
		{ "Mt. Tsukimi 1F (Sala)", "tsukimi_sala", 4, 6, "up" },
		{ "Mt. Tsukimi B1F", "tsukimi_b1f", 3, 4, "down" },
		{ "Mt. Tsukimi B2F", "tsukimi_b2f", 21, 2, "down" },
		{ "Musutafu", "musutafu", 35, 17, "down" },
		{ "Obstacle Race (Minas)", "cor_minas", 4, 54, "up" },
		{ "Obstacle Race (Queda)", "cor_queda", 22, 1, "down" },
		{ "Obstacle Race (Robos)", "cor_robos", 22, 1, "down" },
		{ "Repentance Bridge", "ponte_renji", 6, 28, "up" },
		{ "Route 11", "route11", 21, 20, "down" },
		{ "Ruins of Negal", "hm_negal", 15, 30, "up" },
		{ "Sabaody Archipelago", "sabaody", 39, 14, "down" },
		{ "Sabaody Park", "sab_parque", 11, 6, "down" },
		{ "Sabaody Shipyards", "sab_estaleiro", 8, 15, "down" },
		{ "Seireitei", "seireitei", 40, 45, "down" },
		{ "Sokyoku Hill (Subida)", "sokyoku_subida", 11, 1, "down" },
		{ "Sokyoku Hill (sokyoku)", "sokyoku", 15, 24, "up" },
		{ "Sunken Springs - Hidden Valley", "nas_vale", 9, 3, "down" },
		{ "Tower Courtyard", "torre_patio", 23, 8, "down" },
		{ "Tres Cifras", "ln_tres_cifras", 13, 12, "down" },
		{ "U.A. High School", "ua", 1, 26, "down" },
		{ "U.A. Stadium (Arena)", "estadio_arena", 1, 17, "up" },
		{ "U.A. Stadium (Fora)", "estadio_fora", 13, 14, "up" },
		{ "U.S.J.", "usj_fora", 11, 5, "down" },
		{ "U.S.J. Central Plaza", "usj_praca", 16, 13, "up" },
		{ "Vizard Training Ground", "vz_subsolo", 12, 2, "down" },
		{ "Wave Village", "vila_ondas", 7, 7, "down" },
		{ "Wild Cats' Lodge (Alojamento)", "mata_alojamento", 15, 20, "up" },
		{ "Wisteria Village", "glicinias", 15, 28, "up" },
		{ "rota1", "rota1", 10, 35, "up" },
		{ "vila", "vila", 12, 0, "down" },
	} },
	{ Group = "Buildings", List = {
		{ "Anchor Forge - Sabaody Shipyards", "sab_int_pedra", 3, 6, "up" },
		{ "Arcade - Musutafu", "musu_fliperama", 5, 8, "up" },
		{ "Ashido's Hut - Forest of Menos (2)", "hmn_cabana", 5, 7, "up" },
		{ "Auction House - Lawless Area", "sab_leilao", 9, 13, "up" },
		{ "Blade Corridor", "esc_laminas", 16, 4, "left" },
		{ "Bubble House - Sabaody Archipelago", "sab_int_rosa", 3, 6, "up" },
		{ "Bubble Sanctum (Abismo)", "bol_abismo", 9, 11, "up" },
		{ "Bubble Sanctum (Arena)", "bol_arena", 6, 9, "up" },
		{ "Bubble Sanctum (Atrio)", "bol_atrio", 2, 3, "down" },
		{ "Bubble Sanctum (Canal)", "bol_canal", 9, 10, "up" },
		{ "Bubble Sanctum (Coracao)", "bol_coracao", 7, 10, "up" },
		{ "Bubble Sanctum (Ouricos)", "bol_ouricos", 8, 11, "up" },
		{ "Bubble Sanctum (Vestibulo) - Sea Forest", "bol_vestibulo", 7, 9, "up" },
		{ "Butterfly Mansion Gym - Wisteria Village", "ginasio_borboleta", 7, 22, "up" },
		{ "Candy Factory - Coral Hill", "gyo_fabrica", 5, 8, "up" },
		{ "Cannon Cellar", "kukaku_porao", 1, 2, "down" },
		{ "Cartographer's House - Konoha", "k_cartografo", 3, 6, "up" },
		{ "Cave of Marks - Route 03", "gruta", 5, 7, "up" },
		{ "Center (Glicinias) - Wisteria Village", "center_glicinias", 6, 8, "up" },
		{ "Center (Gyojin) - Fish-Man Island", "center_gyojin", 6, 8, "up" },
		{ "Center (Hosu) - Hosu", "center_hosu", 6, 8, "up" },
		{ "Center (Konoha) - Konoha", "center_konoha", 6, 8, "up" },
		{ "Center (Musu) - Musutafu", "center_musu", 6, 8, "up" },
		{ "Center (Ondas) - Wave Village", "center_ondas", 6, 8, "up" },
		{ "Center (Sabaody) - Sabaody Archipelago", "center_sabaody", 6, 8, "up" },
		{ "Cirucci's Hall - Tres Cifras", "ln_arena_cirucci", 7, 12, "up" },
		{ "Class 1-A", "ua_1a", 6, 9, "up" },
		{ "Clinic - Lawless Area", "sab_int_lilas", 3, 6, "up" },
		{ "Crafting Room", "sala_crafting", 10, 5, "left" },
		{ "DIO's Mansion - Cairo Street", "dio_hall", 7, 10, "up" },
		{ "Dangai", "dangai", 5, 57, "up" },
		{ "Dark Room - Las Noches", "ln_escuro", 6, 9, "up" },
		{ "Development Studio - U.A. High School", "ua_oficina", 4, 6, "up" },
		{ "Dordoni's Arena - Tres Cifras", "ln_arena_dordoni", 7, 12, "up" },
		{ "Elder's House - Rukongai", "rk_casa_anciao", 4, 6, "up" },
		{ "Empty Tower - Las Noches", "ln_torre_vazia", 5, 8, "up" },
		{ "Endeavor Agency (Agencia) - Musutafu", "musu_agencia", 6, 2, "down" },
		{ "Endeavor Agency (Andar1)", "agencia_andar1", 7, 15, "up" },
		{ "Experiment Cells (Cela41)", "esc_cela41", 3, 5, "up" },
		{ "Experiment Cells (Celas)", "esc_celas", 14, 6, "left" },
		{ "Family House - Rukongai", "rk_casa_familia", 4, 6, "up" },
		{ "Fish-Man District (Dist Barraco) - Fish-Man District (Distrito)", "gyo_dist_barraco", 5, 8, "up" },
		{ "Fish-Man District (Dist Casa) - Fish-Man District (Distrito)", "gyo_dist_casa", 5, 8, "up" },
		{ "Fish-Man Karate Dojo (Coral)", "dojo_coral", 10, 11, "left" },
		{ "Fish-Man Karate Dojo (Gyojin) - Fish-Man Island", "dojo_gyojin", 1, 22, "right" },
		{ "Fisherman's House - Wave Village", "casa_ondas_a", 3, 6, "up" },
		{ "Flute Temple", "esc_templo", 1, 11, "right" },
		{ "Forbidden Library", "esc_biblioteca", 6, 9, "up" },
		{ "Forest Gatehouse North - Wisteria Forest", "gate_bosque_n", 5, 6, "up" },
		{ "Forest Gatehouse South - Route 02 South", "gate_bosque_s", 4, 2, "down" },
		{ "Fossil Cave", "natagumo_caverna", 28, 2, "down" },
		{ "Gantenbainne's Ring - Tres Cifras", "ln_arena_gantenbainne", 7, 12, "up" },
		{ "Garden of Bones", "esc_ossos", 4, 6, "up" },
		{ "Gato's Office", "arm_escritorio", 5, 7, "up" },
		{ "Gato's Vault", "arm_cofre", 5, 7, "up" },
		{ "Gato's Warehouse (Balancas)", "arm_balancas", 9, 3, "down" },
		{ "Gato's Warehouse (Barris)", "arm_barris", 6, 8, "up" },
		{ "Gato's Warehouse (Docas)", "arm_docas", 14, 3, "down" },
		{ "Gato's Warehouse (Escuro)", "arm_escuro", 2, 10, "up" },
		{ "Gato's Warehouse (Gato) - Wave Village", "armazem_gato", 6, 9, "up" },
		{ "Gato's Warehouse (Vigias)", "arm_vigias", 1, 7, "up" },
		{ "Gym Gamma - U.A. High School", "ua_gama", 8, 9, "up" },
		{ "Hokage Office - Konoha", "k_gabinete", 4, 7, "up" },
		{ "Hosu General Hospital - Hosu", "hosu_hospital", 6, 8, "up" },
		{ "House (Casa) - Musutafu", "musu_casa", 3, 6, "up" },
		{ "House (Sobrado) - Musutafu", "musu_sobrado", 6, 3, "down" },
		{ "House 2F", "musu_sobrado_2f", 7, 3, "down" },
		{ "Ichiraku Ramen - Konoha", "k_ichiraku", 3, 6, "up" },
		{ "Informant's House - Lawless Area", "sab_int_branca2", 3, 6, "up" },
		{ "Jirobo's Dome", "esc_cupula", 6, 12, "up" },
		{ "Kabuto's Laboratory", "esc_laboratorio", 1, 7, "right" },
		{ "Karakura High (Corredor)", "escola_corredor", 8, 7, "up" },
		{ "Karakura High (Hall) - Karakura Town (Noite)", "escola_hall", 13, 2, "down" },
		{ "Karakura Town (Asano) - Karakura Town (karakura)", "casa_asano", 3, 6, "up" },
		{ "Karakura Town (Casa Haru) - Karakura Town (karakura)", "k_casa_haru", 4, 6, "up" },
		{ "Karakura Town (Casa Hiro) - Karakura Town (karakura)", "k_casa_hiro", 3, 6, "up" },
		{ "Karakura Town (Casa Kenta) - Karakura Town (karakura)", "k_casa_kenta", 3, 6, "up" },
		{ "Karakura Town (Casa Kunieda) - Karakura Town (karakura)", "k_casa_kunieda", 4, 6, "up" },
		{ "Karakura Town (Casa Ogawa) - Karakura Town (karakura)", "k_casa_ogawa", 4, 6, "up" },
		{ "Karakura Town (Casa Ryohei) - Karakura Town (karakura)", "k_casa_ryohei", 4, 6, "up" },
		{ "Karakura Town (Casa Tanaka) - Karakura Town (karakura)", "k_casa_tanaka", 4, 6, "up" },
		{ "Karakura Town (Karakura) - Karakura Town (karakura) #1", "center_karakura", 5, 7, "up" },
		{ "Karakura Town (Karakura) - Karakura Town (karakura) #2", "shop_karakura", 4, 6, "up" },
		{ "Karakura Town (Orihime) - Karakura Town (karakura)", "apto_orihime", 3, 5, "up" },
		{ "Kiyashi Mall - Musutafu", "musu_kiyashi", 8, 11, "up" },
		{ "Konoha House - Konoha", "k_casa_n", 3, 6, "up" },
		{ "Kota's Hideout - Kota's Secret Base", "kota_cabana", 3, 4, "up" },
		{ "Kukaku's House - Rukongai", "casa_kukaku", 2, 6, "up" },
		{ "Kurosaki Clinic (Kurosaki 2F)", "cli_kurosaki_2f", 7, 3, "down" },
		{ "Kurosaki Clinic (Kurosaki) - Karakura Town (karakura)", "cli_kurosaki", 4, 6, "up" },
		{ "Leaf Arena - Konoha", "gym_konoha", 11, 20, "up" },
		{ "Link Center - Musutafu", "musu_link", 7, 10, "up" },
		{ "Manual Hero Agency - Hosu", "hosu_manual", 5, 7, "up" },
		{ "Mermaid Cafe - Coral Hill", "cafe_sereia", 5, 8, "up" },
		{ "Mountain Center - Route 04", "center_tsukimi", 6, 8, "up" },
		{ "Musutafu Station - Musutafu", "musu_estacao", 10, 13, "up" },
		{ "Ninja Academy - Konoha", "k_academia", 4, 7, "up" },
		{ "Old Angler's Cabin - Sunken Springs - Hidden Valley", "nas_casa_pescador", 3, 4, "up" },
		{ "Old Lady's House - Lawless Area", "sab_int_branca", 3, 6, "up" },
		{ "Old Prison - Fish-Man District (Distrito)", "gyo_prisao_int", 5, 8, "up" },
		{ "Petal Tower - Tower Courtyard", "center_torre", 5, 7, "up" },
		{ "Resin Collector's House - Sabaody Archipelago", "sab_int_creme", 3, 6, "up" },
		{ "Ritual Chamber", "esc_ritual", 7, 10, "up" },
		{ "Route 02 House - Route 02 South", "r02s_casa", 3, 6, "up" },
		{ "Ryugu Palace (2F)", "ryugu_2f", 4, 5, "down" },
		{ "Ryugu Palace (Cofre)", "ryugu_cofre", 5, 7, "up" },
		{ "Ryugu Palace (Oeste)", "ryugu_oeste", 11, 13, "right" },
		{ "Ryugu Palace (Trono)", "ryugu_trono", 11, 16, "up" },
		{ "Ryugu Palace (ryugu) - Fish-Man Island", "ryugu", 13, 4, "down" },
		{ "Serpent's Hideout (Duto)", "esc_duto", 2, 3, "down" },
		{ "Serpent's Hideout (Escada) - Monument Terrace", "esc_escada", 4, 3, "down" },
		{ "Serpent's Hideout (Velas)", "esc_velas", 12, 3, "left" },
		{ "Servants' Passage", "ryugu_tunel", 3, 4, "down" },
		{ "Shakky's Rip-off Café - Lawless Area", "bar_shakky", 4, 7, "up" },
		{ "Shell House (Int Amarela) - Coral Hill", "gyo_int_amarela", 5, 8, "up" },
		{ "Shell House (Int Azul) - Fish-Man Island", "gyo_int_azul", 5, 8, "up" },
		{ "Shell House (Int Coral) - Fish-Man Island", "gyo_int_coral", 4, 5, "down" },
		{ "Shell House (Int Laranja) - Fish-Man Island", "gyo_int_laranja", 5, 8, "up" },
		{ "Shell House (Int Lilas) - Fish-Man Island", "gyo_int_lilas", 5, 8, "up" },
		{ "Shell House (Int Verde) - Coral Hill", "gyo_int_verde", 5, 8, "up" },
		{ "Shipwright's Workshop - Sabaody Shipyards", "sab_int_oficina", 3, 6, "up" },
		{ "Shop (Glicinias) - Wisteria Village", "shop_glicinias", 4, 7, "up" },
		{ "Shop (Gyojin) - Fish-Man Island", "shop_gyojin", 4, 7, "up" },
		{ "Shop (Hosu) - Hosu", "shop_hosu", 4, 7, "up" },
		{ "Shop (Konoha) - Konoha", "shop_konoha", 4, 7, "up" },
		{ "Shop (Musu) - Musutafu", "shop_musu", 4, 7, "up" },
		{ "Shop (Ondas) - Wave Village", "shop_ondas", 4, 7, "up" },
		{ "Shop (Sabaody) - Sabaody Archipelago", "shop_sabaody", 4, 7, "up" },
		{ "Sluice Chamber", "esgoto_camara", 3, 5, "down" },
		{ "Snowfield Cabin - Route 09", "r09_cabana", 4, 6, "up" },
		{ "Souvenir Shop - Sabaody Park", "sab_int_parque", 3, 6, "up" },
		{ "Squad 11 Barracks - Seireitei", "ss_quartel1", 4, 6, "up" },
		{ "Squad 4 Barracks - Seireitei", "ss_quartel2", 4, 6, "up" },
		{ "Squad 4 Infirmary - Squad 4 Garden", "jd_enfermaria", 4, 6, "up" },
		{ "Squad 9 Barracks - Seireitei", "ss_quartel3", 4, 6, "up" },
		{ "Storeroom - Las Noches", "ln_deposito", 6, 9, "up" },
		{ "Sunken Springs (Funda A)", "nas_funda_a", 10, 1, "down" },
		{ "Sunken Springs (Funda B)", "nas_funda_b", 6, 9, "up" },
		{ "Sunken Springs (Terraco)", "nas_terraco", 7, 10, "up" },
		{ "Sunken Springs - Entrance - Beast Forest (Norte)", "nas_entrada", 6, 8, "up" },
		{ "Sunken Springs - Mural Grotto - Sunken Springs - Hidden Valley", "nas_gruta_lore", 4, 5, "up" },
		{ "Sunken Springs - Root Basin", "nas_raizes_b", 1, 9, "right" },
		{ "Sunken Springs - Root Hall", "nas_raizes_a", 14, 9, "left" },
		{ "Sunken Springs - Secret Grotto - Sunken Springs - Hidden Valley", "nas_secreta", 4, 5, "up" },
		{ "Sunken Springs - Spring Well", "nas_poco", 18, 4, "down" },
		{ "Sunken Springs Center", "nas_funda_c", 6, 9, "up" },
		{ "Szayel's Lab - Las Noches", "ln_lab", 6, 9, "up" },
		{ "Tartarus - Atrium", "tar_atrio", 1, 21, "right" },
		{ "Tartarus - Camera Hall", "tar_corredor_cameras", 14, 1, "down" },
		{ "Tartarus - Control Room", "tar_controle", 9, 10, "up" },
		{ "Tartarus - Evidence Vault", "tar_provas", 1, 8, "right" },
		{ "Tartarus - Gatehouse - Route 08", "tar_portaria", 6, 8, "up" },
		{ "Tartarus - Laundry", "tar_lavanderia", 5, 10, "up" },
		{ "Tartarus - Mess Hall", "tar_refeitorio", 22, 8, "left" },
		{ "Tartarus - Visiting Room", "tar_visitas", 18, 6, "left" },
		{ "Tazuna's House - Wave Coast", "casa_tazuna", 3, 6, "up" },
		{ "Tea House - Rukongai", "rk_casa_cha", 4, 6, "up" },
		{ "Teachers' Lounge", "ua_prof", 5, 6, "up" },
		{ "Team Idaten - Hosu", "hosu_idaten", 6, 7, "up" },
		{ "Tourist Inn - Sabaody Archipelago", "sab_int_verde", 3, 6, "up" },
		{ "Tower (Torre 1) - Las Noches", "ln_torre_1", 8, 2, "down" },
		{ "Tower (Torre 2)", "ln_torre_2", 8, 2, "down" },
		{ "Tower Cell", "ln_torre_3", 7, 11, "up" },
		{ "Tower of Repentance (Sala1) - Tower Courtyard", "torre_sala1", 7, 10, "up" },
		{ "Tower of Repentance (Sala2)", "torre_sala2", 7, 3, "down" },
		{ "Tower of Repentance (Sala3)", "torre_sala3", 7, 2, "down" },
		{ "Tower of Repentance (Sala4)", "torre_sala4", 7, 28, "up" },
		{ "Tower of Repentance (Salao)", "torre_salao", 3, 2, "down" },
		{ "U.A. Main Hall - U.A. High School", "ua_hall", 8, 7, "up" },
		{ "U.A. Stadium (Vestiario) - U.A. Stadium (Fora)", "estadio_vestiario", 10, 5, "down" },
		{ "Underwater Temple (P2)", "templo_p2", 7, 14, "up" },
		{ "Underwater Temple (P3)", "templo_p3", 6, 10, "up" },
		{ "Urahara Shop - Karakura Town (karakura)", "urahara_loja", 6, 8, "up" },
		{ "Urahara's Training Ground", "campo_treino", 29, 20, "left" },
		{ "Vegapunk Lab - Musutafu", "musu_lab", 5, 8, "up" },
		{ "Vizard Hideout - Karakura Docks", "vz_dentro", 13, 8, "up" },
		{ "Water Coral Mansion (Mansao 2F)", "gyo_mansao_2f", 5, 3, "down" },
		{ "Water Coral Mansion (Mansao B) - Fish-Man Island", "gyo_mansao_b", 5, 8, "up" },
		{ "Water Coral Mansion (Mansao) - Fish-Man Island", "gyo_mansao", 5, 3, "down" },
		{ "Wave Village House - Wave Village", "casa_ondas_b", 3, 6, "up" },
		{ "Wild Cats' Lodge (Lodge In) - Wild Cats' Lodge (Alojamento)", "mata_lodge_in", 6, 8, "up" },
		{ "Winding Halls (Lab Fim)", "esc_lab_fim", 5, 3, "down" },
		{ "Wisteria Crest House - Wisteria Village", "k_glicinia", 4, 7, "up" },
		{ "Wisteria Inn - Route 07", "r07_hospedaria", 4, 6, "up" },
		{ "Wisteria Village House - Wisteria Village", "k_glic_casa", 3, 6, "up" },
		{ "Yamanaka Flowers - Musutafu", "musu_flores", 3, 6, "up" },
		{ "Zabuza and Haku's House - Wave Village", "casa_zabuza", 3, 6, "up" },
		{ "casa - Akari Hamlet", "casa", 4, 7, "up" },
		{ "lab - Akari Hamlet", "lab", 5, 9, "up" },
		{ "quarto", "quarto", 6, 2, "left" },
		{ "vizinha - vila", "vizinha", 4, 7, "up" },
	} },
}

local ZONES = {
	{ Group = "Wisteria", List = {
		{ "Route 01 - Zone A (Rock Lee 50%, Yamcha 50%)", "route01", 7, 17, "down" },
		{ "Route 02 North - Zone A (Rock Lee 45%, Yamcha 45%, Usopp 5%)", "route02n", 5, 6, "down" },
		{ "Route 02 South - Zone A (Rock Lee 45%, Yamcha 45%, Usopp 5%)", "route02s", 14, 12, "down" },
		{ "Route 03 - Zone A (Yamcha 60%, Nami 30%, Nezuko 10%)", "route03", 21, 9, "down" },
		{ "Sacred Lake - Zone A (Tsuyu 40%, Noelle 30%, Kisame 30%)", "r02_lago", 15, 16, "down" },
		{ "Wisteria Forest - Zone A (Koby 47%, Usopp 47%, Killua 5%)", "route02", 20, 30, "down" },
		{ "Witches' Forest - Zone A (Noelle 31%, Anya 23%, Uta 18%)", "bosque_bruxas", 9, 14, "down" },
	} },
	{ Group = "Sabaody Archipelago", List = {
		{ "East Mangrove - Zone A (Buggy 25%, Nami 25%, Usopp 20%)", "sab_mangue", 17, 13, "down" },
		{ "Route 05 - Zone A (Yamcha 35%, Nami 35%, Gaara 15%)", "route05", 17, 15, "down" },
	} },
	{ Group = "Gyojin", List = {
		{ "Sea Forest - Zone A (Tsuyu 40%, Noelle 35%, Kisame 25%)", "mar_floresta", 16, 26, "down" },
		{ "Undersea Route - Zone A (Tsuyu 40%, Noelle 35%, Kisame 25%)", "undersea", 18, 15, "down" },
	} },
	{ Group = "Musutafu Outskirts", List = {
		{ "Dagoba Beach - Zone A (Chad 45%, Usopp 30%, Noelle 15%)", "dagoba", 17, 6, "down" },
		{ "Route 06 - Zone A (Tsuyu 45%, Noelle 40%, Sanji 15%)", "route06", 13, 20, "down" },
		{ "Route 07 - Zone A (Reze 45%, Mereoleona 39%, Sem Pesos 8%)", "route07", 12, 21, "down" },
		{ "Route 08 - Zone A (Iruka 30%, Reze 20%, Mereoleona 18%)", "route08", 19, 21, "down" },
		{ "Route 08 - Zone B (Tsuyu 45%, Noelle 40%, Zenitsu 15%)", "route08", 19, 38, "down" },
	} },
	{ Group = "Hosu", List = {
		{ "Hosu - Zone A (Shigaraki 30%, Reze 25%, Kirishima 15%)", "hosu", 37, 16, "down" },
		{ "Route 09 - Zone A (Kiba 30%, Noelle 25%, Zabuza 20%)", "route09", 17, 36, "down" },
		{ "Route 09 - Zone B (Noelle 25%, Zabuza 20%, Kisame 20%)", "route09", 17, 21, "down" },
		{ "Route 09 - Zone C (Rukia 25%, Kisame 20%, Zabuza 20%)", "route09", 7, 5, "down" },
	} },
	{ Group = "Land of Waves", List = {
		{ "Wave Coast - Zone A (Tsuyu 52%, Kisame 45%, Noelle 3%)", "costa_ondas", 25, 18, "down" },
		{ "Wave Road - Zone A (Nami 30%, Usopp 30%, Kiba 25%)", "estrada_ondas", 9, 18, "down" },
	} },
	{ Group = "Kota's Cave", List = {
		{ "Kota's Cave - Zone A (Ritual Jashin 28%, Ulquiorra 24%, Gyomei 18%)", "gruta_1f", 17, 10, "down" },
		{ "Kota's Cave B1F - Zone A (Gyomei 30%, Ritual Jashin 22%, Resurrección: Murciélago 15%)", "gruta_b1f", 14, 12, "down" },
	} },
	{ Group = "Beast Forest", List = {
		{ "Beast Forest (Norte) - Zone A (Inosuke 24%, Hisoka 18%, Sanemi 18%)", "mata_norte", 25, 26, "down" },
		{ "Beast Forest (Norte) - Zone C (Respiração da Flor 35%, Instinto Selvagem 35%, Maki Zenin 20%)", "mata_norte", 15, 8, "down" },
		{ "Beast Forest (Sul) - Zone A (Inosuke 28%, Iruka 20%, Hisoka 18%)", "mata_sul", 29, 25, "down" },
		{ "Beast Forest (Sul) - Zone B (Tsuyu 40%, Zenitsu 30%, Noelle 25%)", "mata_sul", 13, 17, "down" },
		{ "Beast Forest Lookout - Zone A (Iruka 30%, Reze 20%, Mereoleona 18%)", "mata_mirante", 6, 12, "down" },
	} },
	{ Group = "Mt. Tsukimi", List = {
		{ "Lunar Crater - Zone A (Ulquiorra 40%, Hidan 30%, Orihime 15%)", "tsukimi_cratera", 9, 5, "down" },
		{ "Route 04 - Zone A (Nami 40%, Rock Lee 35%, Nezuko 15%)", "route04", 20, 12, "down" },
	} },
	{ Group = "U.S.J.", List = {
		{ "Fire Zone - Zone A (Bakugo 47%, Mereoleona 38%, Genos 9%)", "usj_incendio", 12, 11, "down" },
		{ "Flood Zone - Zone A (Tsuyu 45%, Kisame 45%, Valkyrie Dress 10%)", "usj_inundacao", 16, 2, "down" },
		{ "Landslide Zone - Zone A (Shigaraki 55%, Gaara 35%, Sábio 10%)", "usj_deslizamento", 10, 8, "down" },
		{ "Mountain Zone - Zone A (Greed 50%, Kiba 40%, Selo Amaldiçoado 10%)", "usj_montanha", 12, 8, "down" },
		{ "Ruins Zone - Zone A (Shigaraki 45%, Greed 35%, Killua 10%)", "usj_ruinas", 12, 9, "down" },
		{ "Storm Zone - Zone A (Zenitsu 55%, Chad 35%, Killua 10%)", "usj_tempestade", 12, 11, "down" },
	} },
	{ Group = "Seireitei", List = {
		{ "Squad 4 Garden - Zone A (Uta 29%, Anya 29%, Zenitsu 19%)", "jardim_4div", 17, 24, "down" },
		{ "Squad 4 Garden - Zone R (Uta 27%, Anya 27%, Zenitsu 18%)", "jardim_4div", 32, 7, "down" },
	} },
	{ Group = "Rukongai", List = {
		{ "Rukongai - Zone A (Kiba 21%, Lobo de Terra 19%, Inosuke 15%)", "rukongai", 15, 32, "down" },
	} },
	{ Group = "Karakura Town", List = {
		{ "Karakura Town (Noite) - Zone N (Megumi Fushiguro 25%, Ulquiorra 20%, Hidan 18%)", "karakura_noite", 24, 25, "down" },
		{ "Karakura Town (karakura) - Zone A (Rukia 21%, Chad 21%, Kirishima 17%)", "karakura", 24, 25, "down" },
		{ "Route 10 - Zone A (Rukia 35%, Reiner Braun 35%, Chad 20%)", "route10", 7, 28, "down" },
		{ "Route 10 - Zone B (Arthur Boyle 30%, Zabuza 25%, Reiner Braun 25%, Dio 20%)", "route10", 18, 17, "down" },
		{ "Route 10 - Zone C (Dio Brando 50%, Rukia 45%, Resurrección: Murciélago 5%)", "route10", 29, 7, "down" },
	} },
	{ Group = "Hueco Mundo", List = {
		{ "Dune Sea - Zone A (Ulquiorra 20%, Dio Brando 18%, Hidan 16%)", "hm_dunas", 7, 18, "down" },
		{ "Forest of Menos (1) - Zone A (Ulquiorra 18%, Kimimaro 18%, Hidan 18%)", "menos_1", 21, 19, "down" },
		{ "Las Noches - Zone A (Ulquiorra 24%, Dio Brando 18%, Hidan 16%)", "ln_ceu_falso", 34, 29, "down" },
		{ "Quartz Grove - Zone A (Ulquiorra 20%, Dio Brando 18%, Hidan 16%)", "hm_quartzo", 8, 17, "down" },
		{ "White Desert - Zone A (Ulquiorra 20%, Dio Brando 18%, Hidan 16%)", "deserto_branco", 37, 31, "down" },
		{ "Wind Canyon - Zone A (Ulquiorra 19%, Dio Brando 17%, Hidan 15%)", "hm_canion", 15, 23, "down" },
	} },
	{ Group = "Other", List = {
		{ "Fake Karakura - Zone A (Rukia 21%, Chad 21%, Kirishima 17%)", "karakura_falsa", 24, 25, "down" },
	} },
}

local function teleport(map, x, y, dir)
	if not Overworld or not Overworld.warp then
		return false, "Warp not available"
	end
	if State and State.inBattle then
		return false, "Leave the battle first"
	end
	local ok, err = pcall(Overworld.warp, map, x, y, dir)
	task.wait(0.4)
	if State and State.location and State.location.map == map and (State.location.x ~= x or State.location.y ~= y) then
		State.location.x, State.location.y = x, y
		local origin = Overworld3D and Overworld3D.ORIGIN and Overworld3D.ORIGIN[map]
		local character = LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if origin and root then
			root.CFrame = CFrame.new(origin.X + x * 4 + 2, root.Position.Y, origin.Z + y * 4 + 2)
		end
	end
	return ok, err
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
		if Config.AutoWalk and os.clock() >= pauseUntil then
			local a, b = keys()
			local key = side and a or b
			press(key, true)
			local held, target = 0, Config.HoldTime * (0.9 + math.random() * 0.2)
			while held < target and alive and Config.AutoWalk and os.clock() >= pauseUntil do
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

track(GuiService.ErrorMessageChanged:Connect(function(message)
	if alive and Config.WebhookEnabled and Config.WebhookAlerts and message and message ~= "" then
		sendWebhook("🔌 Disconnected", 15158332, message)
	end
end))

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
	SubTitle = "Animemon  ·  by onetime.999",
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
	Min = 0.3,
	Max = 5,
	Default = Config.HoldTime,
	Rounding = 1,
}):OnChanged(function(value)
	Config.HoldTime = value
	saveConfig()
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

-- Teleport
local function buildPicker(section, key, groups, groupTitle, itemTitle, result)
	local groupNames, groupIndex = {}, {}
	for i, group in ipairs(groups) do
		groupNames[i] = group.Group
		groupIndex[group.Group] = group
	end
	local function itemNames(group)
		local names = {}
		for i, entry in ipairs(group.List) do
			names[i] = entry[1]
		end
		return names
	end
	local selectedGroup = groups[1]
	local selectedItem = selectedGroup.List[1][1]
	local itemDropdown
	section:AddDropdown(key .. "Group", {
		Title = groupTitle,
		Values = groupNames,
		Default = groupNames[1],
	}):OnChanged(function(value)
		selectedGroup = groupIndex[value] or groups[1]
		local names = itemNames(selectedGroup)
		selectedItem = names[1]
		if itemDropdown then
			itemDropdown:SetValues(names)
			itemDropdown:SetValue(names[1])
		end
	end)
	itemDropdown = section:AddDropdown(key .. "Item", {
		Title = itemTitle,
		Values = itemNames(selectedGroup),
		Default = selectedItem,
	})
	itemDropdown:OnChanged(function(value)
		selectedItem = value
	end)
	section:AddButton({
		Title = "Teleport",
		Callback = function()
			for _, entry in ipairs(selectedGroup.List) do
				if entry[1] == selectedItem then
					local ok, err = teleport(entry[2], entry[3], entry[4], entry[5])
					result:SetTitle(ok and "Teleported" or "Failed")
					result:SetDesc(ok and entry[1] or tostring(err))
					return
				end
			end
		end,
	})
end

local tpTab = Window:AddTab({ Title = "Teleport", Icon = "map-pin" })
local tpResult = tpTab:AddSection("Status"):AddParagraph({ Title = "Ready", Content = "Pick a destination and press Teleport." })
buildPicker(tpTab:AddSection("Places"), "Tp", DESTINATIONS, "Category", "Destination", tpResult)

local zonesTab = Window:AddTab({ Title = "Zones", Icon = "map" })
local zoneResult = zonesTab:AddSection("Status"):AddParagraph({
	Title = "Ready",
	Content = "Drops you in the middle of the grass of the chosen zone.",
})
buildPicker(zonesTab:AddSection("Wild Zones"), "Zone", ZONES, "Region", "Zone", zoneResult)

local customSection = tpTab:AddSection("Custom")
local custom = { Map = "", X = 0, Y = 0 }
customSection:AddInput("TpMap", { Title = "Map id", Placeholder = "route01", Finished = true }):OnChanged(function(text)
	custom.Map = (text or ""):gsub("%s", "")
end)
customSection:AddInput("TpX", { Title = "Tile X", Placeholder = "0", Numeric = true, Finished = true }):OnChanged(function(text)
	custom.X = tonumber(text) or 0
end)
customSection:AddInput("TpY", { Title = "Tile Y", Placeholder = "0", Numeric = true, Finished = true }):OnChanged(function(text)
	custom.Y = tonumber(text) or 0
end)
customSection:AddButton({
	Title = "Teleport to tile",
	Callback = function()
		if custom.Map == "" then
			return
		end
		local ok, err = teleport(custom.Map, custom.X, custom.Y, "down")
		tpResult:SetTitle(ok and "Teleported" or "Failed")
		tpResult:SetDesc(ok and (custom.Map .. " " .. custom.X .. "," .. custom.Y) or tostring(err))
	end,
})

-- Performance
local perfTab = Window:AddTab({ Title = "Performance", Icon = "gauge" })
local perfSection = perfTab:AddSection("Graphics")
perfSection:AddToggle("NoTextures", { Title = "Remove Textures", Default = false }):OnChanged(function(value)
	Config.NoTextures = value
	task.spawn(setNoTextures, value)
	saveConfig()
end)
perfSection:AddToggle("NoTexturesOnStart", {
	Title = "Enable on start",
	Description = "Turns on Remove Textures automatically every time the hub loads",
	Default = Config.NoTexturesOnStart,
}):OnChanged(function(value)
	Config.NoTexturesOnStart = value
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

-- apply saved state
pcall(function()
	Fluent.Options.AutoWalk:SetValue(Config.AutoWalk)
end)
if Config.NoTexturesOnStart then
	pcall(function()
		Fluent.Options.NoTextures:SetValue(true)
	end)
end

Fluent:Notify({ Title = "Slow Hub", Content = "Animemon loaded!", Duration = 4 })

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

		if Config.AutoWalk and #mons > 0 then
			if moved then
				idleSeconds, attempts, alerted = 0, 0, false
			else
				idleSeconds += 1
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
		task.wait(1)
	end
end)

---------------------------------------------------------------- shutdown
local function stop()
	if not alive then
		return
	end
	alive = false
	Config.AutoWalk = false
	setWalking(false)
	releaseAll()
	setNoTextures(false)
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

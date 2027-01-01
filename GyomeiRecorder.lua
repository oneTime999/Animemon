-- Slow Hub | Gravador de ações da prova Gyomei.
-- Diagnóstico passivo: não clica, não interfere na batalha, não intercepta remotos.
-- Executar uma vez para iniciar; GyomeiRecorderStop() para parar e salvar.
local VERSION = "2.1"
local env = (getgenv and getgenv()) or _G
if env.__GyomeiRecorderRaidObserverV2 then
    warn("[Gyomei Recorder 2.1] A versão 2.0 ainda está carregada. Salve a gravação, feche o Roblox e abra novamente.")
    return
end
if env.__GyomeiRecorder and env.__GyomeiRecorder.active then
    print("[Gyomei Recorder] Já está gravando. Use GyomeiRecorderStop() primeiro.")
    return
end

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local LogService = game:GetService("LogService")
local player = Players.LocalPlayer
if not player then
    warn("[Gyomei Recorder] Execute no cliente do jogo.")
    return
end
local pg = player:FindFirstChild("PlayerGui")
if not pg then
    warn("[Gyomei Recorder] PlayerGui ainda não está disponível. Aguarde o jogo abrir.")
    return
end

local SAMPLE_SECONDS = 0.25
local SAVE_SECONDS = 3
local MAX_EVENTS = 6000
local MAX_BYTES = 3 * 1024 * 1024
local MAX_BUTTONS = 60
local stamp = os.date("!%Y%m%d_%H%M%S")
local suffix = tostring(math.floor(os.clock() * 1000) % 1000000)
local fileName = "Gyomei_Acoes_" .. stamp .. "_" .. suffix .. ".json"
local session = {
    active = true, started = os.clock(), events = {}, bytes = 0,
    dirty = true, connections = {}, buttons = {}, lastSaveError = nil,
}
env.__GyomeiRecorder = session
local stop

local function capText(value, limit)
    if type(value) ~= "string" then return "" end
    local s = value:gsub("[%z\1-\31]", " "):gsub("https?://%S+", "[url]")
    for _, name in ipairs({player.Name or "", player.DisplayName or ""}) do
        if #name >= 3 then s = s:gsub((name:gsub("([^%w])", "%%%1")), "[jogador]") end
    end
    s = s:sub(1, limit or 180)
    while #s > 0 and utf8 and not utf8.len(s) do s = s:sub(1, -2) end
    return s
end

local function elapsed()
    return math.floor(((session.ended or os.clock()) - session.started)*1000 + 0.5)
end

local function payload()
    return {
        format = "slowhub-gyomei-actions-1", version = VERSION,
        startedAt = session.startUtc, elapsedMs = elapsed(),
        active = session.active, stopReason = session.stopReason,
        eventCount = #session.events, events = session.events,
        scope = "game Canvas/Dialog and Canvas/Touch; map attributes; SlowHub Gyomei status",
    }
end

local function flush()
    local ok, result = pcall(function()
        if type(writefile) ~= "function" then error("writefile indisponível") end
        writefile(fileName, HttpService:JSONEncode(payload()))
    end)
    if ok then
        session.lastSaveError, session.dirty = nil, false
    else
        session.lastSaveError = capText(tostring(result), 160)
    end
    return ok
end

local function record(kind, data)
    if not session.active then return end
    local event = {ms = elapsed(), kind = kind, data = data}
    local ok, encoded = pcall(function() return HttpService:JSONEncode(event) end)
    if not ok then return end
    if #session.events >= MAX_EVENTS or session.bytes + #encoded + 1 > MAX_BYTES then
        stop("limite_de_gravacao")
        return
    end
    session.events[#session.events + 1] = event
    session.bytes = session.bytes + #encoded + 1
    session.dirty = true
end

local function canvas()
    local aa = pg:FindFirstChild("AventuraAnime")
    return aa and aa:FindFirstChild("Canvas")
end

-- Apenas as duas árvores da interface usadas pela prova. Nenhum chat/overlay externo.
local function scopedPath(o)
    local c = canvas()
    if not c or not o then return nil end
    local parts, x = {}, o
    while x and x ~= c do
        if x:IsA("TextBox") then return nil end
        table.insert(parts, 1, capText(x.Name, 100))
        x = x.Parent
    end
    if x ~= c or #parts == 0 or (parts[1] ~= "Dialog" and parts[1] ~= "Touch") then
        return nil
    end
    return "Canvas/" .. table.concat(parts, "/"), parts[1]
end

local function visible(o)
    local x = o
    while x and x ~= pg do
        if x:IsA("GuiObject") and not x.Visible then return false end
        if x:IsA("LayerCollector") and not x.Enabled then return false end
        x = x.Parent
    end
    return x == pg
end

local function labels(o)
    local out = {}
    -- Somente texto exibido pelo botão; nunca campos digitáveis.
    local function add(x)
        if (x:IsA("TextButton") or x:IsA("TextLabel")) and visible(x) then
            local text = capText(x.Text, 180)
            if text ~= "" and #out < 4 then out[#out+1] = text end
        end
    end
    add(o)
    for _, child in ipairs(o:GetChildren()) do
        if not child:IsA("TextBox") then add(child) end
    end
    return out
end

local function buttonInfo(o)
    local path = scopedPath(o)
    if not path then return nil end
    local pos, size = o.AbsolutePosition, o.AbsoluteSize
    return {
        path = path,
        text = labels(o),
        rect = {
            math.floor(pos.X+0.5), math.floor(pos.Y+0.5),
            math.floor(size.X+0.5), math.floor(size.Y+0.5),
        },
    }
end

local function location()
    local map = player:GetAttribute("AA_Map")
    local dir = player:GetAttribute("AA_Dir")
    local x, y = player:GetAttribute("AA_X"), player:GetAttribute("AA_Y")
    return {
        map = type(map) == "string" and capText(map, 80) or nil,
        x = type(x) == "number" and x == x and math.abs(x) < 1e7 and x or nil,
        y = type(y) == "number" and y == y and math.abs(y) < 1e7 and y or nil,
        dir = type(dir) == "string" and capText(dir, 20) or nil,
    }
end

local function snapshot()
    local c = canvas()
    local result = {location = location(), canvas = c ~= nil, panels = {}, buttons = {}, dialogue = {}}
    local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
    if view then result.viewport = {view.X, view.Y} end
    if c then
        for _, rootName in ipairs({"Dialog", "Touch"}) do
            local root = c:FindFirstChild(rootName)
            if root then
                if rootName == "Dialog" then
                    for _, p in ipairs(root:GetChildren()) do
                        if p:IsA("GuiObject") and visible(p) then
                            result.panels[#result.panels+1] = capText(p.Name, 100)
                        end
                    end
                    local dialogue = root:FindFirstChild("Dialogo")
                    if dialogue and visible(dialogue) then
                        for _, o in ipairs(dialogue:GetDescendants()) do
                            if o:IsA("TextLabel") and visible(o) and scopedPath(o) and #result.dialogue < 6 then
                                local line = capText(o.Text, 180)
                                if line ~= "" then result.dialogue[#result.dialogue+1] = line end
                            end
                        end
                    end
                end
                -- O limite evita salvar uma captura gigante a cada mudança.
                for _, o in ipairs(root:GetDescendants()) do
                    if o:IsA("GuiButton") and visible(o) and o.AbsoluteSize.X > 0 and o.AbsoluteSize.Y > 0 then
                        local info = buttonInfo(o)
                        if info and #result.buttons < MAX_BUTTONS then
                            result.buttons[#result.buttons+1] = info
                        end
                    end
                end
            end
        end
    end
    table.sort(result.dialogue)
    table.sort(result.panels)
    table.sort(result.buttons, function(a,b)
        if a.path ~= b.path then return a.path < b.path end
        if a.rect[2] ~= b.rect[2] then return a.rect[2] < b.rect[2] end
        return a.rect[1] < b.rect[1]
    end)
    -- Assinatura estável: evita depender da ordem de chaves do JSONEncode.
    local loc = result.location
    local signature = {tostring(result.canvas), tostring(loc.map), tostring(loc.x), tostring(loc.y), tostring(loc.dir)}
    if result.viewport then signature[#signature+1] = "V:"..table.concat(result.viewport,",") end
    for _, p in ipairs(result.panels) do signature[#signature+1] = "P:"..p end
    for _, line in ipairs(result.dialogue) do signature[#signature+1] = "D:"..line end
    for _, b in ipairs(result.buttons) do
        signature[#signature+1] = "B:"..b.path..":"..table.concat(b.text,"|")..":"..table.concat(b.rect,",")
    end
    return result, table.concat(signature, "\n")
end

local function captureState(force)
    if not session.active then return end
    local ok, state, signature = pcall(snapshot)
    if ok and (force or signature ~= session.signature) then
        session.signature = signature
        record("state", state)
    end
end

local function listen(sig, callback)
    local c = sig:Connect(function(...)
        if session.active then pcall(callback, ...) end
    end)
    session.connections[#session.connections+1] = c
    return c
end

local function bindButton(o)
    if not o:IsA("GuiButton") or session.buttons[o] or not scopedPath(o) then return end
    local c = o.Activated:Connect(function()
        if not session.active then return end
        pcall(function()
            local info = buttonInfo(o)
            if info then
                info.visible = visible(o)
                record("button_activated", info)
                task.defer(captureState, false)
            end
        end)
    end)
    session.buttons[o] = c
end

local function unbindButton(o)
    local c = session.buttons[o]
    if c then c:Disconnect(); session.buttons[o] = nil end
end

-- Registra clique/toque apenas se o objeto superior estiver na UI do próprio jogo.
-- O evento Activated é separado, pois permite confirmar se o botão respondeu.
local function pointInput(input)
    local kind = input.UserInputType
    if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then return end
    if UserInputService:GetFocusedTextBox() then return end
    local pos = input.Position
    local hits = pg:GetGuiObjectsAtPosition(math.floor(pos.X), math.floor(pos.Y))
    local top = hits[1]
    local path = scopedPath(top)
    if not path then return end
    record("pointer", {
        input = kind == Enum.UserInputType.Touch and "touch" or "mouse",
        x = math.floor(pos.X), y = math.floor(pos.Y), target = path,
    })
end

function stop(reason)
    if not session.active then return fileName, session.lastSaveError end
    if reason ~= "limite_de_gravacao" then
        captureState(true)
        if not session.active then return fileName, session.lastSaveError end
    end
    session.active = false
    session.ended = os.clock()
    session.stopReason = reason or "parada_manual"
    for _, c in ipairs(session.connections) do pcall(function() c:Disconnect() end) end
    for _, c in pairs(session.buttons) do pcall(function() c:Disconnect() end) end
    session.connections, session.buttons = {}, {}
    local saved = flush()
    if saved then
        print(("[Gyomei Recorder] Parado: %s | %d registros"):format(fileName,#session.events))
    else
        warn("[Gyomei Recorder] Não foi possível salvar. Use GyomeiRecorderCopy() se houver suporte a clipboard.")
    end
    return fileName, session.lastSaveError
end

env.GyomeiRecorderStop = function() return stop("parada_manual") end
env.GyomeiRecorderStatus = function()
    print(("[Gyomei Recorder] %s | %d registros | %s"):format(session.active and "Gravando" or "Parado",#session.events,fileName))
    return session.active, #session.events, fileName
end
env.GyomeiRecorderMark = function(note)
    if type(note) == "string" then record("mark", {note = capText(note, 120)}) end
end
env.GyomeiRecorderCopy = function()
    if type(setclipboard) ~= "function" then
        warn("[Gyomei Recorder] Clipboard indisponível.")
        return false
    end
    local ok = pcall(function() setclipboard(HttpService:JSONEncode(payload())) end)
    if ok then print("[Gyomei Recorder] JSON copiado.") end
    return ok
end

session.startUtc = os.date("!%Y-%m-%dT%H:%M:%SZ")
listen(pg.DescendantAdded, bindButton)
listen(pg.DescendantRemoving, unbindButton)
listen(UserInputService.InputEnded, pointInput)
listen(LogService.MessageOut, function(message)
    -- Apenas as mensagens de estado do Auto Gyomei, não o console inteiro.
    if type(message) == "string" and message:sub(1, 17) == "[SlowHub Gyomei] " then
        record("slowhub_status", {message = capText(message, 200)})
    end
end)
local c = canvas()
if c then for _, o in ipairs(c:GetDescendants()) do bindButton(o) end end
record("start", {version = VERSION})
captureState(true)
if not flush() then warn("[Gyomei Recorder] Arquivo não gravado; confira suporte a writefile.") end
print("[Gyomei Recorder 2.1] Gravando pela interface. Faça a prova manualmente. Para parar: GyomeiRecorderStop()")
print("[Gyomei Recorder] Arquivo: " .. fileName)

task.spawn(function()
    local savedAt = os.clock()
    while session.active do
        task.wait(SAMPLE_SECONDS)
        if not session.active then break end
        captureState(false)
        if session.active and session.dirty and os.clock() - savedAt >= SAVE_SECONDS then
            flush()
            savedAt = os.clock()
        end
    end
end)

return session

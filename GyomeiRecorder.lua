-- Slow Hub | Gravador de ações da prova Gyomei.
-- Diagnóstico passivo: não clica, não interfere na batalha, não intercepta remotos.
-- Executar uma vez para iniciar; GyomeiRecorderStop() para parar e salvar.
local VERSION = "2.3"
local env = (getgenv and getgenv()) or _G
if env.__GyomeiRecorderRaidObserverV2 then
    warn("[Gyomei Recorder 2.3] A versão 2.0 ainda está carregada. Salve a gravação, feche o Roblox e abra novamente.")
    return
end
if env.__GyomeiRecorder and env.__GyomeiRecorder.active then
    print("[Gyomei Recorder] Já está gravando. Use GyomeiRecorderStop() primeiro.")
    return
end

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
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

local MAX_EVENTS = 1000
local stamp = os.date("!%Y%m%d_%H%M%S")
local suffix = tostring(math.floor(os.clock() * 1000) % 1000000)
local fileName = "Gyomei_Acoes_" .. stamp .. "_" .. suffix .. ".json"
local session = {
    active = true, started = os.clock(), events = {}, dropped = 0,
    startUtc = os.date("!%Y-%m-%dT%H:%M:%SZ"),
}
local connection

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
        scope = "Canvas/Dialog and Canvas/Touch pointer targets and manual marks",
        dropped = session.dropped,
    }
end

local function flush()
    local ok, result = pcall(function()
        if type(writefile) ~= "function" then error("writefile indisponível") end
        writefile(fileName, HttpService:JSONEncode(payload()))
    end)
    if ok then
        session.lastSaveError = nil
    else
        session.lastSaveError = capText(tostring(result), 160)
    end
    return ok
end

local function record(kind, data)
    if not session.active then return end
    if #session.events >= MAX_EVENTS then
        session.dropped = session.dropped + 1
        return
    end
    session.events[#session.events+1] = {ms=elapsed(),kind=kind,data=data}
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

local function pointInput(input)
    local kind = input.UserInputType
    if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then return end
    if UserInputService:GetFocusedTextBox() then return end
    local pos = input.Position
    local hits = pg:GetGuiObjectsAtPosition(math.floor(pos.X), math.floor(pos.Y))
    local top = hits[1]
    local path = scopedPath(top)
    if not path then return end
    local button = top
    while button and button ~= pg and not button:IsA("GuiButton") do
        button = button.Parent
    end
    local label
    if button and button ~= pg and button:IsA("TextButton") then
        label = capText(button.Text, 90)
    elseif top:IsA("TextLabel") then
        label = capText(top.Text, 90)
    end
    local candidates, seen = {}, {}
    if path == "Canvas/Touch" or path == "Canvas/Touch/Toque" or path == "Canvas/Dialog" then
        for i=2,math.min(#hits,32) do
            local hit = hits[i]
            if not scopedPath(hit) then break end
            local x, candidate = hit, nil
            while x and x ~= pg do
                if x:IsA("GuiObject") and not x.Visible then candidate=nil; break end
                if x:IsA("GuiButton") then candidate=x end
                x=x.Parent
            end
            if x==pg and not candidate and hit:IsA("TextLabel") then candidate=hit end
            if candidate and not seen[candidate] then
                seen[candidate]=true
                local text
                if candidate:IsA("TextButton") or candidate:IsA("TextLabel") then
                    text=capText(candidate.Text,90)
                elseif hit:IsA("TextLabel") then text=capText(hit.Text,90) end
                candidates[#candidates+1]={path=scopedPath(candidate),label=text}
                if #candidates>=4 then break end
            end
        end
    end
    record("pointer", {
        input = kind == Enum.UserInputType.Touch and "touch" or "mouse",
        target = path, label = label, candidates = candidates,
    })
end

local function stop(reason)
    if session.active then
        session.active = false
        session.ended = os.clock()
        session.stopReason = reason
        connection:Disconnect()
    elseif not session.lastSaveError then
        return fileName
    end
    if flush() then
        print("[Gyomei Recorder 2.3] Salvo em " .. fileName)
    else
        warn("[Gyomei Recorder] Falha ao salvar. Tente Stop novamente ou use GyomeiRecorderCopy().")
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

connection = UserInputService.InputBegan:Connect(function(input)
    if session.active then pcall(pointInput, input) end
end)
env.__GyomeiRecorder = session
record("start", {version = VERSION})
print("[Gyomei Recorder 2.3] Somente toques e cliques. Use GyomeiRecorderStop() para salvar antes de sair.")
return session

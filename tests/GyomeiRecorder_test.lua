-- Teste local de lógica com serviços simulados; não requer Roblox.
local function signal()
    local s={listeners={}}
    function s:Connect(fn)
        local c={active=true,fn=fn}
        function c:Disconnect() self.active=false end
        self.listeners[#self.listeners+1]=c
        return c
    end
    function s:Fire(...) for _,c in ipairs(self.listeners) do if c.active then c.fn(...) end end end
    return s
end
local function node(name,kind,parent)
    local o={Name=name,kind=kind,Parent=parent,children={},Visible=true,Enabled=true,Text="",AbsolutePosition={X=20,Y=30},AbsoluteSize={X=100,Y=40}}
    function o:IsA(k)
        return self.kind==k or (k=="GuiObject" and ({Frame=true,TextBox=true,TextLabel=true,TextButton=true,ImageButton=true})[self.kind])
          or (k=="GuiButton" and (self.kind=="TextButton" or self.kind=="ImageButton")) or (k=="LayerCollector" and self.kind=="ScreenGui")
    end
    function o:GetChildren() return self.children end
    function o:GetDescendants()
        local a={}
        for _,c in ipairs(self.children) do
            a[#a+1]=c
            for _,d in ipairs(c:GetDescendants()) do a[#a+1]=d end
        end
        return a
    end
    function o:FindFirstChild(n) for _,c in ipairs(self.children) do if c.Name==n then return c end end end
    if kind=="TextButton" or kind=="ImageButton" then o.Activated=signal() end
    if parent then parent.children[#parent.children+1]=o end
    return o
end
local player=node("TestPlayer","Player")
player.DisplayName="TestDisplay"
local attrs={AA_Map="hashira_campo",AA_X=56,AA_Y=21,AA_Dir="up"}
function player:GetAttribute(k) return attrs[k] end
local pg=node("PlayerGui","PlayerGui",player)
pg.DescendantAdded=signal();pg.DescendantRemoving=signal()
local aa=node("AventuraAnime","ScreenGui",pg)
local canvas=node("Canvas","Frame",aa)
local dialog=node("Dialog","Frame",canvas)
local menu=node("ProvasTreino","Frame",dialog)
local b=node("Jogar","TextButton",menu);b.Text="Jogar"
local chat=node("Chat","ScreenGui",pg)
local chatButton=node("Private","TextButton",chat);chatButton.Text="PRIVATE"
local textbox=node("TextBox","TextBox",menu);textbox.Text="DO NOT LOG"
local hits={b}
function pg:GetGuiObjectsAtPosition() return hits end
local uis={InputEnded=signal()}
function uis:GetFocusedTextBox() return self.focus end
local log={MessageOut=signal()}
local lastPayload,writes=nil,0
local http={}
function http:JSONEncode(t)
    if t.format then lastPayload=t end
    return "{}"
end
local services={Players={LocalPlayer=player},HttpService=http,UserInputService=uis,LogService=log}
game={GetService=function(_,k) return services[k] end}
workspace={CurrentCamera={ViewportSize={X=800,Y=600}}}
Enum={UserInputType={MouseButton1=1,Touch=2}}
task={defer=function(fn,...) fn(...) end,spawn=function(fn) task.loop=fn end,wait=function() end}
local function noop() end
warn=noop
writefile=function(name,content) assert(name:match("^Gyomei_Acoes_.*%.json$"));assert(content=="{}");writes=writes+1 end
function getgenv() return _G end
local starts=0
b.Activated:Connect(function() starts=starts+1 end)
__GyomeiRecorderRaidObserverV2={}
assert(loadfile("GyomeiRecorder.lua"))()
assert(writes==0 and not __GyomeiRecorder)
__GyomeiRecorderRaidObserverV2=nil
local s=assert(loadfile("GyomeiRecorder.lua"))()
assert(s.active and writes==1 and lastPayload.active and #s.events==2)
assert(s.events[2].data.buttons[1].path=="Canvas/Dialog/ProvasTreino/Jogar")
assert(#s.events[2].data.buttons==1)
-- Ação real e clique no jogo; nenhuma ação da interface de chat.
b.Activated:Fire()
assert(starts==1)
uis.InputEnded:Fire({UserInputType=2,Position={X=21,Y=31}})
local n=#s.events
chatButton.Activated:Fire()
hits={chatButton};uis.InputEnded:Fire({UserInputType=2,Position={X=21,Y=31}})
assert(#s.events==n)
uis.focus=textbox;hits={b};uis.InputEnded:Fire({UserInputType=2,Position={X=21,Y=31}});uis.focus=nil
assert(#s.events==n)
-- O botão foi criado durante a prova e deve ser conectado automaticamente.
local b2=node("SIM","TextButton",menu);b2.Text="SIM";pg.DescendantAdded:Fire(b2)
b2.Activated:Fire()
assert(s.events[#s.events].kind=="state")
assert(#s.events[#s.events].data.buttons==2)
log.MessageOut:Fire("[SlowHub Gyomei] Waiting for the trial to open")
assert(s.events[#s.events].kind=="slowhub_status")
local name,err=GyomeiRecorderStop()
assert(name and not err and not s.active and writes==2 and lastPayload.stopReason=="parada_manual")
local prev=#s.events
b.Activated:Fire();b2.Activated:Fire();log.MessageOut:Fire("[SlowHub Gyomei] Test")
assert(#s.events==prev and starts==2)
GyomeiRecorderStop();assert(writes==2)
-- A segunda execução e o limite de tamanho não devem causar recursão.
local second=assert(loadfile("GyomeiRecorder.lua"))()
second.bytes=3*1024*1024
GyomeiRecorderMark("limit")
assert(not second.active and lastPayload.stopReason=="limite_de_gravacao")
print("Gravador: testes locais aprovados.")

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
local uis={InputBegan=signal()}
function uis:GetFocusedTextBox() return self.focus end
local log={MessageOut=signal()}
local lastPayload,writes,encodes=nil,0,0
local http={}
function http:JSONEncode(t)
    encodes=encodes+1; if t.format then lastPayload=t end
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
assert(s.active and writes==0 and encodes==0 and not task.loop)
assert(#b.Activated.listeners==1 and #pg.DescendantAdded.listeners==0 and #log.MessageOut.listeners==0)
local function touch()
    uis.InputBegan:Fire({UserInputType=2,Position={X=21,Y=31}})
end
touch()
b.Activated:Fire()
assert(starts==1 and #s.events==2 and s.events[2].data.label=="Jogar")
assert(s.events[2].data.target=="Canvas/Dialog/ProvasTreino/Jogar")
hits={chatButton};touch()
hits={textbox};touch()
hits={b};uis.focus=textbox;touch();uis.focus=nil
assert(#s.events==2 and encodes==0 and writes==0)
local overlay=node("Touch","Frame",canvas)
hits={overlay,b,b};touch()
assert(s.events[3].data.target=="Canvas/Touch" and #s.events[3].data.candidates==1)
assert(s.events[3].data.candidates[1].label=="Jogar" and starts==1)
hits={overlay,chatButton,b};touch()
assert(#s.events[4].data.candidates==0)
menu.Visible=false
local moves=node("Golpes","Frame",dialog)
local first=node("Botao","ImageButton",moves)
node("Name","TextLabel",first).Text="Strike"
local secondMove=node("Botao","ImageButton",moves)
secondMove.AbsolutePosition.X=200
node("Name","TextLabel",secondMove).Text="Other"
node("Hidden","TextBox",moves).Text="PRIVATE"
hits={overlay};touch()
local v=s.events[5].data.visual
assert(#v.panels==1 and v.panels[1]=="Golpes" and #v.lines==0)
assert(#v.buttons==2 and v.buttons[1].containsTap and not v.buttons[2].containsTap)
assert(v.buttons[1].text[1]=="Strike" and starts==1 and writes==0 and encodes==0)
moves.Visible=false
touch()
assert(not s.events[6].data.visual)
hits={b}
local name,err=GyomeiRecorderStop()
assert(name and not err and writes==1 and encodes==1 and not lastPayload.active)
touch();b.Activated:Fire();GyomeiRecorderStop()
assert(starts==2 and writes==1 and #s.events==6)
local second=assert(loadfile("GyomeiRecorder.lua"))()
for i=1,1000 do touch() end
assert(second.dropped==1 and writes==1 and encodes==1)
local save=writefile
writefile=nil
local _,problem=GyomeiRecorderStop()
assert(problem and not second.active)
writefile=save
GyomeiRecorderStop()
assert(writes==2)
print("OK")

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
local storage=node("ReplicatedStorage","ReplicatedStorage")
local raid=node("AA_Raid","RemoteFunction",storage);raid.ClassName="RemoteFunction"
local other=node("Unrelated","RemoteFunction",storage)
local hooked,actual,hookCount=nil,nil,0
local method="InvokeServer"
function getnamecallmethod() return method end
function hookmetamethod(_,name,wrapper)
    assert(name=="__namecall")
    hooked=wrapper;hookCount=hookCount+1
    return function(self,...) actual={self=self,args=table.pack(...)};return "unchanged",nil,123 end
end
local services={ReplicatedStorage=storage,Players={LocalPlayer=player},HttpService=http,UserInputService=uis,LogService=log}
game={GetService=function(_,k) return services[k] end}
workspace={CurrentCamera={ViewportSize={X=800,Y=600}}}
Enum={UserInputType={MouseButton1=1,Touch=2}}
task={defer=function(fn,...) fn(...) end,spawn=function(fn) task.loop=fn end,wait=function() end}
local function noop() end
warn=noop
writefile=function(name,content) assert(name:match("^Gyomei_Acoes_.*%.json$"));assert(content=="{}");writes=writes+1 end
function getgenv() return _G end
local s=assert(loadfile("GyomeiRecorder.lua"))()
assert(s.active and writes==1 and lastPayload.active and #s.events==3 and s.remote.status=="active" and hookCount==1)
assert(s.events[3].data.buttons[1].path=="Canvas/Dialog/ProvasTreino/Jogar")
assert(#s.events[3].data.buttons==1)
-- Scope, ordering, nil arguments, and untouched forwarding.
local a,bret,c=hooked(raid,"solo","ht_gyomei",1,"easy")
assert(a=="unchanged" and bret==nil and c==123 and actual.args[3]==1)
local e=s.events[#s.events]
assert(e.kind=="remote_request" and e.data.action=="solo" and e.data.argumentCount==4 and e.data.arguments[3].value==1)
local choice={kind="fight",slot=2,token="private",playerId=123456789}
hooked(raid,"act","private-session-token",nil,choice)
e=s.events[#s.events]
assert(e.data.argumentCount==4 and e.data.arguments[2].redacted and e.data.arguments[3].type=="nil")
assert(actual.args.n==4 and actual.args[2]=="private-session-token" and actual.args[4]==choice)
local entries=e.data.arguments[4].entries
local count,masked=0,0
for _,entry in ipairs(entries) do
    if entry.key=="slot" then assert(entry.data.value==2);count=count+1 end
    if entry.key=="kind" then assert(entry.data.value=="fight");count=count+1 end
    if entry.key=="[sensitive]" then assert(entry.data.redacted and entry.data.value==nil);masked=masked+1 end
end
assert(count==2 and masked==2 and s.remote.requests==2)
local before=#s.events
hooked(other,"solo","ht_gyomei",1,"easy")
method="GetFullName";hooked(raid);method="InvokeServer"
assert(#s.events==before and s.remote.requests==2)
-- Ação real e clique no jogo; nenhuma ação da interface de chat.
b.Activated:Fire()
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
assert(name and not err and not s.active and writes==2 and lastPayload.stopReason=="parada_manual" and lastPayload.remoteCapture.status=="stopped")
local prev=#s.events
b.Activated:Fire();b2.Activated:Fire();log.MessageOut:Fire("[SlowHub Gyomei] Test")
hooked(raid,"solo","ht_gyomei",1,"easy")
assert(#s.events==prev and s.remote.requests==2)
GyomeiRecorderStop();assert(writes==2)
-- A segunda execução e o limite de tamanho não devem causar recursão.
local second=assert(loadfile("GyomeiRecorder.lua"))()
assert(second.remote.status=="active" and hookCount==1)
hooked(raid,"act",4);assert(second.remote.requests==1 and s.remote.requests==2)
second.bytes=3*1024*1024
GyomeiRecorderMark("limit")
assert(not second.active and lastPayload.stopReason=="limite_de_gravacao")
hookmetamethod=nil
local third=assert(loadfile("GyomeiRecorder.lua"))()
assert(third.active and third.remote.status=="executor_not_supported")
GyomeiRecorderStop()
print("Gravador: testes locais aprovados.")

-- Run from the repo root with texlua tests/Preferences_test.lua.
local file=assert(io.open("SlowHub.lua"))
local src=file:read("*a");file:close()
local function extract(name)
 return assert(src:match("%-%- "..name.." BEGIN\n(.-)\n%-%- "..name.." END"))
end
local config={HoldTime=-1,WebhookInterval=0,AlphaWaitMin=99,FpsCap=999,
 GyomeiSlot=9,GyomeiMove=1.5,Axis="bad",AutoGyomei=true,AutoChests=true}
local pending,writes={},{}
local env=setmetatable({Config=config,loading=true,alive=true,CONFIG_FILE="mock.json",
 warn=function() end,task={delay=function(t,fn) table.insert(pending,fn) end},
 HttpService={JSONEncode=function(_,c) return tostring(c.HoldTime) end},
 writefile=function(name,value) assert(name=="mock.json");table.insert(writes,value) end},{__index=_G})
math.clamp=math.clamp or function(v,a,b) return math.max(a,math.min(v,b)) end
local prefs,save=assert(load(extract("SETTINGS CHECK").."\n"..extract("SETTINGS WRITE").."\nreturn prefs,saveConfig","prefs","t",env))()
assert(config.HoldTime==0.1 and config.WebhookInterval==5 and config.AlphaWaitMin==30 and config.FpsCap==60)
assert(config.GyomeiSlot==1 and config.GyomeiMove==2 and not config.AutoChests and config.Axis=="Horizontal")
save();assert(#pending==0)
env.loading=false
for i=1,100 do config.HoldTime=i/20; save() end
assert(#pending==1 and #writes==0)
pending[1]();assert(#writes==1 and tonumber(writes[1])==5 and prefs.status=="Saved")
save();prefs.flush();env.alive=false;pending[2]();save()
assert(#pending==2 and #writes==2 and prefs.writes==2)
env.alive=true;env.writefile=function() error("full") end
save();pending[3]();assert(prefs.status=="Save failed")
env.writefile=false;save();pending[4]();assert(prefs.status=="Session only")
print("Preferences: validation, coalescing, flush and error handling passed")

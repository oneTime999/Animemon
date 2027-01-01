-- Regression tests from the recorded manual trial (synthetic fixtures, no user log).
-- Run from repository root with texlua tests/GyomeiFlow_test.lua.
local fp=assert(io.open("SlowHub.lua","r"));local source=fp:read("*a");fp:close()
local code=assert(source:match("%-%- GYOMEI DECISION BEGIN\n(.-)\n%-%- GYOMEI DECISION END"))
local new, decide, committed=assert(load(code.."\nreturn gyNewFlow, gyDecision, gyCommitted"))()
local f=new()
local function step(t,mode,near,expected,extra)
	local s={mode=mode,near=near,ready=true}
	for k,v in pairs(extra or {}) do s[k]=v end
	local action,message=decide(f,s,t)
	assert(action==expected, ("%s at %.2f: expected %s, got %s (%s)"):format(mode,t,tostring(expected),tostring(action),message))
	if action then committed(f,action,t) end
end
-- Exact manual route and the long blank window after choosing a team.
step(20.45,"talk","goto","talk")
step(20.97,"dialogue","goto","dialogue")
step(22.54,"training","goto","open",{count=5})
step(26.12,"trials","goto","trials")
step(26.84,"dialogue","goto","dialogue")
step(29.62,"dialogue","gyomei","dialogue")
step(33.71,"choice","gyomei","choice")
step(35.49,"team","gyomei","team")
assert(f.phase=="loading" and f.deadline>80)
-- A stale team screen or talk button must not cause a second trial.
step(36.00,"team","gyomei",nil)
step(45.50,"talk","gyomei",nil)
step(50.50,"none","gyomei",nil)
step(54.52,"dialogue","gyomei","dialogue")
step(55.82,"actions","gyomei","actions",{timer=true})
step(56.03,"moves","gyomei",nil,{timer=true,ready=false})
step(57.36,"moves","gyomei","moves",{timer=true})
step(57.50,"moves","gyomei",nil,{timer=true})
step(58.00,"none","gyomei",nil)
step(61.88,"dialogue","gyomei","dialogue")
step(62.05,"dialogue","gyomei",nil) -- throttle
step(62.24,"dialogue","gyomei","dialogue")
step(75.75,"actions","gyomei","actions",{timer=true})
step(76.22,"moves","gyomei","moves",{timer=true})
step(84.62,"reward","gyomei","reward")
assert(f.phase=="after_reward")
step(84.70,"reward","gyomei",nil)
step(86.63,"dialogue","gyomei","dialogue")
step(92.22,"training","gyomei","repeat",{count=2})
assert(f.phase=="loading")
step(92.30,"training","gyomei",nil,{count=2})
step(103.00,"talk","gyomei",nil)
step(111.20,"dialogue","gyomei","dialogue")
step(112.43,"actions","gyomei","actions",{timer=true})
step(112.85,"moves","gyomei","moves",{timer=true})
step(131.92,"actions","gyomei","actions",{timer=true})
step(132.30,"moves","gyomei","moves",{timer=true})
step(141.51,"reward","gyomei","reward")
step(143.67,"dialogue","gyomei","dialogue")
step(148.85,"training","gyomei","repeat",{count=2})
-- A loading timeout, unexpected panels and other raids remain non-destructive.
step(194,"talk","gyomei",nil)
f=new()
step(0,"training","goto",nil,{count=2})
step(1,"training","gyomei",nil,{count=5})
step(2,"actions","gyomei",nil,{timer=true,otherRaid=true})
step(3,"actions",nil,nil,{wild=true})
step(4,"none",nil,nil)
-- Test the actual UI adapter using mock panels and button geometry.
local ui=assert(source:match("%-%- GYOMEI VIEW BEGIN\n(.-)\n\t%-%- GYOMEI VIEW END"))
local panels={}
local function fakeButton(name,x,y,w,h)
	local b={Name=name,AbsolutePosition={X=x,Y=y},AbsoluteSize={X=w,Y=h},Visible=true}
	function b:IsA(k) return k=="GuiButton" end
	return b
end
local pos={AA_Map="hashira_campo",AA_X=11,AA_Y=28}
local mock=setmetatable({
	LocalPlayer={GetAttribute=function(_,k) return pos[k] end},
	location=function() return {} end,
	Config={GyomeiMove=2,GyomeiSlot=1},
	raid={on=false},inBattle=function() return false end,
	panel=function(k) return panels[k] end,
	canvas=function() return nil end,
	visible=function(b) return b.Visible end,
	buttons=function(p,name) return p.buttons end,
}, {__index=_G})
local view=assert(load(ui.."\nreturn view\nend","view","t",mock))()
local m1=fakeButton("Botao",162,222,268,52)
local m2=fakeButton("Botao",436,222,268,52)
local m3=fakeButton("Botao",162,280,268,52)
local m4=fakeButton("Botao",436,280,268,52)
local back=fakeButton("Botao",710,222,48,110)
panels.Golpes={buttons={m1,back}}
panels.RaidPrazo={}
local v=view(new())
assert(v.mode=="moves" and not v.ready,"must wait for animated cards")
panels.Golpes.buttons={m1,m2,back,m3,m4}
v=view(new())
assert(v.mode=="moves" and v.ready and v.button==m2,"slot 2 must be top-right, not Back")
mock.Config.GyomeiMove=4
assert(view(new()).button==m4)
-- Dialogo may be visible even with no actual TextButton or ToqueAvanca.
panels.Golpes=nil; panels.RaidPrazo=nil
panels.Dialogo={FindFirstChild=function() return nil end}
assert(view(new()).mode=="none","an empty dialog container must not cause a click")
local function parent(key,child)
	return {FindFirstChild=function(_,name) if name==key then return child end end}
end
local talk=fakeButton("button",0,0,40,40)
mock.canvas=function() return parent("Touch",parent("Toque",parent("Acao",parent("Corpo",parent("button",talk))))) end
assert(view(new()).button==talk and view(new()).mode=="talk")
panels.Golpes={buttons={m1,m2,back}}
assert(not view(new()).ready)
mock.Config.GyomeiMove=2
assert(view(new()).button==m2)
panels.Golpes.buttons={m1,m3,back}
assert(not view(new()).ready)
panels.Golpes.buttons={m1,m2,back,m4}
mock.Config.GyomeiMove=3
assert(not view(new()).ready)
mock.Config.GyomeiMove=4
assert(view(new()).button==m4)
f=new()
step(7.957,"dialogue","gyomei","dialogue")
step(13.785,"choice","gyomei","choice")
step(14.439,"team","gyomei","team")
for _,r in ipairs({{34.836,35.167,52.137,52.506,60.238,63.937},{84.134,85.006,104.052,104.851,112.405,118.404}}) do
	for i=1,3,2 do
		step(r[i],"actions","gyomei","actions",{timer=true})
		step(r[i+1],"moves","gyomei","moves",{timer=true})
	end
	step(r[5],"reward","gyomei",nil,{ready=false})
	step(r[5]+0.3,"reward","gyomei","reward")
	step(r[6],"training","gyomei","repeat",{count=2})
end
print("Gyomei flow and UI adapter: all regression tests passed")
-- Transient input failure, loading lock, and a missed reward panel.
local sample,fail=assert(load(code.."\nreturn gySample,gyFailure"))()
f=new()
local function read(t,button)
 return sample(f,{mode="talk",near="gyomei",signature="talk",button=button,ready=true},t)
end
assert(not read(0,talk))
assert(read(0.11,talk)=="talk")
fail(f,0.11)
assert(not read(0.8,talk) and read(1,talk)=="talk")
fail(f,1)
assert(not read(3,talk))
local replacement=fakeButton("button",0,0,40,40)
assert(not read(4,replacement) and read(4.12,replacement)=="talk")
f=new()
step(1,"talk","gyomei","talk")
step(27,"talk","gyomei","talk")
step(54,"talk","gyomei",nil)
f=new()
step(1,"team","gyomei","team")
step(15,"training","gyomei",nil,{count=2})
step(50,"training","gyomei",nil,{count=2})
step(55,"actions","gyomei","actions",{timer=true})
step(56,"moves","gyomei","moves",{timer=true})
step(64,"training","gyomei",nil,{count=2})
step(64.9,"training","gyomei","repeat",{count=2})
step(65.5,"training","gyomei",nil,{count=2})
-- Read one dialog subtree per sample even if the canvas also has Touch.
local calls=0
mock.canvas=function()
 calls=calls+1
 return parent("Dialog",parent("Golpes",{Visible=true,buttons={m1,m2,back}}))
end
mock.Config.GyomeiMove=2
assert(view(new()).button==m2 and calls==1)
print("Gyomei: recovery, input cooldown, cached panel lookup and loading lock passed")

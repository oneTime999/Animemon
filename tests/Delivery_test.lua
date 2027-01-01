-- Run with texlua tests/Delivery_test.lua. No network requests.
local fp=assert(io.open("SlowHub.lua"));local source=fp:read("*a");fp:close()
local code=assert(source:match("%-%- DELIVERY BEGIN\n(.-)\n%-%- DELIVERY END"))
math.clamp=math.clamp or function(x,a,b) return math.min(math.max(a,x),b) end
local now,calls,results=0,0,{}
local env=setmetatable({WEBHOOK_URL="mock",alive=true,Config={WebhookEnabled=true},
 os={clock=function() return now end,date=function() return "test" end},
 reportBody=function(title) return title end,
 httpRequest=function(r)
  calls=calls+1
  assert(r.Url=="mock" and r.Method=="POST")
  return table.remove(results,1)
 end,
 HttpService={JSONDecode=function(_,text) if text=="limited" then return {retry_after=2.5} end; error("invalid") end},
 task={spawn=function(fn) fn() end,wait=function(dt) now=now+dt end}
},{__index=_G})
local d,send=assert(load(code.."\nreturn delivery,sendWebhook","delivery","t",env))()
results={{StatusCode=204}}
send("one");send("one")
assert(d.sent==1 and d.skipped==1 and calls==1)
results={{StatusCode=429,Body="limited"},{status_code="200"}}
send("two")
assert(now>=2.5 and d.sent==2 and calls==3)
results={{StatusCode=429,Headers={["Retry-After"]="4"}},{StatusCode=429}}
local before=now
send("three")
assert(now-before>=4 and d.failed==1 and calls==5)
results={{StatusCode=403},{Success=true}}
send("four");send("five");send("six")
assert(d.failed==4 and d.sent==2 and calls==8)
env.Config.WebhookEnabled=false
send("disabled");assert(calls==8)
results={{StatusCode=204}}
send("manual",nil,nil,true);assert(d.sent==3)
env.Config.WebhookEnabled=true
local delayed={}
env.task.spawn=function(fn) delayed[#delayed+1]=fn end
send("slow")
for i=1,12 do send("q"..i) end
assert(#d.queue==10 and #delayed==1)
env.task.spawn=function() end
delayed[1]()
assert(not d.running and d.failed==14 and #d.queue==0)
assert(env.lastWebhook:find("Timeout"))
env.alive=false
send("stopped");assert(not d.running and calls==9)
print("Delivery: deduplication, HTTP codes, retry delays, queue limit, timeout and disable passed")
local report=assert(source:match("%-%- REPORT BEGIN\n(.-)\n%-%- REPORT END"))
local test={Config={WebhookShowName=false,WebhookGyomei=false},LocalPlayer={Name="Player123"},
 HttpService={JSONEncode=function(_,obj) return obj end},VERSION="test",DateTime={now=function() return {ToIsoDate=function() return "date" end} end},
 daycareMons=function() return {} end, battleStats={won=1,caught=0,fled=0,alphaWon=0,alphaCaught=0},
 gy={runs=12},walkAllowed=function() return false end,walkTime=function() return 4 end,duration=tostring,fmt=tostring,
 sessionSteps=2,stepsPerSecond=0,antiAfkCount=0,gyomeiField=function() return {name="test field"} end}
local build=assert(load(report.."\nreturn reportBody","report","t",setmetatable(test,{__index=_G})))()
local body=build("Test",42,"https://example.invalid/secret "..string.rep("á",700))
local embed=body.embeds[1]
assert(embed.footer.text=="test" and not next(body.allowed_mentions.parse))
assert(not embed.fields[1].value:find("secret") and utf8.len(embed.fields[1].value))
assert(not embed.fields[3].value:find("Gyomei"))
test.Config.WebhookShowName=true;test.Config.WebhookGyomei=true
embed=build("Test").embeds[1]
assert(embed.footer.text:find("Player123") and embed.fields[3].name=="test field")
print("Report: name preference, redaction, UTF-8 and Gyomei fields passed")

-- Exercise the same sequence seen on a phone: queued startup, manual tap and HTTP 404.
-- All requests here terminate in a local stub. No real URLs or response bodies enter the UI.
local panelCode=assert(source:match("%-%- DELIVERY PANEL BEGIN\n(.-)\n%-%- DELIVERY PANEL END"))
local function newSession(url)
    local state={WEBHOOK_URL=url,Config={WebhookEnabled=true},alive=true,attempts=0,waits={},calls=0}
    state.reportBody=function() state.calls=state.calls+1;return "mock" end
    state.httpRequest=function(r)
        assert(r.Url=="mock")
        state.attempts=state.attempts+1
        return {StatusCode=404,Body="never display this response"}
    end
    state.task={wait=function() end,spawn=function(fn) table.insert(state.waits,fn) end}
    local info,submit=assert(load(code.."\nreturn delivery,sendWebhook","missing","t",setmetatable(state,{__index=_G})))()
    state.delivery=info
    state.sendWebhook=submit
    local panel={}
    state.hookSection={
        AddStatus=function(_,options)
            panel.kind=options.Kind
            return {SetStatus=function(_,kind) panel.kind=kind end}
        end,
        AddButton=function(_,options)
            panel.press=options.Callback
            panel.disabled=options.Disabled
            return {SetDisabled=function(_,disabled) panel.disabled=disabled end}
        end,
    }
    state.liveParagraph=function(_,refresh) panel.refresh=refresh end
    assert(load(panelCode,"panel","t",state))()
    return state,panel
end
local missing,panel=newSession("mock")
missing.sendWebhook("startup")
panel.press()
missing.sendWebhook("scheduled")
assert(#missing.delivery.queue==3 and #missing.waits==1)
panel.refresh()
assert(panel.disabled)
missing.task.spawn=function(fn) fn() end
missing.waits[1]()
local message=panel.refresh()
assert(panel.disabled and panel.kind=="Error" and message:find("404") and message:find("AnimemonWebhook"))
assert(not message:find("never display") and not message:find("mock"))
assert(missing.delivery.failed==1 and missing.delivery.skipped==2 and #missing.delivery.queue==0)
assert(missing.delivery.blocked and not missing.delivery.running and missing.WEBHOOK_URL=="")
panel.press()
missing.sendWebhook("next interval")
assert(missing.attempts==1 and missing.calls==1 and panel.refresh()==message)
local unconfigured,warning=newSession("")
warning.press()
assert(warning.refresh():find("AnimemonWebhook") and warning.disabled and warning.kind=="Warning")
assert(unconfigured.attempts==0 and unconfigured.calls==0)
print("Delivery: 404 pause, queue purge, disabled button, missing setup and safe diagnostics passed")
local template,placeholder = newSession("YOUR_WEBHOOK_URL")
placeholder.press()
assert(placeholder.disabled and template.attempts==0 and template.WEBHOOK_URL=="")

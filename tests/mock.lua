-- Run from repository root: lua5.1 tests/mock.lua
local units, plates, frames, messages, sounds = {}, {}, {}, {}, 0
local clock = 0
local cursorData
C_TooltipInfo={GetWorldCursor=function() return cursorData end}
Enum={TooltipDataType={Corpse=3}}
local secret = {}
function issecretvalue(v) return rawequal(v, secret) end
function GetTime() return clock end
function GetBuildInfo() return "1.60.1", "mock", "", 16001 end
function print(msg) messages[#messages+1] = msg end
function PlaySound() sounds = sounds+1 end
SOUNDKIT = {RAID_WARNING=8959}
SlashCmdList = {}
UIParent = {GetCenter=function() return 0,0 end}
ChatFontNormal = {}
local function frame()
    local f = {scripts={}, shown=true}
    local methods = {}
    function methods:SetScript(k,v) self.scripts[k]=v end
    function methods:CreateFontString() return frame() end
    function methods:CreateTexture() return frame() end
    function methods:Show() self.shown=true end
    function methods:Hide() self.shown=false end
    function methods:IsShown() return self.shown end
    function methods:SetText(v) self.text=v end
    return setmetatable(f,{__index=function(_,k) return methods[k] or function() end end})
end
function CreateFrame() local f=frame(); frames[#frames+1]=f; return f end
C_NamePlate = {GetNamePlateForUnit=function(u, forbidden) assert(forbidden==false); return plates[u] and {} or nil end}
C_CVar = {GetCVar=function() return "1" end}
function UnitExists(u) return units[u] ~= nil end
function UnitIsPlayer(u) return units[u].player end
function UnitIsFriend(_,u) return units[u].friend end
function UnitCanAssist(_,u) return units[u].assist end
function UnitIsDead(u) return units[u].dead end
function UnitIsGhost(u) return units[u].ghost end
function UnitIsFeignDeath(u) return units[u].feign end
function UnitIsUnit(_,u) return units[u].self or false end
function UnitInParty() return false end
function UnitInRaid() return nil end
function UnitGUID(u) return units[u].guid end
function UnitName(u) return units[u].name or "Test player" end
local function unit(guid)
    return {player=true,friend=true,assist=true,dead=false,ghost=false,feign=false,guid=guid}
end
local function count()
    local n=0
    for _,m in ipairs(messages) do if m:find("Downed player detected:",1,true) then n=n+1 end end
    return n
end
assert(loadfile("AnotherMedicAddon.lua"))()
local driver=frames[1]
local function event(e,u) driver.scripts.OnEvent(driver,e,u) end
local function tick() clock=clock+0.5; driver.scripts.OnUpdate(driver,0.5) end
local function put(t,u) units[t]=u; plates[t]=true; event("NAME_PLATE_UNIT_ADDED",t) end
local function check(n) assert(count()==n, "expected "..n.." alerts, got "..count()) end
event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD")
put("nameplate1",unit("p1")); check(0)
units.nameplate1.dead=true; tick(); check(1); tick(); check(1)
plates.nameplate1=nil; units.nameplate1=nil; event("NAME_PLATE_UNIT_REMOVED","nameplate1")
local p=unit("p1"); p.dead=true; put("nameplate2",p); check(1)
p.dead=false; tick(); p.dead=true; tick(); check(2)
local other=unit("p2"); other.dead=true; other.assist=false; put("nameplate3",other); check(3)
local ghost=unit("g"); ghost.dead=true; ghost.ghost=true; put("nameplate4",ghost)
local feign=unit("f"); feign.dead=true; feign.feign=true; put("nameplate5",feign)
local npc=unit("n"); npc.dead=true; npc.player=false; put("nameplate6",npc)
local enemy=unit("e"); enemy.dead=true; enemy.friend=false; put("nameplate7",enemy)
local myself=unit("me"); myself.dead=true; myself.self=true; put("nameplate8",myself); check(3)
local restricted=unit("r"); restricted.dead=secret; put("nameplate9",restricted); check(3)
local anon=unit(secret); anon.dead=true; anon.name=secret; put("nameplate10",anon); check(4); tick(); check(4)
units.target=other; SlashCmdList.ANOTHERMEDICADDON("target"); check(4)
units.nameplate11=unit("hidden"); units.nameplate11.dead=true; event("UNIT_DIED","hidden"); tick(); check(4)
units.nameplate12=unit("seed"); units.nameplate12.dead=true; plates.nameplate12=true; tick(); check(5)
event("NAME_PLATE_UNIT_ADDED","nameplate41"); units.nameplate41=unit("late"); units.nameplate41.dead=true; plates.nameplate41=true; tick(); check(6)
SlashCmdList.ANOTHERMEDICADDON("off"); put("nameplate13",unit("paused")); units.nameplate13.dead=true; tick(); check(6)
SlashCmdList.ANOTHERMEDICADDON("on"); check(7)
-- A removed living plate may match a death event, but must never trigger an alarm.
local recent=unit("Player-recent"); put("nameplate14",recent)
units.nameplate14=nil; plates.nameplate14=nil; event("NAME_PLATE_UNIT_REMOVED","nameplate14")
event("UNIT_DIED","Player-recent"); check(7)
event("UNIT_DIED","Player-unmatched"); event("UNIT_DIED","Creature-test"); event("UNIT_DIED",secret)
local hp=unit("Player-health"); put("nameplate15",hp); hp.dead=true
event("UNIT_HEALTH","nameplate15"); check(8)
SlashCmdList.ANOTHERMEDICADDON("log")
local diagnostics
for _,f in ipairs(frames) do if type(f.text)=="string" and f.text:find("DEATH DIAGNOSTICS",1,true) then diagnostics=f.text end end
assert(diagnostics and diagnostics:find("GUID match recent",1,true))
assert(diagnostics:find("unmatched player=1",1,true))
assert(diagnostics:find("other=1",1,true))
assert(diagnostics:find("restricted=1",1,true))
assert(not diagnostics:find("Player-recent",1,true))
-- Simulate leaving the old zone: no stale corpses may reappear in the new zone.
units, plates = {}, {}
event("PLAYER_ENTERING_WORLD")
-- Only general entries, not new confirmed death transitions, should churn this buffer.
for i=1,200 do event("PLAYER_ENTERING_WORLD") end
check(8)
SlashCmdList.ANOTHERMEDICADDON("log")
for _,f in ipairs(frames) do if type(f.text)=="string" and f.text:find("DEATH DIAGNOSTICS",1,true) then diagnostics=f.text end end
assert(diagnostics:find("GUID match recent",1,true), "general log must not evict death diagnostics")
-- Death before ghost, ghost before death, and no alert for either.
event("UNIT_DIED","Player-ghost-a")
local ga=unit("Player-ghost-a"); ga.ghost=true; put("nameplate1",ga); tick(); check(8)
local gb=unit("Player-ghost-b"); gb.ghost=true; put("nameplate2",gb)
event("UNIT_DIED","Player-ghost-b"); tick(); check(8)
-- Different GUIDs and expired death records must not correlate.
event("UNIT_DIED","Player-expired"); clock=clock+61; tick()
local gc=unit("Player-expired"); gc.ghost=true; put("nameplate3",gc); check(8)
-- Ordinary cursor inspection, no unit token and no alert.
cursorData={type=3,guid="Corpse-private",lines={{leftText="Corpse of PrivateName"}}}
tick(); tick(); check(8)
SlashCmdList.ANOTHERMEDICADDON("mouseover")
cursorData=nil; tick()
cursorData={type=secret,lines=secret}; tick()
cursorData={type=3,guid=secret,lines=secret}; tick(); check(8)
SlashCmdList.ANOTHERMEDICADDON("log")
for _,f in ipairs(frames) do if type(f.text)=="string" and f.text:find("DEATH DIAGNOSTICS",1,true) then diagnostics=f.text end end
assert(diagnostics:find("ghost/death links=2",1,true))
assert(diagnostics:find("cursor corpse hovers=2",1,true))
assert(diagnostics:find("manual tooltip type=3",1,true))
assert(diagnostics:find("tooltip restricted=1",1,true))
assert(not diagnostics:find("PrivateName",1,true) and not diagnostics:find("Corpse-private",1,true))
assert(sounds>=1)
io.write("PASS: 8 expected alerts, no duplicate, exclusions, secret mock, manual probe, absent plate, late token, pause, diagnostics.\n")

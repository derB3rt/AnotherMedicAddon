-- Another Medic Addon 0.1.2 | AI-assisted development
-- Read-only public API prototype. No targeting, casting or CVar changes.
local VERSION, INTERVAL, SEED_LIMIT = "0.1.2", 0.5, 40
local active, previous, notified, lines = {}, {}, {}, {}
local enabled, sound, elapsed, lastSound = true, true, 0, -100
local eventCount, removeCount, deaths, alerts = 0, 0, 0, 0
local panel, status, logWindow, logEdit
local cache, deathLines = {}, {}
local CACHE_TTL, CACHE_LIMIT, DEATH_LIMIT = 60, 512, 120
local recentDeaths, ghostSeen = {}, {}
local ghosts, ghostMatches, corpseHovers, tooltipRestricted = 0, 0, 0, 0
local lastCursorCorpse, lastCursorKey = false, nil
local matched, playerUnmatched, otherDeaths, unknownDeaths, restrictedDeaths = 0, 0, 0, 0, 0
local confirmedTransitions, deathDropped = 0, 0
local platesText, downText, alertsText, badge, pill, statusSub, settings, icon
local gold, grey, white = {.89,.77,.49}, {.66,.68,.70}, {.97,.98,.98}
local asset = "Interface\\AddOns\\AnotherMedicAddon\\Assets\\"
local prefix = "|cff75d8c0AMA|r "
local function say(msg) print(prefix .. msg) end
local function public(v)
    if type(issecretvalue) == "function" and issecretvalue(v) then return false end
    return true
end
local function read(fn, ...)
    if type(fn) ~= "function" then return nil, "missing" end
    local ok, value = pcall(fn, ...)
    if not ok then return nil, "error" end
    if not public(value) then return nil, "secret" end
    if value == nil then return nil, "nil" end
    return value, "ok"
end
local function bool(fn, ...)
    local v, why = read(fn, ...)
    if type(v) == "boolean" then return v, why end
    return nil, why == "ok" and "type" or why
end
local function textValue(v, why)
    if v == nil then return "?" .. (why or "nil") end
    return tostring(v)
end
local function log(s)
    lines[#lines + 1] = string.format("%.1f %s", GetTime(), s)
    if #lines > 180 then table.remove(lines, 1) end
end
local function deathLog(s)
    deathLines[#deathLines+1] = string.format("%.1f %s", GetTime(), s)
    if #deathLines > DEATH_LIMIT then table.remove(deathLines,1); deathDropped = deathDropped+1 end
end
local function boundedPut(map,key,value)
    if not map[key] then
        local n,oldest,at=0,nil,math.huge
        for k,v in pairs(map) do n=n+1; if v.seen<at then oldest,at=k,v.seen end end
        if n>=CACHE_LIMIT and oldest then map[oldest]=nil end
    end
    map[key]=value
end
local function correlate(guid, order)
    local death,ghost=recentDeaths[guid],ghostSeen[guid]
    if death and ghost and not death.correlated and math.abs(death.seen-ghost.seen)<=CACHE_TTL
        and GetTime()-death.seen<=CACHE_TTL and GetTime()-ghost.seen<=CACHE_TTL then
        death.correlated=true; ghostMatches=ghostMatches+1
        deathLog(string.format("ghost/death same GUID (%s) delta=%.1fs; corpse location unknown",order,math.abs(death.seen-ghost.seen)))
    end
end
local function remember(s, state, u)
    if not s.guid then return end
    if s.friend == false or s.self == true then cache[s.guid] = nil; return end
    if s.player ~= true or s.friend ~= true or s.self ~= false then return end
    if not cache[s.guid] then
        local n, oldest, at = 0, nil, math.huge
        for k,v in pairs(cache) do n=n+1; if v.seen<at then oldest,at=k,v.seen end end
        if n>=CACHE_LIMIT and oldest then cache[oldest]=nil end
    end
    cache[s.guid] = {seen=GetTime(), state=state, token=u}
    if state=="ghost" then
        local old=ghostSeen[s.guid]
        if not old or GetTime()-old.seen>CACHE_TTL then
            ghosts=ghosts+1
            deathLog("friendly ghost observed; "..u.." (not a corpse alert)")
            boundedPut(ghostSeen,s.guid,{seen=GetTime()})
        end
        correlate(s.guid,"ghost observed")
    elseif state=="alive" then
        ghostSeen[s.guid]=nil
        recentDeaths[s.guid]=nil
    end
end
local function validToken(u)
    return public(u) and type(u) == "string" and u:match("^nameplate%d+$") ~= nil
end
local function snapshot(u)
    local s = {}
    s.exists, s.ex = bool(UnitExists, u)
    if s.exists ~= true then return s, s.exists == false and "absent" or "unknown" end
    s.player, s.pl = bool(UnitIsPlayer, u)
    if s.player ~= true then return s, s.player == false and "nonplayer" or "unknown" end
    s.friend, s.fr = bool(UnitIsFriend, "player", u)
    s.assist, s.as = bool(UnitCanAssist, "player", u)
    s.dead, s.de = bool(UnitIsDead, u)
    s.ghost, s.gh = bool(UnitIsGhost, u)
    s.feign, s.fe = bool(UnitIsFeignDeath, u)
    s.self, s.se = bool(UnitIsUnit, "player", u)
    s.party, s.pa = bool(UnitInParty, u)
    s.raid, s.ra = read(UnitInRaid, u)
    s.guid, s.gu = read(UnitGUID, u)
    if type(s.guid) ~= "string" or s.guid == "" then s.guid = nil end
    if s.self == true then return s, "self" end
    if s.friend == false then return s, "unfriendly" end
    if s.ghost == true then return s, "ghost" end
    if s.feign == true then return s, "feign" end
    if s.friend == true and s.self == false and s.dead == true and s.ghost == false and s.feign == false then
        return s, "dead"
    end
    if s.dead == false and s.ghost == false and s.feign == false and s.friend == true then return s, "alive" end
    return s, "unknown"
end
local function describe(s, state)
    return state .. " exists=" .. textValue(s.exists,s.ex) .. " player=" .. textValue(s.player,s.pl)
        .. " friend=" .. textValue(s.friend,s.fr) .. " assist=" .. textValue(s.assist,s.as)
        .. " dead=" .. textValue(s.dead,s.de) .. " ghost=" .. textValue(s.ghost,s.gh)
        .. " feign=" .. textValue(s.feign,s.fe) .. " self=" .. textValue(s.self,s.se)
        .. " party=" .. textValue(s.party,s.pa) .. " raid=" .. (s.raid ~= nil and "yes" or (s.ra == "nil" and "no" or "?" .. (s.ra or "not-read")))
        .. " guid=" .. (s.guid and "readable" or (s.gu or "not-read"))
end
-- Read only public fields of the actual cursor tooltip. Never move the cursor,
-- create hidden world queries or use tooltip data to trigger target/cast actions.
local function field(obj,key)
    if not public(obj) or type(obj)~="table" then return nil,"unavailable" end
    return read(function() return obj[key] end)
end
local function guidKind(v)
    if type(v)~="string" then return "none" end
    if v:match("^Player%-") then return "player" end
    if v:match("^Corpse%-") then return "corpse" end
    return "other"
end
local function tooltipProbe(manual)
    local data,why=read(C_TooltipInfo and C_TooltipInfo.GetWorldCursor)
    local kind,kw=field(data,"type")
    local corpseType=Enum and Enum.TooltipDataType and Enum.TooltipDataType.Corpse or 3
    if type(kind)~="number" then
        if why=="secret" or kw=="secret" then tooltipRestricted=tooltipRestricted+1 end
        lastCursorCorpse,lastCursorKey=false,nil
        if manual then
            local line="manual tooltip data="..why.." type="..kw
            deathLog(line); say(line)
        end
        return
    end
    local guid,gw=field(data,"guid")
    local ls,lw=field(data,"lines")
    local first,fw=field(ls,1)
    local title,tw=field(first,"leftText")
    -- Title is used only transiently to distinguish consecutive hovered corpses;
    -- never print or persist it, or use localized text to classify a corpse.
    local key=type(guid)=="string" and guid or (type(title)=="string" and title or nil)
    local corpse=kind==corpseType
    local detail=string.format("tooltip type=%d corpse=%s guid=%s/%s title=%s mouseover=%s; faction/range unknown",
        kind,tostring(corpse),guidKind(guid),gw,tw,textValue(bool(UnitExists,"mouseover")))
    if corpse and (not lastCursorCorpse or (key and key~=lastCursorKey)) then
        corpseHovers=corpseHovers+1; deathLog("cursor corpse observed "..detail)
    end
    lastCursorCorpse,lastCursorKey=corpse,corpse and key or nil
    if manual then deathLog("manual "..detail); say(detail) end
end
local function plateAvailable(u)
    local plate, why = read(C_NamePlate and C_NamePlate.GetNamePlateForUnit, u, false)
    if plate == nil then return false, why end
    return true, "ok"
end
local function notify(s, u)
    local key = s.guid or ("token:" .. u)
    local now = GetTime()
    local fresh = not notified[key]
    notified[key] = now
    if not fresh then return end
    alerts = alerts + 1
    local name = read(UnitName, u)
    if type(name) ~= "string" or name == "" then name = "Friendly player" end
    say("Downed player detected: " .. name .. " [nameplate; range unknown]")
    if sound and now - lastSound >= 2 and type(PlaySound) == "function" then
        local id = SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959
        pcall(PlaySound, id, "Master")
        lastSound = now
    end
end
local function inspect(u)
    local s, state = snapshot(u)
    local old = previous[u]
    local desc = describe(s, state)
    if not old or old.desc ~= desc or old.guid ~= s.guid then
        if s.player == true or state == "unknown" or (old and old.player) then log(u .. " " .. desc) end
    end
    remember(s,state,u)
    if state=="dead" and (not old or old.state~="dead" or old.guid~=s.guid) then
        confirmedTransitions=confirmedTransitions+1
        deathLog("confirmed nameplate "..u.." "..desc)
    end
    previous[u] = { desc = desc, state = state, guid = s.guid, player = s.player == true }
    if state == "alive" then
        if s.guid then notified[s.guid] = nil end
        notified["token:" .. u] = nil
    elseif state == "dead" then notify(s, u) end
    return state
end
local function refresh()
    if not status then return end
    local n,d=0,0
    for _,row in pairs(previous) do
        if row.player then n=n+1 end
        if row.state=="dead" then d=d+1 end
    end
    platesText:SetText(tostring(n)); downText:SetText(tostring(d)); alertsText:SetText(tostring(alerts))
    badge:SetText(enabled and "Active" or "Paused")
    if enabled then
        badge:SetTextColor(.24,.83,.44); pill:SetVertexColor(.06,.19,.13)
    else
        badge:SetTextColor(unpack(grey)); pill:SetVertexColor(.20,.22,.24)
    end
    if not enabled then status:SetText("Medic mode paused")
    elseif d>0 then status:SetText("Downed player detected")
    else status:SetText("Scanning for downed players") end
    if not enabled then statusSub:SetText("Detection disabled")
    elseif d>0 then statusSub:SetText("Resurrection range unknown")
    else statusSub:SetText(string.format("Ghost links: %d | Corpse hovers: %d (diag.)",ghostMatches,corpseHovers)) end
end
local function scan()
    if not enabled then return end
    local checked = {}
    for i = 1, SEED_LIMIT do checked["nameplate" .. i] = true end
    for u in pairs(active) do checked[u] = true end
    for u in pairs(checked) do
        local available = plateAvailable(u)
        if available then inspect(u)
        elseif previous[u] then
            if previous[u].player then log(u .. " unavailable; last=" .. previous[u].state) end
            previous[u] = nil
        end
    end
    local now = GetTime()
    for key, seen in pairs(notified) do if now - seen > 60 then notified[key] = nil end end
    for _,map in ipairs({cache,recentDeaths,ghostSeen}) do
        for key,row in pairs(map) do if now-row.seen>CACHE_TTL then map[key]=nil end end
    end
    tooltipProbe(false)
    refresh()
end
local function tex(parent,name,w,h,x,y,layer)
    local t=parent:CreateTexture(nil,layer or "ARTWORK")
    t:SetTexture(asset..name..".tga"); t:SetSize(w,h)
    t:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); return t
end
local function label(parent,size,x,y,color,content)
    local t=parent:CreateFontString(nil,"OVERLAY")
    t:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",size,"")
    t:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); t:SetTextColor(unpack(color))
    t:SetText(content or ""); return t
end
local function action(parent,title,w,x,y,callback)
    local b=CreateFrame("Button",nil,parent)
    b:SetSize(w,23); b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
    local bg=b:CreateTexture(nil,"BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(.16,.18,.20,1)
    local l=b:CreateFontString(nil,"OVERLAY"); l:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",11,"")
    l:SetPoint("CENTER"); l:SetTextColor(unpack(gold)); l:SetText(title)
    b:SetScript("OnEnter",function() bg:SetColorTexture(.23,.25,.27,1) end)
    b:SetScript("OnLeave",function() bg:SetColorTexture(.16,.18,.20,1) end)
    b:SetScript("OnClick",callback); return b
end
local function command(s) SlashCmdList.ANOTHERMEDICADDON(s) end
local function toggleSettings()
    if not settings then
        settings=CreateFrame("Frame",nil,UIParent)
        settings:SetSize(370,174); settings:SetPoint("CENTER"); settings:SetFrameStrata("DIALOG")
        settings:SetMovable(true); settings:EnableMouse(true); settings:SetClampedToScreen(true)
        settings:RegisterForDrag("LeftButton"); settings:SetScript("OnDragStart",settings.StartMoving)
        settings:SetScript("OnDragStop",settings.StopMovingOrSizing)
        tex(settings,"Panel",370,174,0,0,"BACKGROUND")
        label(settings,13,14,-16,gold,"ANOTHER MEDIC ADDON")
        label(settings,11,14,-40,grey,"OPTIONS / FOREVER PROTOTYPE")
        action(settings,"Toggle scanner",160,14,-65,function() command(enabled and "off" or "on") end)
        action(settings,"Toggle sound",160,190,-65,function() command("sound") end)
        action(settings,"Open diagnostics",160,14,-98,function() settings:Hide(); command("log") end)
        action(settings,"Scan now",160,190,-98,function() command("scan") end)
        action(settings,"Close",90,140,-135,function() settings:Hide() end)
        settings:Show()
    elseif settings:IsShown() then settings:Hide() else settings:Show() end
end
local function makePanel()
    if type(AnotherMedicAddonSettings)~="table" then AnotherMedicAddonSettings={} end
    panel=CreateFrame("Frame",nil,UIParent)
    panel:SetSize(370,230); panel:SetPoint("TOP",UIParent,"TOP",0,-120)
    local p=AnotherMedicAddonSettings
    if type(p.x)=="number" and type(p.y)=="number" then
        panel:ClearAllPoints(); panel:SetPoint("CENTER",UIParent,"CENTER",p.x,p.y)
    end
    if type(p.sound)=="boolean" then sound=p.sound end
    panel:SetClampedToScreen(true); panel:SetMovable(true); panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart",function(self) self:StartMoving() end)
    panel:SetScript("OnDragStop",function(self)
        self:StopMovingOrSizing()
        local x,y=self:GetCenter(); local px,py=UIParent:GetCenter()
        if x and y and px and py then
            local dx,dy=x-px,y-py
            self:ClearAllPoints(); self:SetPoint("CENTER",UIParent,"CENTER",dx,dy)
            p.x,p.y=dx,dy
        end
    end)
    tex(panel,"Panel",370,230,0,0,"BACKGROUND")
    icon=tex(panel,"Medic",24,24,12,-12)
    label(panel,13,42,-17,gold,"ANOTHER MEDIC ADDON")
    pill=tex(panel,"Pill",68,23,254,-12)
    badge=panel:CreateFontString(nil,"OVERLAY")
    badge:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",12,""); badge:SetPoint("CENTER",pill,"CENTER")
    local gear=CreateFrame("Button",nil,panel)
    gear:SetSize(26,26); gear:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-12,-10)
    local gearIcon=gear:CreateTexture(nil,"ARTWORK"); gearIcon:SetTexture(asset.."Gear.tga")
    gearIcon:SetSize(20,20); gearIcon:SetPoint("CENTER"); gearIcon:SetVertexColor(unpack(grey))
    gear:SetScript("OnEnter",function() gearIcon:SetVertexColor(unpack(gold)) end)
    gear:SetScript("OnLeave",function() gearIcon:SetVertexColor(unpack(grey)) end)
    gear:SetScript("OnClick",toggleSettings)
    local line=panel:CreateTexture(nil,"ARTWORK"); line:SetColorTexture(.22,.23,.24,1)
    line:SetSize(344,1); line:SetPoint("TOPLEFT",panel,"TOPLEFT",13,-47)
    label(panel,12,13,-61,grey,"Player plates")
    label(panel,12,132,-61,grey,"Downed")
    label(panel,12,252,-61,grey,"Alerts")
    platesText=label(panel,26,13,-82,white,"0")
    downText=label(panel,26,132,-82,white,"0")
    alertsText=label(panel,26,252,-82,white,"0")
    local field=CreateFrame("Frame",nil,panel)
    field:SetSize(344,78); field:SetPoint("TOPLEFT",panel,"TOPLEFT",13,-119)
    tex(field,"Status",344,78,0,0,"BACKGROUND")
    tex(field,"Medic",26,26,159,-6)
    status=field:CreateFontString(nil,"OVERLAY"); status:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",15,"")
    status:SetTextColor(unpack(white)); status:SetPoint("TOP",field,"TOP",0,-35)
    status:SetWidth(330); status:SetJustifyH("CENTER")
    statusSub=field:CreateFontString(nil,"OVERLAY"); statusSub:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",10,"")
    statusSub:SetTextColor(unpack(grey)); statusSub:SetPoint("TOP",status,"BOTTOM",0,-4)
    statusSub:SetWidth(328); statusSub:SetJustifyH("CENTER")
    label(panel,11,13,-209,grey,"Prototype "..VERSION)
    action(panel,"Diagnostics",88,141,-202,function() command("log") end)
    local footer=label(panel,11,290,-209,grey,"/ama")
    refresh()
end
local function dumpLog()
    if not logWindow then
        logWindow = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        logWindow:SetSize(660, 420); logWindow:SetPoint("CENTER"); logWindow:SetFrameStrata("DIALOG")
        logWindow:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
        logWindow:SetBackdropColor(0.035,0.045,0.055,0.98)
        local title = logWindow:CreateFontString(nil,"OVERLAY","GameFontNormal")
        title:SetPoint("TOPLEFT",12,-12); title:SetText("AMA diagnostics | Ctrl+A, Ctrl+C | anonymous session log")
        local close = CreateFrame("Button", nil, logWindow, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT")
        close:SetScript("OnClick", function() logWindow:Hide() end)
        local scroll = CreateFrame("ScrollFrame", nil, logWindow, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT",12,-36); scroll:SetPoint("BOTTOMRIGHT",-30,12)
        logEdit = CreateFrame("EditBox", nil, scroll)
        logEdit:SetMultiLine(true); logEdit:SetAutoFocus(false); logEdit:SetFontObject(ChatFontNormal)
        logEdit:SetWidth(610); logEdit:SetHeight(370); scroll:SetScrollChild(logEdit)
        logEdit:SetScript("OnEscapePressed",function() logEdit:ClearFocus(); logWindow:Hide() end)
    end
    local version, build, _, interface = GetBuildInfo()
    local friends, why = read(C_CVar and C_CVar.GetCVar, "nameplateShowFriends")
    local source="C_CVar"
    if friends==nil then
        local fallback, fw=read(GetCVar,"nameplateShowFriends")
        if fallback~=nil then friends,why,source=fallback,fw,"GetCVar"
        else why=why.."/"..fw end
    end
    local header = string.format("AMA %s | WoW %s build %s interface %s | friendly plates=%s (%s)\\nadded=%d removed=%d UNIT_DIED readable=%d alerts=%d\\n", VERSION, tostring(version),tostring(build),tostring(interface),textValue(friends,why),source,eventCount,removeCount,deaths,alerts)
    header=header..string.format("death GUID matches=%d unmatched player=%d other=%d unknown=%d restricted=%d confirmed plate transitions=%d death log dropped=%d\\n",matched,playerUnmatched,otherDeaths,unknownDeaths,restrictedDeaths,confirmedTransitions,deathDropped)
    header=header..string.format("ghost observations=%d ghost/death links=%d cursor corpse hovers=%d tooltip restricted=%d\\n",ghosts,ghostMatches,corpseHovers,tooltipRestricted)
    header=header.."--- DEATH DIAGNOSTICS (independent buffer; matches are not corpse/range proof) ---\\n"..table.concat(deathLines,"\\n").."\\n--- RECENT GENERAL LOG ---\\n"
    logEdit:SetText(header .. table.concat(lines,"\n")); logWindow:Show(); logEdit:SetFocus(); logEdit:HighlightText()
end
local function probe(u)
    local s, state = snapshot(u)
    local line = "manual " .. u .. " " .. describe(s,state)
    log(line); deathLog(line); say(line)
    if u=="mouseover" then tooltipProbe(true) end
end
SLASH_ANOTHERMEDICADDON1 = "/ama"
SlashCmdList.ANOTHERMEDICADDON = function(msg)
    msg = msg:lower():match("^%s*(.-)%s*$")
    if msg == "on" then enabled = true; scan(); say("Scanner enabled.")
    elseif msg == "off" then enabled = false; previous, cache, recentDeaths, ghostSeen = {}, {}, {}, {}; lastCursorCorpse,lastCursorKey=false,nil; refresh(); say("Scanner paused.")
    elseif msg == "scan" then scan(); say(enabled and "Scan complete." or "Scanner paused.")
    elseif msg == "target" or msg == "mouseover" then probe(msg)
    elseif msg == "tooltip" then tooltipProbe(true)
    elseif msg == "log" then dumpLog()
    elseif msg == "clear" then lines, deathLines = {}, {}; deathDropped=0; say("Diagnostic logs cleared.")
    elseif msg == "sound" then sound = not sound; if AnotherMedicAddonSettings then AnotherMedicAddonSettings.sound=sound end; say(sound and "Sound enabled." or "Sound disabled.")
    elseif msg == "ui" then if panel:IsShown() then panel:Hide() else panel:Show() end
    else say("/ama on | off | scan | target | mouseover | tooltip | log | clear | sound | ui") end
end
local driver = CreateFrame("Frame")
local function register(event)
    local ok = pcall(driver.RegisterEvent, driver, event)
    if not ok then log("event unavailable: " .. event) end
end
for _, event in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","NAME_PLATE_UNIT_ADDED","NAME_PLATE_UNIT_REMOVED","UNIT_DIED","UNIT_HEALTH"}) do register(event) end
driver:SetScript("OnEvent",function(_,event,u)
    if event == "PLAYER_LOGIN" then
        makePanel(); say("v" .. VERSION .. " loaded. Enable friendly nameplates manually. /ama")
    elseif event == "PLAYER_ENTERING_WORLD" then
        active, previous, notified, cache, recentDeaths, ghostSeen = {}, {}, {}, {}, {}, {}; lastCursorCorpse,lastCursorKey=false,nil; log("entering world"); refresh()
    elseif event == "NAME_PLATE_UNIT_ADDED" and validToken(u) then
        active[u] = true; eventCount = eventCount + 1
        if enabled and plateAvailable(u) then inspect(u); refresh() end
    elseif event == "NAME_PLATE_UNIT_REMOVED" and validToken(u) then
        removeCount = removeCount + 1
        local old=previous[u]
        if enabled and old and old.player then
            log(u .. " removed; last=" .. old.state)
            if old.guid and cache[old.guid] and cache[old.guid].token==u then cache[old.guid].seen=GetTime() end
            -- Only diagnose a readable same-GUID final snapshot; never alert on removal.
            local ss,st=snapshot(u)
            if ss.guid and ss.guid==old.guid and st=="dead" then
                deathLog("removal snapshot "..u.." "..describe(ss,st))
            end
        end
        active[u], previous[u] = nil, nil; refresh()
    elseif event=="UNIT_HEALTH" and enabled and validToken(u) and plateAvailable(u) then
        inspect(u); refresh()
    elseif event == "UNIT_DIED" and enabled then
        if not public(u) or type(u)~="string" then
            restrictedDeaths=restrictedDeaths+1
            return
        end
        deaths=deaths+1
        local row=cache[u]
        if u:match("^Player%-") or row then
            local old=recentDeaths[u]
            if not old or GetTime()-old.seen>2 then boundedPut(recentDeaths,u,{seen=GetTime()}) end
            correlate(u,"death event")
        end
        if row and GetTime()-row.seen<=CACHE_TTL then
            matched=matched+1
            local current=previous[row.token]
            local still=current and current.guid==u
            deathLog(string.format("UNIT_DIED GUID match %s %s last=%s age=%.1fs; diagnostic only",still and "active" or "recent",row.token,row.state,GetTime()-row.seen))
            -- Inspect only a currently available plate with the SAME readable GUID.
            if still and plateAvailable(row.token) then
                local actual=read(UnitGUID,row.token)
                if actual==u then inspect(row.token) end
            end
        elseif u:match("^Player%-") then
            playerUnmatched=playerUnmatched+1
            deathLog("UNIT_DIED player GUID unmatched; faction/location unknown")
        elseif u:match("^Creature%-") or u:match("^Pet%-") or u:match("^Vehicle%-") or u:match("^GameObject%-") then
            otherDeaths=otherDeaths+1
        else
            unknownDeaths=unknownDeaths+1
        end
        refresh()
    end
end)
driver:SetScript("OnUpdate",function(_,dt)
    if not enabled then return end
    elapsed = elapsed + dt
    if elapsed >= INTERVAL then elapsed = 0; scan() end
end)

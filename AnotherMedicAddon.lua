-- Another Medic Addon 0.1.0 | AI-assisted development
-- Read-only public API prototype. No targeting, casting or CVar changes.
local VERSION, INTERVAL, SEED_LIMIT = "0.1.0", 0.5, 40
local active, previous, notified, lines = {}, {}, {}, {}
local enabled, sound, elapsed, lastSound = true, true, 0, -100
local eventCount, removeCount, deaths, alerts = 0, 0, 0, 0
local panel, status, logWindow, logEdit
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
    previous[u] = { desc = desc, state = state, guid = s.guid, player = s.player == true }
    if state == "alive" then
        if s.guid then notified[s.guid] = nil end
        notified["token:" .. u] = nil
    elseif state == "dead" then notify(s, u) end
    return state
end
local function refresh()
    if not status then return end
    if not enabled then status:SetText("Paused | /ama on"); return end
    local n, d = 0, 0
    for _, row in pairs(previous) do
        if row.player then n = n + 1 end
        if row.state == "dead" then d = d + 1 end
    end
    status:SetText(string.format("Player plates: %d    Downed: %d\nAlerts: %d    /ama log", n, d, alerts))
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
    refresh()
end
local function makePanel()
    panel = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    panel:SetSize(250, 76); panel:SetPoint("TOP", UIParent, "TOP", 0, -120)
    panel:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    panel:SetBackdropColor(0.055,0.075,0.085,0.92); panel:SetBackdropBorderColor(0.25,0.48,0.43,1)
    panel:SetMovable(true); panel:EnableMouse(true); panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving); panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
    panel:SetClampedToScreen(true)
    local heading = panel:CreateFontString(nil,"OVERLAY","GameFontNormal")
    heading:SetPoint("TOPLEFT", 12, -9); heading:SetText("|cff75d8c0AMA|r  /  Prototype " .. VERSION)
    status = panel:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    status:SetPoint("TOPLEFT",12,-30); status:SetJustifyH("LEFT")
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
    local friends = read(C_CVar and C_CVar.GetCVar, "nameplateShowFriends")
    local header = string.format("AMA %s | WoW %s build %s interface %s | friendly plates=%s\nadded=%d removed=%d UNIT_DIED readable=%d alerts=%d\n", VERSION, tostring(version),tostring(build),tostring(interface),tostring(friends),eventCount,removeCount,deaths,alerts)
    logEdit:SetText(header .. table.concat(lines,"\n")); logWindow:Show(); logEdit:SetFocus(); logEdit:HighlightText()
end
local function probe(u)
    local s, state = snapshot(u)
    local line = "manual " .. u .. " " .. describe(s,state)
    log(line); say(line)
end
SLASH_ANOTHERMEDICADDON1 = "/ama"
SlashCmdList.ANOTHERMEDICADDON = function(msg)
    msg = msg:lower():match("^%s*(.-)%s*$")
    if msg == "on" then enabled = true; scan(); say("Scanner enabled.")
    elseif msg == "off" then enabled = false; previous = {}; refresh(); say("Scanner paused.")
    elseif msg == "scan" then scan(); say(enabled and "Scan complete." or "Scanner paused.")
    elseif msg == "target" or msg == "mouseover" then probe(msg)
    elseif msg == "log" then dumpLog()
    elseif msg == "clear" then lines = {}; say("Diagnostic log cleared.")
    elseif msg == "sound" then sound = not sound; say(sound and "Sound enabled." or "Sound disabled.")
    elseif msg == "ui" then if panel:IsShown() then panel:Hide() else panel:Show() end
    else say("/ama on | off | scan | target | mouseover | log | clear | sound | ui") end
end
local driver = CreateFrame("Frame")
local function register(event)
    local ok = pcall(driver.RegisterEvent, driver, event)
    if not ok then log("event unavailable: " .. event) end
end
for _, event in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","NAME_PLATE_UNIT_ADDED","NAME_PLATE_UNIT_REMOVED","UNIT_DIED"}) do register(event) end
driver:SetScript("OnEvent",function(_,event,u)
    if event == "PLAYER_LOGIN" then
        makePanel(); say("v" .. VERSION .. " loaded. Enable friendly nameplates manually. /ama")
    elseif event == "PLAYER_ENTERING_WORLD" then
        active, previous, notified = {}, {}, {}; log("entering world"); refresh()
    elseif event == "NAME_PLATE_UNIT_ADDED" and validToken(u) then
        active[u] = true; eventCount = eventCount + 1
        if enabled and plateAvailable(u) then inspect(u); refresh() end
    elseif event == "NAME_PLATE_UNIT_REMOVED" and validToken(u) then
        removeCount = removeCount + 1
        if enabled and previous[u] and previous[u].player then log(u .. " removed; last=" .. previous[u].state) end
        active[u], previous[u] = nil, nil; refresh()
    elseif event == "UNIT_DIED" and enabled and public(u) and type(u) == "string" then
        deaths = deaths + 1
        for token,row in pairs(previous) do
            if row.player and row.guid == u then log("UNIT_DIED matched " .. token .. "; last=" .. row.state) end
        end
    end
end)
driver:SetScript("OnUpdate",function(_,dt)
    if not enabled then return end
    elapsed = elapsed + dt
    if elapsed >= INTERVAL then elapsed = 0; scan() end
end)

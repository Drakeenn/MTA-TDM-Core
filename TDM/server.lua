-- ===== Team Deathmatch (server) =====
local LIMIT = 100 -- kill limit per team

-- Each lobby has its own dimension, so players of different lobbies never see each other
local lobbies = {
    m4      = { title = "M4",     weapon = 31, dim = 11 },
    ak      = { title = "AK-47",  weapon = 30, dim = 12 },
    uzi     = { title = "UZI",    weapon = 28, dim = 13 },
    oneshot = { title = "1 Shot", weapon = 24, dim = 14, oneshot = true }, -- Deagle, one hit = kill
}

-- Maps rotate after every round.
-- Each team has one base point {x, y, z, rotation}; players spawn randomly around it (+-5 units).
-- To add a map: stand where you want and type /getpos, then copy the numbers here.
local maps = {
    { name = "DrA Arena", file = "tdma-DrA-Arena.map",
      spawns = {
        red  = { {366.0, 423.7, 4.6, 0}, {366.0, 431.7, 4.6, 0}, {366.0, 440.3, 4.6, 0}, {366.0, 448.5, 4.6, 0}, {356.5, 442.2, 4.6, 90} },
        blue = { {170.4, 466.7, 4.5, 180}, {170.4, 441.4, 4.5, 180}, {170.4, 458.9, 4.5, 180}, {180.2, 448.2, 4.5, 270}, {170.4, 450.2, 4.5, 180} },
      } },
    { name = "LS Airport",
      red  = { 1920, -2330, 13.5, 90 },
      blue = { 2000, -2330, 13.5, 270 } },
    { name = "Ocean Docks",
      red  = { 2700, -2400, 13.6, 90 },
      blue = { 2780, -2400, 13.6, 270 } },
    { name = "Verdant Meadows",
      red  = { 330, 2505, 16.5, 90 },
      blue = { 470, 2505, 16.5, 270 } },
}

local defaultSkin = { red = 114, blue = 105 }

local teams = {
    red  = createTeam("Red", 255, 40, 40),
    blue = createTeam("Blue", 40, 120, 255),
}

local scores, lobbyMap = {}, {}
for name in pairs(lobbies) do
    scores[name] = { red = 0, blue = 0 }
    lobbyMap[name] = 1
end

-- Loads the objects and health/armor pickups of a .map file into every lobby's dimension.
-- (Weapon pickups are skipped on purpose, so each lobby keeps its own weapon.)
local function readAll(file)
    if not fileExists(file) then
        outputDebugString("TDM: file not found: " .. file .. " (put it next to server.lua inside the resource folder)", 1)
        return nil
    end
    local fh = fileOpen(file, true)
    if not fh then
        outputDebugString("TDM: could not open " .. file, 1)
        return nil
    end
    local text = fileRead(fh, fileGetSize(fh))
    fileClose(fh)
    return text
end

local function parseTags(text, tag)
    local list = {}
    for body in text:gmatch("<" .. tag .. "%s+(.-)/?>") do
        local attrs = {}
        for k, v in body:gmatch('([%w_]+)%s*=%s*"([^"]*)"') do attrs[k] = v end
        list[#list + 1] = attrs
    end
    return list
end

local function loadMapFile(file)
    local text = readAll(file)
    if not text then return end
    local objects = parseTags(text, "object")
    local pickups = parseTags(text, "pickup")
    local objCount, pickCount = 0, 0
    for _, lobby in pairs(lobbies) do
        for _, a in ipairs(objects) do
            local o = createObject(tonumber(a.model) or 1337, tonumber(a.posX) or 0, tonumber(a.posY) or 0, tonumber(a.posZ) or 0,
                tonumber(a.rotX) or 0, tonumber(a.rotY) or 0, tonumber(a.rotZ) or 0)
            if o then setElementDimension(o, lobby.dim) objCount = objCount + 1 end
        end
        for _, a in ipairs(pickups) do
            local id = (a.type == "Health" and 0) or (a.type == "Armor" and 1) or nil
            if id then
                local pk = createPickup(tonumber(a.posX), tonumber(a.posY), tonumber(a.posZ), id,
                    tonumber(a.amount) or 50, tonumber(a.respawn) or 30000)
                if pk then setElementDimension(pk, lobby.dim) pickCount = pickCount + 1 end
            end
        end
    end
    outputDebugString("TDM: loaded " .. file .. " | objects: " .. #objects .. " x " .. 4 .. " lobbies (created " .. objCount .. "), pickups created: " .. pickCount)
end

for _, m in ipairs(maps) do
    if m.file then loadMapFile(m.file) end
end

addEvent("tdm:join", true)
addEvent("tdm:setSkin", true)

local function lobbyPlayers(l)
    local list = {}
    for _, p in ipairs(getElementsByType("player")) do
        if getElementData(p, "tdm.lobby") == l then list[#list + 1] = p end
    end
    return list
end

local function teamCount(l, t)
    local n = 0
    for _, p in ipairs(lobbyPlayers(l)) do
        if getElementData(p, "tdm.team") == t then n = n + 1 end
    end
    return n
end

local function sendScore(l)
    for _, p in ipairs(lobbyPlayers(l)) do
        triggerClientEvent(p, "tdm:score", p, l, scores[l].red, scores[l].blue, LIMIT, maps[lobbyMap[l]].name)
    end
end

local function spawnIn(p)
    local l = getElementData(p, "tdm.lobby")
    local t = getElementData(p, "tdm.team")
    if not l or not t then return end
    local m = maps[lobbyMap[l]]
    local x, y, z, r
    if m.spawns then
        local sp = m.spawns[t][math.random(#m.spawns[t])]
        x, y, z, r = sp[1] + math.random(-1, 1), sp[2] + math.random(-1, 1), sp[3], sp[4]
    else
        local b = m[t]
        x, y, z, r = b[1] + math.random(-5, 5), b[2] + math.random(-5, 5), b[3], b[4]
    end
    local skin = getElementData(p, "tdm.skin") or defaultSkin[t]
    spawnPlayer(p, x, y, z, r, skin, 0, lobbies[l].dim, teams[t])
    setElementHealth(p, 100)
    setPedArmor(p, 0)
    takeAllWeapons(p)
    giveWeapon(p, lobbies[l].weapon, 9999, true)
    fadeCamera(p, true)
    setCameraTarget(p, p)
end

local function joinLobby(p, l)
    if not lobbies[l] then return end
    local old = getElementData(p, "tdm.lobby")
    setElementData(p, "tdm.lobby", nil)
    setElementData(p, "tdm.team", nil)
    local t = (teamCount(l, "red") <= teamCount(l, "blue")) and "red" or "blue"
    setElementData(p, "tdm.lobby", l)
    setElementData(p, "tdm.team", t)
    setElementData(p, "tdm.kills", 0)
    setElementData(p, "tdm.deaths", 0)
    spawnIn(p)
    outputChatBox("You joined lobby " .. lobbies[l].title .. " | Team: " .. t:upper() .. " | Map: " .. maps[lobbyMap[l]].name, p, 255, 255, 0)
    sendScore(l)
    if old and old ~= l then sendScore(old) end
end

addEventHandler("tdm:join", root, function(l)
    joinLobby(client, l)
end)

addEventHandler("tdm:setSkin", root, function(skin)
    skin = tonumber(skin)
    if not skin then return end
    if setElementModel(client, skin) then -- returns false for invalid skin ids
        setElementData(client, "tdm.skin", skin)
    end
end)

local function startNextMap(l)
    scores[l].red, scores[l].blue = 0, 0
    lobbyMap[l] = lobbyMap[l] % #maps + 1
    for _, p in ipairs(lobbyPlayers(l)) do
        outputChatBox("Next map: " .. maps[lobbyMap[l]].name, p, 0, 200, 255)
        spawnIn(p)
    end
    sendScore(l)
end

local function winRound(l, winner)
    for _, p in ipairs(lobbyPlayers(l)) do
        outputChatBox("Team " .. winner:upper() .. " won the match! Next map in 5 seconds.", p, 0, 255, 0)
    end
    setTimer(startNextMap, 5000, 1, l)
end

addEventHandler("onPlayerWasted", root, function(ammo, killer)
    local victim = source
    local l = getElementData(victim, "tdm.lobby")
    if not l then return end
    setElementData(victim, "tdm.deaths", (getElementData(victim, "tdm.deaths") or 0) + 1)

    if killer and isElement(killer) and getElementType(killer) == "player" and killer ~= victim
       and getElementData(killer, "tdm.lobby") == l then
        local kt = getElementData(killer, "tdm.team")
        if kt and kt ~= getElementData(victim, "tdm.team") then
            setElementData(killer, "tdm.kills", (getElementData(killer, "tdm.kills") or 0) + 1)
            scores[l][kt] = scores[l][kt] + 1
            sendScore(l)
            if scores[l][kt] == LIMIT then winRound(l, kt) end
        end
    end

    setTimer(function()
        if isElement(victim) and getElementData(victim, "tdm.lobby") == l then spawnIn(victim) end
    end, 2000, 1)
end)

addEventHandler("onPlayerDamage", root, function(attacker, weapon, bodypart, loss)
    local victim = source
    local l = getElementData(victim, "tdm.lobby")
    if not l or not attacker or not isElement(attacker) or getElementType(attacker) ~= "player" then return end
    if attacker == victim then return end

    -- no friendly fire
    if getElementData(attacker, "tdm.team") == getElementData(victim, "tdm.team") then
        cancelEvent()
        return
    end

    -- 1-shot lobby: any hit with the lobby weapon kills
    if lobbies[l].oneshot and weapon == lobbies[l].weapon then
        killPed(victim, attacker, weapon, bodypart)
    end
end)

addEventHandler("onPlayerQuit", root, function()
    local l = getElementData(source, "tdm.lobby")
    setElementData(source, "tdm.lobby", nil)
    if l then sendScore(l) end
end)

-- ===== Commands =====
-- /m4 /ak /uzi /oneshot -> join that lobby directly
for name in pairs(lobbies) do
    addCommandHandler(name, function(p) joinLobby(p, name) end)
end

addCommandHandler("leavelobby", function(p)
    local l = getElementData(p, "tdm.lobby")
    if not l then return end
    setElementData(p, "tdm.lobby", nil)
    setElementData(p, "tdm.team", nil)
    setElementDimension(p, 0)
    setPlayerTeam(p, nil)
    takeAllWeapons(p)
    sendScore(l)
    triggerClientEvent(p, "tdm:score", p, nil, 0, 0, LIMIT, "")
end)

-- Admin: skip to the next map in your lobby
addCommandHandler("nextmap", function(p)
    if not hasObjectPermissionTo(p, "function.kickPlayer", false) then return end
    local l = getElementData(p, "tdm.lobby")
    if l then startNextMap(l) end
end)

-- Prints your position in the format used by the maps table
addCommandHandler("getpos", function(p)
    local x, y, z = getElementPosition(p)
    local _, _, rz = getElementRotation(p)
    outputChatBox(string.format("{ %.1f, %.1f, %.1f, %d }", x, y, z, rz), p, 255, 255, 0)
end)
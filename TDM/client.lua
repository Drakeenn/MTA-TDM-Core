-- ===== Team Deathmatch (client) =====
addEvent("tdm:score", true)

local sw, sh = guiGetScreenSize()
local f = math.max(0.75, math.min(1.6, sh / 1080)) -- UI scale

local ACCENT = { 88, 101, 242 }
local lobbyList = {
    { id = "m4",      title = "M4",     sub = "Assault rifle",     col = { 235, 87, 87 } },
    { id = "ak",      title = "AK-47",  sub = "Heavy damage",      col = { 242, 153, 74 } },
    { id = "uzi",     title = "UZI",    sub = "Fast fire rate",    col = { 47, 190, 142 } },
    { id = "oneshot", title = "1 SHOT", sub = "One hit, one kill", col = { 155, 89, 245 } },
}
local presets = { 0, 105, 107, 114, 121, 280, 285, 292 }
local invalidSkin = { [3]=1, [4]=1, [5]=1, [6]=1, [8]=1, [42]=1, [65]=1, [74]=1, [86]=1, [119]=1, [149]=1, [208]=1, [273]=1 }

local panel = { open = false, tab = 1, skin = 114 }
local hits = {}

-- ===== Rounded rectangles (SVG, cached) =====
local svgCache = {}
local function rr(x, y, w, h, r, color)
    w, h, r = math.floor(w + 0.5), math.floor(h + 0.5), math.floor(r + 0.5)
    if w <= 0 or h <= 0 then return end
    r = math.max(0, math.min(r, math.floor(math.min(w, h) / 2)))
    local key = w .. "x" .. h .. "x" .. r
    local svg = svgCache[key]
    if svg == nil then
        svg = false
        if svgCreate then
            svg = svgCreate(w, h, string.format(
                '<svg width="%d" height="%d" xmlns="http://www.w3.org/2000/svg"><rect width="%d" height="%d" rx="%d" ry="%d" fill="#ffffff"/></svg>',
                w, h, w, h, r, r)) or false
        end
        svgCache[key] = svg
    end
    if svg then
        dxDrawImage(x, y, w, h, svg, 0, 0, 0, color)
    else
        dxDrawRectangle(x, y, w, h, color) -- fallback for old clients
    end
end

local function closePanel()
    panel.open = false
    showCursor(false)
end

local function togglePanel()
    panel.open = not panel.open
    showCursor(panel.open)
end

bindKey("F5", "down", togglePanel)
addCommandHandler("panel", togglePanel)
addCommandHandler("tdm", togglePanel)

local function setSkin(v, dir)
    dir = dir or 1
    v = math.max(0, math.min(312, v))
    while invalidSkin[v] do v = v + dir end
    v = math.max(0, math.min(312, v))
    panel.skin = v
    triggerServerEvent("tdm:setSkin", localPlayer, v)
end

local function lobbyCount(id)
    local n = 0
    for _, p in ipairs(getElementsByType("player")) do
        if getElementData(p, "tdm.lobby") == id then n = n + 1 end
    end
    return n
end

-- ===== Kill counter / HUD =====
local hud = { lobby = nil, red = 0, blue = 0, limit = 100, map = "" }
addEventHandler("tdm:score", root, function(l, red, blue, limit, map)
    hud.lobby, hud.red, hud.blue, hud.limit, hud.map = l, red, blue, limit, map or ""
end)

local function drawHud()
    if not hud.lobby then
        rr(12 * f, sh - 44 * f, 250 * f, 30 * f, 15 * f, tocolor(16, 18, 26, 200))
        dxDrawText("Press F5 to open the lobby menu", 12 * f, sh - 44 * f, 262 * f, sh - 14 * f,
            tocolor(255, 255, 255, 220), 0.95 * f, "default-bold", "center", "center")
        return
    end

    local cx = sw / 2
    local W, H, pad, midW = 440 * f, 62 * f, 6 * f, 72 * f
    local x, y = cx - W / 2, 14 * f
    local blockW, blockH = (W - pad * 2 - midW) / 2, H - pad * 2

    -- container
    rr(x, y, W, H, 18 * f, tocolor(14, 16, 24, 225))

    -- red block
    rr(x + pad, y + pad, blockW, blockH, 13 * f, tocolor(214, 56, 56, 240))
    dxDrawText("RED", x + pad + 14 * f, y + pad, x + pad + blockW, y + pad + blockH, tocolor(255, 255, 255, 170), 0.85 * f, "default-bold", "left", "center")
    dxDrawText(tostring(hud.red), x + pad, y + pad, x + pad + blockW - 14 * f, y + pad + blockH, tocolor(255, 255, 255), 2.1 * f, "default-bold", "right", "center")

    -- blue block
    local bx = x + pad + blockW + midW
    rr(bx, y + pad, blockW, blockH, 13 * f, tocolor(46, 108, 228, 240))
    dxDrawText("BLUE", bx, y + pad, bx + blockW - 14 * f, y + pad + blockH, tocolor(255, 255, 255, 170), 0.85 * f, "default-bold", "right", "center")
    dxDrawText(tostring(hud.blue), bx + 14 * f, y + pad, bx + blockW, y + pad + blockH, tocolor(255, 255, 255), 2.1 * f, "default-bold", "left", "center")

    -- center: limit
    dxDrawText("FIRST TO", x + pad + blockW, y + pad, x + pad + blockW + midW, y + pad + blockH / 2 + 4 * f, tocolor(150, 156, 178), 0.75 * f, "default-bold", "center", "bottom")
    dxDrawText(tostring(hud.limit), x + pad + blockW, y + pad + blockH / 2 - 2 * f, x + pad + blockW + midW, y + pad + blockH, tocolor(255, 255, 255), 1.5 * f, "default-bold", "center", "center")

    -- progress bars toward the limit
    local barY, barH = y + H + 7 * f, 6 * f
    local trackW = blockW
    local rx, bxx = x + pad, bx
    rr(rx, barY, trackW, barH, 3 * f, tocolor(14, 16, 24, 200))
    rr(bxx, barY, trackW, barH, 3 * f, tocolor(14, 16, 24, 200))
    local rf = math.floor(trackW * math.min(1, hud.red / hud.limit))
    local bf = math.floor(trackW * math.min(1, hud.blue / hud.limit))
    if rf > 0 then rr(rx, barY, rf, barH, 3 * f, tocolor(214, 56, 56, 255)) end
    if bf > 0 then rr(bxx + trackW - bf, barY, bf, barH, 3 * f, tocolor(46, 108, 228, 255)) end

    -- map name pill
    local py = barY + barH + 9 * f
    rr(cx - 110 * f, py, 220 * f, 26 * f, 13 * f, tocolor(14, 16, 24, 205))
    dxDrawText(hud.map, cx - 110 * f, py, cx + 110 * f, py + 26 * f, tocolor(255, 255, 255, 230), 0.95 * f, "default-bold", "center", "center")

    -- personal kills / deaths
    local k = getElementData(localPlayer, "tdm.kills") or 0
    local d = getElementData(localPlayer, "tdm.deaths") or 0
    local ky = py + 32 * f
    rr(cx - 90 * f, ky, 180 * f, 26 * f, 13 * f, tocolor(14, 16, 24, 205))
    dxDrawText("KILLS  " .. k .. "     DEATHS  " .. d, cx - 90 * f, ky, cx + 90 * f, ky + 26 * f, tocolor(190, 196, 215), 0.9 * f, "default-bold", "center", "center")
end

-- ===== Panel =====
local function drawPanel()
    hits = {}
    local W, H = 560 * f, 430 * f
    local x, y = (sw - W) / 2, (sh - H) / 2
    local mx, my = getCursorPosition()
    if mx then mx, my = mx * sw, my * sh else mx, my = -1, -1 end

    local function btn(bx, by, bw, bh, col, fn, text, scale, radius)
        local hov = mx >= bx and mx <= bx + bw and my >= by and my <= by + bh
        local k = hov and 22 or 0
        rr(bx, by, bw, bh, (radius or 11) * f, tocolor(math.min(255, col[1] + k), math.min(255, col[2] + k), math.min(255, col[3] + k), hov and 255 or 225))
        if text then
            dxDrawText(text, bx, by, bx + bw, by + bh, tocolor(255, 255, 255), (scale or 1.1) * f, "default-bold", "center", "center")
        end
        hits[#hits + 1] = { bx, by, bw, bh, fn }
        return hov
    end

    -- background + window
    dxDrawRectangle(0, 0, sw, sh, tocolor(0, 0, 0, 130))
    rr(x, y, W, H, 22 * f, tocolor(16, 18, 26, 250))
    dxDrawText("TEAM DEATHMATCH", x + 28 * f, y + 20 * f, x + W, y + 58 * f, tocolor(255, 255, 255), 1.7 * f, "default-bold", "left", "center")
    rr(x + 28 * f, y + 60 * f, 54 * f, 4 * f, 2 * f, tocolor(ACCENT[1], ACCENT[2], ACCENT[3], 255))
    btn(x + W - 56 * f, y + 20 * f, 32 * f, 32 * f, { 52, 56, 74 }, closePanel, "X", 1.0, 16)

    -- tabs
    local tabs = { "LOBBIES", "SKINS" }
    for i, t in ipairs(tabs) do
        local col = (panel.tab == i) and ACCENT or { 36, 39, 54 }
        btn(x + 28 * f + (i - 1) * 134 * f, y + 80 * f, 126 * f, 34 * f, col, function() panel.tab = i end, t, 1.0, 17)
    end

    local top = y + 134 * f
    if panel.tab == 1 then
        local gap = 20 * f
        local cw = (W - gap * 3) / 2
        local ch = 110 * f
        for i, b in ipairs(lobbyList) do
            local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
            local cx = x + gap + col * (cw + gap)
            local cy = top + row * (ch + gap)
            btn(cx, cy, cw, ch, { 30, 33, 46 }, function()
                triggerServerEvent("tdm:join", localPlayer, b.id)
                closePanel()
            end, nil, nil, 16)
            rr(cx + 12 * f, cy + 16 * f, 5 * f, ch - 32 * f, 3 * f, tocolor(b.col[1], b.col[2], b.col[3], 255))
            dxDrawText(b.title, cx + 30 * f, cy + 12 * f, cx + cw, cy + 52 * f, tocolor(255, 255, 255), 1.7 * f, "default-bold", "left", "center")
            dxDrawText(b.sub, cx + 30 * f, cy + 52 * f, cx + cw, cy + 74 * f, tocolor(170, 175, 195), 1.0 * f, "default-bold", "left", "center")
            dxDrawText(lobbyCount(b.id) .. " players", cx + 30 * f, cy + 76 * f, cx + cw, cy + 100 * f, tocolor(b.col[1], b.col[2], b.col[3], 255), 1.0 * f, "default-bold", "left", "center")
        end
    else
        dxDrawText("SKIN ID", x, top, x + W, top + 24 * f, tocolor(170, 175, 195), 1.0 * f, "default-bold", "center", "center")
        dxDrawText(tostring(panel.skin), x, top + 24 * f, x + W, top + 94 * f, tocolor(255, 255, 255), 3.4 * f, "default-bold", "center", "center")
        local bw, bh, g = 80 * f, 42 * f, 12 * f
        local total = bw * 4 + g * 3
        local bx = x + (W - total) / 2
        local by = top + 104 * f
        btn(bx, by, bw, bh, { 36, 39, 54 }, function() setSkin(panel.skin - 10, -1) end, "-10", 1.1, 14)
        btn(bx + (bw + g), by, bw, bh, ACCENT, function() setSkin(panel.skin - 1, -1) end, "<", 1.1, 14)
        btn(bx + (bw + g) * 2, by, bw, bh, ACCENT, function() setSkin(panel.skin + 1, 1) end, ">", 1.1, 14)
        btn(bx + (bw + g) * 3, by, bw, bh, { 36, 39, 54 }, function() setSkin(panel.skin + 10, 1) end, "+10", 1.1, 14)

        dxDrawText("QUICK PICKS", x, by + 60 * f, x + W, by + 82 * f, tocolor(170, 175, 195), 1.0 * f, "default-bold", "center", "center")
        local pw, pg = 56 * f, 8 * f
        local ptotal = #presets * pw + (#presets - 1) * pg
        local px = x + (W - ptotal) / 2
        for i, id in ipairs(presets) do
            btn(px + (i - 1) * (pw + pg), by + 88 * f, pw, 36 * f, { 30, 33, 46 }, function() setSkin(id) end, tostring(id), 1.0, 12)
        end
    end

    dxDrawText("F5 - open / close", x, y + H - 30 * f, x + W, y + H - 6 * f, tocolor(120, 125, 145), 0.95 * f, "default-bold", "center", "center")
end

addEventHandler("onClientClick", root, function(button, state)
    if not panel.open or button ~= "left" or state ~= "down" then return end
    local mx, my = getCursorPosition()
    if not mx then return end
    mx, my = mx * sw, my * sh
    for _, h in ipairs(hits) do
        if mx >= h[1] and mx <= h[1] + h[3] and my >= h[2] and my <= h[2] + h[4] then
            h[5]()
            return
        end
    end
end)

addEventHandler("onClientRender", root, function()
    drawHud()
    if panel.open then drawPanel() end
end)
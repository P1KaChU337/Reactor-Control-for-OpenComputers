-- Заставка при запуске: логотип-атом (орбиты прорисовываются, электроны летают), крупная надпись
-- REACTOR CONTROL (буквы появляются по одной со вспышкой), сайт и автор, полоса загрузки.
-- Рисуется вместо главного экрана DURATION секунд анимации (после загрузки); защита в это время уже работает.
-- Нажатие на экран или клавиша — пропустить.
local unicode = require("unicode")
local braille = require("ui.braille")

local M = {}

M.DURATION = 4.5

local BIT = {{0x01, 0x08}, {0x02, 0x10}, {0x04, 0x20}, {0x40, 0x80}}

-- Холст в точках: set(x, y) с 0; cells() -> {[cy][cx] = маска}
local function canvas(w, h)
    local c = {w = w, h = h, cells = {}}
    function c.set(x, y)
        x, y = math.floor(x + 0.5), math.floor(y + 0.5)
        if x < 0 or y < 0 or x >= w or y >= h then return end
        local cx, cy = x // 2 + 1, y // 4 + 1
        local row = c.cells[cy]
        if not row then row = {} c.cells[cy] = row end
        row[cx] = (row[cx] or 0) | BIT[y % 4 + 1][x % 2 + 1]
    end
    return c
end

local drawSite
local function drawCanvas(buffer, x, y, cv, color, bg)
    for cy, row in pairs(cv.cells) do
        for cx, mask in pairs(row) do
            if mask > 0 then buffer.set(x + cx - 1, y + cy - 1, bg, color, braille.char(mask)) end
        end
    end
end

-------------------------------------------------------------------------------
-- Логотип: атом 64x64 точки (32x16 ячеек)

local LW, LH = 64, 64
local CX, CY = 31.5, 31.5
local RX, RY = 30, 9
local ORBITS = {0, math.pi / 3, 2 * math.pi / 3}

local function orbitPoint(k, a)
    local rot = ORBITS[k]
    local ex, ey = RX * math.cos(a), RY * math.sin(a)
    return CX + ex * math.cos(rot) - ey * math.sin(rot), CY + ex * math.sin(rot) + ey * math.cos(rot)
end

-- Орбиты, прорисованные на долю frac (0..1)
local orbitCache = {}
local function orbits(frac)
    local key = math.floor(frac * 20 + 0.5)
    if orbitCache[key] then return orbitCache[key] end
    local cv = canvas(LW, LH)
    local steps = 360
    for k = 1, #ORBITS do
        for i = 0, math.floor(steps * key / 20) do
            local px, py = orbitPoint(k, i / steps * 2 * math.pi + k)
            cv.set(px, py)
        end
    end
    orbitCache[key] = cv
    return cv
end

local nucleusCv
local function nucleus()
    if nucleusCv then return nucleusCv end
    nucleusCv = canvas(LW, LH)
    for y = -5, 5 do
        for x = -5, 5 do
            if x * x + y * y <= 22 then nucleusCv.set(CX + x, CY + y) end
        end
    end
    return nucleusCv
end

-------------------------------------------------------------------------------
-- Буквы 10x12 точек (5x3 ячейки)

local O = {"..######..", ".########.", "###....###", "###....###", "###....###", "###....###",
           "###....###", "###....###", "###....###", "###....###", ".########.", "..######.."}
local LETTERS = {
    R = {"########..", "#########.", "###....###", "###....###", "###....###", "#########.",
         "########..", "###..###..", "###...###.", "###....###", "###....###", "###....###"},
    E = {"##########", "##########", "###.......", "###.......", "###.......", "########..",
         "########..", "###.......", "###.......", "###.......", "##########", "##########"},
    A = {"...####...", "..######..", ".###..###.", "###....###", "###....###", "###....###",
         "##########", "##########", "###....###", "###....###", "###....###", "###....###"},
    C = {"..#######.", ".#########", "###.....##", "###.......", "###.......", "###.......",
         "###.......", "###.......", "###.......", "###.....##", ".#########", "..#######."},
    T = {"##########", "##########", "...####...", "...####...", "...####...", "...####...",
         "...####...", "...####...", "...####...", "...####...", "...####...", "...####..."},
    O = O,
    N = {"###....###", "####...###", "#####..###", "######.###", "###.######", "###..#####",
         "###...####", "###....###", "###....###", "###....###", "###....###", "###....###"},
    L = {"###.......", "###.......", "###.......", "###.......", "###.......", "###.......",
         "###.......", "###.......", "###.......", "###.......", "##########", "##########"},
}
local letterCache = {}
local function letter(ch)
    if not letterCache[ch] then letterCache[ch] = braille.image(LETTERS[ch]) end
    return letterCache[ch]
end

local TITLE = "REACTOR CONTROL"
-- цвета строк ячеек (сверху вниз): REACTOR — золото, CONTROL — лёд
local WARM = {0xffdb00, 0xffb600, 0xff9200}
local COLD = {0x99ffff, 0x33dbff, 0x3392ff}

local function drawTitle(buffer, y, shown, flashIdx)
    local n = 0
    local w = 0
    for i = 1, #TITLE do w = w + (TITLE:sub(i, i) == " " and 4 or 6) end
    local x = math.floor((160 - w + 1) / 2) + 1
    for i = 1, #TITLE do
        local ch = TITLE:sub(i, i)
        if ch == " " then
            x = x + 4
        else
            n = n + 1
            if n <= shown then
                local img = letter(ch)
                local pal = i <= 7 and WARM or COLD
                for cy = 1, img.h do
                    local color = n == flashIdx and 0xffffff or pal[cy]
                    for cx = 1, img.w do
                        local g = img[cy][cx]
                        if g ~= "⠀" then buffer.set(x + cx - 1, y + cy - 1, 0x000000, color, g) end
                    end
                end
            end
            x = x + 6
        end
    end
end

local function center(buffer, y, color, s)
    local w = unicode.wlen and unicode.wlen(s) or unicode.len(s)
    buffer.drawText(math.floor((160 - w) / 2) + 1, y, color, s)
end

-------------------------------------------------------------------------------
-- Сайт мелким брайль-шрифтом: строчные буквы 6x8 точек (w — 8), меньше букв названия

local SMALL = {
    w = {"........", "........", "##....##", "##....##", "##.##.##", "##.##.##", "########", ".##..##."},
    p = {"......", "......", "#####.", "######", "##..##", "######", "#####.", "##...."},
    z = {"......", "......", "######", "######", "...##.", "..##..", "######", "######"},
    a = {"......", "......", ".####.", "....##", ".#####", "##..##", "##..##", ".#####"},
    s = {"......", "......", ".#####", "##....", ".####.", "....##", "....##", "#####."},
    u = {"......", "......", "##..##", "##..##", "##..##", "##..##", "##.###", ".##.##"},
    ["."] = {"..", "..", "..", "..", "..", "..", "##", "##"},
}
local SITE = "www.pzapps.uz"
local siteCv
local function siteCanvas()
    if siteCv then return siteCv end
    local w = 0
    for i = 1, #SITE do w = w + #SMALL[SITE:sub(i, i)][1] + 2 end
    w = w - 2
    siteCv = canvas(w, 8)
    local x = 0
    for i = 1, #SITE do
        local g = SMALL[SITE:sub(i, i)]
        for y = 1, 8 do
            for dx = 1, #g[y] do
                if g[y]:sub(dx, dx) == "#" then siteCv.set(x + dx - 1, y - 1) end
            end
        end
        x = x + #g[1] + 2
    end
    siteCv.cellsW = math.ceil(w / 2)
    return siteCv
end

-- k — проявление 0..1; блик бежит слева направо
drawSite = function(buffer, y, k, t)
    local cv = siteCanvas()
    local x0 = math.floor((160 - cv.cellsW) / 2) + 1
    -- фиолетовый, проявляется из тёмного; блик — светло-розовый и белый
    local base = k < 0.4 and 0x330040 or k < 0.8 and 0x660080 or 0xcc49ff
    local shine = (t * 30) % (cv.cellsW + 30) - 10
    for cy, row in pairs(cv.cells) do
        for cx, mask in pairs(row) do
            local d = math.abs(cx - shine)
            local color = k >= 1 and (d < 1.5 and 0xffffff or d < 3 and 0xffb6ff) or base
            buffer.set(x0 + cx - 1, y + cy - 1, 0x000000, color, braille.char(mask))
        end
    end
end

-------------------------------------------------------------------------------

-- t — секунды с начала заставки
function M.draw(ui, t)
    local buffer = ui.buffer
    buffer.drawRectangle(1, 1, 160, 50, 0x000000, 0x000000, " ")
    local lx, ly = 65, 7

    -- орбиты прорисовываются за первую секунду
    drawCanvas(buffer, lx, ly, orbits(math.min(1, t / 1.0)), 0x3392ff, 0x000000)
    -- ядро пульсирует
    local pulse = (math.floor(t * 4) % 2 == 0) and 0x66ff33 or 0xccff66
    drawCanvas(buffer, lx, ly, nucleus(), pulse, 0x000000)
    -- электроны: по одному на орбите, разные скорости
    if t > 0.4 then
        for k = 1, #ORBITS do
            local px, py = orbitPoint(k, t * (2.2 + k * 0.5) + k * 2)
            local cx, cy = lx + math.floor(px / 2), ly + math.floor(py / 4)
            buffer.set(cx, cy, 0x000000, ({0xffffff, 0xffdb00, 0x99ffff})[k], "●")
        end
    end

    -- буквы по одной, только что появившаяся вспыхивает белым
    local letters = 14
    local T0, STEP = 0.3, 0.045
    local shown = t < T0 and 0 or math.min(letters, math.floor((t - T0) / STEP) + 1)
    local flash = t >= T0 and shown or nil
    if t > T0 + letters * STEP + 0.1 then flash = nil end
    drawTitle(buffer, 26, shown, flash)

    -- сайт брайлем проявляется, по нему пробегает блик; ниже автор
    if t > 1.2 then
        local k = math.min(1, (t - 1.2) / 0.5)
        drawSite(buffer, 31, k, t)
        local dim = k < 0.4 and 0x222222 or k < 0.8 and 0x555555 or 0x999999
        center(buffer, 35, dim, "Автор: P1KaChU337")
    end

    -- полоса загрузки
    local barW = 40
    local bx = math.floor((160 - barW) / 2) + 1
    local fill = math.floor(math.min(1, t / (M.DURATION - 0.4)) * barW)
    buffer.drawText(bx, 41, 0x222222, string.rep("⣤", barW))
    if fill > 0 then buffer.drawText(bx, 41, 0x33dbff, string.rep("⣤", fill)) end
    center(buffer, 43, 0x444444, "v" .. ui.app.VERSION)
    -- пока идёт загрузка — что сейчас делается
    if ui.splashLoading and ui.splashText then center(buffer, 45, 0x666666, ui.splashText) end
end

return M

-- Новогодняя сцена главного экрана (тема "newyear").
--   M.background — сразу после картинки фона, до виджетов: звёздное небо с градиентом, луна,
--                  заснеженные холмы на поле и снежная земля внизу экрана;
--   M.draw       — после всего: снег на виджетах, ёлки, гирлянда, падающий снег, поздравление.
-- Всё рисуется только в свободные клетки фона, поэтому ничего не закрывает.
-- Анимация (мерцание звёзд, гирлянда, снег) идёт вместе с перерисовкой часов — раз в секунду.
local unicode = require("unicode")
local braille = require("ui.braille")

local M = {}

-- Шаг анимации, с: гирлянда, мерцание звёзд и падение снега двигаются раз в шаг
M.STEP = 0.5
local function tick(now) return math.floor(now / M.STEP + 1e-6) end

local SNOW = 0xffffff
local BLANK = {[" "] = true, ["⠀"] = true}
local BULBS = {0xff2424, 0xffd700, 0x33ff33, 0x33aaff, 0xff66ff}

-- Брайль-ячейка, заполненная снизу: hl/hr — высота столбиков точек (0..4) слева и справа
local LEFT = {0x40, 0x04, 0x02, 0x01}
local RIGHT = {0x80, 0x20, 0x10, 0x08}
local function fill(hl, hr)
    local mask = 0
    for i = 1, hl do mask = mask | LEFT[i] end
    for i = 1, hr do mask = mask | RIGHT[i] end
    return unicode.char(0x2800 + mask)
end

-- Детерминированный «случайный» генератор, чтобы украшения не прыгали между кадрами
local function rng(seed)
    local s = seed
    return function(a, b)
        s = (s * 1103515245 + 12345) % 2147483648
        return a + s % (b - a + 1)
    end
end

-- Ёлка 3x4 ячейки (6x16 точек). Средний столбец ячеек потом раскрашивается:
-- верх — звезда, середина — шары на зелёном фоне, низ — коричневый ствол.
local TREE = braille.image{
    "......",
    "......",
    ".####.",
    ".####.",
    ".####.",
    "######",
    ".####.",
    "######",
    ".####.",
    "######",
    "######",
    "######",
}
local GREEN, TRUNK = 0x1f9e3a, 0x8b4513
local GROUND, GROUND_SHADE = 0xccdbff, 0x99b6ff   -- снег внизу экрана: голубоватый, не слепит

-- Небо: снаружи поля тёмная ночь, на поле («окно») светлее книзу; только чисто синие цвета
-- из палитры GPU 3 уровня (промежуточные там сине-зелёные и дают полосы)
local function outerSky(y)
    return 0x000040
end
local function fieldSky(y)
    if y <= 20 then return 0x002480 else return 0x334980 end
end
local SKY = {[0x000040] = true, [0x002480] = true, [0x334980] = true}
M.SKY = SKY

local MOON = braille.image{
    "..##..",
    ".##...",
    "##....",
    "##....",
    "##....",
    "###...",
    ".####.",
    "..##..",
}

-- Высота заснеженных холмов на поле (в точках от низа строки 41); у ёлок ровно 6 —
-- ствол стоит в снегу
local TREES = {5, 42, 79, 116}
local function hill(c)
    local h = 6 + 2.6 * math.sin(c * 0.13) + 1.4 * math.sin(c * 0.43 + 1)
    for _, tx in ipairs(TREES) do
        local d = math.abs(c - (tx * 2 + 0.5))
        if d <= 4 then return 6 end
        if d <= 12 then local k = (d - 4) / 8 h = 6 + (h - 6) * k end
    end
    return math.max(3, math.min(10, math.floor(h + 0.5)))
end

local stars
local function starList()
    if stars then return stars end
    local r = rng(1231)
    stars = {}
    for i = 1, 160 do
        stars[i] = {x = r(1, 160), y = r(3, 36), ch = ({"⠂", "⠐", "*", "⠁", "⠈", "+"})[r(1, 6)],
            c = ({0xffffff, 0xffffff, 0xfff2a8, 0xccdbff})[r(1, 4)]}
    end
    return stars
end

-- Цифры года 10x12 точек (5x3 ячеек): верхняя строка ячеек — снежная шапка,
-- остальное — цветом ёлочной игрушки
local GLYPHS = {
    ["2"] = {"..######..", ".########.", "###....###", "###....###", ".......###", "......###.",
             ".....###..", "....###...", "...###....", "..###.....", "##########", "##########"},
    ["0"] = {"..######..", ".########.", "###....###", "###....###", "###....###", "###....###",
             "###....###", "###....###", "###....###", "###....###", ".########.", "..######.."},
    ["7"] = {"##########", "##########", ".......###", "......###.", "......###.", ".....###..",
             ".....###..", "....###...", "....###...", "...###....", "...###....", "...###...."},
    ["1"] = {"....###...", "...####...", "..#####...", ".###.##...", "....###...", "....###...",
             "....###...", "....###...", "....###...", "....###...", "..#######.", "..#######."},
    ["3"] = {"..######..", ".########.", "###....###", ".......###", ".......###", "...#####..",
             "...#####..", ".......###", ".......###", "###....###", ".########.", "..######.."},
    ["4"] = {"......###.", ".....####.", "....#####.", "...###.##.", "..###..##.", ".###...##.",
             "###....##.", "##########", "##########", ".......##.", ".......##.", ".......##."},
    ["5"] = {"##########", "##########", "###.......", "###.......", "########..", "#########.",
             ".......###", ".......###", ".......###", "###....###", ".########.", "..######.."},
    ["6"] = {"..######..", ".########.", "###....###", "###.......", "###.......", "########..",
             "#########.", "###....###", "###....###", "###....###", ".########.", "..######.."},
    ["8"] = {"..######..", ".########.", "###....###", "###....###", "###....###", ".########.",
             ".########.", "###....###", "###....###", "###....###", ".########.", "..######.."},
    ["9"] = {"..######..", ".########.", "###....###", "###....###", "###....###", ".#########",
             "..########", ".......###", ".......###", "###....###", ".########.", "..######.."},
}
local YEAR_COLORS = {0xcc2440, 0xffd700, 0x339240, 0x33aaff}
local glyphCache = {}
local function glyph(ch)
    if not glyphCache[ch] then glyphCache[ch] = braille.image(GLYPHS[ch]) end
    return glyphCache[ch]
end

-- Оформление цифр: цвет каждой ячейки по номеру цифры i, столбцу cx (по всему году),
-- строке cy (1..3) и шагу анимации t
M.YEAR_STYLES = {
    -- ёлочные игрушки: у каждой цифры свой цвет и снежная шапка
    toys = function(i, cx, cy) return cy == 1 and SNOW or YEAR_COLORS[(i - 1) % #YEAR_COLORS + 1] end,
    -- карамельная трость: диагональные красно-белые полосы
    candy = function(i, cx, cy) return (cx + cy) % 2 == 0 and 0xcc2440 or SNOW end,
    -- лёд: сверху снег, ниже голубой, снизу синий
    ice = function(i, cx, cy) return ({SNOW, 0x99dbff, 0x3392ff})[cy] end,
    -- золото с гирляндой: в средней строке через ячейку огоньки, они переливаются
    lights = function(i, cx, cy, t)
        if cy == 1 then return SNOW end
        if cy == 2 and cx % 2 == 0 then return BULBS[(cx // 2 + t) % #BULBS + 1] end
        return 0xffd700
    end,
    -- золото с бликом: белая полоса пробегает по цифрам слева направо
    shine = function(i, cx, cy, t)
        local d = (cx - cy - t * 2) % 34
        if d <= 1 then return 0xffffff elseif d <= 3 then return 0xfff2a8 end
        return 0xffb600
    end,
    -- переливы: цвет каждой цифры по очереди меняется, шапка снежная
    rainbow = function(i, cx, cy, t)
        if cy == 1 then return SNOW end
        return BULBS[(i + t) % #BULBS + 1]
    end,
}
M.YEAR_STYLE = "ice"

-- Год (по реальной дате, core/season.lua): x, y — левый верхний угол; ширина 23 ячейки, высота 3 строки
local season = require("core.season")
function M.year(buffer, x, y, t)
    local style = M.YEAR_STYLES[M.YEAR_STYLE] or M.YEAR_STYLES.toys
    local year = M.YEAR or season.year()   -- M.YEAR — только для сценариев эмулятора
    for i = 1, #year do
        local img = glyph(year:sub(i, i))
        local gx = x + (i - 1) * 6
        for cy = 1, img.h do
            for c = 1, img.w do
                local ch = img[cy][c]
                if ch ~= "⠀" then
                    buffer.drawText(gx + c - 1, y + cy - 1, style(i, gx + c - x, cy, t or 0), ch)
                end
            end
        end
    end
end

-- Где показывать год: "plate" — на табличке вместо «РЕАКТОРЫ», "sky" — на небе слева от таблички
M.YEAR_POS = "plate"

-- Клетки фона (снаружи и на поле) -> небо, звёзды, луна, холмы, земля
function M.background(ui)
    local buffer, th = ui.buffer, ui:theme()
    local outer, field = th.bg3, th.bg4
    for y = 1, 50 do
        for x = 1, 160 do
            local bg, _, sym = buffer.get(x, y)
            if BLANK[sym] or sym == nil then
                if bg == outer then
                    if y >= 43 then
                        buffer.set(x, y, y >= 49 and GROUND_SHADE or GROUND, 0, " ")
                    else
                        buffer.set(x, y, outerSky(y), 0, " ")
                    end
                elseif bg == field then
                    -- переход между оттенками неба — брайль-растром, без резкой границы
                    if y == 19 then buffer.set(x, y, fieldSky(y), fieldSky(21), ({"⢀", "⠠", "⡀", "⠄"})[x % 4 + 1])
                    elseif y == 20 then buffer.set(x, y, fieldSky(y), fieldSky(21), ({"⣠", "⢔", "⣀", "⡢"})[x % 4 + 1])
                    elseif y == 21 then buffer.set(x, y, fieldSky(y), fieldSky(20), ({"⠊", "⠑", "⠉", "⠕"})[x % 4 + 1])
                    elseif y == 22 then buffer.set(x, y, fieldSky(y), fieldSky(20), ({"⠁", "⠂", "⠈", "⠐"})[x % 4 + 1])
                    else buffer.set(x, y, fieldSky(y), 0, " ") end
                end
            else
                -- рамка и табличка «Реакторы» нарисованы брайлем: цвет фона/поля бывает и у символа
                local fg = select(2, buffer.get(x, y))
                -- нижняя линия рамки поля (строка 42) лежит на снегу, а не на небе
                local nbg = bg == outer and (y == 42 and GROUND or outerSky(y)) or bg == field and fieldSky(y) or bg
                local nfg = fg == outer and outerSky(y) or fg == field and fieldSky(y) or fg
                if nbg ~= bg or nfg ~= fg then buffer.set(x, y, nbg, nfg, sym) end
            end
        end
    end
    -- сугробы снежной земли снаружи поля: волнистый край поднимается до строки 39
    -- у стен рамки поля (x = 4 и x = 119) снег наметён выше
    local function ground(c)
        local h = 5 + 2.5 * math.sin(c * 0.29) + 1.5 * math.sin(c * 0.83 + 2)
        local wall = math.min(math.abs(c - 7.5), math.abs(c - 238.5))
        if wall < 8 then h = h + (8 - wall) * 0.9 end
        return math.max(2, math.min(15, math.floor(h + 0.5)))
    end
    for x = 1, 160 do
        for y = 38, 42 do
            local bg, _, sym = buffer.get(x, y)
            if bg == outerSky(y) and BLANK[sym] then
                local off = (42 - y) * 4
                local hl = math.max(0, math.min(4, ground(x * 2 - 1) - off))
                local hr = math.max(0, math.min(4, ground(x * 2) - off))
                if hl == 4 and hr == 4 then buffer.set(x, y, GROUND, 0, " ")
                elseif hl + hr > 0 then buffer.set(x, y, bg, GROUND, fill(hl, hr)) end
            end
        end
    end
    -- звёзды мерцают: каждую секунду часть из них гаснет
    local t = tick(ui:clock())
    for i, s in ipairs(starList()) do
        local bg, _, sym = buffer.get(s.x, s.y)
        if SKY[bg] and BLANK[sym] and (i + t) % 7 ~= 0 then buffer.set(s.x, s.y, bg, s.c, s.ch) end
    end
    braille.draw(buffer, 112, 4, MOON, 0xfff2a8)
    -- год: на табличке (надпись «РЕАКТОРЫ» стирается) или на небе над виджетами
    if M.YEAR_POS == "plate" then
        local title = th.recolor and th.recolor[0xffb600] or 0xffb600
        for y = 1, 3 do
            for x = 45, 76 do
                local bg, fg, sym = buffer.get(x, y)
                if bg == title then buffer.set(x, y, outerSky(y), 0, " ")
                elseif fg == title then buffer.set(x, y, bg, 0, " ") end
            end
        end
        M.year(buffer, 50, 1, t)
        -- искорки по бокам
        buffer.set(46, 1, outerSky(1), 0xffd700, "+")
        buffer.set(47, 2, outerSky(2), 0xfff2a8, "⠂")
        buffer.set(75, 1, outerSky(1), 0xffd700, "+")
        buffer.set(74, 2, outerSky(2), 0xfff2a8, "⠐")
    elseif M.YEAR_POS == "sky" then
        M.year(buffer, 12, 3, t)
    end
    -- холмы на поле
    for x = 5, 118 do
        for y = 39, 41 do
            local bg = buffer.get(x, y)
            if SKY[bg] or bg == SNOW then
                local off = (41 - y) * 4
                local hl = math.max(0, math.min(4, hill(x * 2 - 1) - off))
                local hr = math.max(0, math.min(4, hill(x * 2) - off))
                if hl == 4 and hr == 4 then buffer.set(x, y, SNOW, 0, " ")
                elseif hl + hr > 0 then buffer.set(x, y, fieldSky(y), SNOW, fill(hl, hr)) end
            end
        end
    end
end

-- Ёлка стоит в сугробе: крона 3 строки (y..y+2), ниже ствол, утопленный в снег
local function tree(buffer, x, y, n)
    braille.draw(buffer, x, y, TREE, GREEN)
    buffer.set(x + 1, y, GREEN, 0xffd700, "⠛")                                       -- звезда
    buffer.set(x + 1, y + 1, GREEN, BULBS[n % #BULBS + 1], "●")                    -- шары
    buffer.set(x + 1, y + 2, GREEN, BULBS[(n + 2) % #BULBS + 1], "●")
    local fbg = buffer.get(x, y + 3)
    if fbg == SNOW then fbg = buffer.get(x, y + 2) end
    buffer.set(x, y + 3, fbg, SNOW, fill(2, 3))                                     -- холмик снега
    buffer.set(x + 1, y + 3, SNOW, TRUNK, "⠛")                                      -- ствол в снегу
    buffer.set(x + 2, y + 3, fbg, SNOW, fill(3, 2))
end

local function isFree(buffer, x, y, colors)
    local bg, _, sym = buffer.get(x, y)
    return colors[bg] and BLANK[sym]
end

-- Снежная шапка на верхнем крае блока x..x+w-1 (строка y — край блока, y-1 — снег над ним)
local function cap(buffer, x, y, w, seed)
    local r = rng(seed)
    local cols = (w - 2) * 2
    for i = 1, w - 2 do
        local cx = x + i
        -- верхняя половина края блока становится снегом
        local bg = buffer.get(cx, y + 1)
        buffer.set(cx, y, SNOW, bg, "⣤")
        local function h(c)
            local t = c / cols
            local base = 0.6 + 2.6 * math.sin(math.pi * t)
            return math.max(0, math.min(4, math.floor(base + r(0, 14) / 10 - 0.2)))
        end
        local fbg = buffer.get(cx, y - 1)
        buffer.set(cx, y - 1, fbg, SNOW, fill(h(i * 2 - 1), h(i * 2)))
    end
end

-- Гирлянда: провод провисает от точки крепления (верх) до лампочки (середина ячейки),
-- поэтому провод упирается прямо в лампочку и не рвётся. Каждый свободный участок строки
-- начинается и заканчивается креплением.
local function garland(buffer, now)
    local phase = tick(now)
    local free = SKY
    local outer = outerSky(1)
    local PERIOD = 8
    local x = 1
    local bulbN = 0
    while x <= 160 do
        if isFree(buffer, x, 1, free) then
            local x2 = x
            while x2 + 1 <= 160 and isFree(buffer, x2 + 1, 1, free) do x2 = x2 + 1 end
            -- целое число пролётов, остаток делим поровну по краям
            local len = x2 - x + 1
            local spans = math.floor(len / PERIOD)
            local start = x + math.floor((len - spans * PERIOD) / 2)
            for cx = start, start + spans * PERIOD - 1 do
                local k = (cx - start) % PERIOD
                if k == PERIOD / 2 then
                    bulbN = bulbN + 1
                    buffer.set(cx, 1, outer, BULBS[(bulbN + phase) % #BULBS + 1], "●")
                else
                    -- строка точки 1..3 сверху: у крепления 1, у лампочки 3 (на уровне её центра);
                    -- соседние точки соединяются по вертикали, чтобы провод был сплошным
                    local function row(c)
                        c = c % (PERIOD * 2)
                        return 1 + math.floor(1 - math.cos(2 * math.pi * c / (PERIOD * 2)) + 0.5)
                    end
                    local mask = 0
                    for d = 0, 1 do
                        local c = k * 2 + d
                        local r1, r2 = row(c), row(c - 1)
                        for rr = math.min(r1, r2), math.max(r1, r2) do
                            mask = mask | (d == 0 and LEFT or RIGHT)[5 - rr]
                        end
                    end
                    buffer.set(cx, 1, outer, 0x33aa33, unicode.char(0x2800 + mask))
                end
            end
            x = x2 + 1
        else
            x = x + 1
        end
    end
end

local flakes
local function snowfall(buffer, now)
    if not flakes then
        local r = rng(2027)
        flakes = {}
        for i = 1, 130 do
            flakes[i] = {x = r(1, 160), y = r(0, 49), sp = 1, ch = ({"*", "⠂", "⠐", "⠄", "*", "⠁"})[r(1, 6)]}
        end
    end
    local free = SKY
    local t = tick(now)
    for _, f in ipairs(flakes) do
        local y = (f.y + t * f.sp) % 50 + 1
        if y == 1 then y = 2 end   -- верхняя строка — гирлянда, её не трогаем
        local x = f.x + (math.floor((t + f.y) / 3) % 2)
        if x <= 160 and isFree(buffer, x, y, free) then
            local bg = buffer.get(x, y)
            buffer.set(x, y, bg, SNOW, f.ch)
        end
    end
end

function M.draw(ui, widgets, widgetW)
    local buffer, th = ui.buffer, ui:theme()
    local now = ui:clock()
    local state = ui.app.state

    -- падающий снег (только по свободному небу)
    snowfall(buffer, now)

    -- снег на виджетах
    for slot = 1, 6 do
        if state.reactors[slot] then
            local p = widgets[slot]
            cap(buffer, p[1], p[2], widgetW, slot * 7919)
        end
    end

    -- ёлки на холмах между виджетами
    for i, tx in ipairs(TREES) do tree(buffer, tx, 37, i) end

    garland(buffer, now)

    -- поздравление над кнопками
    local text = season.greeting()
    local w = unicode.len(text)
    buffer.drawText(math.floor((88 - w) / 2) + 1, 43, 0xcc2440, text)
end

return M

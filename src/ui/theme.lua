-- Цвета тем. Значения взяты из v1.1.3 (switchTheme), опечатка 0x3f3f3ff исправлена на то,
-- что реально показывал GPU (берёт младшие 24 бита): 0xf3f3ff.
local M = {}

M.dark = {
    name = "dark",
    image = "dark.pic",
    bg = 0x202020,       -- панели и виджеты
    bg2 = 0x101010,      -- нижние линии панелей
    bg3 = 0x3c3c3c,      -- фон под кнопками
    bg4 = 0x969696,      -- поле с виджетами
    text = 0xcccccc,
    textBtn = 0xffffff,
    btn = 0x059bff,      -- обычная кнопка
    btnPressed = 0x38afff,
    version = 0x666666,
    info = 0x61ff52,
    ok = 0x61ff52,
    warn = 0xfff700,
    error = 0xff0000,
    title = 0x72f8ff,
}

M.light = {
    name = "light",
    image = "light.pic",
    bg = 0x000000,
    bg2 = 0x202020,
    bg3 = 0xffffff,
    bg4 = 0x5a5a5a,
    text = 0xf3f3ff,
    textBtn = 0x303030,
    btn = 0x059bff,
    btnPressed = 0x38afff,
    version = 0xc3c3c3,
    info = 0x61ff52,
    ok = 0x61ff52,
    warn = 0xfff700,
    error = 0xff0000,
    title = 0x72f8ff,
}

-- общие цвета
-- Новогодняя: фон тёмной темы, перекрашенный в зимние цвета, плюс украшения (ui/festive.lua)
M.newyear = {
    name = "newyear",
    image = "dark.pic",
    recolor = {
        [0x3c3c3c] = 0x0f1e3c,   -- ночное небо вокруг
        [0x696969] = 0x5a87c3,   -- рамка поля: лёд
        [0x969696] = 0x2d4b78,   -- поле с виджетами
        [0xffb600] = 0xffd700,   -- надпись «Реакторы»: золото
    },
    festive = true,
    bg = 0x101a2e,
    bg2 = 0x070d1a,
    bg3 = 0x0f1e3c,
    bg4 = 0x2d4b78,
    text = 0xdfeaff,
    textBtn = 0xffffff,
    btn = 0x336dbf,
    btnPressed = 0x4b9be6,
    version = 0x336dbf,
    info = 0x61ff52,
    ok = 0x61ff52,
    warn = 0xffd700,
    error = 0xff3b3b,
    title = 0x9fe3ff,
    -- кнопки и индикатор приглушены: на снегу яркие цвета режут глаз
    red = 0xcc2440,
    green = 0x339240,
    greenBig = 0x339240,
    purple = 0x6649bf,
    workOn = 0x339240,
    workOnText = 0xccffcc,
    workOff = 0xcc2440,
    workOffText = 0xffdbff,
}

M.NAMES = {dark = "Тёмная", light = "Светлая", newyear = "Новогодняя"}
M.ORDER = {"dark", "light", "newyear"}

-- «Новогодняя» — только в сезон (core/season.lua): вне его не предлагается и показывается «Тёмная»
local season = require("core.season")
local function available(name) return name ~= "newyear" or season.active() end
function M.order()
    local res = {}
    for _, n in ipairs(M.ORDER) do if available(n) then res[#res + 1] = n end end
    return res
end

M.red = 0xfd3232
M.redPressed = 0xfb3737
M.green = 0x2beb1a
M.greenBig = 0x35e525
M.greenPressed = 0x61ff52
M.purple = 0xa91df9
M.purpleDark = 0x8100cc
M.modal = 0xcccccc
M.coolantBottom = 0x0044ff
M.coolantTop = 0x00c8ff

function M.get(name) return M[name] and M.NAMES[name] and available(name) and M[name] or M.dark end

return M

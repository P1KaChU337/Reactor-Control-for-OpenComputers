-- Новогодний сезон по реальной дате (EMU_REAL_TIME): поздравление, год, тема уходит после 14 января.
-- SEASON=jan  — 14 января 23:40 МСК: «С Новым годом!», 2027; через 30 мин (15 января) тема -> тёмная
-- SEASON=dec  — 5 декабря 2027: «С наступающим», 2028
-- SEASON=feb  — 1 февраля: тема не предлагается в настройках
local emu = __EMU__
emu.nick = "P1KaChU337"
local mocks = require("mocks")
local OUT = os.getenv("EMU_OUT") or "/tmp/rc_emu_out"
local SEASON = os.getenv("SEASON") or "jan"
io.popen("mkdir -p " .. OUT):close()
local START = {jan = 1799959200,   -- 14.01.2027 23:40 МСК
               dec = 1827997200,   -- 05.12.2027 12:00 МСК
               feb = 1801472400}   -- 01.02.2027 12:00 МСК
emu.realTime = START[SEASON]
emu.install("../../src", "/home/reactorcontrol")
local fs = require("filesystem")
fs.makeDirectory("/home/reactorcontrol/data")
local f = io.open("/home/reactorcontrol/data/config.cfg", "w")
f:write('{firstStart = false, splash = false, updateCheck = false, users = {"P1KaChU337"}, usersApplied = {"P1KaChU337"}, threshold = 500000, theme = "newyear"}')
f:close()
for i = 1, 6 do emu.addComponent(mocks.reactor({fluid = i ~= 5, gen = 7793856})) end
emu.addComponent(mocks.me({fluid = 10018613}))
emu.addComponent(mocks.flux())
emu.queue = {}
local function shot(n) emu.dump(OUT .. "/season_" .. SEASON .. "_" .. n .. ".txt") end
local function check(name, cond) io.stderr:write((cond and "[ok] " or "[FAIL] ") .. name .. "\n") end
local function has(s) return emu.screenText():find(s, 1, true) ~= nil end
-- модуль программы (загружен внутри песочницы) — берём лениво
local function S() return package.loaded["core.season"] end
emu.at(3, function()
    shot("start")
    local st = S().state
    io.stderr:write(string.format("[info] сезон: %s год=%s %02d.%02d\n", tostring(st.active), tostring(st.year), st.day or 0, st.month or 0))
    if SEASON == "jan" then check("январь: «С Новым годом!»", has("С Новым годом!") and not has("наступающим")) end
    if SEASON == "dec" then check("декабрь 2027: «С наступающим», год 2028", has("наступающим") and st.year == 2028) end
    if SEASON == "feb" then check("февраль: новогодней сцены нет", not has("Новым годом")) end
end)
emu.at(5, function() emu.touch(6, 45) end)       -- настройки
emu.at(6, function()
    shot("settings")
    if SEASON == "feb" then check("февраль: в настройках «Тёмная»", has("Тёмная") and not has("Новогодняя")) end
    if SEASON ~= "feb" then check("сезон: в настройках «Новогодняя»", has("Новогодняя")) end
end)
emu.at(7, function() emu.touch(5, 5) end)        -- закрыть без сохранения
if SEASON == "jan" then
    emu.at(1810, function()
        shot("after")
        check("15 января: тема сама стала тёмной", not has("Новым годом") and not S().active())
    end)
end
emu.endTime = SEASON == "jan" and 1811 or 8
emu.runVirtual("/home/reactorcontrol/main.lua")

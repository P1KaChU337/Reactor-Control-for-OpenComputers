-- Новогодний сезон по реальной дате: границы, год на экране, поздравление, доступность темы
local season = require("core.season")
local T = _G.T

-- os.time() принимает местное время; переводим в UTC сами, чтобы тест не зависел от пояса машины
local function utc(y, m, d, h, mi)
    local t = os.time({year = y, month = m, day = d, hour = h, min = mi or 0, sec = 0, isdst = false})
    local lt, ut = os.date("*t", t), os.date("!*t", t)
    lt.isdst, ut.isdst = false, false
    return t + (os.time(lt) - os.time(ut))
end
local function at(y, m, d, h, mi) return season.at(utc(y, m, d, h or 12, mi) - season.TZ) end

T.test("сезон: ноябрь — нет", function()
    local s = at(2026, 11, 30)
    T.no(s.active, "30 ноября") T.eq(s.year, 2026)
end)
T.test("сезон: декабрь — «наступающим», следующий год", function()
    local s = at(2026, 12, 1, 0, 1)
    T.ok(s.active, "1 декабря 00:01 МСК") T.ok(s.before) T.eq(s.year, 2027)
    s = at(2026, 12, 31, 23, 59)
    T.ok(s.active) T.ok(s.before) T.eq(s.year, 2027)
end)
T.test("сезон: январь до 14-го — «С Новым годом», текущий год", function()
    local s = at(2027, 1, 1, 0, 1)
    T.ok(s.active, "1 января") T.no(s.before) T.eq(s.year, 2027)
    s = at(2027, 1, 14, 23, 59)
    T.ok(s.active, "14 января 23:59")
end)
T.test("сезон: с 15 января — нет; следующий декабрь — 2028", function()
    T.no(at(2027, 1, 15, 0, 1).active, "15 января")
    T.no(at(2027, 7, 1).active, "лето")
    local s = at(2027, 12, 5)
    T.ok(s.active) T.eq(s.year, 2028)
end)
T.test("сезон: смена суток по МСК, не по UTC", function()
    -- 30 ноября 21:30 UTC = 1 декабря 00:30 МСК
    T.ok(season.at(utc(2026, 11, 30, 21, 30)).active)
    T.no(season.at(utc(2026, 11, 30, 20, 30)).active)
end)
T.test("сезон: дата не узналась — состояние не меняется", function()
    season.state = {known = false, active = true, before = true, year = 2027}
    T.no(season.update(nil))
    T.no(season.update(100))   -- 1970 год — мусор
    T.ok(season.active()) T.eq(season.year(), "2027")
end)
T.test("сезон: поздравление и год", function()
    season.update(utc(2026, 12, 10, 12))
    T.eq(season.greeting(), "* С наступающим Новым годом! *") T.eq(season.year(), "2027")
    T.ok(season.update(utc(2027, 1, 2, 12)), "смена декабрь -> январь — изменение")
    T.eq(season.greeting(), "* С Новым годом! *") T.eq(season.year(), "2027")
end)
T.test("сезон: тема вне сезона показывается тёмной и не предлагается", function()
    package.loaded["ui.theme"] = nil
    local theme = require("ui.theme")
    season.update(utc(2026, 12, 10, 12))
    T.eq(theme.get("newyear").name, "newyear")
    T.eq(#theme.order(), 3)
    T.ok(season.update(utc(2027, 2, 1, 12)), "сезон кончился — изменение")
    T.eq(theme.get("newyear").name, "dark")
    T.eq(theme.get("light").name, "light")
    T.eq(#theme.order(), 2)
    season.update(utc(2026, 12, 10, 12))   -- вернуть для других тестов
end)
T.test("сезон: реальное время из даты изменения файла (мс и с)", function()
    local path = os.tmpname()
    local fs = {lastModified = function() return 1796000000000 end}
    T.eq(season.realTime(fs, path), 1796000000)
    fs.lastModified = function() return 1796000000 end
    T.eq(season.realTime(fs, path), 1796000000)
    fs.lastModified = function() error("нет") end
    T.eq(season.realTime(fs, path), nil)
    os.remove(path)
end)

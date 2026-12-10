-- Новогодний сезон по РЕАЛЬНОЙ дате (не игровой: os.date в OpenComputers отдаёт время мира).
-- Реальное время берём из даты изменения файла: записываем маленький файл и читаем
-- filesystem.lastModified — сервер ставит туда настоящее время.
-- Сезон: с 1 декабря по 14 января включительно (до старого Нового года).
--   декабрь — «С наступающим Новым годом!», на экране следующий год;
--   январь  — «С Новым годом!», на экране текущий год.
-- Вне сезона тема «Новогодняя» не предлагается, а у тех, кто её выбрал, показывается «Тёмная»
-- (в настройках выбор сохраняется — в декабре тема вернётся сама).
local M = {}

M.TZ = 3 * 3600          -- часовой пояс для смены дат (МСК)
M.MIN_YEAR = 2024        -- меньше — значит, дату узнать не удалось

-- Текущее состояние. Пока дата неизвестна — как в декабре 2026 (тема доступна, «2027»).
M.state = {known = false, active = true, before = true, year = 2027}

-- Состояние по unix-времени (секунды, UTC)
function M.at(unix)
    local d = os.date("!*t", math.floor(unix + M.TZ))
    if not d or d.year < M.MIN_YEAR then return nil end
    local before = d.month == 12
    local active = before or (d.month == 1 and d.day <= 14)
    return {known = true, active = active, before = before, year = before and d.year + 1 or d.year,
            month = d.month, day = d.day}
end

-- Реальное время в секундах через дату изменения файла; nil — не получилось
function M.realTime(fs, path)
    local ok, t = pcall(function()
        local f = io.open(path, "w")
        if not f then return nil end
        f:write("t") f:close()
        return fs.lastModified(path)
    end)
    if not ok or type(t) ~= "number" or t <= 0 then return nil end
    if t > 1e11 then t = t / 1000 end   -- миллисекунды -> секунды
    return t
end

-- Обновить состояние. Возвращает true, если сезон начался или закончился (нужна перерисовка).
function M.update(unix)
    local s = unix and M.at(unix)
    if not s then return false end
    local changed = s.active ~= M.state.active or s.before ~= M.state.before or s.year ~= M.state.year
    M.state = s
    return changed
end

function M.active() return M.state.active end
function M.year() return tostring(M.state.year) end
function M.greeting() return M.state.before and "* С наступающим Новым годом! *" or "* С Новым годом! *" end

return M

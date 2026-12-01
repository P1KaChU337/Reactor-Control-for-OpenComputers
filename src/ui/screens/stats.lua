-- Окно «Статистика»: вкладка с итогами (этот запуск / за всё время) и журнал аварий.
-- Данные — core/stats.lua. Журнал листается колесом мыши или нажатием на верх/низ списка.
local G = require("ui.gfx")
local T = require("ui.theme")
local fmt = require("ui.format")

local M = {}

local X, Y, W, H = 22, 6, 79, 34
local LIST_H = 25

local TABS = {
    -- обе вкладки у центра окна (центр — X + 39): статистика слева, журнал справа
    {title = "Статистика", x = 24, w = 12},
    {title = "Журнал аварий", x = 44, w = 15},
}
local tab, scroll = 1, 0

-- Открыть на нужной вкладке: require("ui.screens.stats").tab = 2
M.tab = nil
function M.open()
    tab = M.tab or 1
    M.tab = nil
    scroll = 0
end

local function energy(v)
    local val, unit = fmt.si(v, "auto")
    return val .. " " .. unit .. "RF"
end

local function rfPerTick(v)
    local val, unit = fmt.si(v, "auto")
    return val .. " " .. unit .. "RF/t"
end

local function drawStats(ui)
    local app = ui.app
    local s = app.stats
    local now = app.clock()
    local up = s:uptime(now)
    local ses, tot = s.session, s.total
    local x1, x2, x3 = X + 3, X + 40, X + 60
    local y = Y + 6
    G.text(x2, y, 0x555555, "Этот запуск")
    G.text(x3, y, 0x555555, "За всё время")
    y = y + 2
    local function row(title, a, b)
        G.text(x1, y, 0x000000, title)
        G.text(x2, y, 0x1d3f8a, a or "")
        if b then G.text(x3, y, 0x1d3f8a, b) end
        y = y + 2
    end
    row("Время работы программы", fmt.duration(up), fmt.duration(tot.runtime))
    row("Выработано энергии", energy(ses.energy), energy(tot.energy))
    row("Средняя генерация", rfPerTick(up > 0 and ses.energy / up / 20 or 0),
        rfPerTick(tot.runtime > 0 and tot.energy / tot.runtime / 20 or 0))
    row("Пиковая генерация", rfPerTick(ses.peakRf))
    row("Наработка реакторов", fmt.duration(ses.reactorTime))
    row("Аварий", tostring(ses.faults), tostring(tot.faults))
    row("Остановок защитой", tostring(ses.protectStops), tostring(tot.protectStops))
    row("Автозапусков после аварий", tostring(ses.autoStarts), tostring(tot.autoStarts))
    local since = s:sinceFault(now)
    G.text(x1, y, 0x000000, "Без аварий")
    G.text(x2, y, since == 0 and 0xcc2440 or 0x2a8a2a, since == 0 and "сейчас авария" or fmt.duration(since))
    y = y + 2
    row("Запусков программы", nil, tostring(tot.sessions))
end

local function journalLines(app)
    local s = app.stats
    local now = app.clock()
    local out = {}
    for i = #s.journal, 1, -1 do
        local e = s.journal[i]
        local dur = s:duration(e, now)
        local durText, durColor
        if dur then durText, durColor = fmt.hms(dur), 0x555555
        elseif e.lost then durText, durColor = "прервано", 0x777777
        else durText, durColor = "идёт", 0xcc2440 end
        out[#out + 1] = {
            when = (e.session == s.sessionNo and "" or ("запуск " .. e.session .. ", ")) .. "+" .. fmt.hms(e.t),
            slot = e.slot == 0 and "Все жидк." or ("Реактор #" .. e.slot), text = e.text, dur = durText, durColor = durColor,
            old = e.session ~= s.sessionNo,
        }
    end
    return out
end

local function setScroll(app, v)
    scroll = math.max(0, math.min(math.max(0, #app.stats.journal - LIST_H), v))
end

local function drawJournal(ui)
    local app = ui.app
    local l = journalLines(app)
    local y0 = Y + 6
    G.text(X + 3, y0, 0x555555, "Когда (от запуска)")
    G.text(X + 27, y0, 0x555555, "Реактор")
    G.text(X + 40, y0, 0x555555, "Авария")
    G.text(X + 66, y0, 0x555555, "Длилась")
    if #l == 0 then
        G.center(X, W, 0x2a8a2a, "Аварий не было", y0 + 4)
        return
    end
    for i = 1, LIST_H do
        local e = l[i + scroll]
        if not e then break end
        local yy = y0 + 1 + i
        local c = e.old and 0x666666 or 0x000000
        G.text(X + 3, yy, c, G.fit(e.when, 23))
        G.text(X + 27, yy, c, e.slot)
        G.text(X + 40, yy, e.old and 0x666666 or 0x8a1d1d, G.fit(e.text, 25))
        G.text(X + 66, yy, e.durColor, e.dur)
    end
    ui:hit(X, y0 + 2, X + W - 1, y0 + 1 + math.floor(LIST_H / 2), function() setScroll(app, scroll - 10) end)
    ui:hit(X, y0 + 2 + math.floor(LIST_H / 2), X + W - 1, y0 + 1 + LIST_H, function() setScroll(app, scroll + 10) end)
    if #l > LIST_H then
        local pos = math.floor(scroll / math.max(1, #l - LIST_H) * (LIST_H - 1))
        G.rect(X + W - 1, y0 + 2, 1, LIST_H, 0xb4b4b4)
        G.rect(X + W - 1, y0 + 2 + pos, 1, 1, T.purpleDark)
    end
end

function M.draw(ui)
    local app = ui.app
    G.box(X - 1, Y, W + 2, H, T.modal)
    ui:hit(1, 1, 160, 50, function() ui:closeModal() end)
    ui:hit(X - 1, Y, X + W, Y + H - 1, function() end)
    G.center(X, W, 0x000000, "Статистика ReactorControl v" .. app.VERSION_SHORT, Y + 1)
    for i, t in ipairs(TABS) do
        G.text(X + t.x, Y + 3, 0x111111, t.title)
        ui.buffer.drawRectangle(X + t.x - 1, Y + 4, t.w, 1, T.modal, i == tab and T.purpleDark or 0x666666, "⠉")
        ui:hit(X + t.x - 1, Y + 3, X + t.x + t.w - 2, Y + 4, function() tab, scroll = i, 0 end)
    end
    if tab == 1 then drawStats(ui) else drawJournal(ui) end
    G.text(X + 4, Y + H - 1, 0x999999, "P.S. Нажмите вне окна, чтобы выйти")
end

function M.scroll(ui, x, y, dir) if tab == 2 then setScroll(ui.app, scroll - dir * 3) end end

return M

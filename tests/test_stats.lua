local Stats = require("core.stats")
local State = require("core.state")
local T = T

local function setup(path)
    local c = T.clock(100)
    local st = State.new(c.fn)
    local r = st:newReactor(1, "a1")
    r.running, r.rf = true, 1000
    local s = Stats.new({clock = c.fn, path = path})
    return c, st, r, s
end

T.test("stats: энергия = RF/t * 20 * секунды, пик генерации", function()
    local c, st, r, s = setup()
    s:tick(st)
    for _ = 1, 10 do c.t = c.t + 1 s:tick(st) end
    T.near(s.session.energy, 1000 * 20 * 10, 1e-6)
    T.eq(s.session.peakRf, 1000)
    T.near(s.session.reactorTime, 10, 1e-6)
end)

T.test("stats: авария попадает в журнал, по снятию — длительность", function()
    local c, st, r, s = setup()
    s:tick(st)
    c.t = c.t + 5
    r.faults.buffer_low = {since = c.t, text = "Мало жидкости в буфере"}
    s:tick(st)
    T.eq(#s.journal, 1)
    T.eq(s.journal[1].slot, 1)
    T.eq(s.journal[1].text, "Мало жидкости в буфере")
    T.near(s.journal[1].t, 5, 1e-6)
    T.no(s.journal[1].dur)
    T.eq(s:sinceFault(), 0)
    c.t = c.t + 12
    s:tick(st)
    T.eq(#s.journal, 1, "та же авария не дублируется")
    r.faults.buffer_low = nil
    c.t = c.t + 1
    s:tick(st)
    T.near(s.journal[1].dur, 13, 1e-6)
    T.eq(s.session.faults, 1)
    c.t = c.t + 30
    T.near(s:sinceFault(), 30, 1e-6)
end)

T.test("stats: итоги и журнал сохраняются и читаются после перезапуска", function()
    local path = os.tmpname()
    os.remove(path)
    local c, st, r, s = setup(path)
    s:tick(st)
    c.t = c.t + 2
    r.faults.offline = {since = c.t, text = "Нет связи"}
    s:tick(st)
    s:count("protectStops")
    T.ok(s:save())
    local s2 = Stats.new({clock = c.fn, path = path})
    T.eq(s2.total.sessions, 2)
    T.eq(s2.total.faults, 1)
    T.eq(s2.total.protectStops, 1)
    T.near(s2.total.energy, 1000 * 20 * 2, 1e-6)
    T.eq(#s2.journal, 1)
    T.ok(s2.journal[1].lost, "незакрытая авария прошлого запуска помечена")
    T.no(s2:duration(s2.journal[1]))
    os.remove(path)
end)

T.test("stats: битый файл не роняет программу", function()
    local path = os.tmpname()
    local f = io.open(path, "w") f:write("os.exit()") f:close()
    local c = T.clock(0)
    local s = Stats.new({clock = c.fn, path = path})
    T.eq(s.total.sessions, 1)
    os.remove(path)
end)

T.test("stats: авария МЭ у нескольких реакторов — одна запись на комплекс", function()
    local c, st, r, s = setup()
    local r2 = st:newReactor(2, "a2")
    s:tick(st)
    c.t = c.t + 1
    r.faults.me_low = {since = c.t, text = "Мало хладагента в МЭ"}
    r2.faults.me_low = {since = c.t, text = "Мало хладагента в МЭ"}
    s:tick(st)
    T.eq(#s.journal, 1)
    T.eq(s.journal[1].slot, 0)
    T.eq(s.session.faults, 1)
    r.faults.me_low = nil
    c.t = c.t + 1
    s:tick(st)
    T.no(s.journal[1].dur, "у второго реактора авария ещё идёт")
    r2.faults.me_low = nil
    c.t = c.t + 1
    s:tick(st)
    T.near(s.journal[1].dur, 2, 1e-6)
end)

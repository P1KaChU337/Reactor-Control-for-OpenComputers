-- Статистика и журнал аварий.
-- Раз в секунду tick() сравнивает аварии каждого реактора с прошлым замером: так в журнал попадает
-- всё (защита, «нет связи», блокировка), откуда бы авария ни пришла. Энергия считается по генерации
-- работающих реакторов. Итоги «за всё время» и последние записи журнала сохраняются в файл,
-- поэтому переживают перезапуск программы.
local serialize = require("core.serialize")
local fsutil = require("core.fsutil")

local Stats = {}
Stats.__index = Stats

Stats.JOURNAL_KEEP = 100   -- записей журнала в памяти и в файле
Stats.TICKS = 20           -- тиков Minecraft в секунде: RF/t * 20 = RF/с
Stats.SHARED = {me_low = true, me_lost = true}   -- аварии всего комплекса (slot = 0 в журнале)

local function newTotals() return {energy = 0, runtime = 0, faults = 0, protectStops = 0, autoStarts = 0, sessions = 0} end

-- opts: clock, path (файл итогов; nil — не сохранять)
function Stats.new(opts)
    local self = setmetatable({}, Stats)
    self.clock = opts.clock
    self.path = opts.path
    self.startedAt = self.clock()
    self.session = {energy = 0, peakRf = 0, faults = 0, protectStops = 0, autoStarts = 0, reactorTime = 0, lastFault = nil}
    self.total = newTotals()
    self.journal = {}          -- {session, t (с от запуска программы), slot (0 — весь комплекс), code, text, dur (nil — ещё идёт)}
    self.open = {}             -- slot .. ":" .. code -> запись журнала
    self.lastTick = nil
    self.version = 0
    self:load()
    self.total.sessions = self.total.sessions + 1
    self.sessionNo = self.total.sessions
    return self
end

function Stats:load()
    if not self.path then return end
    local text = fsutil.read(self.path)
    local data = text and serialize.unserialize(text)
    if type(data) ~= "table" then return end
    if type(data.total) == "table" then
        for k, v in pairs(newTotals()) do self.total[k] = tonumber(data.total[k]) or v end
    end
    if type(data.journal) == "table" then
        for _, e in ipairs(data.journal) do
            if type(e) == "table" and tonumber(e.t) and tonumber(e.slot) and type(e.text) == "string" then
                -- незакрытые записи прошлого запуска: длительность неизвестна
                self.journal[#self.journal + 1] = {session = tonumber(e.session) or 0, t = tonumber(e.t), slot = tonumber(e.slot),
                    code = tostring(e.code or ""), text = e.text, dur = tonumber(e.dur), lost = e.dur == nil}
            end
        end
    end
end

function Stats:save()
    if not self.path then return true end
    local journal = {}
    for i = math.max(1, #self.journal - Stats.JOURNAL_KEEP + 1), #self.journal do
        local e = self.journal[i]
        journal[#journal + 1] = {session = e.session, t = e.t, slot = e.slot, code = e.code, text = e.text, dur = e.dur}
    end
    return fsutil.writeAtomic(self.path, serialize.serialize({total = self.total, journal = journal}, true))
end

function Stats:touch() self.version = self.version + 1 end

-- Счётчики событий: "protectStops", "autoStarts"
function Stats:count(name)
    self.session[name] = (self.session[name] or 0) + 1
    self.total[name] = (self.total[name] or 0) + 1
    self:touch()
end

local function push(self, e)
    self.journal[#self.journal + 1] = e
    while #self.journal > Stats.JOURNAL_KEEP do table.remove(self.journal, 1) end
end

-- Раз в секунду: энергия, время работы, открытие/закрытие аварий
function Stats:tick(state, now)
    now = now or self.clock()
    local dt = self.lastTick and math.max(0, math.min(5, now - self.lastTick)) or 0
    self.lastTick = now
    local rf = state:totalRf()
    local energy = rf * Stats.TICKS * dt
    self.session.energy = self.session.energy + energy
    self.total.energy = self.total.energy + energy
    self.total.runtime = self.total.runtime + dt
    if rf > self.session.peakRf then self.session.peakRf = rf end

    -- Аварии МЭ общие для всех жидкостных реакторов: одна запись на комплекс, а не на каждый реактор
    local seen = {}
    for slot, r in pairs(state.reactors) do
        if r.running then self.session.reactorTime = self.session.reactorTime + dt end
        for code, f in pairs(r.faults) do
            local shared = Stats.SHARED[code]
            local key = shared and ("all:" .. code) or (slot .. ":" .. code)
            seen[key] = true
            if not self.open[key] then
                local e = {session = self.sessionNo, t = now - self.startedAt, slot = shared and 0 or slot,
                    code = code, text = f.text or code}
                self.open[key] = e
                push(self, e)
                self.session.faults = self.session.faults + 1
                self.total.faults = self.total.faults + 1
                self.session.lastFault = now
                self:touch()
            end
        end
    end
    for key, e in pairs(self.open) do
        if not seen[key] then
            e.dur = now - self.startedAt - e.t
            self.open[key] = nil
            self:touch()
        end
    end
end

-- Длительность идущей аварии
function Stats:duration(e, now)
    if e.dur then return e.dur end
    if e.session == self.sessionNo then return (now or self.clock()) - self.startedAt - e.t end
end

function Stats:uptime(now) return (now or self.clock()) - self.startedAt end

-- Сколько секунд без аварий (nil — аварий в этой сессии не было: тогда всё время работы)
function Stats:sinceFault(now)
    now = now or self.clock()
    for _ in pairs(self.open) do return 0 end
    local last = self.session.lastFault
    if not last then return now - self.startedAt end
    local lastEnd = last
    for _, e in ipairs(self.journal) do
        if e.session == self.sessionNo and e.dur then lastEnd = math.max(lastEnd, self.startedAt + e.t + e.dur) end
    end
    return math.max(0, now - lastEnd)
end

return Stats

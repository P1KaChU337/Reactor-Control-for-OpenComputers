-- Все действия над комплексом. Один вход и для кнопок, и для чат-команд, и для защиты.
local reactorHw = require("hw.reactor")
local protection = require("logic.protection")

local Actions = {}
Actions.__index = Actions

-- app: {state, cfg, saveConfig(), log, proxies, scheduler, computer}
function Actions.new(app) return setmetatable({app = app}, Actions) end

local function targets(state, slot)
    if slot then
        local r = state.reactors[slot]
        return r and {r} or {}
    end
    return state:list()
end

local function doStart(self, r)
    local proxy = self.app.proxies.reactors[r.slot]
    local ok, err = reactorHw.activate(proxy)
    if ok then
        r.running = true
        r.halted = false
        r.startedAt = self.app.clock()
        self.app.state:touch()
        return true
    end
    self.app.log:error("Реактор #" .. r.slot .. ": не удалось запустить: " .. tostring(err))
    return false
end

local function doStop(self, r)
    local proxy = self.app.proxies.reactors[r.slot]
    local ok, err = reactorHw.deactivate(proxy)
    if ok then
        r.running = false
        r.stoppedAt = self.app.clock()
        self.app.state:touch()
        return true
    end
    self.app.log:error("Реактор #" .. r.slot .. ": не удалось остановить: " .. tostring(err))
    return false
end

local function kindName(r)
    return r.kind == "fluid" and "жидкостный" or r.kind == "air" and "воздушный" or "?"
end
Actions.kindName = kindName

-- Запуск по просьбе пользователя (slot = nil: все)
function Actions:start(slot, who)
    local state, log, cfg = self.app.state, self.app.log, self.app.cfg
    local list = targets(state, slot)
    if #list == 0 then log:warn(slot and ("Реактора #" .. slot .. " нет") or "Не подключено ни одного реактора!") return end
    if not slot then log:info("Запуск реакторов...") end
    local started, already, waiting, offline = 0, 0, 0, 0
    for _, r in ipairs(list) do
        if not r.online then
            offline = offline + 1
            log:warn("Реактор #" .. r.slot .. ": нет связи, запуск невозможен")
        else
            -- Запуск при пустом буфере опасен (реактор может взорваться): даём не больше maxManualStarts попыток
            local blocked = false
            if r.faults.locked then
                blocked = true
            elseif r.faults.buffer_low and not r.running then
                r.manualTries = (r.manualTries or 0) + 1
                if r.manualTries > cfg.maxManualStarts then
                    r.faults.locked = {since = self.app.clock(), text = protection.TEXT.locked}
                    blocked = true
                else
                    log:warn(string.format("Реактор #%d: запуск при пустом буфере, попытка %d из %d",
                        r.slot, r.manualTries, cfg.maxManualStarts))
                end
            end
            if blocked then
                r.desired = false
                r.halted = false
                log:error("Реактор #" .. r.slot .. " заблокирован: хладагент не поступает в реактор. "
                    .. "Проверьте подключение МЭ к реактору и запустите вручную через интерфейс реактора")
            else
            r.desired = true
            -- ручной запуск сбрасывает "частые аварии" и аварию буфера: пользователь берёт решение на себя,
            -- защита всё равно остановит реактор, если буфер начнёт пустеть
            r.faults.unstable = nil
            r.faults.buffer_low = nil
            r.restarts = {}
            if r.running then
                already = already + 1
                if slot then log:warn("Реактор #" .. r.slot .. " уже запущен") end
            elseif protection.hasFaults(r) then
                local _, text = protection.firstFault(r)
                r.halted = true
                waiting = waiting + 1
                log:warn("Реактор #" .. r.slot .. " не запущен: " .. text
                    .. (cfg.autoRestart and ". Запустится сам, когда авария пройдёт" or ""))
            elseif doStart(self, r) then
                started = started + 1
                log:ok("Реактор #" .. r.slot .. " (" .. kindName(r) .. ") запущен!")
            end
            end
        end
    end
    if not slot then
        if started == 0 and waiting == 0 and offline == 0 and already == #list then
            log:warn("Все реакторы уже запущены!")
        elseif started > 0 and started + already == #list then
            log:ok("Реакторы запущены! (" .. (started + already) .. "/" .. #list .. ")")
        elseif started > 0 then
            log:warn("Запущено " .. started .. ", работает " .. (started + already) .. " из " .. #list)
        end
    end
    state:touch()
end

function Actions:stop(slot, who)
    local state, log = self.app.state, self.app.log
    local list = targets(state, slot)
    if #list == 0 then log:warn(slot and ("Реактора #" .. slot .. " нет") or "Не подключено ни одного реактора!") return end
    if not slot then log:info("Отключение реакторов...") end
    local stopped, cancelled = 0, 0
    for _, r in ipairs(list) do
        local wasWaiting = r.halted and r.desired and not r.running
        r.desired = false
        r.halted = false
        if r.online and r.running then
            if doStop(self, r) then
                stopped = stopped + 1
                log:ok("Реактор #" .. r.slot .. " (" .. kindName(r) .. ") отключен!")
            end
        elseif wasWaiting then
            cancelled = cancelled + 1
            log:info("Реактор #" .. r.slot .. ": автозапуск отменён")
        elseif slot then
            log:warn("Реактор #" .. r.slot .. " уже отключен")
        end
    end
    if not slot then
        if stopped == 0 and cancelled == 0 then log:warn("Реакторы уже отключены!")
        else log:ok("Реакторы отключены!") end
    end
    state:touch()
end

function Actions:toggle(slot, who)
    local r = self.app.state.reactors[slot]
    if not r then return end
    if r.running then self:stop(slot, who) else self:start(slot, who) end
end

-- Команды защиты
function Actions:apply(commands)
    for _, c in ipairs(commands) do
        local r = self.app.state.reactors[c.slot]
        if r and r.online then
            if c.op == "stop" and r.running then
                doStop(self, r)
                self.app.log:warn("Реактор #" .. r.slot .. " остановлен защитой: " .. tostring(protection.TEXT[c.reason] or c.reason))
                if self.app.stats then self.app.stats:count("protectStops") end
            elseif c.op == "start" and not r.running and c.reason == "auto" then
                if doStart(self, r) then
                    self.app.log:ok("Реактор #" .. r.slot .. " (" .. kindName(r) .. ") запущен автоматически")
                    if self.app.stats then self.app.stats:count("autoStarts") end
                end
            elseif c.op == "start" and not r.running then
                if doStart(self, r) then self.app.log:ok("Реактор #" .. r.slot .. " запущен") end
            end
        end
    end
end

-- Наблюдаемое состояние разошлось с ожидаемым (реактор включили/выключили не мы, кончилось топливо)
function Actions:observeRunning(r, observed)
    if observed == nil or observed == r.running then return end
    local log = self.app.log
    if observed then
        r.running = true
        r.desired = true
        r.halted = false
        r.startedAt = self.app.clock()   -- льготный период до первого долива, как при запуске из программы
        if r.faults.locked or r.faults.buffer_low then
            r.faults.locked = nil
            r.faults.buffer_low = nil
            r.manualTries = 0
            log:ok("Реактор #" .. r.slot .. " запущен через интерфейс реактора, блокировка снята")
        else
            log:info("Реактор #" .. r.slot .. " запущен не программой")
        end
    else
        r.running = false
        r.stoppedAt = self.app.clock()
        if not protection.hasFaults(r) then
            r.desired = false
            r.halted = false
            local noFuel = r.rods and r.rods.count > 0 and r.rods.max <= 0
            log:warn("Реактор #" .. r.slot .. (noFuel and " остановился: кончилось топливо" or " остановлен не программой"))
        end
    end
    self.app.state:touch()
end

-- Забыть реактор, которого больше нет (только без связи). renumber: сдвинуть остальные номера по порядку.
function Actions:forget(slot, renumber)
    local app = self.app
    local state, cfg, log = app.state, app.cfg, app.log
    local r = state.reactors[slot]
    if not r then return false, "Реактора #" .. tostring(slot) .. " нет" end
    if r.online then return false, "Реактор #" .. slot .. " на связи — забыть можно только пропавший реактор" end
    cfg.reactorSlots[r.address] = nil
    state:removeReactor(slot)
    app.proxies.reactors[slot] = nil
    log:ok("Реактор #" .. slot .. " забыт")
    if renumber then
        local list = state:list()
        local newReactors, newProxies = {}, {}
        local moved = {}
        for i, rr in ipairs(list) do
            local old = rr.slot
            if old ~= i then moved[#moved + 1] = "#" .. old .. " -> #" .. i end
            newProxies[i] = app.proxies.reactors[old]
            rr.slot = i
            newReactors[i] = rr
            cfg.reactorSlots[rr.address] = i
        end
        state.reactors = newReactors
        app.proxies.reactors = newProxies
        if #moved > 0 then log:info("Номера реакторов: " .. table.concat(moved, ", ")) end
    end
    app.saveConfig()
    state:touch()
    return true
end

function Actions:refreshMe()
    local me, sched = self.app.state.me, self.app.scheduler
    local wait = math.max(0, (me.cooldownUntil or 0) - self.app.clock())
    sched:runSoon("me", wait)
    if wait > 0 then
        self.app.log:info(string.format("МЭ обновится через %d с (ограничение сервера)", math.ceil(wait)))
    end
end

function Actions:setThreshold(v)
    v = tonumber(v)
    if not v or v < 0 then return false end
    self.app.cfg.threshold = math.floor(v)
    self.app.saveConfig()
    self.app.log:info("Порог жидкости: " .. self.app.cfg.threshold .. " mB")
    self.app.state:touch()
    return true
end

-- Белый список игроков -> computer.addUser/removeUser
-- Белый список -> пользователи компьютера (computer.addUser/removeUser).
-- Истина — реальный список computer.users(), а не записи в конфиге: доступ мог не выдаться
-- (OpenComputers выдаёт его только игроку в сети), компьютер могли заменить и т.п.
-- Кому не удалось выдать — пробуем снова (app вызывает это раз в 30 с), предупреждение пишется один раз.
function Actions:syncUsers()
    local cfg, log, computer = self.app.cfg, self.app.log, self.app.computer
    if not computer or not computer.addUser then return true end
    self.userWarned = self.userWarned or {}
    local want, have = {}, {}
    for _, n in ipairs(cfg.users) do want[n] = true end
    -- computer.users() возвращает имена несколькими значениями (в OpenOS); таблицу тоже понимаем
    local res = computer.users and table.pack(pcall(computer.users)) or {false}
    if res[1] then
        if type(res[2]) == "table" then
            for _, n in ipairs(res[2]) do have[n] = true end
        else
            for i = 2, res.n do if type(res[i]) == "string" then have[res[i]] = true end end
        end
    else
        for _, n in ipairs(cfg.usersApplied) do have[n] = true end
    end
    local missing = 0
    for _, n in ipairs(cfg.users) do
        if not have[n] then
            local ok, err = computer.addUser(n)
            if ok then
                have[n] = true
                self.userWarned[n] = nil
                log:ok("Доступ к компьютеру выдан: " .. n)
            else
                missing = missing + 1
                if not self.userWarned[n] then
                    self.userWarned[n] = true
                    log:warn("Не удалось выдать доступ " .. n .. " (" .. tostring(err) .. "), повторю, когда игрок зайдёт")
                end
            end
        end
    end
    -- лишних убираем, только если белый список не пуст (иначе компьютер открыт для всех — так задумано)
    if #cfg.users > 0 then
        for n in pairs(have) do
            if not want[n] then
                pcall(computer.removeUser, n)
                have[n] = nil
                log:info("Доступ к компьютеру убран: " .. n)
            end
        end
    end
    local applied = {}
    for _, n in ipairs(cfg.users) do if have[n] then applied[#applied + 1] = n end end
    local changed = #applied ~= #cfg.usersApplied
    for i, n in ipairs(applied) do if cfg.usersApplied[i] ~= n then changed = true end end
    if changed then
        cfg.usersApplied = applied
        self.app.saveConfig()
    end
    if #cfg.users == 0 and not self.openWarned then
        self.openWarned = true
        log:warn("Компьютер не защищён: добавьте игроков в белый список")
    elseif #cfg.users > 0 then
        self.openWarned = nil
    end
    return missing == 0
end

-- Может ли игрок управлять программой (кнопки, клавиатура). Пустой белый список — могут все.
function Actions:canUse(player)
    local users = self.app.cfg.users
    if #users == 0 then return true end
    for _, n in ipairs(users) do if n == player then return true end end
    return false
end

function Actions:addUser(name)
    local cfg = self.app.cfg
    name = tostring(name or ""):match("^%s*(.-)%s*$")
    if #name < 3 or #name > 16 then return false, "Ник должен быть от 3 до 16 символов" end
    for _, n in ipairs(cfg.users) do if n == name then return false, "Уже в белом списке" end end
    cfg.users[#cfg.users + 1] = name
    self.app.saveConfig()
    self:syncUsers()
    return true
end

function Actions:removeUser(name)
    local cfg = self.app.cfg
    for i, n in ipairs(cfg.users) do
        if n == name then
            table.remove(cfg.users, i)
            self.app.saveConfig()
            self:syncUsers()
            return true
        end
    end
    return false, "Нет в белом списке"
end

return Actions

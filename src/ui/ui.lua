-- Интерфейс: рисует состояние в буфер и превращает нажатия в действия.
-- Ничего не опрашивает и ничего не ждёт. Модальное окно — это слой поверх главного экрана,
-- главный цикл и защита при этом работают как обычно.
local image = require("image")
local G = require("ui.gfx")
local theme = require("ui.theme")

local UI = {}
UI.__index = UI

UI.PRESS_TIME = 0.2       -- сколько кнопка выглядит нажатой
UI.CLOCK_INTERVAL = 1     -- перерисовка часов и таймеров
UI.MIN_FRAME = 0.1        -- не чаще 10 кадров в секунду

-- opts: imagesDir
function UI.new(app, buffer, opts)
    local self = setmetatable({}, UI)
    self.app = app
    self.buffer = buffer
    self.imagesDir = opts.imagesDir
    self.images = {}
    self.hits = {}
    self.pressed = {}         -- id -> время отпускания
    self.modal = nil          -- открытое окно (screens.settings / screens.info)
    self.drawnVersion = -1
    self.lastFrame = -math.huge
    self.nextClock = 0
    self.dirty = true
    self.main = require("ui.screens.main")
    G.init(buffer)
    return self
end

function UI:clock() return self.app.clock() end

function UI:theme() return theme.get(self.app.cfg.theme) end

function UI:background()
    local t = self:theme()
    if self.images[t.name] == nil then
        local pic, err = image.load(self.imagesDir .. "/" .. t.image)
        if pic and t.recolor then
            for layer = 3, 4 do
                local arr = pic[layer]
                for i = 1, #arr do arr[i] = t.recolor[arr[i]] or arr[i] end
            end
        end
        self.images[t.name] = pic or false
        if not pic then self.app.log:error("Нет картинки " .. t.image .. ": " .. tostring(err)) end
    end
    return self.images[t.name] or nil
end

-- Зона нажатия на текущем кадре. Позже добавленные лежат сверху.
function UI:hit(x1, y1, x2, y2, fn, id)
    self.hits[#self.hits + 1] = {x1 = x1, y1 = y1, x2 = x2, y2 = y2, fn = fn, id = id}
end

function UI:isPressed(id) return id ~= nil and (self.pressed[id] or 0) > self:clock() end

-- Кнопка с зоной нажатия и анимацией
function UI:button(id, x, y, len, text, color, textColor, onClick)
    local x1, y1, x2, y2 = G.button(x, y, len, text, color, textColor or self:theme().textBtn, self:isPressed(id))
    self:hit(x1, y1, x2, y2, onClick, id)
end

function UI:invalidate() self.dirty = true end

function UI:openModal(screen)
    self.modal = screen
    if screen.open then screen.open(self) end
    self:invalidate()
end

function UI:closeModal()
    self.modal = nil
    self:invalidate()
end

-- Заставка (ui/splash.lua) поверх всего на первые секунды работы.
-- Время анимации (splashT) копится по нарисованным кадрам, а не по часам: шаг кадра не больше
-- SPLASH_STEP. Пока идёт загрузка (app:init — десятки вызовов компонентов по тику каждый),
-- анимация стоит и показывает, что грузится; потом проигрывается целиком. Если компьютер
-- медленный, анимация замедляется, но не перескакивает.
UI.SPLASH_STEP = 0.15
UI.SPLASH_MAX_WALL = 20     -- страховка: заставка не дольше N секунд по часам

function UI:startSplash()
    self.splashStart = self:clock()
    self.splashT = 0
    self.splashLast = nil
    self.splashLoading = true
end

-- шаг загрузки: показать надпись и сразу вывести кадр (во время app:init главного цикла ещё нет)
function UI:splashStatus(text)
    if not self.splashStart then return end
    self.splashText = text
    self:frame(true)
end

-- загрузка закончилась: анимация пойдёт с этого момента, время загрузки не засчитывается
function UI:splashReady()
    if not self.splashStart then return end
    self.splashLoading = false
    self.splashText = nil
    self.splashLast = self:clock()
end

function UI:splashActive()
    if not self.splashStart then return false end
    local splash = require("ui.splash")
    if self.splashT < splash.DURATION and self:clock() - self.splashStart < UI.SPLASH_MAX_WALL then return true end
    self:endSplash()
    return false
end

function UI:endSplash()
    self.splashStart = nil
    self.dirty = true
    self.buffer.clear(0x000000)
end

-- Сколько можно спать до следующего кадра (для главного цикла)
function UI:timeUntilNext()
    local now = self:clock()
    if self.splashStart then return math.max(0, self.lastFrame + UI.MIN_FRAME - now) end
    local t = self.nextClock - now
    for _, untilT in pairs(self.pressed) do
        if untilT > now and untilT - now < t then t = untilT - now end
    end
    if self.modal and self.modal.wakeIn then
        local w = self.modal.wakeIn(self)
        if w and w < t then t = w end
    end
    if self.dirty then t = math.min(t, self.lastFrame + UI.MIN_FRAME - now) end
    return math.max(0, t)
end

function UI:frame(force)
    local now = self:clock()
    if self:splashActive() then
        if not force and now - self.lastFrame < UI.MIN_FRAME then return false end
        self.lastFrame = now
        self.hits = {}
        if not self.splashLoading then
            local dt = self.splashLast and math.min(now - self.splashLast, UI.SPLASH_STEP) or 0
            self.splashT = self.splashT + math.max(0, dt)
            self.splashLast = now
        end
        require("ui.splash").draw(self, self.splashT)
        self.buffer.drawChanges()
        return true
    end
    -- найдено обновление: показать окно один раз (если сейчас не открыто другое окно)
    local latest = self.app.remote and self.app.remote.latest
    if latest and self.updateShown ~= latest and not self.modal then
        self.updateShown = latest
        self:openModal(require("ui.screens.update"))
    end
    local state = self.app.state
    local need = force or self.dirty or state.version ~= self.drawnVersion or now >= self.nextClock
    for id, untilT in pairs(self.pressed) do
        if untilT <= now then self.pressed[id] = nil need = true end
    end
    if self.modal and self.modal.wakeIn then
        local w = self.modal.wakeIn(self)
        if w and w <= 0 then need = true end
    end
    if not need or (not force and now - self.lastFrame < UI.MIN_FRAME) then return false end
    self.lastFrame = now
    self.drawnVersion = state.version
    self.dirty = false
    self.nextClock = now + (self:theme().festive and require("ui.festive").STEP or UI.CLOCK_INTERVAL)
    self.hits = {}
    self.main.draw(self)
    if self.modal then
        self.hits = {}   -- под окном ничего не нажимается
        G.dim(0.4)
        self.modal.draw(self)
    end
    self.buffer.drawChanges()
    return true
end

-- Чужим (не из белого списка) интерфейс не отвечает. Пустой белый список — пускаем всех.
function UI:allowed(player)
    if self.app.actions:canUse(player) then return true end
    local now = self:clock()
    self.denied = self.denied or {}
    if (self.denied[player or "?"] or -math.huge) + 60 <= now then
        self.denied[player or "?"] = now
        self.app.log:warn("Игрок " .. tostring(player) .. " не в белом списке: управление запрещено")
    end
    return false
end

function UI:touch(x, y, button, player)
    if not self:allowed(player) then return false end
    if self.splashStart then self:endSplash() return true end   -- нажатие пропускает заставку
    for i = #self.hits, 1, -1 do
        local h = self.hits[i]
        if x >= h.x1 and x <= h.x2 and y >= h.y1 and y <= h.y2 then
            -- сначала показать нажатие (действие может занять несколько тиков: каждый вызов реактора = тик),
            -- потом выполнить, и только после этого отсчитывать время "отжатия"
            if h.id then
                self.pressed[h.id] = math.huge
                self:frame(true)
            end
            if h.fn then h.fn(x, y, player) end
            if h.id then self.pressed[h.id] = self:clock() + UI.PRESS_TIME end
            self:invalidate()
            return true
        end
    end
    return false
end

function UI:key(char, code, player)
    if not self:allowed(player) then return end
    if self.splashStart then self:endSplash() return end
    if self.modal and self.modal.key then
        self.modal.key(self, char, code, player)
        self:invalidate()
    end
end

function UI:scroll(x, y, dir, player)
    if not self:allowed(player) then return end
    if self.modal and self.modal.scroll then
        self.modal.scroll(self, x, y, dir)
        self:invalidate()
    end
end

-- Подключение к приложению: события и кадры в общем цикле
function UI:attach()
    local app = self.app
    app:on("touch", function(_, _, x, y, button, player) self:touch(x, y, button, player) end)
    app:on("key_down", function(_, _, char, code, player) self:key(char, code, player) end)
    app:on("scroll", function(_, _, x, y, dir, player) self:scroll(x, y, dir, player) end)
    app.onFrame = function() self:frame() end
    app.waitHint = function() return self:timeUntilNext() end
end

return UI

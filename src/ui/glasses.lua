-- Вывод на очки OpenGlasses: оставшееся время до распада стержней каждого реактора.
-- Использует готовый расчёт программы (r.burn:remaining) — те же цифры, что на главном экране.
-- Только читает app.state и ничего не меняет в логике защиты.
local fmt = require("ui.format")

local M = {}
M.__index = M

local LINES = 8 -- заголовок, до 6 реакторов (State.MAX_REACTORS), строка статуса

function M.new(app)
  local component = app.component
  if not component.isAvailable("glasses") then return nil end
  local g = component.glasses

  -- Удаляем виджеты от предыдущего запуска.
  pcall(g.removeAll)

  local self = setmetatable({app = app, g = g, lines = {}, cache = {}}, M)
  for i = 1, LINES do
    local w = g.addText2D()
    w.addTranslation(16, 14 + (i - 1) * 12, 0)
    w.setText("")
    self.lines[i] = w
  end
  return self
end

-- Меняем текст только когда он изменился: меньше вызовов компонента.
function M:set(i, text)
  text = text or ""
  if self.cache[i] ~= text then
    self.cache[i] = text
    self.lines[i].setText(text)
  end
end

function M:reactorLine(r, now)
  local name = "Реактор " .. tostring(r.slot) .. ": "

  if not r.online then return name .. "нет связи" end

  local rods = r.rods
  if not rods or (rods.count or 0) == 0 then return name .. "нет стержней" end

  -- first: до распада первого стержня, last: до распада последнего
  local first, last = r.burn:remaining(now, r.running, r.stoppedAt)
  if not first then
    return name .. (r.running and "замер..." or "остановлен")
  end

  local text = name .. fmt.hms(first) .. " / " .. fmt.hms(last)
  if not r.running then text = text .. " (стоп)" end
  return text
end

function M:draw(now)
  local list = self.app.state:list()

  self:set(1, "Время до распада")

  local running = 0
  for i = 1, LINES - 2 do
    local r = list[i]
    if r then
      if r.running then running = running + 1 end
      self:set(i + 1, self:reactorLine(r, now))
    else
      self:set(i + 1, "")
    end
  end

  if #list == 0 then
    self:set(2, "Реакторы не найдены")
    self:set(LINES, "")
  else
    self:set(LINES, "Работает: " .. running .. " из " .. #list)
  end
end

-- Безопасная обёртка: отключённые очки не должны мешать программе.
function M:tick(now)
  local ok, err = pcall(self.draw, self, now)
  if not ok then
    self.cache = {} -- после переподключения перерисуем всё
    return false, err
  end
  return true
end

function M:clear()
  pcall(self.g.removeAll)
end

return M
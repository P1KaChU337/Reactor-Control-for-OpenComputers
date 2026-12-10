-- Варианты «2027» и окно настроек с интервалом МЭ
local emu = __EMU__
emu.nick = "P1KaChU337"   -- нажимает игрок из белого списка
local mocks = require("mocks")
local OUT = os.getenv("EMU_OUT") or "/tmp/rc_emu_out"
local POS = os.getenv("YEAR_POS") or "plate"
io.popen("mkdir -p " .. OUT):close()
emu.install("../../src", "/home/reactorcontrol")
local fs = require("filesystem")
fs.makeDirectory("/home/reactorcontrol/data")
local f = io.open("/home/reactorcontrol/data/config.cfg", "w")
f:write('{firstStart = false, splash = false, users = {"P1KaChU337", "oGoOgO"}, usersApplied = {"P1KaChU337", "oGoOgO"}, threshold = 500000, theme = "newyear"}')
f:close()
for i = 1, 6 do emu.addComponent(mocks.reactor({fluid = i ~= 5, gen = i == 5 and 651800 or 7793856})) end
emu.addComponent(mocks.me({fluid = 10018613}))
emu.addComponent(mocks.flux())
emu.queue = {}
local realRequire = require
_G.require = function(name)
    local m = realRequire(name)
    if name == "ui.festive" then m.YEAR_POS = POS end
    if name == "core.app" and not m.__wrapped then
        local new = m.new
        m.new = function(...) local a = new(...) _G.__RC_APP__ = a return a end
        m.__wrapped = true
    end
    return m
end
local function shot(n) emu.dump(OUT .. "/year_" .. POS .. "_" .. n .. ".txt") end
local function log(s) io.stderr:write("[check] " .. s .. "\n") end
emu.at(2, function() emu.touch(50, 45) end)
emu.at(60, function() shot("main") end)
emu.at(61, function() emu.touch(6, 45) end)               -- настройки
emu.at(62, function() emu.touch(40, 34) end)              -- интервал МЭ: 60 -> 20
emu.at(63, function() shot("settings") end)
emu.at(64, function() emu.touch(80, 34) end)              -- сохранить
emu.at(65, function()
    local a = _G.__RC_APP__
    log("cfg.meInterval=" .. tostring(a.cfg.meInterval) .. " task.interval=" .. a.scheduler.tasks.me.interval
        .. " next in " .. string.format("%.1f", a.scheduler.tasks.me.due - a.clock()))
end)
emu.at(130, function()
    local a = _G.__RC_APP__
    log("after 65s: lastOk=" .. string.format("%.1f", a.state.me.lastOk) .. " now=" .. string.format("%.1f", a.clock())
        .. " next in " .. string.format("%.1f", a.scheduler.tasks.me.due - a.clock()))
    local cfgText = io.open("/home/reactorcontrol/data/config.cfg"):read("a")
    log("saved meInterval: " .. tostring(cfgText:match("meInterval%s*=%s*(%d+)")))
end)
emu.endTime = 131
emu.runVirtual("/home/reactorcontrol/main.lua")

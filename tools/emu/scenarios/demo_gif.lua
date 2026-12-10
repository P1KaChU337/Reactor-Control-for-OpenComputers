-- Демо для GIF: заставка -> главный экран -> «Запуск реакторов!» -> настройки
local emu = __EMU__
emu.nick = "P1KaChU337"   -- нажимает игрок из белого списка
local mocks = require("mocks")
local OUT = os.getenv("EMU_OUT") or "/tmp/rc_emu_out"
local THEME = os.getenv("THEME") or "newyear"
io.popen("mkdir -p " .. OUT):close()
emu.install("../../src", "/home/reactorcontrol")
local fs = require("filesystem")
fs.makeDirectory("/home/reactorcontrol/data")
local f = io.open("/home/reactorcontrol/data/config.cfg", "w")
f:write('{firstStart = false, users = {"P1KaChU337", "oGoOgO"}, usersApplied = {"P1KaChU337", "oGoOgO"}, threshold = 500000, theme = "' .. THEME .. '"}')
f:close()
for i = 1, 6 do emu.addComponent(mocks.reactor({fluid = i ~= 5, gen = i == 5 and 651800 or 7793856})) end
emu.addComponent(mocks.me({fluid = 10018613}))
emu.addComponent(mocks.flux())
emu.addComponent(mocks.chatbox())
emu.queue = {}
local n = 0
local function frame() emu.dump(string.format("%s/demo_%03d.txt", OUT, n)) n = n + 1 end
local STEP = 0.25
for t = 0.01, 13.0, STEP do emu.at(t, frame) end
emu.at(6.6, function() emu.touch(50, 45) end)    -- «Запуск реакторов!»
emu.at(10.6, function() emu.touch(6, 45) end)    -- настройки
emu.endTime = 13.1
emu.runVirtual("/home/reactorcontrol/main.lua")

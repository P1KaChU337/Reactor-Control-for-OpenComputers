-- Кадры анимации новогодней темы: дамп экрана каждые 0.5 с
local emu = __EMU__
emu.nick = "P1KaChU337"   -- нажимает игрок из белого списка
local mocks = require("mocks")
local OUT = os.getenv("EMU_OUT") or "/tmp/rc_emu_out"
io.popen("mkdir -p " .. OUT):close()
emu.install("../../src", "/home/reactorcontrol")
local fs = require("filesystem")
fs.makeDirectory("/home/reactorcontrol/data")
local f = io.open("/home/reactorcontrol/data/config.cfg", "w")
f:write('{firstStart = false, splash = false, users = {"P1KaChU337"}, usersApplied = {"P1KaChU337"}, threshold = 500000, theme = "newyear"}')
f:close()
for i = 1, 6 do emu.addComponent(mocks.reactor({fluid = i ~= 5, gen = i == 5 and 651800 or 7793856})) end
emu.addComponent(mocks.me({fluid = 10018613}))
emu.addComponent(mocks.flux())
emu.queue = {}
emu.at(2, function() emu.touch(50, 45) end)
for i = 0, 19 do
    emu.at(60 + i * 0.5, function() emu.dump(string.format("%s/anim_%02d.txt", OUT, i)) end)
end
emu.endTime = 70.5
emu.runVirtual("/home/reactorcontrol/main.lua")

-- Оформление цифр «2027»: кадры анимации для стиля из YEAR_STYLE
local emu = __EMU__
emu.nick = "P1KaChU337"   -- нажимает игрок из белого списка
local mocks = require("mocks")
local OUT = os.getenv("EMU_OUT") or "/tmp/rc_emu_out"
local STYLE = os.getenv("YEAR_STYLE") or "toys"
io.popen("mkdir -p " .. OUT):close()
emu.install("../../src", "/home/reactorcontrol")
local fs = require("filesystem")
fs.makeDirectory("/home/reactorcontrol/data")
local f = io.open("/home/reactorcontrol/data/config.cfg", "w")
f:write('{firstStart = false, splash = false, users = {"P1KaChU337"}, usersApplied = {"P1KaChU337"}, threshold = 500000, theme = "newyear"}')
f:close()
for i = 1, 6 do emu.addComponent(mocks.reactor({fluid = i ~= 5})) end
emu.addComponent(mocks.me({fluid = 10018613}))
emu.queue = {}
local realRequire = require
_G.require = function(name)
    local m = realRequire(name)
    if name == "ui.festive" then m.YEAR_STYLE = STYLE end
    return m
end
emu.at(2, function() emu.touch(50, 45) end)
for i = 0, 11 do
    emu.at(30 + i * 0.5, function() emu.dump(string.format("%s/style_%s_%02d.txt", OUT, STYLE, i)) end)
end
emu.endTime = 36.5
emu.runVirtual("/home/reactorcontrol/main.lua")

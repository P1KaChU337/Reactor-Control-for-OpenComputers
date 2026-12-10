local emu = __EMU__
emu.nick = "P1KaChU337"   -- нажимает игрок из белого списка
local mocks = require("mocks")
local OUT = os.getenv("EMU_OUT") or "/tmp/rc_emu_out"
io.popen("mkdir -p " .. OUT):close()
emu.install("../../src", "/home/reactorcontrol")
local fs = require("filesystem")
fs.makeDirectory("/home/reactorcontrol/data")
local f = io.open("/home/reactorcontrol/data/config.cfg", "w")
f:write('{firstStart = false, splash = false, users = {"P1KaChU337", "oGoOgO"}, usersApplied = {"P1KaChU337", "oGoOgO"}, threshold = 500000, theme = "newyear"}')
f:close()
local rs = {}
local fuelBase = {3900, 6200, 2500, 7400, 5100, 8300}
for i = 1, 6 do
    local r = mocks.reactor({fluid = i ~= 5, gen = i == 5 and 651800 or 7793856, temp = i == 5 and 0 or 9998})
    local k = 0
    for slot, rod in pairs(r.state.rods) do k = k + 1 rod.fuel = math.min(10000, fuelBase[i] + (k * 337) % 4500) end
    rs[i] = r
    emu.addComponent(r)
end
emu.addComponent(mocks.me({fluid = 10018613}))
emu.addComponent(mocks.flux())
emu.addComponent(mocks.chatbox())
emu.queue = {}
local function shot(n) emu.dump(OUT .. "/ny_" .. n .. ".txt") end
emu.at(2, function() emu.touch(50, 45) end)
emu.at(150, function() shot("main1") end)
emu.at(151.2, function() shot("main2") end)
emu.at(152, function() emu.touch(6, 45) end)
emu.at(153, function() shot("settings") end)
emu.at(154, function() emu.touch(48, 18) end)   -- кнопка темы
emu.at(155, function() shot("settings2") end)
emu.at(156, function() emu.touch(5, 5) end)
emu.at(170.5, function() rs[2].state.supply = false end)
emu.at(200, function() shot("fault") end)
emu.endTime = 201
emu.runVirtual("/home/reactorcontrol/main.lua")

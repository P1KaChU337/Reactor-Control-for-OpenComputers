-- Заставка, новые кнопки «Статистика» / «Журнал аварий», окно статистики, настройки с метрикой, Flux
local emu = __EMU__
emu.nick = "P1KaChU337"   -- нажимает игрок из белого списка
local mocks = require("mocks")
local OUT = os.getenv("EMU_OUT") or "/tmp/rc_emu_out"
local THEME = os.getenv("THEME") or "dark"
io.popen("mkdir -p " .. OUT):close()
emu.install("../../src", "/home/reactorcontrol")
local fs = require("filesystem")
fs.makeDirectory("/home/reactorcontrol/data")
local f = io.open("/home/reactorcontrol/data/config.cfg", "w")
f:write('{firstStart = false, users = {"P1KaChU337", "oGoOgO"}, usersApplied = {"P1KaChU337", "oGoOgO"}, threshold = 500000, theme = "' .. THEME .. '"}')
f:close()
local rs = {}
for i = 1, 6 do rs[i] = mocks.reactor({fluid = i ~= 5, gen = i == 5 and 651800 or 7793856}) emu.addComponent(rs[i]) end
local me = mocks.me({fluid = 10018613})
emu.addComponent(me)
local flux = mocks.flux()
emu.addComponent(flux)
emu.queue = {}
local function shot(n) emu.dump(OUT .. "/ss_" .. THEME .. "_" .. n .. ".txt") end
for i = 0, 18 do emu.at(i * 0.25 + 0.01, function() shot(string.format("splash_%02d", i)) end) end
emu.at(6, function() emu.touch(50, 45) end)                         -- «Запуск реакторов!»
emu.at(40.5, function() rs[3].state.supply = false end)             -- авария буфера у №3
emu.at(70, function() emu.touch(50, 45) end)                        -- ручной запуск обратно
emu.at(70.2, function() rs[3].state.supply = true end)
emu.at(90, function() me.state.fluid = 400000 end)                  -- мало хладагента в МЭ
emu.at(140, function() me.state.fluid = 10018613 end)
emu.at(230, function() shot("main") end)
emu.at(231, function() emu.touch(75, 45) end)                       -- «Статистика»
emu.at(232, function() shot("stats") end)
emu.at(233, function() emu.touch(5, 5) end)
emu.at(234, function() emu.touch(75, 48) end)                       -- «Журнал аварий»
emu.at(235, function() shot("journal") end)
emu.at(236, function() emu.touch(5, 5) end)
emu.at(237, function() emu.touch(6, 45) end)                        -- настройки
emu.at(237.5, function() shot("settings") end)
emu.at(238, function() emu.touch(80, 30) end)                       -- «Единицы измерения: Настроить»
emu.at(238.5, function() emu.touch(50, 23) end)                     -- «Генерация всех»: Авто -> Rf/t
emu.at(239, function() shot("units") end)
emu.at(239.5, function() emu.touch(80, 32) end)                     -- «Сохранить и выйти»
emu.at(240, function() shot("after_units") end)
emu.at(241, function() flux.state.input = flux.state.output * 1.2 end)   -- дисбаланс Flux
emu.at(247, function() shot("flux") end)
emu.endTime = 248
emu.runVirtual("/home/reactorcontrol/main.lua")

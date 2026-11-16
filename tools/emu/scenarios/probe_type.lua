-- Зонд с --type: только транспозер и чат-бокс; методы со стороной — по 6 сторонам, инвентари по сторонам
local emu = __EMU__
local mocks = require("mocks")
emu.addComponent(mocks.reactor({fluid = true, active = true}))
emu.addComponent(mocks.me())
emu.addComponent(mocks.chatbox())

-- транспозер: сундук снизу (27 слотов, 2 стака), бак сверху; описания методов как в OpenComputers
local inv = {[0] = {size = 27, slots = {[1] = {name = "minecraft:iron_ingot", label = "Iron Ingot", size = 64, damage = 0},
                                       [5] = {name = "minecraft:coal", label = "Coal", size = 12, damage = 0}}}}
local tanks = {[1] = {{name = "water", label = "Water", amount = 8000, capacity = 16000}}}
local t = {type = "transposer", address = "transposer-0", __doc = {
    getInventorySize = "function(side:number):number -- Get the number of slots in the inventory on the specified side of the device.",
    getStackInSlot = "function(side:number, slot:number):table -- Get a description of the stack in the inventory on the specified side of the device.",
    getInventoryName = "function(side:number):string -- Get the the name of the inventory on the specified side of the device.",
    getTankCount = "function(side:number):number -- Get the number of tanks available on the specified side.",
    getFluidInTank = "function(side:number [, tank:number]):table -- Get a description of the fluid in the the specified tank on the specified side.",
    getSlotStackSize = "function(side:number, slot:number):number -- Get number of items in the specified slot of the inventory on the specified side of the device.",
    transferItem = "function(sourceSide:number, sinkSide:number[, count:number[, sourceSlot:number[, sinkSlot:number]]]):number -- Transfer some items between two inventories.",
}}
local moved = false
function t.getInventorySize(side) assert(type(side) == "number", "bad argument #1 (number expected, got no value)") return inv[side] and inv[side].size or nil, "no inventory" end
function t.getStackInSlot(side, slot) assert(type(slot) == "number", "bad argument #2") return inv[side] and inv[side].slots[slot] end
function t.getInventoryName(side) assert(type(side) == "number", "bad argument #1") return inv[side] and "minecraft:chest" or nil, "no inventory" end
function t.getTankCount(side) assert(type(side) == "number", "bad argument #1") return tanks[side] and #tanks[side] or 0 end
function t.getFluidInTank(side) assert(type(side) == "number", "bad argument #1") return tanks[side] or {n = 0} end
function t.getSlotStackSize(side, slot) assert(type(slot) == "number", "bad argument #2") return 0 end
function t.transferItem() moved = true return 1 end
emu.addComponent(t)
emu.queue = {}
emu.run("../probe/probe.lua", "--type=transposer,chat")
local f = io.open("/home/probe_report.txt", "r")
local report = f and f:read("a") or "НЕТ ОТЧЁТА"
print(report)
local fails = 0
local function check(c, m) print((c and "[ok] " or "[FAIL] ") .. m) if not c then fails = fails + 1 end end
check(report:find("=== transposer"), "транспозер опрошен")
check(report:find("=== chat_box"), "чат-бокс опрошен")
check(not report:find("=== htc_reactors"), "реакторы не опрашивались (не в --type)")
check(not report:find("ME: хладагент"), "раздел ME пропущен")
check(not report:find("Наблюдение"), "наблюдение за реактором пропущено")
check(report:find("getInventoryName%s+по сторонам"), "getInventoryName вызван по сторонам")
check(report:find("getStackInSlot%s+не вызывался: нужны аргументы"), "getStackInSlot не вызывался вслепую")
check(report:find("Iron Ingot") and report:find("Coal"), "содержимое сундука показано")
check(report:find("Water"), "жидкость в баке показана (getFluidInTank по сторонам)")
check(not moved, "transferItem не вызывался")
print(fails == 0 and "ALL OK" or ("FAILED: " .. fails))

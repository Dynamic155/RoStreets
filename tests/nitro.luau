-- The nitrous tank. Run from the repo root: luau tests/nitro.luau
local Nitro = require("../src/shared/Vehicle/Nitro")
local Rig = require("./rig")
local DT = 1 / 60
local function check(name, ok, value) print((if ok then "ok   " else "FAIL ") .. name, value or "") assert(ok, name) end
local n = Nitro.new(3)
local open = 0
for _ = 1, 60 * 5 do if n:step(true, true, DT) > 0 then open += DT end end
check("a tank lasts about as long as it says, s", open > 2.9 and open < 3.4, open)
for _ = 1, 60 * 2 do n:step(true, true, DT) end
check("holding the button on an empty tank does not stutter", n.push == 0 and not n.isOpen)
n:step(false, true, DT)
for _ = 1, 60 * 4 do n:step(false, true, DT) end
check("it fills up by itself", n.left > 0.15, n.left)
n:step(true, true, DT)
check("and can be used again", n.isOpen)
n:reward(5)
check("tricks fill it, but no further than full", n.left == 1)
check("nothing happens without the gas", n:step(true, false, DT) == 0 or not n.isOpen)
local none = Nitro.new(0)
check("a car without a bottle has none", none:step(true, true, DT) == 0)
local function sprint(push, wake, sling)
	local c = Rig.car(60, {})
	c.settle(1)
	c.v.input.throttle, c.v.nitro, c.v.wake, c.v.sling = 1, push, wake or 0, sling or 0
	c.settle(8)
	return c.kmh(), c.v.slideAngle
end
local slow, fast = sprint(0), sprint(1)
check("it is faster with it, km/h after 8 s", fast > slow + 15, fast)
check("and stays straight", select(2, sprint(1)) < 1)
local slung, towed = sprint(0, 0, 1), sprint(0, 1, 0)
check("a slingshot helps too, but less", slung > slow + 8 and slung < fast, slung)
check("and a tow a little", towed > slow, towed)
print("all checks passed")

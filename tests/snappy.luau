-- Turning at speed on keys: every car has to cross a lane quickly, lean no more for it, and not swing round when the key is
-- let go. Run from the repo root: luau --codegen tests/snappy.luau
local Fleet = require("../src/shared/Vehicle/FleetSettings")
local Pedals = require("../src/shared/Vehicle/Pedals")
local Settings = require("../src/shared/Vehicle/Settings")
local Rig = require("./rig")

local failures = 0
local function check(name, value, low, high, unit)
	local ok = value >= low and value <= high
	if not ok then failures += 1 end
	print(string.format("%-4s %-52s %7.2f %-4s (expected %g to %g)", if ok then "ok" else "FAIL", name, value, unit, low, high))
end

local QUICK = { coupe = 0.84, hatch = 0.84, muscle = 0.86, super = 0.78, van = 0.9, offroad = 1.12, lorry = 1.02 }
for name, most in QUICK do
	for _, speed in { 100, 150, 200 } do
		local c = Rig.car(60, { settings = if name == "coupe" then Settings.coupe() else Fleet.build(name) })
		c.setSpeed(speed)
		local pedals, keys = Pedals.new(), { forward = 0.6, backward = 0, handbrake = 0, steer = 0, analog = true }
		local lane, lean, slide = nil, 0, 0
		local function go(seconds, steer, each)
			keys.steer = steer
			local from = c.t
			while c.t - from < seconds do
				pedals:update(c.v, keys, c.dt)
				c.step()
				lean = math.max(lean, math.deg(math.acos(math.min(c.b.up.y, 1))))
				if each then each(c.t - from) end
			end
		end
		go(0.5, 0)
		local x = c.b.com.x
		go(1.6, 1, function(t) if not lane and math.abs(c.b.com.x - x) > 3.5 then lane = t end end)
		go(1.2, -1)
		go(2.5, 0, function() slide = math.max(slide, c.v.slideAngle) end)
		check(`{name} at {speed}, a lane further over after`, lane or 9, 0.3, most, "s")
		check("  leans", lean, 0, 7, "deg")
		check("  slides once the key is let go", slide, 0, 14, "deg")
		check("  and still turns after that", math.abs(c.b.omega.y), 0, 0.05, "r/s")
	end
end
assert(failures == 0, `{failures} checks failed`)
print("all checks passed")

-- The gearbox one shifts oneself, tires that wear down, an engine that takes knocks, and the keys.
-- Run from the repo root: luau tests/wear.luau
local Pedals = require("../src/shared/Vehicle/Pedals")
local Rig = require("./rig")
local Keys = require("../src/shared/Garage/Keys")
local Options = require("../src/shared/Garage/Options")
local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, value or "")
	assert(ok, name)
end
local function car()
	local self = Rig.car(60, { ground = function() return 0 end })
	function self.run(seconds, fn)
		local stop = self.t + seconds
		while self.t < stop do
			if fn and fn(self.t) then return true end
			self.step()
		end
		return false
	end
	self.run(1)
	return self
end

-- ---- Gears
local c = car()
local drive, input = c.v.drive, c.v.input
drive.isManual = true
input.throttle = 1
c.run(8)
check("it stays in first until told", drive.gear == 1 and c.kmh() < 75, c.kmh())
check("held by the limiter, which does it no good", drive.health < 1 and drive.health > 0.85, drive.health)
check("no reverse at speed", not drive:change(-1, c.v.speedForward) and drive.gear == 1)
check("second", drive:change(1, c.v.speedForward) and drive.gear == 2)
c.run(4)
check("goes on pulling", c.kmh() > 90, c.kmh())
check("not back into first now", not drive:change(-1, c.v.speedForward) and drive.gear == 2, c.kmh())
for _ = 1, 3 do drive:change(1, c.v.speedForward) end
check("there is an end to it", drive.gear == #drive.gearbox.ratios and not drive:change(1, c.v.speedForward), drive.gear)
input.throttle, input.brake = 0, 1
c.run(8)
check("at a red light it is in first again", drive.gear == 1 and math.abs(c.kmh()) < 1, c.kmh())
-- The brake stays a brake.
local pedals = Pedals.new()
c.run(2, function() pedals:update(c.v, { forward = 0, backward = 1, handbrake = 0, steer = 0, analog = false }, 1 / 60) end)
check("the brake does not reverse", math.abs(c.kmh()) < 1 and drive.gear == 1, c.kmh())
check("reverse", drive:change(-1, c.v.speedForward) and drive.gear == -1)
c.run(3, function() pedals:update(c.v, { forward = 1, backward = 0, handbrake = 0, steer = 0, analog = false }, 1 / 60) end)
check("the gas goes backwards now", c.kmh() < -8, c.kmh())

-- Well shifted it is about as quick as by itself, and pulling away in third is hopeless.
local function sprint(isManual, from)
	local one = car()
	one.v.drive.isManual = isManual
	one.v.drive.gear = from or 1
	one.v.input.throttle = 1
	local start = one.t
	one.run(40, function()
		if isManual and one.v.drive.rpm > one.v.drive.engine.maxRpm * 0.95 then one.v.drive:change(1, one.v.speedForward) end
		return one.kmh() >= 100
	end)
	return one.t - start
end
local auto, hand, third = sprint(false), sprint(true), sprint(true, 3)
check("0 to 100 by hand against by itself", math.abs(hand - auto) < 1, `{hand} {auto}`)
check("and from third", third > hand + 1.5, third)

-- ---- Tires
local function worn(one) local most = 0 for _, w in one.v.wheels do most = math.max(most, w.tire.wear) end return most end
c = car()
c.run(300, function() c.v.input.throttle = math.clamp((90 - c.kmh()) * 0.2, 0, 1) c.v.input.steer = math.sin(c.t * 0.5) * 0.35 end)
check("five minutes of ordinary driving hardly show", worn(c) < 0.12, worn(c))
c = car()
for _ = 1, 20 do
	c.setSpeed(90)
	local foot, began = Pedals.new(), c.t
	c.run(6, function()
		local pull = if c.t - began < 0.5 then 1 else 0
		foot:update(c.v, { forward = 1, backward = 0, handbrake = pull, steer = pull, analog = false }, 1 / 60)
	end)
end
check("two minutes of drifting do", worn(c) > 0.15 and worn(c) < 0.8, worn(c))
local function grip(wear)
	local one = car()
	for _, w in one.v.wheels do w.tire.wears, w.tire.wear = false, wear end
	one.v.input.throttle = 1
	one.run(30, function() return one.kmh() >= 100 end)
	one.v.input.throttle, one.v.input.brake = 0, 1
	local from = one.b.com
	one.run(12, function() return one.v.speedForward < 0.1 end)
	return vector.magnitude(one.b.com - from)
end
local new, bald = grip(0), grip(1)
check("bald ones take longer to stop, m from 100 km/h", bald > new * 1.15 and bald < new * 1.5, `{new} {bald}`)
c.v:reset()
check("a fresh car has fresh tires", worn(c) == 0)
for _, w in c.v.wheels do w.tire.wears = false end
c.run(20, function() c.v.input.throttle, c.v.input.steer = 1, 1 end)
check("nothing wears when that is off", worn(c) == 0)

-- ---- The engine
local function top(health)
	local one = car()
	one.v.drive.health = health
	one.v.input.throttle = 1
	local start, missed = one.t, 0
	one.run(60, function() missed += if one.v.drive.isMissing then 1 else 0 return one.kmh() >= 100 end)
	return one.t - start, missed
end
local well, none = top(1)
local ill, some = top(0.2)
check("a sick one is slower to 100", ill > well * 1.4 and ill < 40, `{well} {ill}`)
check("and misses beats, a healthy one never", none == 0 and some > 0, some)
c.v.drive:hurt(0.4)
check("a blow counts", math.abs(c.v.drive.health - 0.6) < 0.05, c.v.drive.health)
c.v.drive.wears = false
c.v.drive:hurt(0.4)
check("but not when that is off", c.v.drive.health > 0.55)
c.v:reset()
check("and a fresh car is well again", c.v.drive.health == 1)

-- ---- Keys
local set = Options.read(nil)
local seen = {}
for _, action in Keys.list do
	check(action.name .. " has a key of its own", Keys.names[action.key] and not seen[action.key], Keys.names[action.key])
	seen[action.key] = true
end
check("what W does", Keys.does(set, 119) == "gas" and Keys.shown(set, "nitro") == "Shift")
local changed = Keys.give(set, "horn", 119)
for id, value in changed do set[id] = value end
check("taking a key gives the old one in return", Keys.does(set, 119) == "horn" and Keys.does(set, 102) == "gas")
check("not any key will do", Keys.give(set, "horn", 13) == nil and Keys.give(set, "horn", 27) == nil)
local back = Options.read(set)
check("they are saved like the rest", back.key_horn == 119 and back.key_gas == 102 and Options.read({ key_horn = 13 }).key_horn == 102)
print("all checks passed")

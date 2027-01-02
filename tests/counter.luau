-- The counter-steering helper, for a driver with nothing but keys: how long slides last and how often they end in a spin,
-- with it and without it, and with every other helper off as on the drift track. Run: luau tests/counter.luau
local Pedals = require("../src/shared/Vehicle/Pedals")
local Cars = require("../src/shared/Garage/Cars")
local Rig = require("./rig")
local DEG = 180 / math.pi
local function check(name, ok, value) print((if ok then "ok   " else "FAIL ") .. name, value or "") assert(ok, name) end

-- Somebody at a keyboard: looks at the slide a fifth of a second ago, and presses left, right or nothing.
local STYLES = {
	gas = function() return 0 end, -- only stays on the throttle
	hands = function(slide) return if slide > 30 then -1 elseif slide < 18 then 1 else 0 end, -- steers against it, and in again
	late = function(slide) return if slide > 42 then -1 else 0 end,
	greedy = function(slide) return if slide < 35 then 1 else 0 end, -- steers in, and hopes
}
local function slide(id, kmh, style, counter, others, pull)
	local car = Rig.car(60, { settings = Cars.find(id).settings({}), assists = { steering = others, traction = others, drift = others, brakes = others, counter = counter } })
	car.settle(1)
	car.setSpeed(kmh)
	local pedals, keys = Pedals.new(), { forward = 1, backward = 0, handbrake = 1, steer = 1, nitro = 0, analog = false }
	local seen, held, worst, spun, t = {}, 0, 0, false, 0
	while t < 6 do
		t += car.dt
		local v = car.b:read().velocity
		local along, aside = vector.dot(v, car.b.forward), vector.dot(v, car.b.right)
		local now = if vector.magnitude(v) < 2 then 0 else -math.atan2(aside, along) * DEG -- to the right is more
		table.insert(seen, now)
		keys.handbrake = if t < pull then 1 else 0
		keys.steer = if t < pull then 1 else STYLES[style](seen[math.max(1, #seen - 12)])
		pedals:update(car.v, keys, car.dt)
		car.step()
		worst = math.max(worst, math.abs(now))
		if math.abs(now) > 100 then spun = true break end
		if math.abs(now) > 12 and vector.magnitude(v) > 5 then held += car.dt end
	end
	return spun, held, worst, car
end
local function all(counter, others, isLoud)
	local spins, held, n = 0, 0, 0
	for _, id in { "coupe", "sedan", "muscle", "super", "roadster", "taxi" } do
		for _, kmh in { 50, 70, 90 } do
			for style in STYLES do
				for _, pull in { 0.4, 0.7 } do
					local spun, h, worst = slide(id, kmh, style, counter, others, pull)
					n += 1 spins += if spun then 1 else 0 held += h
					if isLoud then print(string.format("  %-9s %d %-6s %.1f  %s held %.1f worst %.0f", id, kmh, style, pull, if spun then "SPUN" else "    ", h, worst)) end
				end
			end
		end
	end
	return spins, held / n, n
end
local before, short, n = all(0, 0)
local after, long = all(1, 0)
check("on keys alone almost every slide ends in a spin", before > n * 0.7, `{before} of {n}, sideways for {short // 0.1 / 10} s`)
check("with the helper hardly any does", after <= n * 0.06, `{after} of {n}`)
check("and they last longer", long > short * 1.8, `{long // 0.1 / 10} s`)
local was = all(0, 1)
local is = all(1, 1)
check("it does no harm beside the others", is <= was, `{was} and {is}`)
-- Round and round a barrel still works: gas and full lock from a slow roll.
for _, id in { "coupe", "sedan", "muscle" } do
	local car = Rig.car(60, { settings = Cars.find(id).settings({}), assists = { steering = 0, traction = 0, drift = 0, brakes = 0, counter = 1 } })
	car.settle(1) car.setSpeed(25)
	local pedals, keys, turned, sideways, t = Pedals.new(), { forward = 1, backward = 0, handbrake = 0, steer = 1, nitro = 0, analog = false }, 0, 0, 0
	local far, at = 0, car.b.com
	while t < 10 do
		t += car.dt
		keys.handbrake = if t < 0.4 then 1 else 0
		pedals:update(car.v, keys, car.dt) car.step()
		turned += car.b.omega.y * car.dt
		sideways += if car.v.slideAngle > 12 then car.dt else 0
		far = math.max(far, vector.magnitude(car.b.com - at))
	end
	check(`donuts in the {id}`, math.abs(turned) / 6.283 > 1.5 and sideways > 5, string.format("%.1f turns in 10 s, %.1f s of it sliding, %.0f m across", math.abs(turned) / 6.283, sideways, far))
end
print("all checks passed")

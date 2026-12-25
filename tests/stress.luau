-- Throws the car at everything the road can do to it: kerbs, potholes, crests, drops and hard steering.
-- Run from the repo root: luau tests/stress.luau
local Rig = require("./rig")
local G = 9.81

local function smooth(t) t = math.clamp(t, 0, 1) return t * t * (3 - 2 * t) end
local flat = function() return 0 end
local kerb = function(from) return function(x, z) return 0.13 * smooth((z - from) / 0.22) end end
-- A kerb met at an angle: right wheels first.
local slant = function(from) return function(x, z) return 0.13 * smooth((z + x * 1.2 - from) / 0.34) end end
local hole = function(z0) return function(x, z)
	local r2 = ((x - 0.74) ^ 2 + (z - z0) ^ 2) / 0.36
	return if r2 < 1 then -0.07 * (1 - r2) ^ 1.5 else 0
end end
local hill = function(x, z)
	if z < 100 then return 0 elseif z < 240 then return 7 * smooth((z - 100) / 140) elseif z < 340 then return 7 end
	return 7 - 7 * smooth((z - 340) / 140)
end
local side = function(x, z) return if z < 60 then 0 else 0.13 * smooth((x - 1.6) / 0.22) end

-- Drives at a speed over a surface and reports the worst of what happens after the start.
local function run(name, ground, kmh, seconds, options)
	options = options or {}
	local c = Rig.car(60, { ground = ground })
	c.setSpeed(kmh)
	c.settle(0.4)
	local up, tilt, air, highest, start = 0, 1, 0, 0, c.t
	local base = c.height()
	while c.t < start + seconds do
		c.v.input.throttle = math.clamp((kmh - c.kmh()) * 0.2, 0, 1)
		c.v.input.steer = if options.steer then options.steer(c.t - start) else 0
		c.step()
		up = math.max(up, c.b.velocity.y - (c.slope and c.slope() or 0))
		tilt = math.min(tilt, c.b.up.y)
		highest = math.max(highest, c.height() - base)
		local grounded = 0
		for _, w in c.v.wheels do if w.isGrounded then grounded += 1 end end
		if grounded == 0 then air += c.dt end
	end
	local result = { rise = highest, up = up, tilt = math.deg(math.acos(math.clamp(tilt, -1, 1))), air = air }
	print(string.format("%-40s body rises %5.2f m, %5.2f m/s up, tilts %5.1f deg, airborne %4.2f s", name, result.rise, result.up, result.tilt, result.air))
	return result
end

local r = {}
r.flat = run("flat road, 100 km/h", flat, 100, 2)
r.kerb50 = run("kerb head on, 50 km/h", kerb(20), 50, 3)
r.kerb100 = run("kerb head on, 100 km/h", kerb(30), 100, 3)
r.slant60 = run("kerb at an angle, 60 km/h", slant(25), 60, 3)
r.slant120 = run("kerb at an angle, 120 km/h", slant(40), 120, 3)
r.hole100 = run("pothole, 100 km/h", hole(30), 100, 2)
r.hole180 = run("pothole, 180 km/h", hole(50), 180, 2)
r.hill150 = run("hill, 150 km/h", hill, 150, 12)
r.sideways = run("onto a side kerb in a bend, 80 km/h", side, 80, 5, { steer = function(t) return if t > 2 then 0.35 else 0 end })
r.slalom = run("slalom on full keys, 110 km/h", flat, 110, 6, { steer = function(t) return if t % 1.2 < 0.6 then 1 else -1 end })

-- How quickly the car answers the steering key.
for _, kmh in { 50, 80, 120 } do
	local c = Rig.car(60, { ground = flat })
	c.setSpeed(kmh)
	c.settle(0.4)
	c.v.input.steer = 1
	local track, start = {}, c.t
	while c.t < start + 2.5 do
		c.v.input.throttle = math.clamp((kmh - c.kmh()) * 0.2, 0, 1)
		c.step()
		table.insert(track, math.abs(c.b.omega.y) * vector.magnitude(c.b.velocity) / G)
	end
	local final = 0
	for i = #track - 30, #track do final += track[i] / 31 end
	local rise = 0
	for i, a in track do if a >= 0.9 * final then rise = i / 60 break end end
	r["snap" .. kmh] = { time = rise, g = final }
	print(string.format("steering key at %3d km/h: 90%% of the turn after %.2f s, holds %.2f g", kmh, rise, final))
end
-- What the car must survive, with room to spare.
local function check(name, ok) print((if ok then "ok   " else "FAIL ") .. name) assert(ok, name) end
check("flat road is smooth", r.flat.up < 0.05)
check("kerbs do not launch the car", r.kerb100.rise < 0.15 and r.slant120.rise < 0.15 and r.slant120.air < 0.1)
check("potholes are felt, not feared", r.hole100.tilt < 2 and r.hole180.tilt < 3 and r.hole180.rise < 0.05)
check("hills keep the wheels down", r.hill150.air < 0.05)
check("nothing tilts the car past 15 degrees", math.max(r.sideways.tilt, r.slant60.tilt, r.slant120.tilt, r.slalom.tilt) < 15)
check("steering answers within 0.2 s, and faster at speed", r.snap50.time < 0.2 and r.snap80.time < 0.12 and r.snap120.time < 0.1)

-- A car dropped on its springs from a metre up settles without bouncing on.
local c = Rig.car(60, { ground = flat })
c.settle(1)
local rest = c.b.com.y
c.b.com += vector.create(0, 1, 0)
for _, w in c.v.wheels do w.springLength = w.axle.longest end
c.settle(0.45)
local second = 0
c.settle(0.15)
for _ = 1, 90 do c.step() second = math.max(second, c.b.com.y - rest) end
print(string.format("dropped from 1 m: swings back up to %.3f m above rest", second))
check("a landing settles at once", second < 0.15 and c.b.up.y > 0.999)

-- The same with no assists, sideways into a kerb: the worst way to trip.
c = Rig.car(60, { ground = function(x) return 0.13 * smooth((x - 4) / 0.22) end, assists = { steering = 0, traction = 0, drift = 0, brakes = 0 } })
c.settle(1)
c.b.velocity = vector.create(14, 0, 4)
local least = 1
for _ = 1, 180 do c.step() least = math.min(least, c.b.up.y) end
print(string.format("sliding sideways into a kerb at 50 km/h: tilts %.0f deg", math.deg(math.acos(least))))
check("a kerb does not flip a sliding car", least > 0.8 and c.b.up.y > 0.98)
print("all checks passed")
return r

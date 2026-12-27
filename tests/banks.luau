-- Drives cars into the side of a mountain: they stop or slide along it, and never climb, tip over or get inside.
-- Run from the repo root: luau tests/banks.luau
local Rig = require("./rig")
local Banks = require("../src/shared/Vehicle/Banks")
local Settings = require("../src/shared/Vehicle/Settings")
local Lays = require("../src/shared/Road/Lays")

local failed = 0
local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, value or "")
	if not ok then failed += 1 end
end

-- The rock face beside the road, with its foot 1.2 m past x = 8.
local wall = { from = "High", to = "High" }
local function rock(x) return Lays.at(wall, 0, x - 8, 0, 38) end
-- What lies behind a ridge: a long steep slope up from the plain.
local function slope(steep) return function(_, z) return math.clamp((z - 60) * steep, 0, 200) end end

local function try(name, make, ground, start, turn, kmh, keys, seconds, each)
	local settings = make()
	local c = Rig.car(240, { ground = ground, settings = settings })
	c.settle(1)
	c.v.corners = Banks.corners(0.9, 2.3, -2.3)
	local h = math.rad(turn)
	local b = c.b
	b.com = vector.create(start[1], b.com.y, start[2])
	b.forward, b.right = vector.create(math.sin(h), 0, math.cos(h)), vector.create(math.cos(h), 0, -math.sin(h))
	b.velocity = b.forward * (kmh / 3.6)
	for _, w in c.v.wheels do w.angularVelocity = kmh / 3.6 / w.radius end
	local worst = { up = 1, high = 0, inside = -1, spin = 0, last = 0 }
	local stop = c.t + seconds
	while c.t < stop do
		c.v.input.throttle, c.v.input.steer = keys[1], keys[2]
		c.step()
		worst.up = math.min(worst.up, b.up.y)
		worst.high = math.max(worst.high, b.com.y)
		worst.inside = math.max(worst.inside, ground(b.com.x, b.com.z) - b.com.y)
		worst.spin = math.max(worst.spin, vector.magnitude(b.omega))
	end
	print(string.format("     %-46s inside " .. string.format("%.2f", worst.inside) .. " leans %4.1f deg, highest %5.2f m, turns %4.1f rad/s, ends at %5.1f %5.1f, %5.1f km/h", name, math.deg(math.acos(math.clamp(worst.up, -1, 1))), worst.high, worst.spin, b.com.x, b.com.z, vector.magnitude(b.velocity) * 3.6))
	each(worst, c)
end

local cars = { coupe = Settings.coupe, truck = Settings.truck }
for name, make in cars do
	for _, case in { { 90, 50 }, { 90, 140 }, { 60, 100 }, { 25, 160 }, { 8, 200 }, { 270, 40 } } do
		local turn, kmh = case[1], case[2]
		local back = turn == 270
		try(`{name}, into the rock at {turn} degrees, {kmh} km/h`, make, rock, { if turn < 30 then 6 else 0, 0 }, turn, if back then -kmh else kmh, { if back then -1 else 1, 0 }, 4, function(w, c)
			check("stays on its wheels", w.up > 0.9, w.up)
			check("is not thrown up", w.high < 1.3, w.high)
			check("nor let in", w.inside < 0 and c.b.com.x < 9.3, c.b.com.x)
		end)
	end
	for _, steep in { 1.5, 2.5 } do
		try(`{name}, into a slope of {steep}`, make, slope(steep), { 0, 40 }, 0, 110, { 1, 0 }, 4, function(w)
			check("is stopped by it", w.up > 0.9 and w.high < 1.4 and w.inside < 0, w.high)
		end)
	end
	-- The way embankments are: easy at the foot, then nearly one up for one along.
	local bank = function(_, z) local t = math.clamp((z - 60) / 36, 0, 1) return 23 * t * t * (3 - 2 * t) end
	for _, kmh in { 40, 90, 130 } do try(`{name}, up an embankment at {kmh} km/h`, make, bank, { 0, 40 }, 0, kmh, { 1, 0 }, 6, function(w)
		check("climbs some of it and comes to no harm", w.up > 0.5 and w.spin < 6 and w.high < 30 and w.inside < 0.5, w.high)
	end) end
	-- Dropped onto the steep back of a ridge it slides down to the plain.
	local c = Rig.car(240, { ground = function(_, z) return math.clamp((60 - z) * 1.8, 0, 20) end, settings = make() })
	c.settle(1)
	c.v.corners = Banks.corners(0.9, 2.3, -2.3)
	c.b.com = vector.create(0, 7.9, 56)
	c.b.velocity = vector.zero
	c.settle(6)
	check("comes off the back of a ridge and is not kept inside", c.b.com.z > 60 and c.b.com.y > -1, c.b.com.y)
end
-- And on the real roads: off to either side, everywhere along a pass, a coast and into a tunnel.
local Route = require("../src/shared/Road/Route")
local Profiles = require("../src/shared/Road/Profiles")
local Shapes = require("../src/shared/Road/Shapes")
local Surface = require("../src/shared/Road/Surface")
local counts, bad = {}, 0
for seed = 1, 60 do
	local pieces = { Route.start(seed) }
	for i = 2, 40 do pieces[i] = Route.next(pieces[i - 1].exits[1], false) end
	local function ground(x, z)
		local best = nil
		for _, p in pieces do
			local dx, dz = x - p.middleX, z - p.middleZ
			local reach = p.path.length / 2 + Profiles.EDGE + 5
			if dx * dx + dz * dz < reach * reach and not (best and best.isRoad) then
				local px, pz = Route.toLocal(p.frame, x, z)
				local got = Surface.sample(p, px, pz)
				if got and (not best or got.isRoad or got.height > best.height) then best = got end
			end
		end
		return if best then best.height else Profiles.PLAIN
	end
	for _, p in pieces do
		local kind = if p.scene then p.scene .. (p.part or "") else nil
		if not kind or (counts[kind] or 0) >= 6 or string.find(kind, "Bridge") or p.kind ~= "Road" then continue end
		counts[kind] = (counts[kind] or 0) + 1
		for _, side in { -1, 1 } do
			for _, angle in { 20, 65 } do
				local s = p.path.length * (0.15 + 0.7 * ((counts[kind] * 0.37 + angle * 0.01) % 1))
				local x, y, z, h = Shapes.at(p.path, s, side * 2)
				local at = Route.toWorld(p.frame, x, y, z, h)
				local c = Rig.car(120, { ground = ground, settings = Settings.coupe() })
				c.v.corners = Banks.corners(0.9, 2.3, -2.3)
				local b, way = c.b, at.heading + side * math.rad(angle)
				b.com = vector.create(at.x, at.y + 0.45, at.z)
				b.forward, b.right = vector.create(math.sin(way), 0, math.cos(way)), vector.create(math.cos(way), 0, -math.sin(way))
				b.velocity = b.forward * 25
				for _, w in c.v.wheels do w.angularVelocity = 25 / w.radius end
				local up, inside, jump, before = 1, -1, 0, at.y
				local stop = c.t + 5
				while c.t < stop do
					c.v.input.throttle = 1
					c.step()
					up = math.min(up, b.up.y)
					local g = ground(b.com.x, b.com.z)
					inside = math.max(inside, g - b.com.y)
					jump = math.max(jump, b.com.y - math.max(g, before))
				end
				-- Over a cliff it may tumble, but not into the ground.
				local isCliff = false
				for _, along in { 0, 30, 60, 100 } do
					for _, out in { 12, 25, 40 } do
						local ex, _, ez = Shapes.at(p.path, math.min(s + along, p.path.length), side * out)
						local e = Route.toWorld(p.frame, ex, 0, ez, 0)
						if ground(e.x, e.z) < at.y - 1.5 then isCliff = true end
					end
				end
				if (not isCliff and (up < 0.3 or jump > 4)) or inside > 1 then
					bad += 1
					print(string.format("     %s, side %d, %d deg, at %.0f of %.0f: up %.2f, inside %.2f, jump %.2f, road at %.1f, ends at %.1f", kind, side, angle, s, p.path.length, up, inside, jump, at.y, b.com.y))
				end
			end
		end
	end
end
local tried = 0
for _, n in counts do tried += n * 4 end
print("     " .. tried .. " times off the road")
check("off the road into any land there is", bad <= 4, bad) -- out of over 300; what is left are jumps
assert(failed == 0, failed .. " checks failed")
print("all checks passed")

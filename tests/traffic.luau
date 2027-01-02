--!nocheck
-- Drives a player through an endless road full of traffic and watches everyone.
-- Run from the repo root: luau tests/traffic.luau
local Lanes = require("../src/shared/Traffic/Lanes")
local Traffic = require("../src/shared/Traffic/Traffic")
local Signals = require("../src/shared/Traffic/Signals")
local Kinds = require("../src/shared/Traffic/Kinds")
local Route = require("../src/shared/Road/Route")
local Shapes = require("../src/shared/Road/Shapes")
local Profiles = require("../src/shared/Road/Profiles")
local Rng = require("../src/shared/Road/Rng")

local DT = 1 / 60

-- The same bookkeeping as client/World, without the parts.
local function newRoad(seed, leftHand)
	local road = { leftHand = leftHand, active = {} }
	local root = { piece = Route.start(seed), parent = nil, entry = 0, children = {} }
	road.root, road.current = root, root
	local function child(node, i)
		node.children[i] = node.children[i] or { piece = Route.next(node.piece.exits[i], leftHand), parent = node, entry = i, children = {} }
		return node.children[i]
	end
	function road:child(node, i) return child(node, i) end
	function road.gather()
		table.clear(road.active)
		local function forward(node, distance, limit)
			road.active[node] = true
			local stop = distance + node.piece.path.length
			for i, exit in node.piece.exits do
				local reach = if exit.isSide then math.min(limit, stop + 100) else limit
				if stop < reach then forward(child(node, i), stop, reach) end
			end
		end
		forward(road.current, 0, 430)
		local node, distance = road.current, 0
		while node.parent and distance < 160 do
			local parent = node.parent
			distance += parent.piece.path.length
			road.active[parent] = true
			for i in parent.piece.exits do
				if i ~= node.entry and distance < 100 and not road.active[child(parent, i)] then forward(child(parent, i), distance, distance + 40) end
			end
			node = parent
		end
	end
	road.gather()
	return road
end

local function boxesTouch(a, b, slack)
	local dx, dz = b.x - a.x, b.z - a.z
	if dx * dx + dz * dz > (a.half + b.half) ^ 2 then return false end
	local as, ac, bs, bc = math.sin(a.h), math.cos(a.h), math.sin(b.h), math.cos(b.h)
	local d1, d2 = math.abs(as * bs + ac * bc), math.abs(as * bc - ac * bs)
	local aw, bw, ah, bh = a.width / 2 - slack, b.width / 2 - slack, a.half - slack, b.half - slack
	return math.abs(dx * as + dz * ac) < ah + bh * d1 + bw * d2 and math.abs(dx * ac - dz * as) < aw + bh * d2 + bw * d1
		and math.abs(dx * bs + dz * bc) < bh + ah * d1 + aw * d2 and math.abs(dx * bc - dz * bs) < bw + ah * d2 + aw * d1
end

local function check(name, value, low, high, unit)
	local ok = value >= low and value <= high
	print(string.format("%s %-44s %9.2f %-5s (expected %g to %g)", if ok then "ok  " else "FAIL", name, value, unit or "", low, high))
	return ok
end

-- Nobody plays here; the traffic is watched from a point that travels along the road.
local function run(seed, minutes, leftHand, density, most, cruise, r)
	local road = newRoad(seed, leftHand)
	local traffic = Traffic.new(road, seed)
	traffic.density, traffic.most = density, most
	local rng = Rng.new(seed, 9)
	local node, s = road.root, 12
	local touching = {}
	local hand = if leftHand then -1 else 1
	local time = seed * 3.7
	local was = {}
	for tick = 1, math.floor(minutes * 3600) do
		time += DT
		s += cruise * DT
		if s > node.piece.path.length then
			s -= node.piece.path.length
			local exits = node.piece.exits
			node = road:child(node, if #exits > 1 and rng:chance(0.25) then rng:int(2, #exits) else 1)
			road.current = node
			road.gather()
		end
		local x, _, z, h = Shapes.at(node.piece.path, s, 0)
		local p = Route.toWorld(node.piece.frame, x, 0, z, h)
		local clock = os.clock()
		traffic:step(DT, time, nil, { x = p.x, z = p.z, dx = math.sin(p.heading), dz = math.cos(p.heading) })
		clock = os.clock() - clock
		r.cpu += clock
		r.worstCpu = math.max(r.worstCpu, clock)
		r.steps += 1
		r.most = math.max(r.most, #traffic.cars)
		r.cars += #traffic.cars
		for i, a in traffic.cars do
			r.carSeconds += DT
			r.metres += a.v * DT
			local old = was[a]
			if old then
				local jump = math.sqrt((a.x - old[1]) ^ 2 + (a.z - old[2]) ^ 2) - a.v * DT
				if jump > r.jump then r.jump, r.jumpAt = jump, `{a.lane.node.piece.key} {a.lane.turn} v {a.v}` end
				old[1], old[2] = a.x, a.z
				-- Someone crossing the line on red, who was not already past it.
				local c = a.crossing
				if c and c.lane.profile == "City" and c.isInside and not old[3] then
					r.crossed += 1
					if Signals.at(Lanes.arm[c.lane.fromPort], time) == "Red" then r.reds += 1 end
				end
				old[3] = if c then c.isInside else false
			else
				was[a] = { a.x, a.z, true }
			end
			if a.aim < -5 and a.age > 4 then
				r.hard += DT
			end
			r.longest = math.max(r.longest, a.waited)
			if a.waited > 60 and not a.told and not a.hazard then
				a.told = true
				r.stuck += 1
			end
			if a.change and not a.seen then r.changes += 1 end a.seen = a.change ~= nil
			for j = i + 1, #traffic.cars do
				local b = traffic.cars[j]
				if math.abs(a.x - b.x) < 12 and math.abs(a.z - b.z) < 12 and math.abs(a.y - b.y) < 2 and boxesTouch(a, b, 0.05) then
					local key = a.id * 100000 + b.id
					if not touching[key] then
						touching[key] = true
						r.hits += 1
					end
				end
			end
		end
	end
end

local function fresh() return { cpu = 0, worstCpu = 0, steps = 0, most = 0, cars = 0, carSeconds = 0, metres = 0, jump = 0, crossed = 0, reds = 0, hard = 0, longest = 0, stuck = 0, changes = 0, hits = 0 } end

-- A player in the inner lane who drives straight on. brain(p, road, traffic, time) sets the speed.
local function withPlayer(seed, minutes, start, brain, density)
	local road = newRoad(seed, true)
	local traffic = Traffic.new(road, seed)
	traffic.density = density or 1
	-- Walk ahead to a piece of the wanted kind.
	for _ = 1, 400 do
		if start(road.current.piece) then break end
		road.current = road:child(road.current, 1)
	end
	road.gather()
	local lane = Lanes.of(road.current, true)[1]
	local s, v = 30, 0
	local p = { x = 0, y = 0, z = 0, h = 0, v = 0, vx = 0, vz = 0, half = 2.2, width = 1.78, signal = 0, isPlayer = true }
	local out = { hits = 0, near = 0, passed = 0, held = 0, worst = 0, cars = 0 }
	local hit, ahead = {}, {}
	local time = seed
	for _ = 1, minutes * 3600 do
		time += DT
		v = brain(p, road, traffic, time, lane, s)
		s += v * DT
		if s > lane.length then
			s -= lane.length
			road.current = road:child(road.current, 1)
			road.gather()
			local best
			for _, l in Lanes.of(road.current, true) do
				if l.fromPort == 0 and l.fromLane == math.max(1, lane.toLane) and l.turn == "Straight" then best = l break end
			end
			lane = best
		end
		p.x, p.y, p.z, p.h = Lanes.at(lane, s)
		p.v, p.vx, p.vz = v, math.sin(p.h) * v, math.cos(p.h) * v
		traffic:step(DT, time, p, { x = p.x - p.vx * 0.01 - math.sin(p.h) * 8, z = p.z - math.cos(p.h) * 8, dx = math.sin(p.h), dz = math.cos(p.h) })
		for _, c in traffic:touching(p, DT) do
			if not hit[c] and c.age > 2 then
				hit[c] = true
				out.hits += 1
			end
		end
		for _, c in traffic.cars do
			out.cars += DT
			local along = (c.x - p.x) * math.sin(p.h) + (c.z - p.z) * math.cos(p.h)
			local d2 = (c.x - p.x) ^ 2 + (c.z - p.z) ^ 2
			if d2 < 1600 and math.cos(c.h - p.h) > 0.7 then
				if ahead[c] == false and along > 5 then out.passed += 1 end
				if along < -5 then ahead[c] = false elseif along > 5 then ahead[c] = true end
			end
			if d2 < 900 then out.worst = math.max(out.worst, c.waited) end
		end
	end
	return out, traffic
end

local passed = true
local function expect(...)
	passed = check(...) and passed
end

for _, set in { { "normal traffic", 1, 40 }, { "heavy traffic", 2, 70 } } do
	print("--- " .. set[1])
	local r = fresh()
	for seed = 11, 26 do
		run(seed, 2.5, seed % 2 == 0, set[2], set[3], ({ 0, 16, 30, 50 })[seed % 4 + 1], r)
	end
	expect("driven by everyone together", r.metres / 1000, 400, 5000, "km")
	expect("cars on the road", r.cars / r.steps, set[3] * 0.5, set[3])
	expect("light contacts between them", r.hits, 0, 5)
	expect("cars that never got away", r.stuck, 0, 2)
	expect("crossings entered", r.crossed, 500, 1e5)
	expect("of those on red", r.reds, 0, 4)
	expect("lane changes", r.changes, 500, 1e5)
	expect("time spent braking hard", r.hard / r.carSeconds * 100, 0, 0.1, "%")
	expect("mean speed, stops included", r.metres / r.carSeconds * 3.6, 30, 80, "km/h")
	expect("largest jump sideways or ahead in a frame", r.jump, 0, 0.3, "m")
	expect("cost of a frame", r.cpu / r.steps * 1000, 0, 0.5, "ms")
end

print("--- around the player")
local function straight(profile)
	return function(p)
		return p.kind == "Road" and p.frame.z ~= 0 and p.profile == profile and p.path.straight and p.path.rise == 0
	end
end
local function parked()
	return 0
end
-- Keeps off the car in front, but looks at no traffic light.
local function reckless(speed)
	return function(p, _, traffic)
		local v = speed
		for _, c in traffic.cars do
			local dx, dz = c.x - p.x, c.z - p.z
			local along, side = dx * math.sin(p.h) + dz * math.cos(p.h), math.abs(dx * math.cos(p.h) - dz * math.sin(p.h))
			if along > 0 and along < 70 and side < 2.3 then
				v = math.min(v, math.max(0, c.vx * math.sin(p.h) + c.vz * math.cos(p.h)) + math.max(0, along - c.half - 6) * 0.5)
			end
		end
		return if v < p.v then math.max(v, p.v - 0.16) else math.min(v, p.v + 0.08)
	end
end
local total = { city = 0, rural = 0, highway = 0, slow = 0, hits = 0, reckless = 0 }
for seed = 1, 4 do
	for name, set in {
		city = { "City", parked, 3 }, rural = { "Rural", parked, 3 }, highway = { "Highway", parked, 3 }, slow = { "Highway", reckless(17), 2 },
	} do
		local o = withPlayer(seed, set[3], straight(set[1]), set[2])
		total[name] += o.passed
		total.hits += o.hits
	end
	for _, speed in { 16.7, 27 } do
		total.reckless += withPlayer(seed, 4, straight("City"), reckless(speed)).hits
	end
end
expect("passed a player parked in a street", total.city, 25, 1e4)
expect("passed one parked on a two-lane road", total.rural, 12, 1e4)
expect("passed one parked on the highway", total.highway, 150, 1e4)
expect("overtook a slow player on the highway", total.slow, 15, 1e4)
-- Somebody in a hurry behind the others, with a hand on the horn.
local asked, moved, heard, hitThen = 0, 0, 0, 0
for seed = 1, 4 do
	local drive, last, asks, done = reckless(27), 0, {}, {}
	local o = withPlayer(seed, 3, straight("Highway"), function(p, road, traffic, time)
		traffic.onHonk = function() heard += 1 end
		if time - last > 1.5 and p.v > 5 then
			last = time
			local before = {}
			for _, c in traffic.cars do before[c] = c.yields end
			traffic:horn(p)
			for _, c in traffic.cars do
				if c.yields > 6.9 and (before[c] or 0) < 6.9 then asks[c] = asks[c] or c.lane.index end
			end
		end
		for c, lane in asks do done[c] = done[c] or c.lane.index ~= lane or nil end
		return drive(p, road, traffic)
	end)
	for _ in asks do asked += 1 end
	for _ in done do moved += 1 end
	hitThen += o.hits
end
expect("drivers who heard the horn", asked, 4, 1e4)
expect("  and moved over, of those", moved / math.max(asked, 1), 0.55, 1)
expect("somebody honked back or got a fright", heard, 1, 1e4)
expect("hit by a player in such a hurry", hitThen, 0, 4)
expect("ran into any of those", total.hits, 0, 0)
expect("hit a player who ran every red light", total.reckless, 0, 4)
assert(passed, "some checks failed")
print("all checks passed")

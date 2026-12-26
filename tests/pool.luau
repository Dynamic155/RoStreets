--!nocheck
-- Several players on one road, each device driving the cars nearest to it and hearing of the others over a slow line
-- that loses some of what is sent. Run from the repo root: luau -O2 --codegen tests/pool.luau
local Lanes = require("../src/shared/Traffic/Lanes")
local Traffic = require("../src/shared/Traffic/Traffic")
local Route = require("../src/shared/Road/Route")
local Rng = require("../src/shared/Road/Rng")
local Wire = require("../src/shared/Net/Wire")

local DT = 1 / 30
local passed = true
local function check(name, value, low, high, unit)
	local ok = value >= low and value <= high
	passed = passed and ok
	print(string.format("%s %-55s %9.3f %-5s (expected %g to %g)", if ok then "ok  " else "FAIL", name, value, unit or "", low, high))
end

-- ---------------------------------------------------------------- What is sent arrives as it was
do
	local state = {
		time = 12345.678, serial = 0, x = -4321.25, y = 7.125, z = 88888.5, turn = { x = 0.1, y = 0.7, z = -0.1, w = 0.7 }, vx = -40.5, vy = 1, vz = 62, yaw = -1.25,
		steer = -17.5, throttle = 1, brake = 0, rpm = 6400, gear = 4, lights = true, left = false, right = true, horn = false, nitro = true, sliding = false, out = false, parked = false,
		springs = { 0.1, 0.2, 0.3, 0.15 }, doors = { 1, 0, 0.2, 0 }, score = 123456, metres = 5432.1,
	}
	local b = Wire.car(state)
	Wire.stamp(b, 77)
	assert(Wire.kindOf(b) == Wire.CAR)
	local got = Wire.readCar(b)
	assert(got.serial == 77 and got.time == state.time and got.gear == 4 and got.lights and got.right and got.nitro and not got.left and not got.parked)
	assert(math.abs(got.x - state.x) < 0.01 and math.abs(got.z - state.z) < 0.01 and math.abs(got.vz - 62) < 0.01 and math.abs(got.yaw + 1.25) < 0.01)
	assert(math.abs(got.turn.y - 0.7) < 0.01 and got.doors[1] == 1 and got.doors[3] == 0.2 and got.score == 123456 and math.abs(got.metres - 5432.1) < 0.1 and math.abs(got.springs[4] - 0.15) < 0.01)
	print("ok   a car packs into " .. buffer.len(b) .. " bytes and comes out the same")
	-- Nonsense is turned down.
	assert(Wire.kindOf("x") == nil and Wire.kindOf(buffer.create(3)) == nil and Wire.kindOf(buffer.create(2000)) == nil and Wire.kindOf(buffer.create(60)) == nil)
	local bad = Wire.car(state)
	buffer.writef32(bad, 11, 0 / 0)
	assert(Wire.readCar(bad) == nil)
	local rng = Rng.new(5)
	for _ = 1, 3000 do
		local junk = buffer.create(rng:int(11, 200))
		for i = 0, buffer.len(junk) - 1 do buffer.writeu8(junk, i, rng:int(0, 255)) end
		buffer.writeu8(junk, 0, rng:int(1, 3))
		local kind = Wire.kindOf(junk)
		if kind == Wire.CAR then Wire.readCar(junk) elseif kind == Wire.TRAFFIC then Wire.readTraffic(junk) elseif kind == Wire.WRECKS then Wire.readWrecks(junk, 0) end
	end
	print("ok   nonsense does no harm")
end

-- ---------------------------------------------------------------- The road, as client/World keeps it
local function newRoad(root)
	local road = { leftHand = true, active = {} }
	local first = { piece = root, parent = nil, entry = 0, children = {} }
	road.current = first
	function road:child(node, i)
		node.children[i] = node.children[i] or { piece = Route.next(node.piece.exits[i], true), parent = node, entry = i, children = {} }
		return node.children[i]
	end
	function road.gather()
		table.clear(road.active)
		local function forward(node, distance, limit)
			road.active[node] = true
			local stop = distance + node.piece.path.length
			for i, exit in node.piece.exits do
				local reach = if exit.isSide then math.min(limit, stop + 100) else limit
				if stop < reach then forward(road:child(node, i), stop, reach) end
			end
		end
		forward(road.current, 0, 430)
		local node, distance = road.current, 0
		while node.parent and distance < 160 do
			local parent = node.parent
			distance += parent.piece.path.length
			road.active[parent] = true
			for i in parent.piece.exits do
				if i ~= node.entry and distance < 100 and not road.active[road:child(parent, i)] then forward(road:child(parent, i), distance, distance + 40) end
			end
			node = parent
		end
	end
	road.gather()
	return road
end

local LATE, LOSS = 0.09, 0.04
-- plan: for each player when they come, how fast they go, which way they turn and when they leave.
local function run(seed, minutes, plan)
	local rng = Rng.new(seed, 5)
	local room, mail, now = {}, {}, seed * 11.3
	local out = { claims = 0, off = 0, offs = 0, worst = 0, doubles = 0, blind = 0, cars = 0, frames = 0, twice = 0, spots = 0, bytes = 0, seconds = 0, orphans = 0, popped = 0 }
	local function send(from, message, isReliable)
		if type(message) == "buffer" then out.bytes += buffer.len(message) end
		for _, other in room do
			if (other ~= from or isReliable) and (isReliable or not rng:chance(LOSS)) then
				table.insert(mail, { to = other, at = now + LATE + (if isReliable then 0 else rng:next() * 0.03), message = message })
			end
		end
	end
	for tick = 1, minutes * 60 / DT do
		now += DT
		local time = tick * DT
		for i, p in plan do
			if not p.at and time >= p.from then
				-- Starts where somebody else is, or at the beginning of the road.
				local friend = room[1]
				local start = Route.start(seed)
				if friend then
					local node = friend.road.current
					for _ = 1, 3 do node = node.parent or node end
					start = if node.parent then Route.next(node.parent.piece.exits[node.entry], true) else node.piece
				end
				p.at = true
				local road = newRoad(start)
				if friend then
					-- Down the road to where the friend is.
					local way = {}
					local node = friend.road.current
					while node and node.piece.id ~= start.id do table.insert(way, 1, node.entry) node = node.parent end
					for _, exit in way do road.current = road:child(road.current, exit) end
					road.gather()
				end
				local t = Traffic.new(road, seed, i)
				local me = { serial = i, road = road, traffic = t, plan = p, v = 0, s = 12 + i * 9, since = 0,
					body = { x = 0, y = 0, z = 0, h = 0, v = 0, vx = 0, vz = 0, half = 2.2, width = 1.8, signal = 0, isPlayer = true, serial = i } }
				me.lane = Lanes.of(road.current, true)[if i % 2 == 0 and Lanes.of(road.current, true)[2].fromPort == 0 then 2 else 1]
				t.fillAt = if friend then 0.8 + i * 0.4 else 0
				t.onClaim = function(id, isGone)
					out.claims += 1
					send(me, { "claim", id, if isGone then 0 else i }, true)
				end
				t.onRemove = function(car)
					local d = math.sqrt((car.x - me.body.x) ^ 2 + (car.z - me.body.z) ^ 2)
					local ahead = (car.x - me.body.x) * math.sin(me.body.h) + (car.z - me.body.z) * math.cos(me.body.h)
					if d < 180 and ahead > 20 and me.since > 5 then out.popped += 1 end
				end
				table.insert(room, me)
			end
		end
		for i = #room, 1, -1 do
			if time > (room[i].plan.till or 1e9) then table.remove(room, i) end
		end
		-- The post.
		for i = #mail, 1, -1 do
			local m = mail[i]
			if m.at <= now then
				if type(m.message) == "table" then
					-- In the order it was sent.
					continue
				end
				table.remove(mail, i)
				local kind = Wire.kindOf(m.message)
				local serial, at = Wire.from(m.message)
				if kind == Wire.TRAFFIC then
					for _, news in Wire.readTraffic(m.message) do m.to.traffic:hear(news, serial, now - at) end
				elseif kind == Wire.WRECKS then
					for _, news in Wire.readWrecks(m.message, now) do m.to.traffic:hearWreck(news, serial) end
				end
			end
		end
		local kept = {}
		for _, m in mail do
			if m.at <= now and type(m.message) == "table" then m.to.traffic:give(m.message[2], m.message[3]) else table.insert(kept, m) end
		end
		mail = kept
		for _, me in room do
			local p, road, t = me.body, me.road, me.traffic
			me.since += DT
			-- Drives on, behind whatever is in front.
			local v = me.plan.speed
			for _, c in t.cars do
				local dx, dz = c.x - p.x, c.z - p.z
				local along, side = dx * math.sin(p.h) + dz * math.cos(p.h), math.abs(dx * math.cos(p.h) - dz * math.sin(p.h))
				if along > 0 and along < 70 and side < 2.3 then v = math.min(v, math.max(0, c.vx * math.sin(p.h) + c.vz * math.cos(p.h)) + math.max(0, along - c.half - 6) * 0.5) end
			end
			for _, o in room do
				if o ~= me then
					local dx, dz = o.body.x - p.x, o.body.z - p.z
					local along, side = dx * math.sin(p.h) + dz * math.cos(p.h), math.abs(dx * math.cos(p.h) - dz * math.sin(p.h))
					if along > 0 and along < 60 and side < 2.3 then v = math.min(v, o.v + (along - 9) * 0.5) end
				end
			end
			me.v = math.max(0, if v < me.v then math.max(v, me.v - 10 * DT) else math.min(v, me.v + 4 * DT))
			me.s += me.v * DT
			if me.s > me.lane.length then
				me.s -= me.lane.length
				local piece = road.current.piece
				local turn = me.plan.turnAt and time > me.plan.turnAt and piece.kind == "Cross"
				local port = if turn then 2 else 1
				if turn then me.plan.turnAt = nil end
				road.current = road:child(road.current, port)
				road.gather()
				local best
				for _, l in Lanes.of(road.current, true) do
					if l.fromPort == 0 and l.fromLane > 0 and l.turn == "Straight" and (not best or math.abs(l.fromLane - me.lane.toLane) < math.abs(best.fromLane - me.lane.toLane)) then best = l end
				end
				me.lane = best
			end
			p.x, p.y, p.z, p.h = Lanes.at(me.lane, me.s)
			p.v, p.vx, p.vz = me.v, math.sin(p.h) * me.v, math.cos(p.h) * me.v
		end
		for _, me in room do
			table.clear(me.traffic.others)
			for _, o in room do if o ~= me then table.insert(me.traffic.others, o.body) end end
			local p = me.body
			me.traffic:step(DT, now, p, { x = p.x - math.sin(p.h) * 8, z = p.z - math.cos(p.h) * 8, dx = math.sin(p.h), dz = math.cos(p.h) })
			if (tick + me.serial) % 4 == 0 then
				local list = me.traffic:news()
				for _, b in Wire.traffic(list, me.serial, now) do send(me, b) end
			end
			out.seconds += DT
		end
		-- Do they all see the same?
		if tick % 10 == 0 then
			for _, me in room do
				if me.since < 3 then continue end
				local mine = 0
				for a, car in me.traffic.cars do
					local d = math.sqrt((car.x - me.body.x) ^ 2 + (car.z - me.body.z) ^ 2)
					if d < 300 then mine += 1 end
					for b = a + 1, #me.traffic.cars do
						local o = me.traffic.cars[b]
						out.spots += 1
						if (car.x - o.x) ^ 2 + (car.z - o.z) ^ 2 < 1.7 ^ 2 and math.abs(car.y - o.y) < 2 and math.cos(car.h - o.h) > 0.5 then out.doubles += 1 end
					end
					for _, other in room do
						if other == me or other.since < 3 then continue end
						local same = other.traffic.byId[car.id]
						if same then
							if not car.isGuest and not same.isGuest then out.twice += 1 end
							if car.isGuest and not same.isGuest and same.state == "Drive" then
								local off = math.sqrt((car.x - same.x) ^ 2 + (car.z - same.z) ^ 2)
								out.off += off
								out.offs += 1
								out.worst = math.max(out.worst, off)
								if off > 3 then out.far = (out.far or 0) + 1 end
							end
						elseif not car.isGuest and car.age > 2 and other.traffic.nodes[car.lane.node.piece.id] and (car.x - other.body.x) ^ 2 + (car.z - other.body.z) ^ 2 < 150 ^ 2 then
							out.blind += 1
						end
					end
				end
				out.cars += mine
				out.frames += 1
			end
		end
	end
	return out
end

local plans = {
	alone = function() return { { from = 0, speed = 18 } } end,
	together = function() return { { from = 0, speed = 20 }, { from = 6, speed = 22 }, { from = 12, speed = 18 } } end,
	apart = function() return { { from = 0, speed = 14 }, { from = 5, speed = 30 }, { from = 9, speed = 22 } } end,
	turning = function() return { { from = 0, speed = 17 }, { from = 5, speed = 17, turnAt = 30 }, { from = 5, speed = 20, turnAt = 60 } } end,
	leaving = function() return { { from = 0, speed = 18, till = 60 }, { from = 5, speed = 19 }, { from = 20, speed = 18, till = 100 }, { from = 70, speed = 25 } } end,
}
local usual = 0
for _, name in { "alone", "together", "apart", "turning", "leaving" } do
	print("--- " .. name)
	local sum = {}
	for seed = 1, 4 do
		for key, value in run(seed * 7, 2.5, plans[name]()) do
			sum[key] = if key == "worst" then math.max(sum[key] or 0, value) else (sum[key] or 0) + value
		end
	end
	check("cars within 300 m of each player", sum.cars / sum.frames, 8, 44)
	check("how far a car is from where its driver has it", sum.off / math.max(sum.offs, 1), 0, 0.8, "m")
	check("of the time it is more than 3 m", (sum.far or 0) / math.max(sum.offs, 1) * 100, 0, 1.5, "%")
	check("a car nearby, on a road they have, that somebody misses", sum.blind / sum.frames, 0, 0.3)
	check("two cars in one place", sum.doubles / sum.frames, 0, 0.03)
	check("a car with two drivers", sum.twice / sum.frames, 0, 0.2)
	check("cars taken over, for each player and minute", sum.claims / sum.seconds * 60, 0, 60)
	-- Some leave by a side street that is not built any further. That is so for one player as well.
	local popped = sum.popped / sum.seconds * 60
	if name == "alone" then usual = popped end
	check("cars that vanished ahead, per minute", popped, 0, math.max(usual * 1.7, 1))
	check("sent by each player", sum.bytes / sum.seconds / 1000, 0, 12, "kB/s")
end
assert(passed, "some checks failed")
print("all checks passed")

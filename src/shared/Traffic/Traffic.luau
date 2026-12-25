--!strict
--!native
--!optimize 2
-- Everyone else on the road. Plain Luau in metres, no Roblox calls; client/TrafficView draws what happens here.
-- Each driver looks ahead ten times a second and picks how hard to push the pedals, which lane to be in and when to
-- go at a crossing. Cars follow their lane until something hits them; from then on real physics moves them.
local Kinds = require("./Kinds")
local Lanes = require("./Lanes")
local Rng = require("../Road/Rng")
local Signals = require("./Signals")

type Lane = Lanes.Lane
type Node = Lanes.Node

-- Anything that takes up road: a car in traffic or the player.
export type Body = {
	x: number, y: number, z: number, h: number, -- metres that never shift, heading in radians
	v: number, -- along its nose, m/s
	vx: number, vz: number,
	half: number, -- half its length
	width: number,
	signal: number, -- -1 left, 1 right, 0 none
	isPlayer: boolean?,
}

type Change = { off: number, length: number, done: number }
type Crossing = { lane: Lane, s: number, isInside: boolean, rank: number }

export type Car = Body & {
	id: number,
	kind: Kinds.Kind,
	driver: Kinds.Driver,
	tint: number,
	state: string, -- Drive, or Loose once it has been hit
	lane: Lane,
	s: number,
	a: number,
	aim: number, -- the push the driver wants, m/s2
	back: Lane?, -- where it came from, for the tail
	route: { Lane },
	reach: number, -- m the route covers from the car on
	ending: string, -- how the route ends: Open, Edge or Dead
	turns: { [any]: number },
	change: Change?,
	wish: number, -- lane change being signalled: -1 inwards, 1 outwards, 0 none
	wishFor: number, -- s it has been signalled
	isForced: boolean, -- it must change, or it misses its turn
	rested: number, -- s since the last change
	dodge: number,
	dodgeTo: number,
	around: { body: any, travelled: number, length: number }?,
	crossing: Crossing?,
	granted: any, -- the crossing it has been cleared to enter
	hasStopped: boolean, -- at the stop sign
	isStopping: boolean, -- for this red or amber light
	waited: number, -- s spent standing
	ahead: number, -- m to whatever is in front
	hazard: boolean,
	flash: number, -- s left of flashing the headlights
	isBraking: boolean,
	pitch: number,
	steer: number, -- radians, for show
	age: number,
	hitAt: number, -- how fast the hardest hit was, m/s
	loose: number, -- s since it was hit
	thinkIn: number,
}

type Entry = { body: any, s: number, v: number, half: number, isGhost: boolean }

local Traffic = {}
Traffic.__index = Traffic

local THINK = 0.1 -- s between decisions
local STANDSTILL = 2 -- m left to the car in front
local MARGIN = 0.25 -- m kept sideways to anything in the way
local HARD = 8 -- m/s2, a full stop
local LINE = 0.3 -- m into a crossing where the front of a car stops
-- Cars per km of lane when set to 1.
local DENSITY = { City = 13, Rural = 10, Highway = 12, Ramp = 4 }

-- What the traffic needs to know about the road. client/World has these.
export type Road = { current: any, active: { [any]: boolean }, leftHand: boolean, child: (any, any, number) -> any }

function Traffic.new(road: Road, seed: number)
	return setmetatable({
		road = road,
		rng = Rng.new(seed, 77),
		cars = {} :: { Car },
		density = 1,
		most = 44,
		near = 260, -- m, closer than this nobody appears in plain sight
		far = 480,
		nextId = 1,
		clock = 0,
		now = 0,
		spawnIn = 0,
		isFilled = false,
		listed = {} :: { [Lane]: boolean },
		wrecks = {} :: { Car },
		player = nil :: Body?,
		onRemove = nil :: ((car: Car) -> ())?,
	}, Traffic)
end

export type Traffic = typeof(Traffic.new(nil :: any, 1))

local function lanesOf(self: Traffic, node: any): { Lane }
	return Lanes.of(node, self.road.leftHand)
end

-- ---------------------------------------------------------------- The way ahead

-- True if the road behind a port goes nowhere: back to the start of the world, or the wrong way up a slip road.
local function leadsNowhere(node: any, port: number): boolean
	if port ~= 0 then
		return false
	end
	for _ = 1, 8 do
		if node.piece.profile == "Ramp" or not node.parent then
			return true
		end
		local parent = node.parent
		if parent.piece.kind == "Cross" then
			return false
		end
		if parent.piece.kind == "Exit" and node.entry == 2 then
			return true
		end
		node = parent
	end
	return false
end

-- Which way a driver takes at a piece, decided the first time it comes up.
local function turnAt(self: Traffic, car: Car, node: any, port: number): number
	local chosen = car.turns[node]
	if chosen then
		return chosen
	end
	local piece = node.piece
	local straight = if port == 0 then 1 elseif port == 1 then 0 elseif port == 2 then 3 else 2
	chosen = straight
	if piece.kind == "Exit" then
		chosen = if port == 0 and self.rng:chance(0.22) then 2 elseif port == 0 then 1 else 0
	elseif piece.kind == "Cross" then
		local ways, total = {}, 0
		for _, to in { 0, 1, 2, 3 } do
			local other, back = Lanes.beyond(node, to)
			if to ~= port and other then
				local weight = if to == straight then (if car.kind.isBig then 6 else 2.6) else 0.6
				if to == 0 and other.parent == nil and not leadsNowhere(other, back) then
					weight = 0.001
				elseif to == 0 and leadsNowhere(node, 0) then
					weight = 0.001
				end
				table.insert(ways, { to, weight })
				total += weight
			end
		end
		local at = self.rng:next() * total
		for _, w in ways do
			at -= w[2]
			if at <= 0 then
				chosen = w[1]
				break
			end
		end
	end
	car.turns[node] = chosen :: number
	return chosen :: number
end

-- The lane that follows, and why there is none.
local function follow(self: Traffic, car: Car, lane: Lane): (Lane?, string)
	if lane.toLane == 0 then
		return nil, "Dead"
	end
	local node, port = Lanes.beyond(lane.node, lane.toPort)
	if not node then
		if lane.toPort == 0 then
			return nil, "Dead"
		end
		-- Not built yet, but people can see further than that.
		node = self.road:child(lane.node, lane.toPort)
	end
	local wanted = turnAt(self, car, node, port)
	local best: Lane?, bestScore = nil, -1
	for _, l in lanesOf(self, node) do
		if l.fromPort == port and l.fromLane == lane.toLane then
			local score = (if l.toPort == wanted then 4 else 0) + (if l.turn == "Straight" then 2 else 0) + (if l.index == lane.toLane then 1 else 0)
			if score > bestScore then
				best, bestScore = l, score
			end
		end
	end
	return best, if best then "Open" else "Dead"
end

local function plan(self: Traffic, car: Car)
	local route = car.route
	table.clear(route)
	route[1] = car.lane
	local reach = car.lane.length - car.s
	local look = math.clamp(math.max(car.v * car.v / 5 + car.v * 2 + 40, car.v * 9 + 20), 70, 270)
	car.ending = "Open"
	while reach < look and #route < 9 do
		local lane, ending = follow(self, car, route[#route])
		if not lane then
			car.ending = ending
			break
		end
		table.insert(route, lane)
		reach += lane.length
	end
	car.reach = reach
end

-- ---------------------------------------------------------------- Who is where

local function list(self: Traffic, lane: Lane, entry: Entry)
	if not self.listed[lane] then
		self.listed[lane] = true
		table.clear(lane.cars)
	end
	local cars = lane.cars
	local i = #cars
	while i > 0 and cars[i].s > entry.s do
		cars[i + 1] = cars[i]
		i -= 1
	end
	cars[i + 1] = entry
end

local function entriesOf(self: Traffic, lane: Lane): { Entry }
	return if self.listed[lane] then lane.cars else {}
end

-- Puts something that follows no lane into every lane it is in, or is about to be in.
local function occupy(self: Traffic, body: Body, node: any)
	local nodes = { node }
	for port = 0, #node.piece.exits do
		local other = Lanes.beyond(node, port)
		if other and self.road.active[other] then
			table.insert(nodes, other)
		end
	end
	for _, n in nodes do
		for _, lane in lanesOf(self, n) do
			if lane.isCross and body.isPlayer and math.abs(body.v) > 1.5 then
				continue -- in motion through a crossing it is watched by its path instead
			end
			local s, side = Lanes.project(lane, body.x, body.z)
			if s < -0.5 or s > lane.length + 0.5 then
				continue
			end
			local _, _, _, h = Lanes.at(lane, s)
			local dx, dz = math.sin(h), math.cos(h)
			local reach = body.width / 2 + 0.75
			local drift = (body.vx * dz - body.vz * dx) * 0.8
			if math.abs(side) < reach or math.abs(side + drift) < reach or side * (side + drift) < 0 then
				list(self, lane, { body = body, s = s, v = body.vx * dx + body.vz * dz, half = body.half, isGhost = false })
			elseif body.signal ~= 0 and body.v > 2 then
				-- An indicator asks for room in the lane it points to.
				local ahead = body.vx * dx + body.vz * dz
				if ahead > 0 and math.abs(side + body.signal * 3.6) < 1.4 then
					list(self, lane, { body = body, s = s, v = ahead, half = body.half, isGhost = true })
				end
			end
		end
	end
end

local function register(self: Traffic)
	table.clear(self.listed)
	table.clear(self.wrecks)
	for _, car in self.cars do
		if car.state == "Loose" then
			table.insert(self.wrecks, car)
			occupy(self, car, car.lane.node)
			continue
		end
		local lane = car.lane
		list(self, lane, { body = car, s = car.s, v = car.v, half = car.half, isGhost = false })
		local change = car.change
		if change then
			-- Until it is most of the way over it still blocks the lane it is leaving.
			local other = if (change.off > 0) == self.road.leftHand then lane.inner else lane.outer
			if other and change.done < change.length * 0.6 then
				local old = lane.node.lanes[other]
				list(self, old, { body = car, s = car.s / lane.length * old.length, v = car.v, half = car.half, isGhost = false })
			end
		elseif car.wish ~= 0 and car.isForced and car.wishFor > 0.5 then
			local other = if car.wish < 0 then lane.inner else lane.outer
			if other then
				local new = lane.node.lanes[other]
				list(self, new, { body = car, s = car.s / lane.length * new.length, v = car.v, half = car.half, isGhost = true })
			end
		end
	end
	local player = self.player
	if player and self.road.current then
		occupy(self, player, self.road.current)
	end
end

-- ---------------------------------------------------------------- Pedals

-- How hard to push to do a speed and keep a distance: the "intelligent driver model".
local function pedal(car: Car, wanted: number, gap: number, theirs: number): number
	local d, v = car.driver, car.v
	local free = 1 - (v / math.max(wanted, 0.1)) ^ 4
	if v > wanted then
		-- Easing off, not braking, to come back to a lower speed.
		free = math.max(-1.2, (wanted - v) * 0.6) / d.pull
	end
	if gap >= 1e4 then
		return d.pull * free
	end
	local desired = STANDSTILL + math.max(0, v * d.headway + v * (v - theirs) / (2 * math.sqrt(d.pull * d.brake)))
	local close = desired / math.max(gap, 0.1)
	-- The model alone stamps on the brakes when someone merges in close but is not slower. People just ease off.
	local closing = math.max(0, v - theirs)
	local need = closing * closing / (2 * math.max(gap - 1, 0.2)) * 1.4 + (if gap < 1.5 then 4 else 1.8)
	return math.max(d.pull * (math.min(free, 1) - close * close), -need, -HARD)
end

-- To stand still with the nose at a line this far ahead.
local function stopAt(car: Car, gap: number): number
	if gap < 0.25 then
		return -math.max(car.v * 3, 1)
	end
	local need = car.v * car.v / (2 * gap)
	if need > car.driver.brake * 0.55 then
		return -math.min(need * 1.05, HARD)
	end
	-- Rolls up to the line.
	return math.min(car.driver.pull, (math.sqrt(2 * 0.45 * car.driver.brake * gap) - car.v) * 1.5)
end

local function speedAt(car: Car, lane: Lane, i: number): number
	local bend = lane.bends[i]
	local wanted = math.min(lane.limits[i] * car.driver.hurry, car.kind.top / 3.6)
	if bend > 1e-4 then
		wanted = math.min(wanted, math.sqrt(car.driver.bend / bend))
	end
	return wanted
end

-- Speed for here, and the push that also suits every bend and limit further on.
local function pace(car: Car): (number, number)
	local lane = car.lane
	local i = Lanes.index(lane, math.max(car.s, 0))
	local wanted = math.min(speedAt(car, lane, i), speedAt(car, lane, i + 1))
	local push = math.huge
	local base = -car.s
	local look = car.v * car.v / (2 * car.driver.brake * 0.6) + 10
	for _, l in car.route do
		for k = (if l == lane then i + 1 else 1), l.count do
			local d = base + l.along[k]
			if d > look then
				return wanted, push
			end
			local limit = speedAt(car, l, k)
			if limit < car.v and d > 0.5 then
				local need = (car.v * car.v - limit * limit) / (2 * d)
				if need > car.driver.brake * 0.5 then
					push = math.min(push, -need)
				end
			end
		end
		base += l.length
	end
	return wanted, push
end

-- ---------------------------------------------------------------- What is in front

local function sideAt(car: Car, ahead: number): number
	local change = car.change
	local off = 0
	if change then
		local t = math.clamp((change.done + ahead) / change.length, 0, 1)
		off = change.off * (1 - t * t * t * (t * (6 * t - 15) + 10))
	end
	return off + car.dodge
end

-- Nearest thing on the route, looking only at the lanes. Returns its body, the gap and its speed.
local function leader(self: Traffic, car: Car, wantGhost: boolean): (any, number, number)
	local base = -car.s
	for n, lane in car.route do
		for _, e in entriesOf(self, lane) do
			if e.body ~= car and e.isGhost == wantGhost and (n > 1 or e.s > car.s) then
				if car.around and car.around.body == e.body then
					continue
				end
				return e.body, base + e.s - e.half - car.half, e.v
			end
		end
		base += lane.length
	end
	return nil, math.huge, 0
end

local points = table.create(40, 0)
local pointZ = table.create(40, 0)
local pointH = table.create(40, 0)

-- Anything standing in the way that does not follow the same lanes, found by its place on the ground.
local function blocker(self: Traffic, car: Car): (any, number, number)
	local reach = math.clamp(car.v * car.v / 6 + car.v + 8, 12, 60)
	local count = math.floor(reach / 2)
	local n, lane, s = 1, car.lane, car.s
	local hasPoints = false
	local bestBody, bestGap, bestSpeed = nil, math.huge, 0
	local sx, cx = math.sin(car.h), math.cos(car.h)

	local function check(o: any)
		local dx, dz = o.x - car.x, o.z - car.z
		if dx * dx + dz * dz > (reach + 12) ^ 2 or dx * sx + dz * cx < 0 or math.abs(o.y - car.y) > 3 then
			return
		end
		if car.around and car.around.body == o and math.abs(car.dodge) > 1.5 then
			return
		end
		if not hasPoints then
			hasPoints = true
			local at = 0
			for i = 1, count do
				while s + at > lane.length and car.route[n + 1] do
					s -= lane.length
					n += 1
					lane = car.route[n]
				end
				local x, _, z, h = Lanes.at(lane, s + at)
				-- Where it will be by then, leaning out or back in.
				local side = sideAt(car, at) + (car.dodgeTo - car.dodge) * math.min(at / 9, 1)
				points[i], pointZ[i], pointH[i] = x + math.cos(h) * side, z - math.sin(h) * side, h
				at += 2
			end
		end
		local room = (car.width + o.width) / 2 + MARGIN
		local ox, oz = math.sin(o.h), math.cos(o.h)
		local span = math.max(o.half - o.width / 2, 0)
		for k = -1, 1 do
			local px, pz = o.x + ox * span * k, o.z + oz * span * k
			local near, least = 1, math.huge
			for i = 1, count do
				local d = (px - points[i]) ^ 2 + (pz - pointZ[i]) ^ 2
				if d < least then
					near, least = i, d
				end
			end
			local h = pointH[near]
			local fx, fz = math.sin(h), math.cos(h)
			local rx, rz = px - points[near], pz - pointZ[near]
			local along = rx * fx + rz * fz
			if math.abs(rx * fz - rz * fx) < room and math.abs(along) < 3 then
				local gap = (near - 1) * 2 + along - o.width / 2 - car.half
				-- Crossing the road ahead, and gone before this car gets there.
				local slide = math.abs(o.vx * fz - o.vz * fx)
				if slide > 2 and gap > car.v * (room + math.abs(rx * fz - rz * fx) + span * (1 - k)) / slide + 1 then
					continue
				end
				if gap < bestGap and gap > -car.half - o.width / 2 then
					bestBody, bestGap, bestSpeed = o, gap, o.vx * fx + o.vz * fz
				end
			end
		end
	end

	for _, o in self.cars do
		if o ~= car then
			-- Cars in the same lane are already kept apart by it.
			if o.state == "Drive" and o.dodge == 0 then
				local isOnRoute = false
				for _, l in car.route do
					if l == o.lane then
						isOnRoute = true
						break
					end
				end
				if isOnRoute then
					continue
				end
			end
			check(o)
		end
	end
	if self.player then
		check(self.player)
	end
	return bestBody, bestGap, bestSpeed
end

-- ---------------------------------------------------------------- Crossings

local function hasLights(lane: Lane): boolean
	return lane.profile == "City"
end

-- Lower goes first.
local function rank(self: Traffic, lane: Lane, isInside: boolean): number
	local arm = Lanes.arm[lane.fromPort]
	local across = if lane.turn == "Across" then 1 else 0
	if hasLights(lane) then
		if isInside and Signals.at(arm, self.now) ~= "Green" then
			return 0 -- caught in the middle: everyone lets them clear it
		end
		return 1 + across
	end
	if arm % 2 == 0 then
		return 1 + across
	end
	return if lane.turn == "Near" then 3 elseif lane.turn == "Straight" then 4 else 5
end

-- Seconds to cover a distance from this speed, pulling away up to a top speed.
local function timeFor(distance: number, v: number, pull: number, top: number): number
	if distance <= 0 then
		return 0
	end
	top = math.max(top, v, 1)
	local run = (top * top - v * v) / (2 * pull)
	if distance <= run then
		return (math.sqrt(v * v + 2 * pull * distance) - v) / pull
	end
	return (top - v) / pull + (distance - run) / top
end

local function topSpeed(car: Car, lane: Lane): number
	return if lane.turn == "Straight" then lane.limits[1] * 0.9 else math.sqrt(car.driver.bend * 9)
end

-- Where on the crossing the car would have to wait, in m along its lane, or nil if it can go.
local function mustWait(self: Traffic, car: Car, lane: Lane, s: number, mine: number): number?
	local wait: number? = nil
	local patience = math.min(car.waited / 25, 1)
	local margin = 1.7 - 0.8 * car.driver.nerve - 0.6 * patience
	local top, pull = topSpeed(car, lane), car.driver.pull * 0.8
	local lights = hasLights(lane)
	for _, o in self.cars do
		local c = o.crossing
		if o == car or not c or c.lane.node ~= lane.node or o.state ~= "Drive" then
			continue
		end
		local meet = lane.conflicts[c.lane.id]
		if not meet or c.s - o.half > meet.otherTo + 0.5 or s + car.half > meet.from + 0.5 then
			continue
		end
		local isGranted = o.granted == lane.node
		if not c.isInside and not isGranted then
			-- Someone who still has to wait is no reason to.
			if lights then
				if Signals.at(Lanes.arm[c.lane.fromPort], self.now) ~= "Green" then
					continue
				end
			elseif c.rank >= 3 then
				continue
			end
		end
		if not (isGranted or c.rank < mine) then
			continue
		end
		-- Someone stuck behind a car that is itself waiting is not coming.
		if o.v < 0.6 and o.waited > 1.5 and o.ahead < 5 and c.s + o.half < meet.otherFrom - 1 then
			continue
		end
		local theirTop, theirPull = topSpeed(o, c.lane), o.driver.pull
		local theyArrive = timeFor(meet.otherFrom - c.s - o.half, o.v, theirPull, theirTop)
		local theyLeave
		if c.isInside and o.v < 5 and o.ahead < 5 + o.v then
			theyLeave = math.huge -- creeping along in a queue; no telling when
		elseif o.v > theirTop then
			-- Still has to slow down for its turn.
			theyLeave = math.max(-c.s, 0) / ((o.v + theirTop) / 2) + (meet.otherTo - math.max(c.s, 0) + o.half) / (theirTop * 0.85)
		else
			theyLeave = timeFor(meet.otherTo - c.s + o.half, o.v, theirPull * 0.6, theirTop * 0.8)
		end
		local iArrive = timeFor(meet.from - s - car.half, car.v, pull, top)
		local iLeave = timeFor(meet.to - s + car.half, car.v, pull, top)
		if iLeave + margin < theyArrive or iArrive > theyLeave + 0.5 then
			continue
		end
		wait = math.min(wait or math.huge, meet.from)
	end
	return wait
end

-- Cleared to go does not mean go blindly. Of two who would still meet, the one further from the spot waits for it.
local function afterYou(self: Traffic, car: Car, lane: Lane, s: number): number
	local push = math.huge
	local nose = s + car.half
	for _, o in self.cars do
		local c = o.crossing
		if o == car or not c or c.lane.node ~= lane.node or o.state ~= "Drive" or not (c.isInside and o.granted) then
			continue
		end
		local meet = lane.conflicts[c.lane.id]
		if not meet or c.s - o.half > meet.otherTo + 0.3 then
			continue
		end
		local left, theirs = meet.from - nose, meet.otherFrom - c.s - o.half
		if left < 0.3 or theirs > left - 0.5 then
			continue
		end
		local iArrive = left / math.max(car.v, 1.5)
		local theyLeave = (meet.otherTo - c.s + o.half) / math.max(o.v, 0.5)
		if iArrive < theyLeave + 0.3 and car.v * car.v / (2 * left) < 6 then
			push = math.min(push, stopAt(car, math.max(left - 0.8, 0.3)))
		end
	end
	return push
end

-- The player keeps to no lane, so their path is compared with this one second by second.
local function playerInTheWay(self: Traffic, car: Car, lane: Lane, s: number): number?
	local p = self.player
	if not p or p.vx * p.vx + p.vz * p.vz < 4 then
		return nil
	end
	local dx, dz = p.x - lane.xs[1], p.z - lane.zs[1]
	if dx * dx + dz * dz > 90 * 90 then
		return nil
	end
	local top = topSpeed(car, lane)
	local speed = math.sqrt(p.vx * p.vx + p.vz * p.vz)
	local px, pz = p.vx / speed, p.vz / speed
	local nose = s + car.half
	for i = 1, lane.count, 2 do
		local at = lane.along[i]
		if at > nose + 0.5 then
			local h = lane.hs[i]
			if px * math.sin(h) + pz * math.cos(h) < 0.7 then
				local rx, rz = lane.xs[i] - p.x, lane.zs[i] - p.z
				local along = rx * px + rz * pz
				if along > -2 and math.abs(rx * pz - rz * px) < 2.4 then
					local they = along / speed
					local me = timeFor(at - nose, car.v, car.driver.pull, top)
					if they < 5 and me < they + 1 and me + car.half * 2 / math.max(car.v, 3) > they - 1.2 then
						return at
					end
				end
			end
		end
	end
	return nil
end

-- Returns the push a crossing calls for, or nothing if it does not matter yet.
local function crossingPush(self: Traffic, car: Car): number
	car.crossing = nil
	local base = -car.s
	local lane: Lane? = nil
	local after: Lane? = nil
	for n, l in car.route do
		if l.isCross then
			lane, after = l, car.route[n + 1]
			break
		end
		base += l.length
	end
	if not lane or base > 200 then
		if car.granted then
			car.granted = nil
		end
		car.isStopping = false
		return math.huge
	end
	local here = lane :: Lane
	local s = -base
	local isInside = s + car.half > LINE + 1
	local mine = rank(self, here, isInside)
	car.crossing = { lane = here, s = s, isInside = isInside, rank = mine }
	if isInside then
		car.isStopping = false
	end
	if car.granted and car.granted ~= here.node then
		car.granted = nil
	end

	local line = base + LINE - car.half
	local surprise = playerInTheWay(self, car, here, s)
	if surprise then
		local gap = if isInside then surprise - 3.2 - s - car.half else line
		if gap > 0 and car.v * car.v / (2 * gap) < HARD then
			return stopAt(car, gap)
		end
	end
	if car.granted == here.node and (isInside or not hasLights(here)) then
		return afterYou(self, car, here, s)
	end
	local comfortable = car.v * car.v / (2 * car.driver.brake * 0.55)
	if not isInside and line > comfortable + 12 then
		car.hasStopped = false
		return math.huge
	end

	local lights = hasLights(here)
	local arm = Lanes.arm[here.fromPort]
	local light = if lights then Signals.at(arm, self.now) else "Green"
	if not isInside then
		local need = car.v * car.v / (2 * math.max(line, 0.1))
		if light == "Green" then
			car.isStopping = false
		elseif car.isStopping or need < 3.6 or (light == "Red" and not (car.granted and need > 5)) then
			-- Once decided, sticks to it.
			car.isStopping = true
			car.granted = nil
			return stopAt(car, line)
		end
		if light == "Amber" then
			car.granted = here.node -- too late to stop
		end
		if car.granted == here.node then
			return math.huge
		end
		if not lights and arm % 2 == 1 and not car.hasStopped then
			-- A stop sign means stop.
			if car.v < 0.4 and line < 1.5 then
				car.hasStopped = true
			else
				return stopAt(car, line)
			end
		end
		-- Nobody enters who could not leave again.
		local room = math.huge
		for _, e in entriesOf(self, here) do
			if e.s > s and e.body ~= car and e.v < 2 then
				room = 0
			end
		end
		if after then
			for _, e in entriesOf(self, after) do
				if e.body ~= car then
					if e.v < 3 then
						room = math.min(room, e.s - e.half)
					end
					break
				end
			end
		end
		if room < car.half * 2 + STANDSTILL + 0.5 and car.v * car.v / (2 * math.max(line, 0.05)) < 3 then
			return stopAt(car, line)
		end
	end

	local wait = mustWait(self, car, here, s, mine)
	if not wait then
		car.granted = here.node
		return math.huge
	end
	if isInside or (lights and here.turn == "Across") then
		-- Waits in the middle for a gap in the oncoming traffic.
		return stopAt(car, math.max(math.min(wait, here.hold) - 1 - s - car.half, 0))
	end
	return stopAt(car, line)
end

-- ---------------------------------------------------------------- Changing lanes

-- The cars ahead of and behind a place in a lane.
local function around(self: Traffic, car: Car, lane: Lane, s: number): (number, number, number, any)
	local ahead, theirs, behind, chaser = math.huge, 0, math.huge, nil
	for _, e in entriesOf(self, lane) do
		if e.body == car or e.isGhost then
			continue
		end
		if e.s > s then
			ahead, theirs = e.s - s - e.half - car.half, e.v
			break
		else
			behind, chaser = s - e.s - e.half - car.half, e
		end
	end
	if ahead == math.huge then
		local nextLane = follow(self, car, lane)
		if nextLane then
			local e = entriesOf(self, nextLane)[1]
			if e and e.body ~= car then
				ahead, theirs = lane.length - s + e.s - e.half - car.half, e.v
			end
		end
	end
	if not chaser and s < 70 then
		local node, port = Lanes.beyond(lane.node, lane.fromPort)
		if node and self.road.active[node] then
			for _, l in lanesOf(self, node) do
				if l.toPort == port and l.toLane == lane.fromLane then
					local cars = entriesOf(self, l)
					local e = cars[#cars]
					if e and e.body ~= car and not e.isGhost then
						local gap = s + l.length - e.s - e.half - car.half
						if gap < behind then
							behind, chaser = gap, e
						end
					end
				end
			end
		end
	end
	return ahead, theirs, behind, chaser
end

-- What it takes to follow someone, for a driver of whom only the speed is known.
local function follower(v: number, gap: number, theirs: number): number
	local desired = STANDSTILL + math.max(0, v * 1.1 + v * (v - theirs) / 4.2)
	return 1.5 * (1 - (desired / math.max(gap, 0.1)) ^ 2)
end

local function isFree(self: Traffic, car: Car, way: number): (Lane?, number, number)
	local lane = car.lane
	local id = if way < 0 then lane.inner else lane.outer
	if not id or lane.isCross then
		return nil, 0, 0
	end
	local target: Lane = lane.node.lanes[id]
	local s = car.s / lane.length * target.length
	-- No use in a lane that is about to end.
	local onward, rest: Lane? = target.length - s, target
	for _ = 1, 3 do
		rest = follow(self, car, rest :: Lane)
		if not rest or onward > 200 then
			break
		end
		local closes = (rest :: Lane).closes
		if closes and way > 0 and onward + (closes :: number) < 90 + car.v * 5 then
			return nil, 0, 0
		end
		onward += (rest :: Lane).length
	end
	if s < target.opens or s > target.length - 3 or (target.closes and target.closes - s < 90) then
		return nil, 0, 0
	end
	local ahead, theirs, behind, chaser = around(self, car, target, s)
	-- Lanes that part or join are not each other's neighbours, so look around as well.
	local x, _, z, h = Lanes.at(target, s)
	local sx, cx = math.sin(h), math.cos(h)
	for _, o in self.cars do
		local dx, dz = o.x - x, o.z - z
		if o ~= car and dx * dx + dz * dz < 200 and math.abs(o.y - car.y) < 3
			and math.abs(dx * sx + dz * cx) < o.half + car.half + 2 + (if o.lane == target then 0 else car.v * 0.4) and math.abs(dx * cx - dz * sx) < (o.width + car.width) / 2 + 0.4 then
			return nil, 0, 0
		end
	end
	local least = 1 + car.v * 0.12
	if ahead < least or behind < least then
		return nil, 0, 0
	end
	local mine = pedal(car, car.driver.hurry * target.limits[1], ahead, theirs)
	local loss = 0
	if chaser then
		loss = follower(chaser.v, behind, car.v)
		if loss < (if car.isForced then -4 else -2) then
			return nil, 0, 0
		end
		loss = math.min(0, loss)
	end
	if mine < (if car.isForced then -3.5 else -2) then
		return nil, 0, 0
	end
	return target, mine, loss
end

-- room: m it may take, so that it is done before a crossing.
local function startChange(self: Traffic, car: Car, target: Lane, room: number)
	local old = car.lane
	local s = car.s / old.length * target.length
	local x, _, z, h = Lanes.at(old, car.s)
	local tx, _, tz = Lanes.at(target, s)
	local off = (x - tx) * math.cos(h) - (z - tz) * math.sin(h) + sideAt(car, 0) - car.dodge
	car.lane, car.s = target, s
	car.back = nil
	car.change = { off = off, length = math.min(math.clamp(car.v * 3.1, 11, 105), math.max(room, 11)), done = 0 }
	car.wish, car.wishFor, car.rested = 0, 0, 0
	car.granted = nil
	plan(self, car)
end

-- The lane the route calls for: which way to move, and the distance left to do it in.
local function needed(self: Traffic, car: Car): (number, number)
	local base = -car.s
	for n, lane in car.route do
		local closes = lane.closes
		if closes then
			return -1, base + closes
		end
		base += lane.length
		local node, port = Lanes.beyond(lane.node, lane.toPort)
		local wanted = if node then car.turns[node] else nil
		local onward = car.route[n + 1]
		if node and wanted and onward and onward.toPort ~= wanted then
			local low: number, high: number = math.huge, 0
			for _, l in lanesOf(self, node) do
				if l.fromPort == port and l.toPort == wanted then
					low, high = math.min(low, l.fromLane), math.max(high, l.fromLane)
				end
			end
			if (high :: number) > 0 then
				return if lane.toLane < (low :: number) then 1 else -1, base
			end
		end
	end
	return 0, math.huge
end

local function changeLanes(self: Traffic, car: Car, dt: number, now: number)
	car.rested += dt
	local lane = car.lane
	if car.change or car.around or lane.isCross then
		car.wish, car.wishFor = 0, 0
		return
	end
	local way, left = needed(self, car)
	car.isForced = way ~= 0 and left < math.max(110, car.v * 9)
	-- Not in the last metres before a crossing.
	local crossing = car.crossing
	local room = if crossing then -crossing.s - car.half else math.huge
	if room < (if car.isForced then math.max(8, car.v * 1.3) else 8 + car.v * 2.4) then
		car.wish, car.wishFor = 0, 0
		if car.isForced and way ~= 0 and not lane.closes and left < car.half + 12 then
			-- Too late: takes the way this lane goes.
			local nextLane = car.route[2]
			if nextLane then
				car.turns[nextLane.node] = nextLane.toPort
			end
		end
		return
	end

	local target: Lane? = nil
	if car.isForced then
		if car.wish ~= way then
			car.wish, car.wishFor = way, 0
		end
	elseif car.wish == 0 and car.rested > 4 then
		local best = car.driver.keen
		for _, side in { -1, 1 } do
			if way == -side then
				continue -- would only have to come back
			end
			local free, mine, loss = isFree(self, car, side)
			if free then
				local gain = mine - now + 0.4 * loss
				if lane.profile ~= "City" then
					-- Keep to the outside unless overtaking. Someone close behind is a good reason to.
					local bias = if car.kind.isBig then 1 else 0.22
					local _, _, behind, chaser = around(self, car, lane, car.s)
					if chaser and behind < 25 and chaser.v > car.v + 1 then
						bias += 0.9
					end
					gain += side * bias
				end
				-- A lane that is about to end is no gain.
				if gain > best then
					best = gain
					car.wish, car.wishFor = side, 0
				end
			end
		end
	end
	if car.wish ~= 0 then
		car.wishFor += dt
		if car.wishFor > (if car.isForced then 0.6 else 1.1) then
			-- From a standstill there must be room to swing out.
			if car.v > 3 or car.ahead > 6.5 then
				target = isFree(self, car, car.wish)
			end
			if target then
				startChange(self, car, target, room)
			elseif not car.isForced and car.wishFor > 3.5 then
				car.wish, car.wishFor, car.rested = 0, 0, 2
			end
		end
	end
end

-- On a road with one lane each way, a way past something that stands still.
local function passObstacle(self: Traffic, car: Car, body: any, gap: number)
	local lane = car.lane
	if car.around or not body or body.v > 0.5 or gap > 14 or car.v > 0.5 or car.waited < 2.5 or lane.isCross or lane.inner or lane.outer then
		return
	end
	if body.state == "Drive" and not body.hazard then
		return -- just a queue
	end
	local span = gap + body.half * 2 + car.half * 2 + 3
	if lane.length - car.s < span + 8 or lane.profile == "Ramp" then
		return
	end
	local sx, cx = math.sin(car.h), math.cos(car.h)
	local function comes(o: any): boolean
		if o == body or o == car then
			return false
		end
		local along = (o.x - car.x) * sx + (o.z - car.z) * cx
		local facing = math.sin(o.h) * sx + math.cos(o.h) * cx
		return along > -6 and along < 35 + math.max(o.v, 0) * (if car.kind.isBig then 11 else 7 - math.min(3, car.waited / 8)) and (facing < -0.3 or (o.around ~= nil and along > 0))
	end
	for _, o in self.cars do
		if comes(o) then
			return
		end
	end
	if self.player and self.player ~= body and comes(self.player) then
		return
	end
	car.around = { body = body, travelled = 0, length = span }
	car.rested = 0
end

-- ---------------------------------------------------------------- One driver's decisions

local function think(self: Traffic, car: Car, dt: number)
	plan(self, car)
	local wanted, push = pace(car)

	local body, gap, theirs = leader(self, car, false)
	local block, blockGap, blockSpeed = blocker(self, car)
	if block and car.waited > 12 and car.crossing and block.state == "Drive" and block.waited > 6 and car.id < block.id then
		blockGap = math.huge -- two who wait for each other: one squeezes by
	elseif block and car.around and car.waited > 6 and block.waited and block.waited > 4 and math.cos(block.h - car.h) < 0 then
		blockGap = math.huge
	end
	if blockGap < gap then
		body, gap, theirs = block, blockGap, blockSpeed
	end
	car.ahead = gap
	local isObstacle = body and (body.state == "Loose" or body.hazard or (body.isPlayer and body.v < 0.5))
	if car.around then
		wanted = math.min(wanted, 9)
	end
	local now = pedal(car, wanted, gap, theirs)
	if isObstacle and theirs < 1 and not car.around then
		-- Leaves room to steer out past it.
		now = math.min(now, if gap > 10 then stopAt(car, gap - 9.5) else pedal(car, wanted, gap - 6, theirs))
	end

	if body and body.around and math.cos(body.h - car.h) < 0 then
		-- Someone on their way past an obstacle needs space to get back.
		now = math.min(now, stopAt(car, math.max(gap - 16, 0)))
	end

	-- Head on: brake, flash and lean away.
	car.dodgeTo = 0
	local hand = if self.road.leftHand then -1 else 1
	if body and theirs < -2 and gap / math.max(car.v - theirs, 1) < 4 then
		car.flash = 0.8
		car.dodgeTo = hand * 0.9
		now = math.min(now, -3)
	elseif body and body.isPlayer and theirs < wanted * 0.4 and gap < 12 and car.v < 3 and car.waited > 6 and car.waited % 9 < dt then
		car.flash = 0.8
	end
	if car.around then
		car.dodgeTo = -hand * 3.5
	end

	-- Someone wants to come in.
	local _, ghostGap, ghostSpeed = leader(self, car, true)
	if ghostGap < 30 then
		now = math.min(now, math.max(pedal(car, wanted, math.max(ghostGap, 1), ghostSpeed), -1.6))
	end
	local before = now
	now = math.min(now, push, crossingPush(self, car))

	changeLanes(self, car, dt, before)
	passObstacle(self, car, body, gap)

	-- A lane that ends, or a road that does.
	local base = -car.s
	for n, lane in car.route do
		local stop = lane.closes
		if n == #car.route and car.ending == "Dead" then
			stop = math.min(stop or math.huge, lane.length - 9)
		end
		if stop then
			now = math.min(now, stopAt(car, base + stop - car.half - 1))
			break
		end
		base += lane.length
	end

	car.aim = math.clamp(now, -HARD, car.driver.pull)
	car.waited = if car.v < 0.4 then car.waited + dt else math.max(0, car.waited - dt * 3)
	-- Indicators: a change of lane first, then the turn coming up.
	local signal = if car.wish ~= 0 then car.wish * hand elseif car.change then -math.sign(car.change.off) else 0
	if car.around then
		signal = -hand
	end
	if signal == 0 then
		local ahead = -car.s
		for _, lane in car.route do
			if ahead > 45 then
				break
			end
			if lane.turn ~= "Straight" then
				signal = if lane.turn == "Near" then hand else -hand
				break
			end
			ahead += lane.length
		end
	end
	car.signal = signal
	car.hazard = car.ending == "Dead" and car.v < 1 and #car.route == 1
end

-- ---------------------------------------------------------------- Moving

local function place(self: Traffic, car: Car)
	local function point(ds: number): (number, number, number)
		local lane, s = car.lane, car.s + ds
		if s > lane.length and car.route[2] then
			s -= lane.length
			lane = car.route[2]
		elseif s < 0 and car.back then
			lane = car.back
			s += lane.length
		end
		local x, y, z, h = Lanes.at(lane, s)
		local side = sideAt(car, ds)
		return x + math.cos(h) * side, y, z - math.sin(h) * side
	end
	local kind = car.kind
	local fx, fy, fz = point(kind.front)
	local rx, ry, rz = point(kind.rear)
	local span = kind.front - kind.rear
	local t = -kind.rear / span
	local before = car.h
	car.x, car.y, car.z = rx + (fx - rx) * t, ry + (fy - ry) * t, rz + (fz - rz) * t
	car.h = math.atan2(fx - rx, fz - rz)
	car.pitch = math.atan((fy - ry) / span)
	car.vx, car.vz = math.sin(car.h) * car.v, math.cos(car.h) * car.v
	return before
end

local function move(self: Traffic, car: Car, dt: number)
	-- Feet move quickly, but not at once.
	local rate = if car.aim < -4 then 45 else 9
	car.a += math.clamp(car.aim - car.a, -rate * dt, rate * dt)
	local before = car.v
	car.v = math.max(0, car.v + car.a * dt)
	if car.v == 0 and car.a < 0 then
		car.a = 0
	end
	local step = (before + car.v) / 2 * dt
	car.s += step
	car.isBraking = car.a < -0.7 or (car.v < 0.3 and car.aim <= 0.1)
	car.flash = math.max(0, car.flash - dt)
	local change = car.change
	if change then
		change.done += step
		if change.done >= change.length then
			car.change = nil
		end
	end
	local pass = car.around
	if pass then
		pass.travelled += step
		if pass.travelled > pass.length then
			car.around = nil
		end
	end
	-- Sideways only as fast as it rolls.
	local slide = math.min(car.v * 0.45, 3) * dt
	car.dodge += math.clamp(car.dodgeTo - car.dodge, -slide, slide)
	while car.s > car.lane.length do
		local nextLane: Lane? = car.route[2]
		if nextLane and not self.road.active[nextLane.node] then
			car.state = "Gone"
			break
		end
		if not nextLane then
			if car.ending == "Dead" then
				car.s, car.v = car.lane.length, 0
			else
				car.state = "Gone"
			end
			break
		end
		car.s -= car.lane.length
		car.back = car.lane
		car.turns[car.lane.node] = nil
		car.lane = nextLane
		table.remove(car.route, 1)
	end
	local old = place(self, car)
	-- The front wheels follow from how the nose turns.
	local turn = (car.h - old + math.pi) % (2 * math.pi) - math.pi
	if step > 0.004 then
		local steer = math.clamp(math.atan(turn / step * (car.kind.front - car.kind.rear)), -0.6, 0.6)
		car.steer += (steer - car.steer) * math.min(1, dt * 8)
	end
end

-- ---------------------------------------------------------------- Coming and going

function Traffic.add(self: Traffic, lane: Lane, s: number, v: number, kind: Kinds.Kind?): Car
	local k = kind or Kinds.pick(self.rng, if lane.profile == "Ramp" then "Rural" else lane.profile)
	local car: Car = {
		id = self.nextId, kind = k, driver = Kinds.driver(self.rng, k), tint = self.rng:int(1, 1000),
		state = "Drive", lane = lane, s = s, v = v, a = 0, aim = 0, back = nil, route = { lane }, reach = 0, ending = "Open", turns = {},
		change = nil, wish = 0, wishFor = 0, isForced = false, rested = self.rng:next() * 4, dodge = 0, dodgeTo = 0, around = nil,
		crossing = nil, granted = nil, hasStopped = false, isStopping = false, waited = 0, ahead = math.huge, hazard = false, flash = 0, isBraking = false,
		pitch = 0, steer = 0, age = 0, hitAt = 0, loose = 0, thinkIn = self.rng:next() * THINK,
		x = 0, y = 0, z = 0, h = 0, vx = 0, vz = 0, half = k.length / 2, width = k.width, signal = 0,
	}
	self.nextId += 1
	plan(self, car)
	place(self, car)
	table.insert(self.cars, car)
	return car
end

function Traffic.clear(self: Traffic)
	for _, car in self.cars do
		car.state = "Gone"
		if self.onRemove then
			self.onRemove(car)
		end
	end
	table.clear(self.cars)
	self.isFilled = false
end

export type Eye = { x: number, z: number, dx: number, dz: number } -- where the camera is and which way it looks

local function isHidden(eye: Eye, x: number, z: number, room: number): boolean
	local dx, dz = x - eye.x, z - eye.z
	local d = math.sqrt(dx * dx + dz * dz)
	return d > room and (dx * eye.dx + dz * eye.dz) / d < 0.35
end

local function spawnOne(self: Traffic, eye: Eye, lanes: { Lane }, weights: { number }, total: number, isFirst: boolean): boolean
	local at = self.rng:next() * total
	local lane = lanes[#lanes]
	for i, w in weights do
		at -= w
		if at <= 0 then
			lane = lanes[i]
			break
		end
	end
	local s = lane.opens + 6 + self.rng:next() * math.max((lane.closes or lane.length) - lane.opens - 12, 0)
	local x, _, z = Lanes.at(lane, s)
	local d = math.sqrt((x - eye.x) ^ 2 + (z - eye.z) ^ 2)
	if d > self.far or d < (if isFirst then 60 else 100) then
		return false
	end
	if d < (if isFirst then 130 else self.near) and not isHidden(eye, x, z, if isFirst then 60 else 100) then
		return false
	end
	local speed = lane.limits[1] * 0.95
	local least = 9 + speed * 0.9
	for _, o in self.cars do
		local dx, dz = o.x - x, o.z - z
		if dx * dx + dz * dz < 80 * 80 then
			if o.lane == lane or dx * dx + dz * dz < 36 then
				local gap = math.sqrt(dx * dx + dz * dz) - o.half
				if gap < least then
					return false
				end
				speed = math.min(speed, o.v + 3)
			else
				-- The same lane may carry on into the next piece, and someone beside it may be changing lanes.
				local side = math.abs(dx * math.cos(o.h) - dz * math.sin(o.h))
				if math.cos(o.h - lane.hs[1]) > 0.5 and side < 5.5 and math.sqrt(dx * dx + dz * dz) < least + o.half then
					return false
				end
			end
		end
	end
	local player = self.player
	if player then
		speed = math.min(speed, math.max(player.v, 0) + math.sqrt(3 * math.max(d - 25, 1)))
	end
	-- Nobody should appear at speed right before a red light.
	local node = Lanes.beyond(lane.node, lane.toPort)
	if not node and lane.toPort > 0 then
		node = self.road:child(lane.node, lane.toPort)
	end
	if node and node.piece.kind == "Cross" then
		speed = math.min(speed, math.sqrt(3 * math.max(lane.length - s - 6, 1)))
	end
	local car = self:add(lane, s, speed)
	local way, left = needed(self, car)
	if way ~= 0 and left < 40 + speed * 7 then
		table.remove(self.cars) -- no time to reach the lane it needs
		return false
	end
	return true
end

local function populate(self: Traffic, eye: Eye)
	local road = self.road
	-- Leave: off the end of the road, far away, or wrecked and out of sight.
	for i = #self.cars, 1, -1 do
		local car = self.cars[i]
		local d = math.sqrt((car.x - eye.x) ^ 2 + (car.z - eye.z) ^ 2)
		local isDone = car.state == "Gone" or not road.active[car.lane.node] or d > self.far + 60
			or ((car.state == "Loose" or car.hazard) and (d > 220 or isHidden(eye, car.x, car.z, 45)) and car.age > 3)
			or (car.waited > 90 and isHidden(eye, car.x, car.z, 60))
		if isDone then
			car.state = "Gone"
			table.remove(self.cars, i)
			if self.onRemove then
				self.onRemove(car)
			end
		end
	end
	if self.density <= 0 then
		return
	end
	local lanes: { Lane }, weights: { number }, total = {}, {}, 0
	for node in road.active do
		if node.piece.kind == "Cross" then
			continue
		end
		for _, lane in lanesOf(self, node) do
			-- Not towards a place where the road stops.
			if lane.toLane == 0 or lane.closes or (lane.toPort == 0 and leadsNowhere(node, 0)) and not road.active[node.children[1]] then
				continue
			end
			if lane.toPort == 0 and leadsNowhere(node, 0) then
				local x, _, z = Lanes.at(lane, 0)
				local start = node
				for _ = 1, 6 do
					start = start.parent or start
				end
				local f = start.piece.frame
				if (f.x - x) ^ 2 + (f.z - z) ^ 2 < 200 * 200 then
					continue
				end
			end
			local weight = lane.length * (DENSITY :: any)[lane.profile]
			table.insert(lanes, lane)
			table.insert(weights, weight)
			total += weight
		end
	end
	if #lanes == 0 then
		return
	end
	local wanted = math.min(math.floor(total / 1000 * self.density + 0.5), self.most)
	if not self.isFilled then
		self.isFilled = true
		for _ = 1, wanted * 6 do
			if #self.cars >= wanted then
				break
			end
			spawnOne(self, eye, lanes, weights, total, true)
		end
		return
	end
	local added = 0
	for _ = 1, 24 do
		if #self.cars >= wanted or added >= 3 then
			break
		end
		if spawnOne(self, eye, lanes, weights, total, false) then
			added += 1
		end
	end
end

-- ---------------------------------------------------------------- Hits

local function overlaps(ax: number, az: number, ah: number, ahalf: number, awide: number, bx: number, bz: number, bh: number, bhalf: number, bwide: number): boolean
	local dx, dz = bx - ax, bz - az
	local as, ac, bs, bc = math.sin(ah), math.cos(ah), math.sin(bh), math.cos(bh)
	-- Two boxes are apart if a line along one of their sides fits between them.
	local d1, d2 = math.abs(as * bs + ac * bc), math.abs(as * bc - ac * bs)
	return math.abs(dx * as + dz * ac) < ahalf + bhalf * d1 + bwide * d2
		and math.abs(dx * ac - dz * as) < awide + bhalf * d2 + bwide * d1
		and math.abs(dx * bs + dz * bc) < bhalf + ahalf * d1 + awide * d2
		and math.abs(dx * bc - dz * bs) < bwide + ahalf * d2 + awide * d1
end

-- Cars on their lanes that this body will be touching a moment from now. Those must be handed to real physics first,
-- because a car that follows a lane cannot be pushed.
function Traffic.touching(self: Traffic, body: Body, dt: number): { Car }
	local hit = {}
	for _, car in self.cars do
		if car.state ~= "Drive" or car == body then
			continue
		end
		local dx, dz = car.x - body.x, car.z - body.z
		if dx * dx + dz * dz > (car.half + body.half + 4) ^ 2 or math.abs(car.y - body.y) > 2.5 then
			continue
		end
		if overlaps(
			body.x + body.vx * dt, body.z + body.vz * dt, body.h, body.half + 0.04, body.width / 2 + 0.04,
			car.x + car.vx * dt, car.z + car.vz * dt, car.h, car.half, car.width / 2
		) then
			table.insert(hit, car)
		end
	end
	return hit
end

-- From now on physics moves this car; tell it where with setBody.
function Traffic.loosen(_: Traffic, car: Car, speed: number)
	car.state = "Loose"
	car.hitAt = math.max(car.hitAt, speed)
	car.loose = 0
	car.hazard = true
	car.crossing, car.granted, car.change, car.around = nil, nil, nil, nil
	car.isBraking = true
end

function Traffic.setBody(_: Traffic, car: Car, x: number, y: number, z: number, h: number, vx: number, vz: number)
	car.x, car.y, car.z, car.h, car.vx, car.vz = x, y, z, h, vx, vz
	car.v = vx * math.sin(h) + vz * math.cos(h)
end

-- Whether a body drives in a lane that goes the other way.
function Traffic.isAgainst(self: Traffic, body: Body): boolean
	local node = self.road.current
	local speed = math.sqrt(body.vx * body.vx + body.vz * body.vz)
	if not node or speed < 1 then
		return false
	end
	local least, against = math.huge, false
	for _, lane in lanesOf(self, node) do
		if lane.isCross then
			continue
		end
		local s, side = Lanes.project(lane, body.x, body.z)
		if s < 0 or s > lane.length or math.abs(side) >= least then
			continue
		end
		least = math.abs(side)
		local _, _, _, h = Lanes.at(lane, s)
		against = (body.vx * math.sin(h) + body.vz * math.cos(h)) / speed < -0.6
	end
	-- Half a lane and a bit: on the pavement it is not brave.
	return against and least < 2.1
end

-- Makes room, for a player who is put back on the road.
function Traffic.clearAround(self: Traffic, x: number, z: number, radius: number)
	for i = #self.cars, 1, -1 do
		local car = self.cars[i]
		if (car.x - x) ^ 2 + (car.z - z) ^ 2 < (radius + car.half) ^ 2 then
			car.state = "Gone"
			table.remove(self.cars, i)
			if self.onRemove then
				self.onRemove(car)
			end
		end
	end
end

-- After a light touch the driver carries on, if the car still stands in a lane and faces along it.
function Traffic.recover(self: Traffic, car: Car): boolean
	if car.hitAt > 4.5 or car.loose < 3 or car.vx * car.vx + car.vz * car.vz > 0.1 then
		return false
	end
	local nodes = { car.lane.node }
	for port = 0, #car.lane.node.piece.exits do
		local other = Lanes.beyond(car.lane.node, port)
		if other and self.road.active[other] then
			table.insert(nodes, other)
		end
	end
	for _, node in nodes do
		for _, lane in lanesOf(self, node) do
			local s, side = Lanes.project(lane, car.x, car.z)
			if lane.isCross or lane.toLane == 0 or s < 4 or s > lane.length - 6 or s < lane.opens or math.abs(side) > 1.7 then
				continue
			end
			local _, _, _, h = Lanes.at(lane, s)
			if math.cos(h - car.h) < 0.94 then
				continue
			end
			car.state = "Drive"
			car.lane, car.s, car.v, car.a, car.aim = lane, s, 0, 0, 0
			car.back, car.turns = nil, {}
			car.change = { off = side, length = 14, done = 0 }
			car.dodge, car.dodgeTo, car.hazard, car.hitAt, car.waited = 0, 0, false, 0, 0
			plan(self, car)
			return true
		end
	end
	return false
end

-- ---------------------------------------------------------------- Every frame

-- now: the clock the traffic lights run by.
function Traffic.step(self: Traffic, dt: number, now: number, player: Body?, eye: Eye)
	self.player = player
	self.now = now
	self.clock += dt
	self.spawnIn -= dt
	if self.spawnIn <= 0 then
		self.spawnIn = 0.2
		populate(self, eye)
	end
	register(self)
	for _, car in self.cars do
		car.age += dt
		if car.state == "Loose" then
			car.loose += dt
			continue
		end
		car.thinkIn -= dt
		if car.thinkIn <= 0 then
			local late = THINK - car.thinkIn
			car.thinkIn = THINK
			think(self, car, math.min(late, 0.3))
		end
	end
	for _, car in self.cars do
		if car.state == "Drive" then
			move(self, car, dt)
		end
	end
end

return Traffic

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
	serial: number?, -- of another player, in a room
	isTrailer: boolean?, -- behind a player's car: in the way, but nobody of their own
}

type Change = { off: number, length: number, done: number }
type Crossing = { lane: Lane, s: number, isInside: boolean, rank: number }

export type Car = Body & {
	id: number,
	kind: Kinds.Kind,
	driver: Kinds.Driver,
	tint: number,
	state: string, -- Drive, or Loose once it has been hit. Chase: Chase.luau drives it
	isPolice: boolean?, -- one of those
	isTarget: boolean?, -- somebody to be stopped, see client/Events
	harm: number?, -- m/s of blows it has taken, for those
	isBack: boolean?, -- it may drive on
	isUp: boolean?, -- on its wheels, while physics moves it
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
	dodgeV: number, -- m/s, how fast it moves over right now
	dodgeFor: number, -- s it stays over after the reason for it has gone
	around: { body: any, travelled: number, length: number }?,
	crossing: Crossing?,
	granted: any, -- the crossing it has been cleared to enter
	hasStopped: boolean, -- at the stop sign
	isStopping: boolean, -- for this red or amber light
	waited: number, -- s spent standing
	ahead: number, -- m to whatever is in front
	hazard: boolean,
	flash: number, -- s left of flashing the headlights
	-- How it takes the others.
	scared: number, -- s it still brakes from fright
	yields: number, -- s in which it wants out of somebody's way
	cross: number, -- s it has been stuck behind somebody slow, for those who mind
	behind: any, -- who was in front of it when it last looked
	isBraking: boolean,
	pitch: number,
	steer: number, -- radians, for show
	age: number,
	hitAt: number, -- how fast the hardest hit was, m/s
	loose: number, -- s since it was hit
	thinkIn: number,
	-- In a room every car is driven by the device of one player; to the others it is a guest that follows what they hear.
	isGuest: boolean,
	owner: number, -- that player's serial
	seen: number, -- when it was last heard of
	held: number, -- when it last changed hands
	off: number, -- m along the lane between where it is shown and where it should be
	pose: Pose?, -- of a guest that has been hit
}
-- Where a car lies that physics is moving: metres, and the two axes of its frame that say how it is turned.
export type Pose = { x: number, y: number, z: number, ahead: vector, up: vector, vx: number, vy: number, vz: number, at: number }
-- What is told about a car on its lane, and about one that has been hit.
export type News = { id: number, kind: number, tint: number, piece: number, lane: number, next: number, s: number, side: number, v: number, a: number, signal: number, isBraking: boolean, hazard: boolean, flash: boolean, granted: boolean }
export type Wreck = { id: number, kind: number, tint: number, pose: Pose }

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

-- serial: this player's number in a room, so that no two devices give a car the same number.
function Traffic.new(road: Road, seed: number, serial: number?)
	return setmetatable({
		road = road,
		rng = Rng.new(seed, 77 + (serial or 0)),
		cars = {} :: { Car },
		density = 1,
		most = 44,
		near = 260, -- m, closer than this nobody appears in plain sight
		far = 480,
		serial = serial or 0,
		nextId = (serial or 0) * 1048576 + 1,
		others = {} :: { Body }, -- the other players in the room
		byId = {} :: { [number]: Car },
		nodes = {} :: { [number]: any }, -- pieces of the road by their number
		onClaim = nil :: ((id: number, isGone: boolean) -> ())?, -- this device has taken over a car, or taken it away
		splits = false, -- a highway made for driving between the lanes: closer together, and people move over
		onlyWatches = false, -- a passenger: drives no traffic, only sees it
		fillAt = 0, -- of the clock. Whoever comes later hears first what is on the road already.
		clock = 0,
		now = 0,
		spawnIn = 0,
		isFilled = false,
		listed = {} :: { [Lane]: boolean },
		wrecks = {} :: { Car },
		player = nil :: Body?,
		onHonk = nil :: ((car: Car, seconds: number) -> ())?,
		hornAt = -1, -- of the clock, when somebody last listened to the player's horn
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

-- The piece of road under a place, or nil if it is not built here.
local function nodeAt(self: Traffic, x: number, z: number): any
	local best, least = nil, math.huge
	for node in self.road.active do
		local p = node.piece
		local d = math.max(math.sqrt((x - p.middleX) ^ 2 + (z - p.middleZ) ^ 2) - p.path.length / 2, 0)
		if d < least then
			best, least = node, d
		end
	end
	return if least < 14 then best else nil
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
		elseif car.state == "Chase" then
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
	for _, other in self.others do
		local node = nodeAt(self, other.x, other.z)
		if node then
			occupy(self, other, node)
		end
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
	for _, other in self.others do
		check(other)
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
local function inTheWay(p: Body?, car: Car, lane: Lane, s: number): number?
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

local function playerInTheWay(self: Traffic, car: Car, lane: Lane, s: number): number?
	local spot = inTheWay(self.player, car, lane, s)
	for _, other in self.others do
		local at = inTheWay(other, car, lane, s)
		if at and (not spot or at < spot) then
			spot = at
		end
	end
	return spot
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
	local x, _, z, h = Lanes.at(old, car.s)
	-- Right beside where it is, or the car would hop a little ahead or back. In a bend the lanes differ in length.
	local s = car.s / old.length * target.length
	local beside = Lanes.project(target, x, z)
	if math.abs(beside - s) < 4 then
		s = math.clamp(beside, 0, target.length)
	end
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
	elseif car.wish == 0 and car.yields > 0 then
		-- Out of the way, to the outside if that is free.
		for _, side in { 1, -1 } do
			if way ~= -side and isFree(self, car, side) then
				car.wish, car.wishFor, car.yields = side, 0.5, 0
				break
			end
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
					local bias = if car.kind.isBig then 1 elseif car.driver.mood == "Slow" then 0 else 0.22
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
	for _, other in self.others do
		if other ~= body and comes(other) then
			return
		end
	end
	car.around = { body = body, travelled = 0, length = span }
	car.rested = 0
end

-- ---------------------------------------------------------------- One driver's decisions

-- Somebody comes up between the lanes: move over a little, away from them, and stay in lane until they are past.
local SEES, ASIDE = 55, 0.6 -- m
local STAYS = 0.7 -- s
local function makeRoom(self: Traffic, car: Car)
	for i = 0, #self.others do
		local p: Body? = if i == 0 then self.player else self.others[i]
		if not p or p.isTrailer or p.v < 8 then
			continue
		end
		local dx, dz, sin, cos = car.x - p.x, car.z - p.z, math.sin(p.h), math.cos(p.h)
		-- From where it would be if it had not moved over, or it would change its mind as soon as it has.
		local ahead, side = dx * sin + dz * cos, dx * cos - dz * sin - car.dodge
		if ahead > -(car.half + p.half + 3) and ahead < SEES and math.abs(side) > 1.1 and math.abs(side) < 3.4 and math.cos(car.h - p.h) > 0.9 then
			car.dodgeTo = math.sign(side) * ASIDE
			if car.wish == 0 then
				car.rested = math.min(car.rested, 2)
			end
			return
		end
	end
end

local function honk(self: Traffic, car: Car, seconds: number)
	local tell = self.onHonk
	if tell then
		tell(car, seconds)
	end
end

-- Something came too close, and every kind of driver takes that in their own way.
function Traffic.spook(self: Traffic, car: Car)
	if car.isGuest or car.state ~= "Drive" or car.around then
		return
	end
	local mood = car.driver.mood
	if mood == "Nervous" then
		car.scared = 0.9
		honk(self, car, 0.9)
	elseif mood == "Pushy" then
		car.flash = 1.2
		honk(self, car, 0.5)
	elseif self.rng:chance(0.35) then
		car.scared = 0.35
		honk(self, car, 0.35)
	end
end

local HEARS = 45 -- m
-- The player leans on the horn: whoever is in front of them gets out of the way, if they can and care to.
function Traffic.horn(self: Traffic, body: Body)
	if self.clock - self.hornAt < 0.7 then
		return
	end
	self.hornAt = self.clock
	local sin, cos = math.sin(body.h), math.cos(body.h)
	local first: Car?, least = nil, HEARS
	for _, car in self.cars do
		if car.isGuest or car.state ~= "Drive" or math.abs(car.y - body.y) > 3 then
			continue
		end
		local dx, dz = car.x - body.x, car.z - body.z
		local ahead, side = dx * sin + dz * cos, math.abs(dx * cos - dz * sin)
		if ahead > 0 and ahead < least and side < 2 and math.cos(car.h - body.h) > 0.8 then
			first, least = car, ahead
		end
	end
	local car = first
	if not car then
		return
	end
	local mood = car.driver.mood
	if mood == "Pushy" and self.rng:chance(0.45) then
		-- Does not like being told. A touch of the brakes, for the lamps.
		car.scared = if least > 10 then 0.3 else 0
		honk(self, car, 0.4)
	elseif mood ~= "Slow" or self.rng:chance(0.5) then
		car.yields = 7
	end
end

-- Whoever passes a wreck has a look, and the next one behind them has to brake.
local LOOKS = 42 -- m
local function gawks(self: Traffic, car: Car): boolean
	for _, wreck in self.wrecks do
		local dx, dz = wreck.x - car.x, wreck.z - car.z
		if dx * dx + dz * dz < LOOKS * LOOKS and math.abs(wreck.y - car.y) < 3 then
			local ahead = dx * math.sin(car.h) + dz * math.cos(car.h)
			if ahead > -2 and wreck.loose > 1 then
				return true
			end
		end
	end
	return false
end

-- What the others do to how fast it wants to go, and the push that fright calls for.
local function feel(self: Traffic, car: Car, body: any, gap: number, theirs: number, wanted: number, dt: number): (number, number)
	local mood = car.driver.mood
	car.scared, car.yields = math.max(0, car.scared - dt), math.max(0, car.yields - dt)
	if #self.wrecks > 0 and car.v > 6 and gawks(self, car) then
		wanted *= if mood == "Nervous" then 0.5 elseif mood == "Pushy" then 0.8 else 0.65
	end
	local isNew = body ~= car.behind
	car.behind = body
	if isNew and body and body.isPlayer and car.v > 9 and gap > 0 and gap < car.v * 0.42 and theirs > 4 then
		self:spook(car) -- cut in right in front of it
	end
	-- Stuck behind somebody slow.
	if mood == "Pushy" and body and theirs > 3 and gap < 9 + car.v * 0.7 and theirs < wanted * 0.85 then
		car.cross += dt
		if car.cross > 2.5 then
			car.cross = -3 - self.rng:next() * 3
			car.flash = 0.9
			if body.isPlayer and self.rng:chance(0.4) then
				honk(self, car, 0.3)
			elseif body.driver and not body.isGuest then
				body.yields = 6
			end
		end
	elseif car.cross > 0 then
		car.cross = 0
	end
	if car.yields > 0 then
		wanted *= if car.lane.inner or car.lane.outer then 1.1 else 0.72
	end
	return wanted, if car.scared > 0 and car.v > 3 then (if mood == "Nervous" then -4.5 else -2.4) else math.huge
end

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
	local fright
	wanted, fright = feel(self, car, body, gap, theirs, wanted, dt)
	local isObstacle = body and (body.state == "Loose" or body.hazard or (body.isPlayer and body.v < 0.5))
	if car.around then
		-- Slowly until it is clear of it on the side, also those in a hurry.
		wanted = math.min(wanted, if math.abs(car.dodge) < 2.3 then 3 else 9)
	end
	local now = pedal(car, wanted, gap, theirs)
	if isObstacle and theirs < 1 and not car.around then
		-- Leaves room to steer out past it.
		now = math.min(now, if gap > 10 then stopAt(car, gap - 9.5) else pedal(car, wanted, gap - 6, theirs))
	end
	now = math.min(now, fright)

	if body and body.around and math.cos(body.h - car.h) < 0 then
		-- Someone on their way past an obstacle needs space to get back.
		now = math.min(now, stopAt(car, math.max(gap - 16, 0)))
	end

	-- Head on: brake, flash and lean away.
	local over = car.dodgeTo
	car.dodgeTo = 0
	car.dodgeFor -= dt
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
	elseif self.splits and not car.change and car.dodgeTo == 0 then
		makeRoom(self, car)
	end
	if car.yields > 0 and car.dodgeTo == 0 and not car.change and not car.lane.isCross and not (car.lane.inner or car.lane.outer) then
		car.dodgeTo = hand * 0.8 -- no other lane: to the edge, and a little slower
	end
	if car.dodgeTo ~= 0 then
		car.dodgeFor = STAYS
	elseif car.dodgeFor > 0 and math.abs(over) < 1 and not car.change then
		car.dodgeTo = over -- not back at once, whoever it was may still be there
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
	-- The nose points to where it goes, also when it only moves over a little.
	local lean = math.clamp(car.dodgeV / math.max(car.v, 3), -0.25, 0.25)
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
		local side = sideAt(car, ds) + lean * ds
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

-- The front wheels follow from how the nose turns. old: the way it pointed before.
local function steer(car: Car, old: number, step: number, dt: number)
	local turn = (car.h - old + math.pi) % (2 * math.pi) - math.pi
	if step > 0.004 then
		local angle = math.clamp(math.atan(turn / step * (car.kind.front - car.kind.rear)), -0.6, 0.6)
		car.steer += (angle - car.steer) * math.min(1, dt * 8)
	end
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
	-- Over to the side like somebody who steers: gently off, gently there, and only as fast as it rolls. In a hurry when
	-- somebody comes the other way.
	local haste = if car.flash > 0 then 5 else 3.2
	local most = math.min(car.v * (if car.around then 0.45 else 0.3), 3)
	car.dodgeV = math.clamp(car.dodgeV + ((car.dodgeTo - car.dodge) * haste - 2 * car.dodgeV) * haste * dt, -most, most)
	car.dodge += car.dodgeV * dt
	if math.abs(car.dodgeTo - car.dodge) < 0.004 and math.abs(car.dodgeV) < 0.02 then
		car.dodge, car.dodgeV = car.dodgeTo, 0
	end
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
	steer(car, place(self, car), step, dt)
end

-- ---------------------------------------------------------------- Coming and going

local function make(self: Traffic, lane: Lane, s: number, v: number, kind: Kinds.Kind?): Car
	local k = kind or Kinds.pick(self.rng, if lane.profile == "Ramp" then "Rural" else lane.profile)
	local car: Car = {
		id = self.nextId, kind = k, driver = Kinds.driver(self.rng, k), tint = self.rng:int(0, 255),
		state = "Drive", lane = lane, s = s, v = v, a = 0, aim = 0, back = nil, route = { lane }, reach = 0, ending = "Open", turns = {},
		change = nil, wish = 0, wishFor = 0, isForced = false, rested = self.rng:next() * 4, dodge = 0, dodgeTo = 0, dodgeV = 0, dodgeFor = 0, around = nil,
		crossing = nil, granted = nil, hasStopped = false, isStopping = false, waited = 0, ahead = math.huge, hazard = false, flash = 0, isBraking = false,
		scared = 0, yields = 0, cross = 0, behind = nil,
		pitch = 0, steer = 0, age = 0, hitAt = 0, loose = 0, thinkIn = self.rng:next() * THINK,
		x = 0, y = 0, z = 0, h = 0, vx = 0, vz = 0, half = k.length / 2, width = k.width, signal = 0,
		isGuest = false, owner = self.serial, seen = 0, held = self.clock, off = 0, pose = nil,
	}
	return car
end

function Traffic.add(self: Traffic, lane: Lane, s: number, v: number, kind: Kinds.Kind?): Car
	local car = make(self, lane, s, v, kind)
	self.nextId += 1
	plan(self, car)
	place(self, car)
	table.insert(self.cars, car)
	self.byId[car.id] = car
	return car
end

local function drop(self: Traffic, i: number)
	local car = table.remove(self.cars, i) :: Car
	car.state = "Gone"
	self.byId[car.id] = nil
	if self.onRemove then
		self.onRemove(car)
	end
end

function Traffic.clear(self: Traffic)
	for _, car in self.cars do
		car.state = "Gone"
		if self.onRemove then
			self.onRemove(car)
		end
	end
	table.clear(self.cars)
	table.clear(self.byId)
	self.isFilled = false
end

export type Eye = { x: number, z: number, dx: number, dz: number } -- where the camera is and which way it looks

local function isHidden(eye: Eye, x: number, z: number, room: number): boolean
	local dx, dz = x - eye.x, z - eye.z
	local d = math.sqrt(dx * dx + dz * dz)
	return d > room and (dx * eye.dx + dz * eye.dz) / d < 0.35
end

-- What another player is taken to see: the way they are going.
local function eyeOf(other: Body): Eye
	return { x = other.x, z = other.z, dx = math.sin(other.h), dz = math.cos(other.h) }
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
	-- Nor right in front of someone else, and each player only looks after their own surroundings.
	for _, other in self.others do
		if other.isTrailer then
			continue
		end
		local away = math.sqrt((x - other.x) ^ 2 + (z - other.z) ^ 2)
		if away < (if isFirst then 60 else 100) or away < d - 60 then
			return false
		end
		if away < (if isFirst then 130 else self.near) and not isHidden(eyeOf(other), x, z, 60) then
			return false
		end
	end
	local speed = lane.limits[1] * 0.95
	local least = 9 + speed * (if self.splits then 0.45 else 0.9)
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
				if math.cos(o.h - lane.hs[1]) > 0.5 and side < 5.5 and math.sqrt(dx * dx + dz * dz) < (if self.splits and side > 2.6 then 9 else least + o.half) then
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
		self.byId[car.id] = nil
		return false
	end
	return true
end

local function populate(self: Traffic, eye: Eye)
	local road = self.road
	-- Leave: off the end of the road, far away, or wrecked and out of sight.
	table.clear(self.nodes)
	for node in road.active do
		self.nodes[node.piece.id] = node
	end
	for i = #self.cars, 1, -1 do
		local car = self.cars[i]
		if car.isPolice or (car.isTarget and car.state ~= "Gone") then
			continue -- they come and go with the chase, or the event
		end
		local d = math.sqrt((car.x - eye.x) ^ 2 + (car.z - eye.z) ^ 2)
		-- It pools around everyone: a car stays for as long as it is near anybody, and goes when nobody would see it.
		local nearest, isWatched, owner = math.huge, false, nil :: Body?
		for _, other in self.others do
			if other.isTrailer then
				continue
			end
			local away = math.sqrt((car.x - other.x) ^ 2 + (car.z - other.z) ^ 2)
			nearest = math.min(nearest, away)
			isWatched = isWatched or not (away > 220 or isHidden(eyeOf(other), car.x, car.z, 60))
			if other.serial == car.owner then
				owner = other
			end
		end
		if car.isGuest then
			local silence = self.clock - car.seen
			if car.state == "Gone" or not road.active[car.lane.node] or (silence > 1.5 and (self.onlyWatches or car.state == "Loose" or d > nearest or d > self.far)) then
				drop(self, i)
			elseif not self.onlyWatches and car.state == "Drive" and d < nearest and d < self.far and self.clock - car.held > 1.5 then
				-- Whoever is clearly nearest looks after it, and so does whoever is left when its owner has gone.
				local away = if owner then math.sqrt((car.x - owner.x) ^ 2 + (car.z - owner.z) ^ 2) else math.huge
				if away > d + 25 or silence > 1 then
					self:claim(car)
				end
			end
			continue
		end
		local isDone = car.state == "Gone" or not road.active[car.lane.node] or math.min(d, nearest) > self.far + 60
			or ((car.state == "Loose" or car.hazard) and (d > 220 or isHidden(eye, car.x, car.z, 45)) and car.age > 3 and not isWatched)
			or (car.waited > 40 and isHidden(eye, car.x, car.z, 60) and not isWatched)
		if isDone then
			drop(self, i)
		end
	end
	if self.density <= 0 or self.onlyWatches then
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
			if self.splits then
				-- Most of them on this side of the barrier, where they can be met.
				local _, _, _, h = Lanes.at(lane, 0)
				weight *= if math.cos(h - node.piece.frame.heading) < 0 then 0.2 else 1.85
			end
			table.insert(lanes, lane)
			table.insert(weights, weight)
			total += weight
		end
	end
	if #lanes == 0 then
		return
	end
	local wanted = math.min(math.floor(total / 1000 * self.density + 0.5), self.most)
	if self.clock < self.fillAt then
		return
	end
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
		if car == body then
			continue
		elseif car.state ~= "Drive" and car.state ~= "Chase" and not (car.isGuest and car.state == "Loose" and self.clock - car.held > 0.8) then
			continue -- physics has it already, here or where somebody has only just hit it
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
function Traffic.loosen(self: Traffic, car: Car, speed: number)
	if car.isGuest then
		self:claim(car) -- whoever hits it, has it
	end
	car.pose = nil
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

-- Whether there is room to pull out beside where a body drives. side: -1 left, 1 right. Returns 2 for a free lane that goes the
-- same way, 1 for an oncoming one with nobody in sight, 0 for neither.
function Traffic.beside(self: Traffic, body: Body, side: number): number
	local node = self.road.current
	if not node then
		return 0
	end
	local sin, cos = math.sin(body.h), math.cos(body.h)
	local x, z = body.x + cos * side * 3.6, body.z - sin * side * 3.6
	local found, least = 0, 2.1
	for _, lane in lanesOf(self, node) do
		if lane.isCross then
			continue
		end
		local s, off = Lanes.project(lane, x, z)
		if s >= 0 and s <= lane.length and math.abs(off) < least then
			local _, _, _, h = Lanes.at(lane, s)
			least = math.abs(off)
			found = if math.cos(h - body.h) > 0.6 then 2 elseif math.cos(h - body.h) < -0.6 then 1 else 0
		end
	end
	if found == 0 then
		return 0
	end
	-- Somebody there already, or about to be.
	for _, car in self.cars do
		local dx, dz = car.x - x, car.z - z
		local ahead, off = dx * sin + dz * cos, math.abs(dx * cos - dz * sin)
		if off < 1.9 and ahead > -(12 + car.half) and ahead < (if found == 2 then 32 else 170) + car.half then
			return 0
		end
	end
	return found
end

-- Makes room, for a player who is put back on the road.
function Traffic.clearAround(self: Traffic, x: number, z: number, radius: number)
	for i = #self.cars, 1, -1 do
		local car = self.cars[i]
		if (car.x - x) ^ 2 + (car.z - z) ^ 2 < (radius + car.half) ^ 2 then
			if self.onClaim then
				self.onClaim(car.id, true) -- so that it is gone for everyone
			end
			drop(self, i)
		end
	end
end

-- Somebody who will not be stopped by one knock: back into the nearest lane that goes about their way, as fast as they are.
local function backInLane(self: Traffic, car: Car): boolean
	if car.loose < 0.6 or not car.isUp then
		return false
	end
	local best: Lane?, bestS, bestSide, least = nil, 0, 0, 7
	for node in self.road.active do
		if node.piece.kind == "Cross" then
			continue
		end
		for _, lane in lanesOf(self, node) do
			local s, side = Lanes.project(lane, car.x, car.z)
			if lane.isCross or lane.toLane == 0 or lane.closes or s < 1 or s > lane.length - 2 or s < lane.opens or math.abs(side) >= least then
				continue
			end
			local _, _, _, h = Lanes.at(lane, s)
			if math.cos(h - car.h) > 0.55 then
				best, bestS, bestSide, least = lane, s, side, math.abs(side)
			end
		end
	end
	if not best then
		return false
	end
	local v = math.clamp(car.vx * math.sin(car.h) + car.vz * math.cos(car.h), 0, 60)
	car.state, car.lane, car.s, car.v, car.a, car.aim = "Drive", best, bestS, v, 0, 0
	car.back, car.turns, car.route = nil, {}, { best }
	car.change = { off = bestSide, length = math.max(16, v * 1.6), done = 0 }
	car.dodge, car.dodgeTo, car.hazard, car.hitAt, car.loose, car.waited, car.wish = 0, 0, false, 0, 0, 0, 0
	car.dodgeV, car.dodgeFor = 0, 0
	plan(self, car)
	return true
end

-- Puts somebody on the road ahead who is to be caught, in a lane that goes the same way. Whoever is in that spot makes way.
-- hurry: share of the speed limit. Nil if there is no such place just now.
function Traffic.addTarget(self: Traffic, body: Body, kind: Kinds.Kind, near: number, far: number, hurry: number): Car?
	local sin, cos = math.sin(body.h), math.cos(body.h)
	local spot: Lane?, at, least = nil, 0, math.huge
	for node in self.road.active do
		if node.piece.kind == "Cross" then
			continue
		end
		for _, lane in lanesOf(self, node) do
			if lane.isCross or lane.closes or lane.opens > 0 or lane.toLane == 0 or lane.length < 30 then
				continue
			end
			for s = 10, lane.length - 12, 12 do
				local x, _, z, h = Lanes.at(lane, s)
				local dx, dz = x - body.x, z - body.z
				local d = math.sqrt(dx * dx + dz * dz)
				local ahead = dx * sin + dz * cos
				if d > near and d < far and d < least and ahead / d > 0.8 and math.cos(h - body.h) > 0.6 then
					spot, at, least = lane, s, d
				end
			end
		end
	end
	if not spot then
		return nil
	end
	local x, _, z = Lanes.at(spot, at)
	for i = #self.cars, 1, -1 do
		local car = self.cars[i]
		if not car.isPolice and (car.x - x) ^ 2 + (car.z - z) ^ 2 < (car.half + kind.length / 2 + 10) ^ 2 then
			drop(self, i)
		end
	end
	local car = self:add(spot, at, math.clamp(body.v * 0.8, 8, kind.top / 3.6), kind)
	car.isTarget, car.harm = true, 0
	car.driver.hurry, car.driver.nerve, car.driver.keen, car.driver.headway = hurry, 1, 0.05, 0.8
	return car
end

-- After a light touch the driver carries on, if the car still stands in a lane and faces along it.
function Traffic.recover(self: Traffic, car: Car): boolean
	if car.isPolice then
		if car.isBack then
			car.isBack, car.state, car.hazard, car.hitAt, car.loose = false, "Chase", false, 0, 0
			return true
		end
		return false
	end
	if car.isTarget then
		return backInLane(self, car)
	end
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
			car.dodgeV, car.dodgeFor = 0, 0
			plan(self, car)
			return true
		end
	end
	return false
end

-- ---------------------------------------------------------------- Shared with the others in a room

local function indexOfKind(car: Car): number
	return table.find(Kinds.list, car.kind) :: number
end

local function take(self: Traffic, car: Car)
	car.isGuest, car.owner, car.held, car.off = false, self.serial, self.clock, 0
	if car.state == "Drive" then
		-- Carries on from where it is shown.
		car.turns, car.rested, car.wish = {}, 0, 0
		if math.abs(car.dodge) > 0.15 then
			car.change = { off = car.dodge, length = math.max(car.v * 2, 14), done = 0 }
		end
		car.dodge, car.dodgeTo, car.dodgeV, car.dodgeFor = 0, 0, 0, 0
		plan(self, car)
	end
end

-- Takes over a car that somebody else was driving, and lets them know.
function Traffic.claim(self: Traffic, car: Car)
	if car.isGuest then
		take(self, car)
		if self.onClaim then
			self.onClaim(car.id, false)
		end
	end
end

-- Somebody has taken over a car, or with 0 taken it away. Everyone hears of this in the same order, so that everyone
-- agrees who has it.
function Traffic.give(self: Traffic, id: number, serial: number)
	local car = self.byId[id]
	if not car then
		return
	end
	if serial == 0 then
		drop(self, table.find(self.cars, car) :: number)
		return
	end
	car.held = self.clock
	if serial == self.serial then
		if car.isGuest then
			take(self, car)
		end
		return
	end
	if not car.isGuest then
		car.isGuest, car.seen, car.off = true, self.clock, 0
		car.dodge = sideAt(car, 0)
		car.dodgeTo, car.change, car.around = car.dodge, nil, nil
		if car.state == "Loose" then
			car.pose = nil
		end
	end
	car.owner = serial
end

function Traffic.indexOf(_: Traffic, car: Car): number
	return indexOfKind(car)
end

-- Everything this device drives, for the others. wrecks: those that physics is moving, whose pose the view fills in.
function Traffic.news(self: Traffic): ({ News }, { Car })
	local list: { News }, wrecks: { Car } = {}, {}
	for _, car in self.cars do
		if car.isGuest then
			continue
		elseif car.state == "Loose" then
			table.insert(wrecks, car)
		elseif car.state == "Drive" then
			local after = car.route[2]
			table.insert(list, {
				id = car.id, kind = indexOfKind(car), tint = car.tint, piece = car.lane.node.piece.id, lane = car.lane.id, next = if after then after.id else 0,
				s = car.s, side = sideAt(car, 0), v = car.v, a = car.a, signal = car.signal, isBraking = car.isBraking, hazard = car.hazard, flash = car.flash > 0, granted = car.granted ~= nil,
			})
		end
	end
	return list, wrecks
end

local function guest(self: Traffic, id: number, kind: number, tint: number, owner: number, lane: Lane, s: number, v: number): Car
	local car = make(self, lane, s, v, Kinds.list[kind])
	car.id, car.tint, car.isGuest, car.owner = id, tint, true, owner
	car.held = -10
	table.insert(self.cars, car)
	self.byId[id] = car
	return car
end

-- News of somebody else's car. late: s since it was true.
function Traffic.hear(self: Traffic, news: News, owner: number, late: number)
	local car: Car? = self.byId[news.id]
	if car and not car.isGuest then
		return -- it has been taken over; they will hear of that
	end
	if car and car.owner ~= owner and self.clock - car.held < 1.5 then
		return -- sent before they had heard that it changed hands
	end
	local node = self.nodes[news.piece]
	local lane = if node then lanesOf(self, node)[news.lane] else nil
	if not lane or not Kinds.list[news.kind] then
		return -- somewhere this device has no road
	end
	late = math.clamp(late, 0, 0.6)
	local s = news.s + math.max(news.v * late + news.a * late * late / 2, 0)
	if not car then
		-- Two devices may have thought of the same spot. The one with the lower number keeps it.
		for i = #self.cars, 1, -1 do
			local o = self.cars[i]
			if not o.isGuest and o.lane == lane and o.age < 3 and math.abs(o.s - s) < o.half + 5 and self.serial > owner then
				drop(self, i)
			end
		end
		car = guest(self, news.id, news.kind, news.tint, owner, lane, s, news.v)
		car.dodge = news.side
	elseif car.state ~= "Drive" then
		-- Back on its wheels.
		car.state, car.pose, car.lane, car.s, car.dodge, car.off = "Drive", nil, lane, s, news.side, 0
	elseif car.lane ~= lane then
		if car.lane.node == lane.node then
			-- Another lane beside the old one: shown where it was, and over it comes.
			local along, side = Lanes.project(lane, car.x, car.z)
			car.lane, car.dodge = lane, math.clamp(side, -5, 5)
			car.s = math.clamp(along, 0, lane.length)
			car.off = s - car.s
		elseif car.route[2] == lane then
			-- They have crossed into the next piece already.
			car.back = car.lane
			car.s -= car.lane.length
			car.lane = lane
			car.off = s - car.s
		elseif car.back == lane then
			-- They have not yet.
			car.s += lane.length
			car.lane = lane
			car.off = s - car.s
		else
			car.lane, car.s, car.off, car.back = lane, s, 0, nil
			car.dodge = news.side
		end
	else
		car.off = s - car.s
	end
	local it = car :: Car
	if math.abs(it.off) > 12 then
		it.s += it.off
		it.off = 0
	end
	table.clear(it.route)
	it.route[1] = lane
	local after = Lanes.beyond(node, lane.toPort)
	it.route[2] = if after and news.next > 0 then lanesOf(self, after)[news.next] else nil
	it.v, it.a, it.dodgeTo = news.v, news.a, news.side
	it.signal, it.isBraking, it.hazard, it.flash = news.signal, news.isBraking, news.hazard, if news.flash then 0.5 else 0
	it.owner, it.seen = owner, self.clock
	it.ahead = math.huge
	-- For those who wait at the same crossing.
	it.crossing, it.granted = nil, nil
	local base = -it.s
	for _, l in it.route do
		if l.isCross then
			local inside = -base + it.half > LINE + 1
			it.crossing = { lane = l, s = -base, isInside = inside, rank = rank(self, l, inside) }
			it.granted = if news.granted then l.node else nil
			break
		end
		base += l.length
	end
end

-- News of somebody else's wreck.
function Traffic.hearWreck(self: Traffic, news: Wreck, owner: number)
	local car: Car? = self.byId[news.id]
	if (car and not car.isGuest) or not Kinds.list[news.kind] then
		return
	end
	if car and car.owner ~= owner and self.clock - car.held < 1.5 then
		return -- sent before they had heard that it changed hands
	end
	local pose = news.pose
	if not car then
		local node = nodeAt(self, pose.x, pose.z)
		if not node then
			return
		end
		car = guest(self, news.id, news.kind, news.tint, owner, lanesOf(self, node)[1], 1, 0)
	end
	local it = car :: Car
	it.state, it.owner, it.seen, it.pose = "Loose", owner, self.clock, pose
	pose.at = self.clock
	it.hazard, it.isBraking, it.crossing, it.granted = true, true, nil, nil
	it.x, it.y, it.z, it.h, it.vx, it.vz = pose.x, pose.y, pose.z, math.atan2(pose.ahead.x, pose.ahead.z), pose.vx, pose.vz
	it.v = pose.vx * math.sin(it.h) + pose.vz * math.cos(it.h)
	local node = nodeAt(self, pose.x, pose.z)
	if node and node ~= it.lane.node then
		it.lane = lanesOf(self, node)[1]
	end
end

-- Between two pieces of news a guest rolls on as it was.
local function glide(car: Car, dt: number)
	car.v = math.max(car.v + car.a * dt, 0)
	local pull = car.off * (1 - math.exp(-5 * dt))
	-- Never backwards, unless it is far out.
	local step = car.v * dt + pull
	if step < 0 and car.off > -4 then
		step = 0
	end
	car.off -= step - car.v * dt
	car.s += step
	local was = car.dodge
	car.dodge += (car.dodgeTo - car.dodge) * (1 - math.exp(-4 * dt))
	local pace = if dt > 0 then math.clamp((car.dodge - was) / dt, -3, 3) else 0
	car.dodgeV += (pace - car.dodgeV) * (1 - math.exp(-6 * dt))
	car.flash = math.max(0, car.flash - dt)
	local crossing = car.crossing
	if crossing then
		crossing.s += step
		crossing.isInside = crossing.s + car.half > LINE + 1
	end
	while car.s > car.lane.length do
		local after = car.route[2]
		if not after then
			car.s = car.lane.length
			break
		end
		car.s -= car.lane.length
		car.back, car.lane = car.lane, after
		table.remove(car.route, 1)
	end
	return step
end

-- ---------------------------------------------------------------- Every frame

-- now: the clock the traffic lights run by.
-- ---------------------------------------------------------------- For the police

-- Which piece of road a car is on that follows no lane. Returns whether there is one.
function Traffic.anchor(self: Traffic, car: Car): boolean
	local node = nodeAt(self, car.x, car.z)
	local lane = if node then lanesOf(self, node)[1] else nil
	if lane then
		car.lane = lane
	end
	return lane ~= nil
end

function Traffic.addPolice(self: Traffic, x: number, z: number, h: number, v: number): Car?
	local node = nodeAt(self, x, z)
	local lane = if node then lanesOf(self, node)[1] else nil
	if not lane then
		return nil
	end
	local car = make(self, lane, 1, v, Kinds.police)
	self.nextId += 1
	car.state, car.isPolice, car.harm = "Chase", true, 0
	car.x, car.z, car.h, car.vx, car.vz = x, z, h, math.sin(h) * v, math.cos(h) * v
	table.insert(self.cars, car)
	self.byId[car.id] = car
	return car
end

function Traffic.remove(self: Traffic, car: Car)
	local at = table.find(self.cars, car)
	if at then
		drop(self, at)
	end
end

-- A place across the road ahead of somebody, between near and far: one spot for every lane that goes their way. Nil if
-- there is none that is straight ahead and free.
function Traffic.across(self: Traffic, body: Body, near: number, far: number): { { x: number, z: number, h: number } }?
	local ahead, side = math.sin(body.h), math.cos(body.h)
	for node in self.road.active do
		if node.piece.kind == "Cross" or node == self.road.current then
			continue
		end
		local spots = {}
		for _, lane in lanesOf(self, node) do
			local x, _, z, h = Lanes.at(lane, lane.length / 2)
			local dx, dz = x - body.x, z - body.z
			local d = math.sqrt(dx * dx + dz * dz)
			if lane.isCross or lane.closes or lane.opens > 0 or d < near or d > far or (dx * ahead + dz * side) / d < 0.8 or math.cos(h - body.h) < 0.5 then
				continue
			end
			for _, car in self.cars do
				if (car.x - x) ^ 2 + (car.z - z) ^ 2 < (car.half + 9) ^ 2 then
					return nil
				end
			end
			table.insert(spots, { x = x, z = z, h = h })
		end
		if #spots > 0 then
			return spots
		end
	end
	return nil
end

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
		if car.isGuest or car.state == "Chase" then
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
		if car.state == "Drive" and car.isGuest then
			local step = glide(car, dt)
			steer(car, place(self, car), step, dt)
		elseif car.state == "Drive" then
			move(self, car, dt)
		end
	end
end

return Traffic

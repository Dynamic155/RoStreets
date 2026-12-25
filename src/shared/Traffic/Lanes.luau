--!strict
--!native
-- The lines traffic drives along. Each piece of road gets one-way lanes from one of its ends to another.
-- An end is called a port: 0 is where the road comes in, 1 and up are the piece's exits.
-- Lanes are numbered from the middle of the road outwards.
local Profiles = require("../Road/Profiles")
local Route = require("../Road/Route")
local Shapes = require("../Road/Shapes")

export type Lane = {
	id: number,
	fromPort: number,
	fromLane: number,
	toPort: number,
	toLane: number, -- 0 when the lane ends inside the piece
	index: number, -- its number where it is widest
	turn: string, -- Straight, Near (hugs the kerb) or Across (cuts through oncoming traffic)
	closes: number?, -- m along, where a lane that ends has become too narrow
	opens: number, -- m along, where a lane that begins is wide enough
	isCross: boolean,
	profile: string,
	length: number,
	count: number,
	along: { number },
	xs: { number },
	ys: { number },
	zs: { number },
	hs: { number }, -- headings
	limits: { number }, -- m/s, posted
	bends: { number }, -- 1 / radius
	inner: number?, -- ids of the lanes beside it that go the same way
	outer: number?,
	hold: number, -- m along, where a car turning across waits for oncoming traffic
	conflicts: { [number]: Conflict }, -- by the id of the other lane
	cars: { any }, -- who is on it, sorted by s
	node: any,
}
-- The stretch of this lane, and of the other, where two cars would touch.
export type Conflict = { from: number, to: number, otherFrom: number, otherTo: number }

-- A piece of road with its neighbours. client/World keeps these.
export type Node = {
	piece: Route.Piece,
	parent: any,
	entry: number,
	children: { [number]: any },
	lanes: { Lane }?,
}

local Lanes = {}

local STEP = 2 -- m between points
local TOUCH = 2.6 -- m between two lines where cars would touch
local ARM = { [0] = 2, 0, 3, 1 } -- port to the arm its traffic light is numbered by
Lanes.arm = ARM

local function new(fromPort: number, fromLane: number, toPort: number, toLane: number, index: number, turn: string, profile: string): Lane
	return {
		id = 0, fromPort = fromPort, fromLane = fromLane, toPort = toPort, toLane = toLane, index = index, turn = turn,
		closes = nil, opens = 0, isCross = false, profile = profile, length = 0, count = 0,
		along = {}, xs = {}, ys = {}, zs = {}, hs = {}, limits = {}, bends = {}, hold = math.huge, conflicts = {}, cars = {}, node = nil,
	}
end

local function add(lane: Lane, x: number, y: number, z: number, h: number, limit: number)
	local n = lane.count
	if n > 0 then
		local step = math.sqrt((x - lane.xs[n]) ^ 2 + (z - lane.zs[n]) ^ 2)
		if step < 0.05 then
			return
		end
		lane.length += step
		lane.bends[n + 1] = math.abs(h - lane.hs[n]) / step
	else
		lane.bends[1] = 0
	end
	n += 1
	lane.count = n
	lane.along[n], lane.xs[n], lane.ys[n], lane.zs[n], lane.hs[n], lane.limits[n] = lane.length, x, y, z, h, limit / 3.6
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function along(piece: Route.Piece, hand: number, out: { Lane })
	local path = piece.path
	local a, b = Profiles.list[piece.profile], Profiles.list[piece.toProfile]
	local isRamp = piece.profile == "Ramp"
	local steps = if path.straight and path.rise == 0 and a == b then 10 else math.ceil(path.length / STEP)
	local countA, countB = math.max(1, a.lanes), math.max(1, b.lanes)
	local most = math.max(countA, countB)
	for _, way in { 1, -1 } do
		-- A slip road is one-way. Where it widens into a road, the oncoming side starts from nothing.
		if isRamp and way < 0 and piece.kind ~= "Change" then
			continue
		end
		local first = #out
		for i = 1, most do
			local fromCount, toCount = countA, countB
			if way < 0 then
				fromCount, toCount = countB, countA
			end
			local lane = new(
				if way > 0 then 0 else 1, math.min(i, fromCount),
				if way > 0 then 1 else 0, if i <= toCount and not (isRamp and way < 0) then i else 0,
				i, "Straight", if way > 0 then piece.toProfile else piece.profile
			)
			for n = 0, steps do
				local t = if way > 0 then n / steps else 1 - n / steps
				local s = t * path.length
				local p = if a == b then a else Profiles.blend(a, b, t)
				local count = math.max(p.lanes, if isRamp then 0.5 else 1)
				local spot = math.min(i, count) - 0.5
				local d = hand * way * (p.median / 2 + spot * p.laneWidth)
				if isRamp and a == b then
					d = 0
				end
				local x, y, z, h = Shapes.at(path, s, d)
				add(lane, x, y, z, if way > 0 then h else h + math.pi, p.speed)
				-- How far the lane is from the next one in tells whether it is usable yet.
				local room = if i > 1 then (spot - (math.min(i - 1, count) - 0.5)) * p.laneWidth else 9
				if room < 2.7 then
					if i > toCount and not lane.closes then
						lane.closes = lane.length
					elseif i <= toCount then
						lane.opens = lane.length
					end
				end
			end
			if isRamp and way < 0 then
				lane.closes = lane.length - 12
			end
			table.insert(out, lane)
			lane.id = #out
			if i > 1 then
				lane.inner = lane.id - 1
				out[lane.id - 1].outer = lane.id
			end
		end
		assert(#out == first + most)
	end
end

local function exit(piece: Route.Piece, hand: number, out: { Lane })
	local profile, ramp = Profiles.list.Highway, Profiles.list.Ramp
	local i = profile.lanes
	local lane = new(0, i, 2, 1, i, "Near", "Ramp")
	local d = hand * (profile.median / 2 + (i - 0.5) * profile.laneWidth)
	local side = piece.side :: Shapes.Path
	local sideX = (piece :: any).sideX
	add(lane, d, 0, 0, 0, profile.speed)
	add(lane, d, 0, 12, 0, profile.speed)
	local n = math.ceil(side.length / STEP)
	for k = 1, n do
		local s = k / n * side.length
		local x, _, z, h = Shapes.at(side, s, 0)
		-- Eases from the middle of the lane to the middle of the slip road.
		local shift = (d - sideX) * (1 - smooth(s / 35))
		add(lane, x + sideX + shift, 0, z + Route.EXIT_START, h, profile.speed + (ramp.speed - profile.speed) * smooth(s / 70))
	end
	table.insert(out, lane)
	lane.id = #out
end

local OPPOSITE = { [0] = 1, 0, 3, 2 }
local OUT = { [0] = 1, [90] = 3, [-90] = 2, [180] = 0 } -- heading of a way out to its port

local function cross(piece: Route.Piece, hand: number, out: { Lane })
	local profile = Profiles.list[piece.profile]
	local half = piece.half
	local kerb = Profiles.asphalt(profile) + piece.corner -- where the kerb's curve is centred
	for _, turned in { 0, 180, 90, -90 } do
		local from = OUT[if turned == 90 then -90 elseif turned == -90 then 90 elseif turned == 0 then 180 else 0]
		local c, s = math.cos(math.rad(turned)), math.sin(math.rad(turned))
		local function movement(turn: string, i: number)
			local d = (i - 0.5) * profile.laneWidth
			local side = if turn == "Near" then hand elseif turn == "Across" then -hand else 0
			local degrees = (turned + side * 90 + 180) % 360 - 180
			local to = OUT[if degrees == -180 then 180 else degrees]
			local lane = new(from, i, to, i, i, turn, piece.profile)
			lane.isCross = true
			local function put(x: number, z: number, h: number)
				add(lane, x * c + z * s, 0, -x * s + z * c + half, h + math.rad(turned), profile.speed)
			end
			local x = hand * d
			if side == 0 then
				local n = math.ceil(half)
				for k = 0, n do
					put(x, -half + 2 * half * k / n, 0)
				end
			else
				-- A quarter circle between two straights. Near turns run alongside the kerb.
				local r = if turn == "Near" then kerb - d else half * 0.58
				local cz = if turn == "Near" then -d - r else d - r
				local cx = x + side * r
				local n = math.max(1, math.ceil(cz + half))
				for k = 0, n - 1 do
					put(x, -half + (cz + half) * k / n, 0)
				end
				for k = 0, 14 do
					local t = k / 14 * math.pi / 2
					put(cx - side * r * math.cos(t), cz + r * math.sin(t), side * t)
				end
				local rest = half - math.abs(cx)
				n = math.max(1, math.ceil(rest))
				for k = 1, n do
					put(cx + side * rest * k / n, cz + r, side * math.pi / 2)
				end
			end
			table.insert(out, lane)
			lane.id = #out
		end
		for i = 1, profile.lanes do
			movement("Straight", i)
		end
		movement("Near", profile.lanes)
		movement("Across", 1)
	end

	-- Where any two of them meet. Lanes that start together are left to the usual keeping of distance.
	for _, a in out do
		for _, b in out do
			if a.fromPort == b.fromPort then
				continue
			end
			local found: Conflict? = nil
			for i = 1, a.count do
				for j = 1, b.count do
					if (a.xs[i] - b.xs[j]) ^ 2 + (a.zs[i] - b.zs[j]) ^ 2 < TOUCH * TOUCH then
						local f = found or { from = math.huge, to = 0, otherFrom = math.huge, otherTo = 0 }
						f.from, f.to = math.min(f.from, a.along[i]), math.max(f.to, a.along[i])
						f.otherFrom, f.otherTo = math.min(f.otherFrom, b.along[j]), math.max(f.otherTo, b.along[j])
						found = f
					end
				end
			end
			if found then
				a.conflicts[b.id] = found
				if a.turn == "Across" and b.turn == "Straight" and OPPOSITE[a.fromPort] == b.fromPort then
					a.hold = math.min(a.hold, found.from)
				end
			end
		end
	end
end

local templates: { [string]: { Lane } } = {}

-- The lanes of a piece in its own frame.
function Lanes.template(piece: Route.Piece, leftHand: boolean): { Lane }
	local key = piece.key .. (if leftHand then "L" else "R")
	local found = templates[key]
	if not found then
		found = {}
		local hand = if leftHand then -1 else 1
		if piece.kind == "Cross" then
			cross(piece, hand, found)
		else
			along(piece, hand, found)
			if piece.side then
				exit(piece, hand, found)
			end
		end
		templates[key] = found
	end
	return found
end

-- The lanes of a node, where it lies in the world. Made on first use.
function Lanes.of(node: Node, leftHand: boolean): { Lane }
	if node.lanes then
		return node.lanes
	end
	local f = node.piece.frame
	local s, c = math.sin(f.heading), math.cos(f.heading)
	local made: { Lane } = {}
	for i, t in Lanes.template(node.piece, leftHand) do
		local lane = table.clone(t)
		local xs: { number }, ys: { number }, zs: { number }, hs: { number } = {}, {}, {}, {}
		for k = 1, t.count do
			local x, z = t.xs[k], t.zs[k]
			xs[k], ys[k], zs[k], hs[k] = f.x + x * c + z * s, f.y + t.ys[k], f.z - x * s + z * c, f.heading + t.hs[k]
		end
		lane.xs, lane.ys, lane.zs, lane.hs = xs, ys, zs, hs
		lane.cars = {}
		lane.node = node
		made[i] = lane
	end
	node.lanes = made
	return made
end

-- The piece behind a port, and which of its own ports that is.
function Lanes.beyond(node: Node, port: number): (Node?, number)
	if port == 0 then
		return node.parent, node.entry
	end
	return node.children[port], 0
end

-- Index of the last point at or before s.
local function index(lane: Lane, s: number): number
	local list, n = lane.along, lane.count
	local i = math.clamp(math.floor(s / lane.length * (n - 1)) + 1, 1, n - 1)
	while i > 1 and list[i] > s do
		i -= 1
	end
	while i < n - 1 and list[i + 1] <= s do
		i += 1
	end
	return i
end
Lanes.index = index

-- The point at s, carried on straight past either end. Returns x, y, z, heading.
function Lanes.at(lane: Lane, s: number): (number, number, number, number)
	local i = index(lane, s)
	local a = lane.along
	local t = (s - a[i]) / (a[i + 1] - a[i])
	local xs, ys, zs, hs = lane.xs, lane.ys, lane.zs, lane.hs
	return xs[i] + (xs[i + 1] - xs[i]) * t,
		ys[i] + (ys[i + 1] - ys[i]) * t,
		zs[i] + (zs[i + 1] - zs[i]) * t,
		hs[i] + (hs[i + 1] - hs[i]) * math.clamp(t, 0, 1)
end

-- The nearest place on the lane. Returns s and the distance to the right of it.
function Lanes.project(lane: Lane, x: number, z: number): (number, number)
	local xs, zs = lane.xs, lane.zs
	local best, least = 1, math.huge
	for i = 1, lane.count do
		local dx, dz = x - xs[i], z - zs[i]
		local d = dx * dx + dz * dz
		if d < least then
			best, least = i, d
		end
	end
	local s, side, off = 0, 0, math.huge
	for i = math.max(1, best - 1), math.min(lane.count - 1, best) do
		local ax, az = xs[i + 1] - xs[i], zs[i + 1] - zs[i]
		local span = lane.along[i + 1] - lane.along[i]
		ax, az = ax / span, az / span
		local dx, dz = x - xs[i], z - zs[i]
		local t = dx * ax + dz * az
		-- Only the very ends reach past themselves.
		local low, high = if i == 1 then -math.huge else 0, if i == lane.count - 1 then math.huge else span
		local over = math.abs(t - math.clamp(t, low, high))
		if over < off then
			off = over
			s, side = lane.along[i] + math.clamp(t, low, high), dx * az - dz * ax
		end
	end
	return s, side
end

return Lanes

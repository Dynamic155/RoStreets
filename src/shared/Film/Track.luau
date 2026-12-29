--!strict
-- The road of the opening film, laid by hand out of the same pieces as every other road of the game: out of the garage
-- into a street, over a crossing, under a mountain, out onto a bridge over the city, and round a corner among the works
-- into the garage again. It is laid backwards: the garage at its end is the one of the main menu, so everything here is
-- in metres from the middle of that room, x to the right and z ahead, away from the camera of the menu. No Roblox calls.
local Lays = require("../Road/Lays")
local Route = require("../Road/Route")
local Shapes = require("../Road/Shapes")

local Track = {}

Track.HIGH = 30 -- m the road lies above the city in the valley
Track.DOOR = 4.1 -- m from the middle of the garage to its door
Track.LANE = -1.7 -- m from the middle of the road to the first lane; people keep left
Track.DOOR_X = -0.2 -- m from the middle of the garage to the middle of its door, seen from inside

type Frame = Route.Frame
export type Spot = { x: number, z: number, h: number }

local function side(from: string, to: string): Lays.Side
	return { from = from, to = to }
end

-- arms: whether the streets one only looks into are there as well.
local function plan(hasArms: boolean): Route.Laid
	local function street(seed: number, zone: string?, length: number?, isCorner: boolean?): Route.Laid
		return { kind = "Road", profile = "City", length = length or 60, seed = seed, zone = zone, isCorner = isCorner }
	end
	-- From the end to the beginning, as each has to know what follows.
	local corner: Route.Laid = { kind = "Cross", profile = "City", seed = 91, zone = "Works", next = {
		[1] = street(61, "Works", if hasArms then 90 else 60, true), [2] = if hasArms then street(62, "Works", 60, true) else nil :: any,
	} }
	local off: Route.Laid = { kind = "Change", profile = "Highway", to = "City", length = 24, seed = 81, zone = "Works", next = { corner } }
	local bridge: Route.Laid = { kind = "Road", profile = "Highway", length = 66, scene = "Bridge", part = "BridgePlain", seed = 71, left = side("Fall", "Fall"), right = side("Fall", "Fall"), next = { off } }
	local out: Route.Laid = { kind = "Road", profile = "Highway", length = 26, scene = "Tunnel", part = "TunnelOut", seed = 51, left = side("High", "Fall"), right = side("High", "Fall"), next = { bridge } }
	local under: Route.Laid = { kind = "Road", profile = "Highway", length = 72, degrees = -14, scene = "Tunnel", part = "Tunnel", seed = 52, left = side("High", "High"), right = side("High", "High"), next = { out } }
	local into: Route.Laid = { kind = "Road", profile = "Highway", length = 30, scene = "Tunnel", part = "TunnelIn", seed = 53, left = side("Fall", "High"), right = side("Fall", "High"), next = { under } }
	local wide: Route.Laid = { kind = "Change", profile = "City", to = "Highway", length = 30, seed = 41, next = { into } }
	local second: Route.Laid = { kind = "Road", profile = "City", length = 88, degrees = 14, seed = 33, next = { wide } }
	local cross: Route.Laid = { kind = "Cross", profile = "City", seed = 21, next = { [1] = second, [2] = if hasArms then street(22, nil, 60, true) else nil :: any, [3] = if hasArms then street(23, nil, 60, true) else nil :: any } }
	return { kind = "Road", profile = "City", length = 100, seed = 12, next = { cross } }
end

-- What Track.new returns:
--   exit: for World.new. pieces: the ones that are driven on, in order. starts: m from the beginning to each. length: to
--   the end of the last. cross, corner: m to the middle of the two crossings. into, out: where the tunnel begins and
--   ends. bend: m to where the drift begins. after, afterStep, afterLength: the way from there to where the car is shown.
--   first: the middle of the garage it sets out from, facing out.
local STEPS = 600
local RADIUS = 14 -- m, of the drift

-- Smooth from one spot to another. pull: how far each end keeps its own way.
local function curve(into: { Spot }, a: Spot, b: Spot, pullA: number, pullB: number)
	local ax, az, bx, bz = math.sin(a.h) * pullA, math.cos(a.h) * pullA, math.sin(b.h) * pullB, math.cos(b.h) * pullB
	for i = if #into > 0 then 1 else 0, STEPS do
		local t = i / STEPS
		local t2, t3 = t * t, t * t * t
		local p, q, r, s = 2 * t3 - 3 * t2 + 1, t3 - 2 * t2 + t, 3 * t2 - 2 * t3, t3 - t2
		local dp, dq, dr, ds = 6 * t2 - 6 * t, 3 * t2 - 4 * t + 1, 6 * t - 6 * t2, 3 * t2 - 2 * t
		table.insert(into, {
			x = a.x * p + ax * q + b.x * r + bx * s, z = a.z * p + az * q + b.z * r + bz * s,
			h = math.atan2(a.x * dp + ax * dq + b.x * dr + bx * ds, a.z * dp + az * dq + b.z * dr + bz * ds),
		})
	end
end

-- stage: where the car stands in the main menu, from Garage: x, z in metres as Roblox has them, and its turn.
function Track.new(stage: { x: number, z: number, turn: number }, hasArms: boolean): any
	local laid = plan(hasArms)
	local function chain(frame: Frame): ({ Route.Piece }, Route.Exit)
		local first = Route.film(laid, frame)
		local pieces = { Route.next(first, true) }
		while pieces[#pieces].exits[1] do
			table.insert(pieces, Route.next(pieces[#pieces].exits[1], true))
		end
		return pieces, first
	end

	-- Once from nowhere, to see where the corner ends up; then so that the garage is where it has to be.
	local pieces = chain({ x = 0, y = Track.HIGH, z = 0, heading = 0 })
	local last = #pieces - 1
	local way = pieces[last].frame.heading -- to the right of that is the garage
	-- The garage is entered going -z, the way its own camera looks back.
	local turn = math.pi - (way + math.pi / 2)
	local function middleOf(piece: Route.Piece): (number, number)
		return piece.frame.x + math.sin(piece.frame.heading) * piece.half, piece.frame.z + math.cos(piece.frame.heading) * piece.half
	end
	local cx, cz = middleOf(pieces[last])
	-- In the end the crossing lies ahead of the door: its middle 19.6 m before it, and the lane into it in line with where
	-- the car comes in.
	local entry = -0.45 -- m, seen from the menu: x of the car as it comes through the door
	local wantX, wantZ = entry - 1.7, Track.DOOR + 19.6
	local s, c = math.sin(turn), math.cos(turn)
	local x, z = wantX - (cx * c + cz * s), wantZ - (cz * c - cx * s)
	local exit
	pieces, exit = chain({ x = x, y = Track.HIGH, z = z, heading = turn })

	local self: any = setmetatable({}, { __index = Track })
	self.exit, self.pieces, self.starts = exit, pieces, {}
	local along = 0
	for i, piece in pieces do
		self.starts[i] = along
		along += piece.path.length
	end
	self.length = along
	self.cross = self.starts[2] + pieces[2].half
	self.into = self.starts[5] + pieces[5].path.length * 0.66
	self.out = self.starts[7] + pieces[7].path.length * 0.34
	self.corner = self.starts[last] + pieces[last].half

	-- The last bit is not along the road: round the corner, straight at the door, and onto the spot.
	self.bend = self.corner + 1.7 - RADIUS
	local a = self:at(self.bend, -5.1)
	local h = a.h
	local round = { x = a.x + math.sin(h) * RADIUS + math.cos(h) * RADIUS, z = a.z + math.cos(h) * RADIUS - math.sin(h) * RADIUS, h = h + math.pi / 2 }
	local door = { x = entry, z = Track.DOOR + 3, h = math.pi }
	-- Roblox turns the other way round, and its z points back.
	local spot = { x = stage.x, z = -stage.z, h = -math.rad(stage.turn) }
	local list: { Spot } = {}
	curve(list, a, round, RADIUS * 1.66, RADIUS * 1.66)
	curve(list, round, door, 6, 6)
	local gap = math.sqrt((spot.x - door.x) ^ 2 + (spot.z - door.z) ^ 2)
	curve(list, door, spot, gap, gap * 0.8)
	-- Evenly spaced.
	local far = { 0 }
	for i = 2, #list do
		far[i] = far[i - 1] + math.sqrt((list[i].x - list[i - 1].x) ^ 2 + (list[i].z - list[i - 1].z) ^ 2)
	end
	local total, even, k = far[#far], {}, 1
	local step = total / STEPS
	local before = list[1].h
	for i = 0, STEPS do
		local want = math.min(i * step, total)
		while k < #list - 1 and far[k + 1] < want do
			k += 1
		end
		local p, q = list[k], list[k + 1]
		local t = math.clamp((want - far[k]) / math.max(far[k + 1] - far[k], 1e-9), 0, 1)
		local dh = (q.h - p.h + math.pi) % (2 * math.pi) - math.pi
		local now = p.h + dh * t
		now = before + ((now - before + math.pi) % (2 * math.pi) - math.pi) -- no jumps by a whole turn
		before = now
		even[i + 1] = { x = p.x + (q.x - p.x) * t, z = p.z + (q.z - p.z) * t, h = now }
	end
	self.after, self.afterStep, self.afterLength = even, step, total
	self.first = self:at(-Track.DOOR, Track.LANE - Track.DOOR_X)
	return self
end

-- s along the road and d to the right of its middle. Before the beginning and past the end it goes straight on.
function Track.at(self: any, s: number, d: number): Spot
	local i = 1
	while i < #self.pieces and s >= self.starts[i + 1] do
		i += 1
	end
	local piece = self.pieces[i]
	local on = s - self.starts[i]
	local kept = math.clamp(on, 0, piece.path.length)
	local x, _, z, h = Shapes.at(piece.path, kept, d)
	x += math.sin(h) * (on - kept)
	z += math.cos(h) * (on - kept)
	local f = Route.toWorld(piece.frame, x, 0, z, h)
	return { x = f.x, z = f.z, h = f.heading }
end

-- The way the car goes: along the road until the drift, and then its own. aside: from there on, m to the right of that.
function Track.way(self: any, s: number, d: number): Spot
	if s <= self.bend then
		return self:at(s, d)
	end
	local f = math.clamp((s - self.bend) / self.afterStep, 0, STEPS)
	local i = math.min(math.floor(f), STEPS - 1)
	local a, b, t = self.after[i + 1], self.after[i + 2], f - i
	local h = a.h + (b.h - a.h) * t
	local off = d + 5.1
	return { x = a.x + (b.x - a.x) * t + math.cos(h) * off, z = a.z + (b.z - a.z) * t - math.sin(h) * off, h = h }
end

-- Where the car comes to rest.
function Track.goal(self: any): number
	return self.bend + self.afterLength
end

return Track

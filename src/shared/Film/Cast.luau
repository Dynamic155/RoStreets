--!strict
-- Who drives where in the opening film. Nobody is driven by physics: every car follows a line that was drawn for it, and
-- how it leans, dips and steers is worked out from that line beforehand, as heavy things on springs would. The same moment
-- always looks the same. No Roblox calls. Metres, seconds, radians.
local Timeline = require("./Timeline")
local Track = require("./Track")

local Cast = {}
Cast.__index = Cast

export type State = {
	x: number, z: number, h: number, -- where it is, and where its nose points
	way: number, -- where it is going
	s: number, d: number, v: number, a: number,
	side: number, -- m/s2 to the right
	pitch: number, roll: number, dip: number, -- nose up, leaning to the right, m lower than at rest
	steer: number, -- of the front wheels, to the right
	slip: number, -- how far the nose points inside the way it is going
	isBraking: boolean, isLit: boolean, isOn: boolean, -- pedal, headlights, dash
	power: number, -- 0 to 1, how hard the driven wheels are turned
	isShown: boolean,
}

local STEP = 1 / 120
local BASE = 2.7 -- m between the axles

-- ---------------------------------------------------------------- When

-- Moments that more than one thing hangs on.
Cast.DASH, Cast.TAIL, Cast.LAMPS, Cast.DOOR, Cast.RELEASE, Cast.LAUNCH = 0.5, 0.9, 1.25, 1.2, 2.3, 2.8
Cast.TEAR, Cast.TEAR2 = 5.6, 9.55 -- out of the first slipstream, and out of the second
Cast.SHOWN = math.rad(22) -- as CarVisuals has it
Cast.END = 17.3 -- everything stands still

-- Slow motion, at the height of the drift only.
local pace = Timeline.line({ { 0, 1 }, { 14.42, 1 }, { 14.66, 0.36 }, { 14.98, 0.36 }, { 15.24, 1 } })

-- ---------------------------------------------------------------- The car

local function heroLine(track: any, half: number): Timeline.Line
	local start = -(half + 1.35)
	return Timeline.flow({
		{ Cast.LAUNCH, start, 0 }, { 4.5, 20, 26 }, { 6.3, 84, 44 }, { 8.5, 188, 50 }, { 10.2, track.into, 53.5 }, { 11.8, track.out, 62 }, { 12.7, track.out + 55.4, 60 },
		{ 14.05, track.bend, 22.5 }, { 15.15, track.bend + 21.8, 16.5 }, { 16.72, track:goal(), 0 },
	})
end

-- Across the road, m to the right of its middle.
local heroAcross = Timeline.line({
	{ 5.45, -1.7 }, { 6.05, 1.85 }, { 6.15, 1.85 }, { 6.8, -1.7 }, -- out from behind the truck, past it, and in again before somebody comes
	{ 9.42, -1.75 }, { 10.02, -5.9 }, { 10.7, -6.75 }, { 12.6, -6.75 }, { 13.7, -5.1 },
})

local heroSlip = Timeline.flow({ { 13.92, 0 }, { 14.12, -0.04 }, { 14.34, 0.36 }, { 14.6, 0.62 }, { 14.86, 0.50 }, { 15.1, 0.14 }, { 15.3, -0.06 }, { 15.5, 0 } })

-- ---------------------------------------------------------------- The two others

-- Out of a side street, and from then on at so many metres from the car.
type Rival = { path: { { number } }, from: number, joins: number, enters: number, gap: Timeline.Line, across: Timeline.Line, wobble: number }
local function rivals(): { Rival }
	return {
		-- From the left, into the lane beside.
		{
			path = { { -46, 1.7 }, { -20, 1.7 }, { -5.3, 17 }, { -5.3, 30 } }, enters = 5.4, from = 6.2, joins = 7.42,
			gap = Timeline.flow({ { 7.42, 12.5, -10 }, { 7.85, 5.4 }, { 8.3, 6.0 }, { 8.75, 5.0 }, { 9.15, 0.8 }, { 9.6, -7.5 }, { 10.2, -23 }, { 11, -52 }, { 12.2, -96 }, { 13.2, -120 } }),
			across = Timeline.line({ { 7.4, -5.3 }, { 8.0, -5.05 }, { 8.6, -5.5 }, { 9.2, -5.2 }, { 9.7, -5.3 }, { 10.7, -9.6 }, { 12, -9.9 } }), wobble = 1.7,
		},
		-- From the right, right behind.
		{
			path = { { 52, -1.7 }, { 22, -1.7 }, { 1.4, 15 }, { 1.5, 30 } }, enters = 5.9, from = 6.5, joins = 7.78,
			gap = Timeline.flow({ { 7.78, -15.5, -4 }, { 8.1, -12 }, { 8.5, -3.2 }, { 8.8, 2.6 }, { 9.1, 1.2 }, { 9.55, -9 }, { 10.2, -29 }, { 11, -64 }, { 12.2, -112 }, { 13.2, -140 } }),
			across = Timeline.line({ { 7.7, 1.5 }, { 8.2, 1.85 }, { 8.7, 1.7 }, { 9.1, 1.95 }, { 9.6, 1.7 }, { 10.3, -3.1 }, { 12, -3.05 } }), wobble = 2.3,
		},
	}
end

-- ---------------------------------------------------------------- Everybody else

-- Ordinary people. meets: when the car is beside them; d: their lane; v: m/s, below zero when they come towards
-- it; waits: they stand there until it is time to go.
export type Other = { kind: string, tint: number, d: number, v: number, meets: number, from: number, to: number, s: number?, arm: number?, isBraking: boolean?, d2: number?, lead: boolean?, waits: number? }
local OTHERS: { Other } = {
	-- Crossing far ahead while the door is still going up.
	{ kind = "Taxi", tint = 0, arm = 1, d = -1.7, v = 11, meets = 2.15, from = 0, to = 6.4 }, { kind = "Hatch", tint = 5, arm = -1, d = 1.7, v = 12, meets = 2.75, from = 0, to = 6.4 },
	{ kind = "Suv", tint = 2, arm = 1, d = -1.7, v = 12, meets = 3.75, from = 0, to = 7 }, { kind = "Sedan", tint = 7, arm = -1, d = 1.7, v = 13, meets = 4.15, from = 1, to = 7.2 },
	-- The street.
	{ kind = "Hatch", tint = 8, d = -5.1, v = 12, meets = 3.95, from = 0, to = 9, waits = 10 }, { kind = "Sedan", tint = 3, d = -5.1, v = 13.5, meets = 4.85, from = 0, to = 9.5, waits = 24 },
	{ kind = "Van", tint = 0, d = 5.1, v = -13, meets = 3.7, from = 0, to = 6 }, { kind = "Taxi", tint = 0, d = 1.7, v = -13, meets = 4.35, from = 0, to = 6.5 }, { kind = "Suv", tint = 6, d = 5.1, v = -12, meets = 4.8, from = 0, to = 7 },
	{ kind = "Truck", tint = 3, d = -1.7, v = 16, meets = 6.12, from = 0, to = 11, lead = true, waits = 15 }, -- the first one to hide behind
	{ kind = "Hatch", tint = 11, d = -5.1, v = 15, meets = 5.75, from = 0, to = 9.5, waits = 40 }, { kind = "Sedan", tint = 5, d = 5.1, v = -14, meets = 5.35, from = 0, to = 8 },
	{ kind = "Pickup", tint = 2, d = 5.1, v = -14, meets = 5.75, from = 0, to = 8 }, { kind = "Taxi", tint = 0, d = 1.7, v = -14, meets = 6.98, from = 0, to = 9 },
	{ kind = "Bus", tint = 0, d = 5.1, v = -12, meets = 6.72, from = 0, to = 9 },
	-- Waiting at the lights in the side streets.
	{ kind = "Sedan", tint = 1, arm = 1, d = -5.1, v = 0, meets = 0, s = -19.5, from = 0, to = 11, isBraking = true }, { kind = "Van", tint = 1, arm = -1, d = 5.1, v = 0, meets = 0, s = 20.5, from = 0, to = 11, isBraking = true },
	-- Past the crossing.
	{ kind = "Hatch", tint = 9, d = 5.1, v = -14, meets = 7.5, from = 2, to = 10 }, { kind = "Suv", tint = 3, d = 5.1, v = -13, meets = 7.95, from = 2, to = 10 }, { kind = "Sedan", tint = 12, d = 5.1, v = -15, meets = 8.35, from = 2, to = 10.5 },
	{ kind = "Truck", tint = 5, d = 5.1, v = -13, meets = 8.8, from = 2, to = 11 }, { kind = "Taxi", tint = 0, d = 5.1, v = -14, meets = 9.25, from = 2, to = 11 }, { kind = "Hatch", tint = 7, d = 5.6, v = -14, meets = 9.6, from = 2, to = 11 },
	{ kind = "Bus", tint = 1, d = -1.75, d2 = -3.05, v = 34, meets = 10.25, from = 2, to = 11.6, lead = true, waits = 205 }, -- the second
	-- Under the mountain.
	{ kind = "Taxi", tint = 0, d = -10.45, v = 24, meets = 10.55, from = 4, to = 15 }, { kind = "Sedan", tint = 4, d = -3.05, v = 25, meets = 11.05, from = 9, to = 15 },
	{ kind = "Van", tint = 2, d = 6.75, v = -24, meets = 10.5, from = 4, to = 14 }, { kind = "Suv", tint = 8, d = 10.45, v = -22, meets = 10.95, from = 4, to = 14 }, { kind = "Truck", tint = 1, d = 10.45, v = -20, meets = 11.5, from = 4, to = 14 },
	-- Over the city.
	{ kind = "Hatch", tint = 0, d = -10.45, v = 26, meets = 12.15, from = 6, to = 17 }, { kind = "Pickup", tint = 1, d = -3.05, v = 26, meets = 12.45, from = 6, to = 17 },
	{ kind = "Sedan", tint = 7, d = 3.05, v = -25, meets = 12.0, from = 10.9, to = 15 }, { kind = "Taxi", tint = 0, d = 6.75, v = -24, meets = 12.3, from = 10.9, to = 15 }, { kind = "Bus", tint = 2, d = 10.45, v = -21, meets = 12.6, from = 10.9, to = 15.5 },
	{ kind = "Suv", tint = 5, d = 3.05, v = -24, meets = 12.75, from = 10.9, to = 15.5 },
	-- And those who wait for the show to end.
	{ kind = "Truck", tint = 6, d = 5.1, v = 0, meets = 0, s = 24.5, arm = 0, from = 9, to = 19, isBraking = true }, { kind = "Sedan", tint = 2, d = 1.7, v = 0, meets = 0, s = 23, arm = 0, from = 9, to = 19, isBraking = true },
	{ kind = "Hatch", tint = 10, arm = 2, d = -1.7, v = 0, meets = 0, s = -22.5, from = 9, to = 19, isBraking = true },
}
Cast.others = OTHERS

-- ---------------------------------------------------------------- Working it out

-- Runs a weight on a spring after what pushes it. push: for every step. Returns where it is at each.
local function spring(push: { number }, much: number, quick: number, damp: number): { number }
	local out, at, going = {}, 0, 0
	for i, p in push do
		going += ((p * much - at) * quick * quick - going * 2 * damp * quick) * STEP
		at += going * STEP
		out[i] = at
	end
	return out
end

local function blur(list: { number }, wide: number): { number }
	local out, n = {}, #list
	local sum, count = 0, 0
	for i = 1, math.min(wide, n) do
		sum += list[i]
		count += 1
	end
	for i = 1, n do
		out[i] = sum / count
		if i + 1 + wide - 1 <= n then
			sum += list[i + wide]
			count += 1
		end
		if i - wide + 1 >= 1 then
			sum -= list[i - wide + 1]
			count -= 1
		end
	end
	return out
end

type Table = { [string]: { number } }

-- spot: where it is and which way it goes at a time. slip: how far the nose is turned in.
local function study(from: number, to: number, spot: (number) -> (number, number, number, number, number), slip: ((number) -> number)?, bump: ((number) -> number)?): Table
	local t: Table = { x = {}, z = {}, way = {}, s = {}, d = {}, v = {}, slip = {}, bump = {} }
	local n = math.ceil((to - from) / STEP) + 1
	for i = 1, n do
		local at = from + (i - 1) * STEP
		t.x[i], t.z[i], t.way[i], t.s[i], t.d[i] = spot(at)
		t.slip[i] = if slip then slip(at) else 0
		t.bump[i] = if bump then bump(at) else 0
	end
	-- The way it really goes, which changing lanes is part of.
	local way = {}
	local last = t.way[1]
	for i = 1, n do
		local a, b = math.max(i - 1, 1), math.min(i + 1, n)
		local dx, dz = t.x[b] - t.x[a], t.z[b] - t.z[a]
		local far = math.sqrt(dx * dx + dz * dz)
		t.v[i] = far / ((b - a) * STEP)
		-- Hardly moving, it points wherever it is put.
		local h = if t.v[i] > 0.4 then math.atan2(dx, dz) else t.way[i]
		last += (h - last + math.pi) % (2 * math.pi) - math.pi
		way[i] = last
	end
	way = blur(way, 5)
	t.v = blur(t.v, 4)
	t.h, t.a, t.side = {}, {}, {}
	for i = 1, n do
		local a, b = math.max(i - 1, 1), math.min(i + 1, n)
		t.a[i] = (t.v[b] - t.v[a]) / ((b - a) * STEP)
		t.side[i] = t.v[i] * (way[b] - way[a]) / ((b - a) * STEP)
		t.h[i] = way[i] + t.slip[i]
	end
	t.way = way
	t.a, t.side = blur(t.a, 7), blur(t.side, 7)
	-- The nose comes up when it pulls and goes down when it brakes; the body leans out of a bend.
	local along, across, down = {}, {}, {}
	for i = 1, n do
		along[i] = math.clamp(t.a[i], -24, 18) + t.bump[i]
		across[i] = math.clamp(t.side[i], -22, 22)
		down[i] = math.abs(across[i]) * 0.5 + math.abs(along[i]) * 0.35
	end
	t.pitch, t.roll, t.dip = spring(along, 0.0030, 15, 0.42), spring(across, -0.0034, 14, 0.45), spring(down, 0.0016, 16, 0.5)
	return t
end

local function look(t: Table, from: number, u: number): (string) -> number
	local n = #t.x
	local f = math.clamp((u - from) / STEP, 0, n - 1)
	local i = math.min(math.floor(f), n - 2)
	local k = f - i
	return function(name: string): number
		local list = t[name]
		return list[i + 1] + (list[i + 2] - list[i + 1]) * k
	end
end

local function stateOf(at: (string) -> number): State
	local v, side, slip, h, way = at("v"), at("side"), at("slip"), at("h"), at("way")
	-- As much as the bend asks for, and into the slide when the tail comes round.
	local bend = if v > 2 then math.atan(BASE * side / math.max(v * v, 20)) else 0
	local steer = math.clamp(bend * 2.2 - slip * 1.25, -0.66, 0.66)
	return {
		x = at("x"), z = at("z"), h = h, way = way, s = at("s"), d = at("d"), v = v, a = at("a"), side = side,
		pitch = at("pitch"), roll = at("roll"), dip = at("dip"), steer = steer, slip = slip,
		isBraking = at("a") < -5, isLit = true, isOn = true, power = 0, isShown = true,
	}
end

-- track: from Track. half: from the middle of the car to its nose, m.
function Cast.new(track: any, half: number)
	local self = setmetatable({ track = track, half = half, times = {} :: { number } }, Cast)
	-- From the time of the film to that of the cars, which stands nearly still for a moment.
	local u = 0
	for i = 0, math.ceil(20 / STEP) do
		self.times[i + 1] = u
		u += pace((i + 0.5) * STEP) * STEP
	end
	local along = heroLine(track, half)
	self.along = along
	self.hero_ = study(0, 18, function(at: number)
		local s, d = along(at), heroAcross(at)
		local p = track:way(s, d)
		return p.x, p.z, p.h, s, d
	end, heroSlip, function(at: number)
		-- The engine catches and rocks it, and then it trembles until it is let go.
		local caught = if at > Cast.TAIL and at < Cast.TAIL + 0.09 then 13 else 0
		local idle = if at > Cast.TAIL and at < Cast.LAUNCH then math.sin(at * 118) * 5 + math.sin(at * 83) * 4 else 0
		-- Held on the brake it squats, and rises again when that is released.
		local held = if at > 1.7 and at < Cast.RELEASE then 3 else 0
		return caught + idle + held
	end)
	self.rivals_ = {}
	for i, one in rivals() do
		local path = one.path
		-- The way out of the side street, seen from the middle of the crossing: a is to the right, b ahead.
		local function out(share: number): (number, number)
			local p, q, r, s = path[1], path[2], path[3], path[4]
			local lead = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
			local bend = 1.52 * math.abs(q[1] - r[1]) * 0.5 + 0.76 * math.abs(q[2] - r[2])
			local tail = math.sqrt((s[1] - r[1]) ^ 2 + (s[2] - r[2]) ^ 2)
			local far = share * (lead + bend + tail)
			if far < lead then
				return p[1] + (q[1] - p[1]) * far / lead, p[2] + (q[2] - p[2]) * far / lead
			elseif far < lead + bend then
				local t = (far - lead) / bend
				-- A corner of its own, round the point where the two ways meet.
				local cx, cz = r[1], q[2]
				local w = 1 - t
				return w * w * q[1] + 2 * w * t * cx + t * t * r[1], w * w * q[2] + 2 * w * t * cz + t * t * r[2]
			end
			local t = (far - lead - bend) / tail
			return r[1] + (s[1] - r[1]) * t, r[2] + (s[2] - r[2]) * t
		end
		-- It has to come out where the rest begins, at that time and as fast.
		local meet = along(one.joins) + one.gap(one.joins)
		local ends = track.cross + path[4][2]
		local gone = (path[4][2] - path[1][2]) + math.abs(path[1][1] - path[4][1])
		local fast = 22
		local begin = Timeline.flow({ { one.enters, 0, 0.7 / 1 * fast / gone }, { one.joins, 1, 44 / gone } })
		local slack = meet - ends
		self.rivals_[i] = study(one.enters, 14.2, function(at: number)
			local s, d
			if at < one.joins then
				local a, b = out(begin(at))
				local p = track:at(track.cross + b, a)
				-- What is left between the two is taken up on the way.
				local t = math.clamp((at - one.from) / (one.joins - one.from), 0, 1)
				local shift = slack * t * t * (3 - 2 * t) * math.clamp((b - 4) / 12, 0, 1)
				s, d = track.cross + b + shift, a
				p = track:at(s, d)
				return p.x, p.z, p.h, s, d
			end
			s = along(at) + one.gap(at)
			d = one.across(at) + math.sin(at * one.wobble) * 0.10
			local p = track:at(s, d)
			return p.x, p.z, p.h, s, d
		end)
	end
	self.enters = {}
	for i, one in rivals() do
		self.enters[i] = one.enters
	end
	return self
end

export type Cast = typeof(Cast.new(nil :: any, 2.2))

-- The time of the cars at a time of the film, and how fast it runs then.
function Cast.clock(self: any, t: number): number
	local f = math.clamp(t / STEP, 0, #self.times - 2)
	local i = math.floor(f)
	return self.times[i + 1] + (self.times[i + 2] - self.times[i + 1]) * (f - i)
end
function Cast.rate(_self: any, t: number): number
	return pace(t)
end

function Cast.hero(self: any, u: number): State
	local state = stateOf(look(self.hero_, 0, u))
	state.isBraking = (u > Cast.TAIL and u < Cast.RELEASE) or (u > Cast.LAUNCH + 1 and state.a < -5) or (u > 15.2 and state.a < -3 and state.v > 0.3)
	state.isOn, state.isLit = u > Cast.DASH, u > Cast.LAMPS and u < 16.62
	-- And then the springs are quiet.
	local quiet = math.clamp((16.92 - u) / 0.26, 0, 1)
	state.pitch *= quiet
	state.roll *= quiet
	state.dip *= quiet
	-- In the main menu the front wheels are turned a little.
	local shown = math.clamp((u - 16.4) / 0.45, 0, 1)
	state.steer += (Cast.SHOWN - state.steer) * shown * shown * (3 - 2 * shown)
	state.power = if u >= Cast.LAUNCH and u < Cast.LAUNCH + 0.75 then 1 - (u - Cast.LAUNCH) / 0.75 elseif u > 13.88 and u < 15.3 then math.clamp(0.45 + state.slip * 1.2, 0, 1) * math.clamp((15.3 - u) / 0.25, 0, 1) else 0
	return state
end

function Cast.rival(self: any, i: number, u: number): State
	local from = self.enters[i]
	local state = stateOf(look(self.rivals_[i], from, u))
	state.isShown = u > from and u < 13.6
	return state
end

-- Everybody else at a time. Those who are not in the picture yet, or any more, are left out.
function Cast.each(self: any, u: number, take: (i: number, one: Other, x: number, z: number, h: number, v: number) -> ())
	local track = self.track
	for i, one in OTHERS do
		if u < one.from or u > one.to then
			continue
		end
		local p: Track.Spot
		if one.arm then
			-- Along a side street: s from the middle of the crossing, d across it.
			local isLast = one.arm == 2 or one.arm == 0
			local middle = if isLast then track.corner else track.cross
			if one.arm == 0 then
				p = track:at(middle + (one.s :: number), one.d)
				take(i, one, p.x, p.z, p.h + (if one.d > 0 then math.pi else 0), 0)
				continue
			end
			local way = if isLast then 1 else one.arm :: number
			local far = if one.s then one.s else (u - one.meets) * one.v * way
			p = track:at(middle + one.d * -way * (if isLast then 1 else way), far)
			p = track:at(middle - one.d, far)
			take(i, one, p.x, p.z, p.h + math.pi / 2 * way, one.v)
			continue
		end
		local s = self.along(one.meets) + one.v * (u - one.meets)
		local v = one.v
		if one.waits then
			local k = 7
			local x = (s - one.waits) / k
			s = one.waits + k * (if x > 30 then x else math.log(1 + math.exp(x)))
			v *= 1 / (1 + math.exp(-x))
		end
		if s < 1 or s > track.length + 40 then
			continue
		end
		local d = one.d
		if one.d2 then
			d += ((one.d2 :: number) - d) * math.clamp((s - track.cross - 107) / 30, 0, 1)
		end
		p = track:at(s, d)
		take(i, one, p.x, p.z, p.h + (if one.v < 0 then math.pi else 0), math.abs(v))
	end
end

-- How strong the slipstream is and whose. Returns the number of whoever makes it, 0 to 1, and how torn it is.
function Cast.wake(self: any, u: number): (number?, number, number)
	for k, tear in { Cast.TEAR, Cast.TEAR2 } do
		if u < tear + 0.55 and u > tear - 1.35 then
			for i, one in OTHERS do
				if one.lead and (one.meets < 8) == (k == 1) then
					local gap = self.along(one.meets) + one.v * (u - one.meets) - self.along(u)
					local close = math.clamp((32 - gap) / 17, 0, 1)
					local torn = math.clamp((u - tear) / 0.5, 0, 1)
					return i, close * (if k == 1 then 0.75 else 1), torn
				end
			end
		end
	end
	return nil, 0, 0
end

return Cast

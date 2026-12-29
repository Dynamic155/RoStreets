--!strict
-- The camera of the opening film: one take, without a cut. Every key says where it stands and what it looks at, beside
-- the car or in the garage at the end, and it flows from one to the next. It has weight: it falls behind when the car
-- leaps ahead, and catches up. No Roblox calls. Metres and seconds.
local Timeline = require("./Timeline")

local Shots = {}
Shots.__index = Shots

local v = vector.create

-- eye and look, beside the car: x to the right, y up from the road, z ahead. lens: degrees. still: comes to rest there.
-- room: eye is in the garage instead, as Track has it. Its look stays on the car unless it says otherwise.
type Key = { t: number, eye: vector, look: vector, lens: number, isRoom: boolean?, isStill: boolean?, looksRoom: boolean? }

local function keysOf(goal: { eye: vector, look: vector, lens: number }, half: number, wide: number, tall: number): { Key }
	-- Longer, wider and taller cars push it out by as much as they are larger than the coupe.
	local l, w, h = half - 2.24, wide - 0.88, tall - 1.24
	return {
		-- So close that there is hardly more than an edge to be seen.
		{ t = 0, eye = v(1.42 + w, 0.44, -2.75 - l), look = v(0.55 + w, 0.58 + h * 0.3, -1.45 - l), lens = 34, isStill = true },
		{ t = 0.95, eye = v(1.22 + w, 0.46, -3.15 - l), look = v(0.32, 0.60 + h * 0.3, -1.7 - l), lens = 38 },
		-- The door goes up. Back and higher, until the whole car stands before the city.
		{ t = 1.75, eye = v(0.95 + w, 0.80 + h * 0.5, -4.5 - l), look = v(0.0, 0.85 + h * 0.4, 0.2), lens = 46 },
		{ t = 2.7, eye = v(0.42, 1.55 + h, -6.35 - l), look = v(0.0, 1.05 + h * 0.4, 5), lens = 54, isStill = true },
		{ t = 3.15, eye = v(0.30, 1.42 + h, -6.3 - l), look = v(0.0, 0.95, 5), lens = 60 },
		-- Out under the door after it, low.
		{ t = 3.75, eye = v(0.15, 0.95, -5.5 - l), look = v(0.0, 0.80, 5), lens = 72 },
		{ t = 4.3, eye = v(1.75 + w, 0.62, -4.7 - l), look = v(-0.2, 0.74, 3), lens = 74 },
		-- Along the side: wheels, sill, wrap.
		{ t = 4.85, eye = v(2.45 + w, 0.55, -1.9), look = v(-0.4, 0.66, 1.0), lens = 72 },
		-- By the front wheel, with the back of the truck coming closer.
		{ t = 5.35, eye = v(2.05 + w, 0.46, -1.1), look = v(-0.65, 0.85, 3.6 + l), lens = 76 },
		-- Out, and through the same gap.
		{ t = 5.72, eye = v(1.15 + w, 0.62, -3.6 - l), look = v(-0.1, 0.9, 5), lens = 82 },
		{ t = 6.15, eye = v(0.25, 1.15 + h * 0.6, -6.0 - l), look = v(0.0, 0.85, 6), lens = 82 },
		{ t = 6.7, eye = v(0.75, 1.75 + h * 0.6, -6.6 - l), look = v(0.4, 0.85, 7), lens = 76 },
		-- Others come out of the side streets. Round the right to the front, until all three are in the picture.
		{ t = 7.2, eye = v(3.6 + w, 2.0 + h * 0.5, -2.6), look = v(0.2, 0.75, 1.6), lens = 72 },
		{ t = 7.65, eye = v(3.2 + w, 1.9 + h * 0.5, 7.4 + l), look = v(-0.6, 0.7, 0.6), lens = 64 },
		{ t = 8.12, eye = v(-0.2, 1.5 + h * 0.5, 15.0 + l), look = v(-0.35, 0.75, 0), lens = 47 },
		-- And back over the one on the right.
		{ t = 8.55, eye = v(3.5, 2.5 + h * 0.4, 8.4 + l), look = v(-0.1, 0.75, 0.4), lens = 60 },
		{ t = 8.92, eye = v(4.1 + w, 2.75 + h * 0.4, 0.2), look = v(-0.3, 0.75, 2.6), lens = 70 },
		{ t = 9.3, eye = v(1.55, 1.9 + h * 0.6, -5.7 - l), look = v(0.0, 0.95, 6), lens = 78 },
		{ t = 9.65, eye = v(0.95, 1.05 + h * 0.5, -5.4 - l), look = v(0.0, 0.95, 6), lens = 82 },
		{ t = 10.1, eye = v(-0.35, 1.0 + h * 0.5, -5.3 - l), look = v(0.0, 0.85, 6), lens = 82 },
		-- Under the mountain, almost on the asphalt, along the car to its lights and back.
		{ t = 10.48, eye = v(1.55 + w, 0.25, -3.9 - l), look = v(-0.2, 0.66, 2.0), lens = 82 },
		{ t = 10.9, eye = v(2.15 + w, 0.27, 0.6), look = v(-0.3, 0.55, 0.9), lens = 76 },
		{ t = 11.22, eye = v(2.05 + w, 0.36, 3.6 + l), look = v(-0.3, 0.55, 0.3), lens = 70 },
		{ t = 11.55, eye = v(2.2 + w, 0.55, -1.6), look = v(-0.3, 0.9, 6), lens = 80 },
		{ t = 11.8, eye = v(1.0, 1.15 + h * 0.5, -6.2 - l), look = v(0.0, 1.5, 9), lens = 86 },
		-- Out, and up: how large it all is, and how small the car.
		{ t = 12.2, eye = v(5.5, 11.5, -19), look = v(0, 3.0, 26), lens = 78 },
		{ t = 12.55, eye = v(10.5, 21, -27), look = v(-1, 2.0, 40), lens = 72 },
		{ t = 12.95, eye = v(9.5, 16.5, -20), look = v(0, 1.0, 26), lens = 68 },
		-- Down again, past it, and there first.
		{ t = 13.4, eye = v(5.4, 6.0, -6.0), look = v(0, 0.8, 5), lens = 64 },
		{ t = 13.85, eye = v(3.9, 1.7, 23.5), look = v(0, 0.7, 0), lens = 52, isRoom = true },
		{ t = 14.35, eye = v(2.9, 0.95, 18.9), look = v(0, 0.62, 0.3), lens = 46, isRoom = true },
		{ t = 14.8, eye = v(2.2, 0.75, 17.9), look = v(0, 0.66, 0.1), lens = 43, isRoom = true },
		{ t = 15.2, eye = v(1.55, 0.95, 13.9), look = v(0, 0.66, 0.0), lens = 50, isRoom = true },
		-- Backwards through the door ahead of it, and to the place the main menu looks from.
		{ t = 15.65, eye = v(-0.55, 1.1, 8.2 - l), look = v(0, 0.75, 0.0), lens = 56, isRoom = true },
		{ t = 16.1, eye = v(-1.2, 1.2, 2.4 - l), look = v(0.0, 0.78, 0.0), lens = 54, isRoom = true },
		{ t = 16.6, eye = goal.eye + (v(-1.35, 1.25, -1.6 - l) - goal.eye) * 0.62, look = goal.look, lens = goal.lens + 1, isRoom = true, looksRoom = true },
		{ t = 17.25, eye = goal.eye, look = goal.look, lens = goal.lens, isRoom = true, isStill = true, looksRoom = true },
	}
end

-- What shakes it, and how much.
local shake = Timeline.line({
	{ 0.88, 0 }, { 0.92, 0.22 }, { 1.3, 0.03 }, { 2.75, 0.05 }, { 2.86, 0.75 }, { 3.6, 0.35 }, { 4.6, 0.22 }, { 5.5, 0.30 }, { 5.7, 0.55 }, { 6.3, 0.28 }, { 8.2, 0.20 }, { 9.5, 0.32 }, { 9.7, 0.6 }, { 10.3, 0.35 },
	{ 11.2, 0.35 }, { 11.7, 0.55 }, { 12.1, 0.18 }, { 13.2, 0.08 }, { 14.1, 0.30 }, { 14.6, 0.14 }, { 15.0, 0.14 }, { 15.25, 0.30 }, { 15.8, 0.10 }, { 16.8, 0 },
}, "linear")

-- cast: who drives. goal: how the main menu looks at the car, in metres as Track has them. half, wide, tall: of the car.
-- options: shake and lag, 0 to 1 or more.
function Shots.new(cast: any, goal: { eye: vector, look: vector, lens: number }, half: number, wide: number, tall: number, options: { shake: number, lag: number })
	return setmetatable({ cast = cast, keys = keysOf(goal, half, wide, tall), options = options }, Shots)
end

-- Soft, endless and the same every time.
local function wander(t: number, seed: number): number
	return math.sin(t * 1.0 + seed * 1.7) * 0.5 + math.sin(t * 2.17 + seed * 4.1) * 0.3 + math.sin(t * 4.63 + seed * 2.3) * 0.2
end
Shots.wander = wander

-- Where the camera is at a time of the film: eye and look in the metres of Track, the lens in degrees, and how far it is
-- tilted, in radians.
function Shots.at(self: any, t: number): (vector, vector, number, number)
	local cast, keys, track = self.cast, self.keys, self.cast.track
	local u = cast:clock(t)
	local now = cast:hero(u)
	-- Beside the road and not beside the car, or every flick of the wheel would throw it about.
	local d, count = 0, 0
	for k = -4, 4 do
		d += cast:hero(math.max(u + k * 0.055 - 0.05, 0)).d
		count += 1
	end
	d /= count
	-- A leap ahead leaves it behind for a moment.
	local late = 0.34
	local before = cast:hero(math.max(u - late, 0))
	local behind = math.clamp(now.s - before.s - now.v * late, -0.9, 0.9) -- below zero while it speeds up
	local s = now.s + behind * self.options.lag * math.clamp((15 - t) / 1.2, 0, 1)
	local base = track:way(s, d)
	local sin, cos = math.sin(base.h), math.cos(base.h)
	local function out(p: vector): vector
		return v(base.x + p.x * cos + p.z * sin, p.y, base.z - p.x * sin + p.z * cos)
	end
	local real = track:way(now.s, now.d)
	local rsin, rcos = math.sin(now.h), math.cos(now.h)

	local n = #keys
	local i = 1
	while i < n - 1 and keys[i + 1].t <= t do
		i += 1
	end
	local function eyeOf(k: number): vector
		local key = keys[math.clamp(k, 1, n)]
		return if key.isRoom then key.eye else out(key.eye)
	end
	local function lookOf(k: number): vector
		local key = keys[math.clamp(k, 1, n)]
		if key.looksRoom then
			return key.look
		elseif key.isRoom then
			return v(real.x + key.look.x * rcos + key.look.z * rsin, key.look.y, real.z - key.look.x * rsin + key.look.z * rcos)
		end
		return out(key.look)
	end
	local a, b = keys[i], keys[i + 1]
	local long = b.t - a.t
	local x = math.clamp((t - a.t) / long, 0, 1)
	local x2, x3 = x * x, x * x * x
	local function flow(of: (number) -> any): any
		local p, q = of(i), of(i + 1)
		local function rate(k: number): any
			if keys[k].isStill or k == 1 or k == n then
				return p * 0
			end
			return (of(k + 1) - of(k - 1)) / (keys[k + 1].t - keys[k - 1].t)
		end
		return p * (2 * x3 - 3 * x2 + 1) + rate(i) * ((x3 - 2 * x2 + x) * long) + q * (3 * x2 - 2 * x3) + rate(i + 1) * ((x3 - x2) * long)
	end
	local eye, look = flow(eyeOf) :: vector, flow(lookOf) :: vector
	local lens = flow(function(k: number): number
		return keys[math.clamp(k, 1, n)].lens
	end) :: number

	local much = shake(t) * self.options.shake
	local q = u * 17
	eye += v(wander(q, 1), wander(q, 2), wander(q, 3)) * (much * 0.045)
	look += v(wander(q, 4), wander(q, 5), wander(q, 6)) * (much * 0.07)
	eye = v(eye.x, math.max(eye.y, 0.16), eye.z)
	-- Leans into the bends with the car, a little.
	local lean = math.clamp(now.side, -20, 20) * 0.0016 * math.clamp((16 - t) / 1, 0, 1)
	return eye, look, lens, lean + wander(q, 7) * much * 0.006
end

return Shots

--!strict
-- The two places that are not part of the endless road: a drift track, and a yard for gymkhana. Where the asphalt is, what
-- stands on it, and where the corners and the tasks are. Metres; x to the right, z ahead. No Roblox calls.
export type Spot = { x: number, z: number, h: number } -- h: heading, radians
export type Wall = { x: number, z: number, h: number, long: number, tall: number, deep: number, kind: string } -- long goes across the heading
export type Thing = { name: string, x: number, z: number, h: number } -- from Shared/Road/Kit; gives way
export type Corner = { s: number, side: number, x: number, z: number, h: number } -- where it is tightest; side: 1 for one to the right
export type Task = {
	kind: string, -- Gate, Donut, Smash, Slide or Stop
	text: string, x: number, z: number, h: number,
	wide: number, -- across; of a Donut, how far from the middle it may be
	long: number, -- of a Slide or a Stop, ahead
	count: number, -- turns, things or metres
}
export type Course = {
	id: string, name: string, start: Spot,
	half: number, -- of the track's width; 0 in a yard
	length: number, xs: { number }, zs: { number }, hs: { number }, step: number, -- the line in the middle of it, closed
	corners: { Corner }, tasks: { Task }, walls: { Wall }, things: { Thing }, lamps: { Spot },
	low: { number }, high: { number }, -- the corners of the land it is on: x, z
	near: { [number]: number }, -- by cell, the nearest place on the line
}

local Courses = {}
Courses.CELL = 8
Courses.KERB = 0.9

local STEP = 2

-- ---------------------------------------------------------------- The track

-- What the line goes through, one after the other, and back to the first.
local LINE = {
	{ 0, 0 }, { 0, 60 }, { 2, 120 }, { 24, 168 }, { 74, 184 }, { 116, 158 }, { 122, 108 }, { 148, 66 }, { 198, 60 }, { 236, 92 }, { 282, 108 }, { 326, 80 }, { 330, 28 }, { 290, -8 },
	{ 236, -10 }, { 190, -38 }, { 142, -62 }, { 96, -40 }, { 54, -52 }, { 16, -46 },
}
local HALF = 6.5

local function spline(a: number, b: number, c: number, d: number, t: number): number
	return 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t * t * t)
end

local function lineOf(points: { { number } }): ({ number }, { number }, { number }, number)
	local fine: { { number } } = {}
	local n = #points
	for i = 1, n do
		local a, b, c, d = points[(i - 2) % n + 1], points[i], points[i % n + 1], points[(i + 1) % n + 1]
		for k = 0, 39 do
			table.insert(fine, { spline(a[1], b[1], c[1], d[1], k / 40), spline(a[2], b[2], c[2], d[2], k / 40) })
		end
	end
	local whole = 0
	local far = { 0 }
	for i = 1, #fine do
		local a, b = fine[i], fine[i % #fine + 1]
		whole += math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		far[i + 1] = whole
	end
	-- The same line in even steps.
	local count = math.floor(whole / STEP)
	local step = whole / count
	local xs, zs, hs = {}, {}, {}
	local at = 1
	for i = 0, count - 1 do
		while far[at + 1] < i * step do
			at += 1
		end
		local t = (i * step - far[at]) / math.max(far[at + 1] - far[at], 1e-6)
		local a, b = fine[at], fine[at % #fine + 1]
		xs[i + 1], zs[i + 1] = a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t
	end
	for i = 1, count do
		local a, b = (i - 2) % count + 1, i % count + 1
		hs[i] = math.atan2(xs[b] - xs[a], zs[b] - zs[a])
	end
	return xs, zs, hs, step
end

local function between(a: number, b: number): number
	return (b - a + math.pi) % (2 * math.pi) - math.pi
end

local function cellOf(x: number, z: number): number
	return (x // Courses.CELL + 500) * 1000 + z // Courses.CELL + 500
end

-- Where a point is along the track: s, and d to the right of its middle.
function Courses.project(course: Course, x: number, z: number): (number, number)
	local xs, zs, hs = course.xs, course.zs, course.hs
	local n = #xs
	if n == 0 then
		return 0, 0
	end
	local guess = course.near[cellOf(x, z)]
	local best, least = 1, math.huge
	local function look(i: number)
		local k = (i - 1) % n + 1
		local dx, dz = x - xs[k], z - zs[k]
		local d = dx * dx + dz * dz
		if d < least then
			best, least = k, d
		end
	end
	if guess then
		for i = guess - 9, guess + 9 do
			look(i)
		end
	else
		for i = 1, n, 4 do
			look(i)
		end
		for i = best - 3, best + 3 do
			look(i)
		end
	end
	local dx, dz, h = x - xs[best], z - zs[best], hs[best]
	local along, aside = dx * math.sin(h) + dz * math.cos(h), dx * math.cos(h) - dz * math.sin(h)
	return ((best - 1) * course.step + along) % course.length, aside
end

-- A place along the track, d to the right of its middle.
function Courses.at(course: Course, s: number, d: number): (number, number, number)
	local n = #course.xs
	local f = (s % course.length) / course.step
	local i = math.floor(f)
	local t = f - i
	local a, b = i % n + 1, (i + 1) % n + 1
	local h = course.hs[a] + between(course.hs[a], course.hs[b]) * t
	return course.xs[a] + (course.xs[b] - course.xs[a]) * t + math.cos(h) * d, course.zs[a] + (course.zs[b] - course.zs[a]) * t - math.sin(h) * d, h
end

local function turnAt(hs: { number }, i: number, over: number): number
	local n = #hs
	return between(hs[(i - over - 1) % n + 1], hs[(i + over - 1) % n + 1])
end

local function track(): Course
	local xs, zs, hs, step = lineOf(LINE)
	local n = #xs
	local low, high = { math.huge, math.huge }, { -math.huge, -math.huge }
	for i = 1, n do
		low = { math.min(low[1], xs[i]), math.min(low[2], zs[i]) }
		high = { math.max(high[1], xs[i]), math.max(high[2], zs[i]) }
	end
	low, high = { low[1] - 60, low[2] - 60 }, { high[1] + 60, high[2] + 60 }
	local near: { [number]: number } = {}
	for x = low[1], high[1] + Courses.CELL, Courses.CELL do
		for z = low[2], high[2] + Courses.CELL, Courses.CELL do
			local cx, cz = (x // Courses.CELL + 0.5) * Courses.CELL, (z // Courses.CELL + 0.5) * Courses.CELL
			local best, least = 1, math.huge
			for i = 1, n do
				local d = (cx - xs[i]) ^ 2 + (cz - zs[i]) ^ 2
				if d < least then
					best, least = i, d
				end
			end
			near[cellOf(cx, cz)] = best
		end
	end
	local course: Course = {
		id = "Drift", name = "The loop", start = { x = xs[1], z = zs[1], h = hs[1] }, half = HALF, length = n * step, xs = xs, zs = zs, hs = hs, step = step,
		corners = {}, tasks = {}, walls = {}, things = {}, lamps = {}, low = low, high = high, near = near,
	}
	-- A corner is where the line turns more than just before and just after.
	for i = 1, n do
		local turn = math.abs(turnAt(hs, i, 5))
		if turn > 0.34 then
			local isMost = true
			for k = -12, 12 do
				local other = math.abs(turnAt(hs, (i + k - 1) % n + 1, 5))
				isMost = isMost and (other < turn or other == turn and k >= 0)
			end
			if isMost then
				table.insert(course.corners, { s = (i - 1) * step, side = if turnAt(hs, i, 5) > 0 then 1 else -1, x = xs[i], z = zs[i], h = hs[i] })
			end
		end
	end
	local function clear(x: number, z: number, room: number): boolean
		for i = 1, n do
			if (x - xs[i]) ^ 2 + (z - zs[i]) ^ 2 < room * room then
				return false
			end
		end
		return true
	end
	-- Barriers on both sides with a strip of grass before them; tires where somebody is sure to end up.
	local long = course.length / math.floor(course.length / 6)
	for s = 0, course.length - long / 2, long do
		for _, side in { -1, 1 } do
			local off = HALF + 7
			local x, z, h = Courses.at(course, s + long / 2, side * off)
			if clear(x, z, off - 0.8) then
				local i = math.floor((s + long / 2) / step) + 1
				local turn = turnAt(hs, i, 6) * side
				local stretch = 1 + math.max(0, -turnAt(hs, i, 2) * side / (4 * step) * off)
				table.insert(course.walls, { x = x, z = z, h = h + math.pi / 2, long = long * stretch + 0.3, tall = 0.95, deep = if turn < -0.35 then 1.1 else 0.5, kind = if turn < -0.35 then "Tires" else "Barrier" })
			end
		end
	end
	-- Two cones where a corner should be touched, and boards that say which way it goes.
	for _, corner in course.corners do
		for _, by in { -5, 0, 5 } do
			local x, z, h = Courses.at(course, corner.s + by, corner.side * (HALF + 1.5))
			table.insert(course.things, { name = "CourseCone", x = x, z = z, h = h })
		end
		for _, by in { -9, -3, 3 } do
			local x, z, h = Courses.at(course, corner.s + by, -corner.side * (HALF + 4.6))
			if clear(x, z, HALF + 3) then
				-- It looks back at whoever comes.
				table.insert(course.things, { name = if corner.side > 0 then "TurnRight" else "TurnLeft", x = x, z = z, h = h + math.pi + corner.side * 0.35 })
			end
		end
	end
	for s = 20, course.length - 30, 62 do
		for _, side in { 1, -1 } do
			local x, z, h = Courses.at(course, s, side * (HALF + 9))
			if clear(x, z, HALF + 8) then
				table.insert(course.lamps, { x = x, z = z, h = h - side * math.pi / 2 })
				break
			end
		end
	end
	return course
end

-- ---------------------------------------------------------------- The yard

local WIDE, DEEP = 150, 124 -- m
local LEFT, NEAR = 24, -30 -- where its first corner is

local function yard(): Course
	local course: Course = {
		id = "Gymkhana", name = "The yard", start = { x = LEFT + 14, z = NEAR + 12, h = 0 }, half = 0, length = 0, xs = {}, zs = {}, hs = {}, step = 1,
		corners = {}, tasks = {}, walls = {}, things = {}, lamps = {}, low = { LEFT, NEAR }, high = { LEFT + WIDE, NEAR + DEEP }, near = {},
	}
	local function at(x: number, z: number): (number, number)
		return LEFT + x, NEAR + z
	end
	local function cone(x: number, z: number)
		local cx, cz = at(x, z)
		table.insert(course.things, { name = "CourseCone", x = cx, z = cz, h = 0 })
	end
	local function task(kind: string, text: string, x: number, z: number, h: number, wide: number, long: number?, count: number?)
		local tx, tz = at(x, z)
		table.insert(course.tasks, { kind = kind, text = text, x = tx, z = tz, h = h, wide = wide, long = long or 0, count = count or 1 })
	end
	-- Two cones with a gap to go through.
	local function gate(text: string, x: number, z: number, h: number, wide: number)
		task("Gate", text, x, z, h, wide)
		for _, side in { -1, 1 } do
			cone(x + math.cos(h) * side * (wide / 2 + 0.3), z - math.sin(h) * side * (wide / 2 + 0.3))
		end
	end
	local function wall(kind: string, x: number, z: number, h: number, long: number, tall: number, deep: number)
		local wx, wz = at(x, z)
		table.insert(course.walls, { x = wx, z = wz, h = h, long = long, tall = tall, deep = deep, kind = kind })
	end
	local function box(x: number, z: number, h: number, high: number?)
		wall("Box", x, z, h, 12.2, 2.6 * (high or 1), 2.45)
	end

	-- All round.
	for x = 6, WIDE - 6, 12.4 do
		wall("Barrier", x, 0, 0, 12, 1, 0.5)
		wall("Barrier", x, DEEP, 0, 12, 1, 0.5)
	end
	for z = 6, DEEP - 6, 12.4 do
		wall("Barrier", 0, z, math.pi / 2, 12, 1, 0.5)
		wall("Barrier", WIDE, z, math.pi / 2, 12, 1, 0.5)
	end

	-- Off, and left and right between the cones.
	gate("Go!", 14, 24, 0, 6)
	gate("Weave through", 10.5, 42, 0, 5)
	gate("Weave through", 17.5, 58, 0, 5)
	gate("Weave through", 10.5, 74, 0, 5)
	gate("Weave through", 17.5, 90, 0.5, 5.5)
	-- Once round the barrel.
	task("Donut", "Donut round the barrels", 44, 102, 0, 15, 0, 1)
	-- Along the boxes, sideways.
	task("Slide", "Slide along the containers", 84, 104, math.pi / 2, 15, 46, 18)
	for i = 0, 2 do
		box(72 + i * 12.6, 117.5, 0, 1 + i % 2)
	end
	-- Crates to run over.
	task("Smash", "Smash 5 crates", 126, 84, math.pi, 30, 44, 5)
	for i, spot in { { 116, 98 }, { 131, 95 }, { 122, 88 }, { 136, 84 }, { 114, 79 }, { 128, 76 }, { 120, 68 }, { 135, 67 } } do
		local x, z = at(spot[1], spot[2])
		table.insert(course.things, { name = if i % 3 == 0 then "PalletStack" else "CrateStack", x = x, z = z, h = i * 0.7 })
	end
	-- Twice round, between high walls.
	task("Donut", "Two donuts, no less", 124, 34, 0, 15, 0, 2)
	box(144, 52, math.pi / 2, 2)
	box(144, 22, math.pi / 2)
	box(104, 7, 0)
	box(130, 7, 0, 2)
	-- Through the gap, which is not much wider than a car.
	task("Gate", "Thread the needle", 88, 30, -math.pi / 2, 4.4)
	box(88, 30 + 2.5 + 6.1, math.pi / 2, 2)
	box(88, 30 - 2.5 - 6.1, math.pi / 2)
	gate("Sharp right", 66, 40, -0.9, 6)
	task("Donut", "Once more, round the tires", 58, 66, 0, 14, 0, 1)
	task("Slide", "Slide back to the line", 46, 36, math.pi, 16, 34, 14)
	task("Stop", "Stop in the box", 32, 11, math.pi, 4.4, 7.5)
	-- What the donuts go round.
	for _, spot in { { 44, 102 }, { 124, 34 } } do
		for _, by in { { 0, 0 }, { 0.7, 0.2 }, { 0.3, -0.65 } } do
			local x, z = at(spot[1] + by[1], spot[2] + by[2])
			table.insert(course.things, { name = "Barrel", x = x, z = z, h = 0 })
		end
	end
	wall("Tires", 58, 66, 0, 1.6, 1.2, 1.6)
	box(88, 74, 0.5, 2)
	box(36, 74, math.pi / 2)
	for _, spot in { { 3, 3 }, { WIDE / 2, 3 }, { WIDE - 3, 3 }, { 3, DEEP - 3 }, { WIDE / 2, DEEP - 3 }, { WIDE - 3, DEEP - 3 } } do
		local x, z = at(spot[1], spot[2])
		table.insert(course.lamps, { x = x, z = z, h = math.atan2(LEFT + WIDE / 2 - x, NEAR + DEEP / 2 - z) })
	end
	return course
end

local known: { [string]: Course } = {}
function Courses.get(id: string): Course?
	if not known[id] then
		if id == "Drift" then
			known[id] = track()
		elseif id == "Gymkhana" then
			known[id] = yard()
		end
	end
	return known[id]
end

-- The ground there: height, grip, how much it holds back, and whether it is the course itself.
function Courses.ground(course: Course, x: number, z: number): (number, number, number, boolean)
	if course.half == 0 then
		local isIn = x > course.low[1] and x < course.high[1] and z > course.low[2] and z < course.high[2]
		return 0, if isIn then 1 else 0.6, if isIn then 0 else 0.03, isIn
	end
	local _, d = Courses.project(course, x, z)
	local isOn = math.abs(d) < course.half + Courses.KERB
	return 0, if isOn then 1 else 0.6, if isOn then 0 else 0.03, isOn
end

return Courses

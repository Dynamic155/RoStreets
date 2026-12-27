--!strict
--!native
--!optimize 2
-- The paint as a picture wrapped around the car: scratches, scuffs, chips and dirt are drawn on it.
-- The car is seen from five sides, each with its own area of the picture. Pure numbers; client/CarDamage shows it.
local Rng = require("../Road/Rng")

type View = { u: number, v: number, w: number, h: number } -- pixels
-- A pattern on the paint, as tools/livery.py writes it. palette: opacity and the share of each of three inks, for
-- each shade. A fourth ink, if there is one, fills what the others leave. runs: a shade in one byte and a length in two, over and over. inks: what colours it is printed in.
export type Livery = { size: number, palette: { number }, runs: buffer, inks: { { number } },
	pixels: buffer?, -- or a finished picture instead of all that: red, green, blue and opacity for every pixel
}
-- flake: how much the paint sparkles. pearl: the colour it turns to towards the top.
export type Finish = { flake: number, pearl: { number }? }
export type Rect = { x0: number, y0: number, x1: number, y1: number }

local Paintwork = {}
Paintwork.__index = Paintwork

local LEFT, RIGHT, TOP, FRONT, REAR = 1, 2, 3, 4, 5
local PRIMER = { 118, 118, 120 }
local METAL = { 176, 178, 182 }
local DIRT = { 104, 86, 64 }

-- low and high: the bounds of the body in m. axles: z of the wheels, for the dirt they throw up.
function Paintwork.new(size: number, low: vector, high: vector, color: { number }, axles: { number }, seed: number, livery: Livery?)
	local span = high - low
	local scale = math.min(size / span.z, size / (span.y * 3 + span.x), size / (span.x * 2)) * 0.985
	local long, wide, tall = math.floor(span.z * scale), math.floor(span.x * scale), math.floor(span.y * scale)
	local views: { View } = {
		{ u = 1, v = 1, w = long, h = tall },
		{ u = 1, v = tall + 3, w = long, h = tall },
		{ u = 1, v = tall * 2 + 5, w = long, h = wide },
		{ u = 1, v = tall * 2 + wide + 7, w = wide, h = tall },
		{ u = wide + 3, v = tall * 2 + wide + 7, w = wide, h = tall },
	}
	local base = buffer.create(size * size * 4)
	local self = setmetatable({
		fresh = nil :: buffer?, -- the paint without a scratch, unless it is one plain colour
		size = size,
		low = low,
		high = high,
		scale = scale,
		views = views,
		color = color,
		axles = axles,
		base = base, -- paint and scratches, without the dirt
		dirt = 0, -- 0 clean, 1 filthy
		rng = Rng.new(seed, 5),
		seed = seed % 97,
		changed = {} :: { Rect },
	}, Paintwork)
	self:paint(color, livery)
	return self
end

export type Paintwork = typeof(Paintwork.new(1, vector.zero, vector.one, { 0 }, { 0 }, 1))

-- A new coat all over. Whatever was on the old one is gone.
function Paintwork.paint(self: any, color: { number }, livery: Livery?, finish: Finish?)
	local size, base = self.size, self.base
	local count = size * size
	self.color = color
	local r, g, b = color[1], color[2], color[3]
	local pixel = bit32.bor(r, bit32.lshift(g, 8), bit32.lshift(b, 16), bit32.lshift(255, 24))
	-- One pixel, then two, then four.
	buffer.writeu32(base, 0, pixel)
	local done = 4
	while done < count * 4 do
		buffer.copy(base, done, base, 0, math.min(done, count * 4 - done))
		done *= 2
	end
	local pearl, flake = if finish then finish.pearl else nil, if finish then finish.flake else 0
	if pearl or flake > 0 then
		local specks = table.create(64, 0)
		for view, v: View in self.views do
			for y = v.v, v.v + v.h - 1 do
				-- From the sills to the roof, and from the middle of the car out to its sides.
				local t = (y - v.v) / v.h
				t = if view == TOP then 1 - math.abs(t * 2 - 1) * 0.35 else math.clamp(1.15 - t * 1.5, 0, 1)
				t = t * t * (3 - 2 * t) * 0.85
				-- Every shade a speck in this row can have, mixed beforehand.
				for k = 0, 63 do
					local spark = (k / 63 - 0.5) * flake
					local mixed = 255 * 16777216
					for c = 0, 2 do
						local plain = color[c + 1]
						if pearl then
							plain += (pearl[c + 1] - plain) * t
						end
						mixed += math.clamp(math.floor(plain * (1 + spark * 0.5) + spark * 26 + 0.5), 0, 255) * 256 ^ c
					end
					specks[k + 1] = mixed
				end
				local roll, at = y * 7919 + view, (y * size + v.u) * 4
				for _ = 1, v.w do
					roll = (roll * 16807 + 11) % 2147483647
					buffer.writeu32(base, at, specks[roll // 1024 % 64 + 1])
					at += 4
				end
			end
		end
	end
	if livery and livery.pixels then
		assert(livery.size == size, "the livery is drawn for another size of picture")
		-- Drawn the way each side is seen from outside. The right side, the top and the front lie the other way round here.
		local over = livery.pixels :: buffer
		for view, v: View in self.views do
			local step = if view == RIGHT or view == FRONT then -4 else 4
			for y = 0, v.h - 1 do
				local at = ((v.v + y) * size + v.u) * 4
				local from = ((v.v + (if view == TOP then v.h - 1 - y else y)) * size + v.u + (if step < 0 then v.w - 1 else 0)) * 4
				for _ = 1, v.w do
					local top = buffer.readu32(over, from)
					local a = bit32.rshift(top, 24)
					if a >= 254 then
						buffer.writeu32(base, at, bit32.bor(top, 0xFF000000))
					elseif a > 1 then
						local share = a / 255
						for c = 0, 2 do
							local under = buffer.readu8(base, at + c)
							buffer.writeu8(base, at + c, math.floor(under + (buffer.readu8(over, from + c) - under) * share + 0.5))
						end
					end
					at += 4
					from += step
				end
			end
		end
	elseif livery then
		assert(livery.size == size, "the livery is drawn for another size of picture")
		local palette, runs, inks = livery.palette, livery.runs, livery.inks
		local shades, cover = {} :: { { number } }, {} :: { number }
		for s = 0, #palette // 4 - 1 do
			local rest = inks[4]
			local total = math.max(palette[s * 4 + 2] + palette[s * 4 + 3] + palette[s * 4 + 4], if rest then 255 else 1)
			local mix = { 0, 0, 0 }
			if rest then
				local share = 1 - (palette[s * 4 + 2] + palette[s * 4 + 3] + palette[s * 4 + 4]) / total
				for c = 1, 3 do
					mix[c] += rest[c] * share
				end
			end
			for ink = 1, 3 do
				local share = palette[s * 4 + 1 + ink] / total
				for c = 1, 3 do
					mix[c] += inks[ink][c] * share
				end
			end
			shades[s + 1], cover[s + 1] = mix, palette[s * 4 + 1] / 255
		end
		local at = 0
		for i = 0, buffer.len(runs) - 3, 3 do
			local shade, length = buffer.readu8(runs, i) + 1, buffer.readu16(runs, i + 1)
			local a, mix = cover[shade], shades[shade]
			if a >= 1 then
				local whole = bit32.bor(math.round(mix[1]), bit32.lshift(math.round(mix[2]), 8), bit32.lshift(math.round(mix[3]), 16), bit32.lshift(255, 24))
				for k = at, math.min(at + length, count) - 1 do
					buffer.writeu32(base, k * 4, whole)
				end
			elseif a > 0 then
				for k = at, math.min(at + length, count) - 1 do
					for c = 0, 2 do
						local under = buffer.readu8(base, k * 4 + c)
						buffer.writeu8(base, k * 4 + c, math.round(under + (mix[c + 1] - under) * a))
					end
				end
			end
			at += length
		end
	end
	if livery or pearl or flake > 0 then
		local fresh = self.fresh or buffer.create(count * 4)
		buffer.copy(fresh, 0, base)
		self.fresh = fresh
	else
		self.fresh = nil
	end
	self.dirt = 0
	table.clear(self.changed)
	table.insert(self.changed, { x0 = 0, y0 = 0, x1 = size - 1, y1 = size - 1 })
end

-- Which side a surface belongs to.
function Paintwork.view(n: vector): number
	if n.y > 0.62 then
		return TOP
	elseif math.abs(n.x) * 1.15 > math.abs(n.z) then
		return if n.x < 0 then LEFT else RIGHT
	end
	return if n.z < 0 then FRONT else REAR
end

-- Where a point lies in the picture, in pixels.
function Paintwork.pixel(self: Paintwork, view: number, p: vector): (number, number)
	local v, s = self.views[view], self.scale
	local q = vector.clamp(p, self.low, self.high)
	if view == LEFT or view == RIGHT then
		return v.u + (q.z - self.low.z) * s, v.v + (self.high.y - q.y) * s
	elseif view == TOP then
		return v.u + (q.z - self.low.z) * s, v.v + (q.x - self.low.x) * s
	end
	return v.u + (q.x - self.low.x) * s, v.v + (self.high.y - q.y) * s
end

-- Picture coordinates (0 to 1), and which of them each corner of each face uses.
function Paintwork.wrap(self: Paintwork, positions: { vector }, normals: { vector }, faces: { { number } }): ({ vector }, { { number } })
	local out: { vector }, corners: { { number } }, known: { [number]: number } = {}, {}, {}
	for _, f in faces do
		local view = Paintwork.view(vector.normalize(normals[f[1]] + normals[f[2]] + normals[f[3]] + vector.create(0, 1e-5, 0)))
		local ids = { 0, 0, 0 }
		for c = 1, 3 do
			local key = f[c] * 8 + view
			local id = known[key]
			if not id then
				local x, y = self:pixel(view, positions[f[c]])
				id = #out + 1
				out[id] = vector.create(x / self.size, y / self.size, 0)
				known[key] = id
			end
			ids[c] = id
		end
		table.insert(corners, ids)
	end
	return out, corners
end

local function mark(self: Paintwork, left: number, above: number, right: number, below: number)
	local top = self.size - 1
	local x0: number, y0: number = math.clamp(math.floor(left), 0, top), math.clamp(math.floor(above), 0, top)
	local x1: number, y1: number = math.clamp(math.ceil(right), 0, top), math.clamp(math.ceil(below), 0, top)
	-- Overlapping areas become one.
	for _, r: Rect in self.changed do
		if x0 <= r.x1 + 4 and x1 >= r.x0 - 4 and y0 <= r.y1 + 4 and y1 >= r.y0 - 4 then
			r.x0, r.y0, r.x1, r.y1 = math.min(r.x0, x0), math.min(r.y0, y0), math.max(r.x1, x1), math.max(r.y1, y1)
			return
		end
	end
	table.insert(self.changed, { x0 = x0, y0 = y0, x1 = x1, y1 = y1 })
end

local function dab(base: buffer, size: number, x: number, y: number, color: { number }, a: number)
	local at = (y * size + x) * 4
	for c = 0, 2 do
		local old = buffer.readu8(base, at + c)
		buffer.writeu8(base, at + c, math.floor(old + (color[c + 1] - old) * a + 0.5))
	end
end

-- One line, soft at the edges and broken up along the way. Stays inside its side of the car.
local function line(self: Paintwork, view: number, x0: number, y0: number, x1: number, y1: number, width: number, color: { number }, strength: number, grain: number)
	local v, size, base = self.views[view], self.size, self.base
	local dx, dy = x1 - x0, y1 - y0
	local length = math.max(math.sqrt(dx * dx + dy * dy), 1)
	dx, dy = dx / length, dy / length
	local half = width / 2
	local seed = self.rng:next() * 200
	local reach = math.ceil(half + 0.5)
	for i = 0, math.floor(length) do
		local t = i / length
		-- Starts and stops thin, and skips.
		local press = math.min(t * 6, (1 - t) * 4, 1) * math.clamp(0.72 + math.noise(i * grain, seed) * 1.5, 0, 1)
		if press <= 0.02 then
			continue
		end
		local cx, cy = x0 + dx * i, y0 + dy * i + math.noise(i * 0.02, seed + 9) * 2
		for k = -reach, reach do
			local x, y = math.floor(cx - dy * k + 0.5), math.floor(cy + dx * k + 0.5)
			if x >= v.u and y >= v.v and x < v.u + v.w and y < v.v + v.h then
				local a = math.clamp(half + 0.5 - math.abs(k), 0, 1) * press * strength
				if a > 0 then
					dab(base, size, x, y, color, a)
				end
			end
		end
	end
	mark(self, math.min(x0, x1) - reach - 3, math.min(y0, y1) - reach - 3, math.max(x0, x1) + reach + 3, math.max(y0, y1) + reach + 3)
end

-- Something dragged along the body. along: which way it went, times how far, in m. height: half the size of the
-- patch that rubbed, m. strength: 0 to 1. from: the colour it left behind, if any.
function Paintwork.scrape(self: Paintwork, p: vector, n: vector, along: vector, height: number, strength: number, from: { number }?)
	local view = Paintwork.view(n)
	local x0, y0 = self:pixel(view, p)
	local x1, y1 = self:pixel(view, p + along)
	local rng, s = self.rng, self.scale
	local dx, dy = x1 - x0, y1 - y0
	local length = math.sqrt(dx * dx + dy * dy)
	if length < 2 then
		return
	end
	local nx, ny = -dy / length, dx / length
	local spread = height * s
	-- A smear first, then the scratches in it.
	if from then
		for _ = 1, math.ceil(2 + strength * 5) do
			local o, a, b = (rng:next() - 0.5) * 2 * spread, rng:next() * 0.4, 0.6 + rng:next() * 0.4
			line(self, view, x0 + dx * a + nx * o, y0 + dy * a + ny * o, x0 + dx * b + nx * o, y0 + dy * b + ny * o, (0.010 + rng:next() * 0.022) * s, from, 0.18 + 0.3 * strength, 0.05)
		end
	end
	for _ = 1, math.ceil(3 + strength * 12) do
		local o, a, b = (rng:next() - 0.5) * 2 * spread, rng:next() * 0.55, 0.45 + rng:next() * 0.55
		local ax, ay = x0 + dx * a + nx * o, y0 + dy * a + ny * o
		local bx, by = x0 + dx * b + nx * (o + (rng:next() - 0.5) * 3), y0 + dy * b + ny * (o + (rng:next() - 0.5) * 3)
		local isDeep = rng:next() < 0.2 + strength * 0.4
		line(self, view, ax, ay, bx, by, if isDeep then 1 + rng:next() * 1.6 else 0.8, if isDeep then METAL else PRIMER, (if isDeep then 0.85 else 0.5) * (0.55 + 0.45 * strength), 0.09)
	end
end

-- Paint that flaked off where the metal bent. radius in m.
function Paintwork.chip(self: Paintwork, p: vector, n: vector, radius: number, strength: number)
	local view = Paintwork.view(n)
	local v, s, size, base, seed = self.views[view], self.scale, self.size, self.base, self.rng:next() * 300
	local cx, cy = self:pixel(view, p)
	local r = radius * s
	for y = math.max(v.v, math.floor(cy - r)), math.min(v.v + v.h - 1, math.ceil(cy + r)) do
		for x = math.max(v.u, math.floor(cx - r)), math.min(v.u + v.w - 1, math.ceil(cx + r)) do
			local d = math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2) / r
			if d < 1 then
				-- Ragged flakes, denser in the middle, with a dark edge around bare metal.
				local rough = math.noise(x / s * 22, y / s * 22, seed) + 0.55 * math.noise(x / s * 70, y / s * 70, seed + 5)
				local open = rough - (0.62 - 0.42 * strength * (1 - d))
				if open > 0.10 then
					dab(base, size, x, y, METAL, 0.85)
				elseif open > 0 then
					dab(base, size, x, y, PRIMER, 0.8)
				elseif rough > 0.05 and d < 0.8 then
					dab(base, size, x, y, PRIMER, 0.16 * strength * (1 - d)) -- dulled
				end
			end
		end
	end
	mark(self, cx - r - 1, cy - r - 1, cx + r + 1, cy + r + 1)
end

-- Everything a hit does to the paint: flakes, and scratches in all directions. radius in m, strength 0 to 1.
function Paintwork.batter(self: Paintwork, p: vector, n: vector, radius: number, strength: number, from: { number }?)
	self:chip(p, n, radius, strength)
	local rng = self.rng
	-- Two directions within the surface.
	local a = vector.normalize(vector.cross(n, if math.abs(n.y) < 0.8 then vector.create(0, 1, 0) else vector.create(0, 0, 1)))
	local b = vector.cross(n, a)
	for _ = 1, math.ceil(2 + strength * 9) do
		local at = p + a * ((rng:next() - 0.5) * 1.7 * radius) + b * ((rng:next() - 0.5) * 1.1 * radius)
		local angle = (rng:next() - 0.5) * 1.6
		local way = a * math.cos(angle) + b * math.sin(angle)
		self:scrape(at, n, way * ((0.1 + rng:next() * 0.4) * radius), 0.02 + rng:next() * 0.05, strength * (0.3 + 0.7 * rng:next()), if rng:next() < 0.5 then from else nil)
	end
end

function Paintwork.setDirt(self: Paintwork, dirt: number)
	self.dirt = math.clamp(dirt, 0, 1)
end

function Paintwork.clean(self: Paintwork)
	local c = self.color
	local fresh = self.fresh
	if fresh then
		buffer.copy(self.base, 0, fresh)
	end
	local pixel = bit32.bor(c[1], bit32.lshift(c[2], 8), bit32.lshift(c[3], 16), bit32.lshift(255, 24))
	for i = 0, if fresh then -1 else self.size * self.size - 1 do
		buffer.writeu32(self.base, i * 4, pixel)
	end
	self.dirt = 0
	table.clear(self.changed)
	mark(self, 0, 0, self.size - 1, self.size - 1)
end

-- How much dirt settles where, 0 to 1 and beyond.
local function grime(self: Paintwork, view: number, x: number, y: number): number
	local v, s = self.views[view], self.scale
	local tall = self.high.y - self.low.y
	local a, b = (x - v.u) / s, (y - v.v) / s
	local rough = 0.5 + 0.55 * math.noise(a * 3.1 + self.seed, b * 3.1, view * 3) + 0.4 * math.noise(a * 13, b * 13 + self.seed, view * 3)
	if view == TOP then
		return 0.16 + 0.34 * rough
	end
	local low = b / tall -- 0 at the top, 1 at the sill
	local amount = 0.12 + 1.15 * low * low
	if view == LEFT or view == RIGHT then
		-- Fans of dirt behind each wheel.
		local z = self.low.z + a
		for _, axle in self.axles do
			local back = z - axle
			if back > 0.1 and back < 1.3 then
				amount += 0.75 * (1 - back / 1.3) * math.clamp(1.25 - (1 - low) * tall / (0.25 + back * 0.4), 0, 1)
			end
		end
	elseif view == REAR then
		amount += 0.35
	end
	return amount * (0.45 + 0.8 * rough)
end

-- The finished pixels of an area.
function Paintwork.compose(self: Paintwork, rect: Rect): buffer
	local w, h = rect.x1 - rect.x0 + 1, rect.y1 - rect.y0 + 1
	local out = buffer.create(w * h * 4)
	local size, base, dirt = self.size, self.base, self.dirt
	for row = 0, h - 1 do
		buffer.copy(out, row * w * 4, base, ((rect.y0 + row) * size + rect.x0) * 4, w * 4)
	end
	if dirt <= 0.01 then
		return out
	end
	for view, v in self.views do
		for y = math.max(rect.y0, v.v), math.min(rect.y1, v.v + v.h - 1) do
			for x = math.max(rect.x0, v.u), math.min(rect.x1, v.u + v.w - 1) do
				local a = math.clamp(grime(self, view, x, y) * dirt * 1.35 - 0.05, 0, 0.88)
				if a > 0.01 then
					dab(out, w, x - rect.x0, y - rect.y0, DIRT, a)
				end
			end
		end
	end
	return out
end

return Paintwork

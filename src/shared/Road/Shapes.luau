--!strict
-- The line a piece of road follows, in its own frame: x right, y up, z forward, starting at 0 going +z.
-- Bends ease in and out, so the steering never has to jump.
export type Path = {
	length: number,
	bend: number, -- total turn in radians, positive right
	rise: number,
	straight: boolean,
	xs: { number },
	zs: { number },
	headings: { number },
	step: number,
}

local Shapes = {}
local STEPS = 80

function Shapes.new(length: number, bend: number, rise: number): Path
	local xs, zs, headings = { 0 }, { 0 }, { 0 }
	local x, z, step = 0, 0, length / STEPS
	local function heading(t: number): number
		return bend * (t - math.sin(2 * math.pi * t) / (2 * math.pi))
	end
	for i = 1, STEPS do
		local middle = heading((i - 0.5) / STEPS)
		x += math.sin(middle) * step
		z += math.cos(middle) * step
		xs[i + 1], zs[i + 1], headings[i + 1] = x, z, heading(i / STEPS)
	end
	return {
		length = length, bend = bend, rise = rise, straight = bend == 0,
		xs = xs, zs = zs, headings = headings, step = step,
	}
end

function Shapes.height(path: Path, s: number): number
	local t = math.clamp(s / path.length, 0, 1)
	return path.rise * t * t * (3 - 2 * t)
end

-- The point at distance s along and d to the right. Returns x, y, z, heading.
function Shapes.at(path: Path, s: number, d: number): (number, number, number, number)
	local y = Shapes.height(path, s)
	if path.straight then
		return d, y, s, 0
	end
	local f = math.clamp(s / path.step, 0, STEPS)
	local i = math.min(math.floor(f), STEPS - 1)
	local t = f - i
	local h = path.headings[i + 1] + (path.headings[i + 2] - path.headings[i + 1]) * t
	local x = path.xs[i + 1] + (path.xs[i + 2] - path.xs[i + 1]) * t
	local z = path.zs[i + 1] + (path.zs[i + 2] - path.zs[i + 1]) * t
	return x + math.cos(h) * d, y, z - math.sin(h) * d, h
end

-- The nearest place on the line. Returns s, d, and s without limits, to tell whether the point lies past an end.
function Shapes.project(path: Path, x: number, z: number): (number, number, number)
	if path.straight then
		return math.clamp(z, 0, path.length), x, z
	end
	local best, bestDistance = 1, math.huge
	for i = 1, STEPS + 1, 4 do
		local dx, dz = x - path.xs[i], z - path.zs[i]
		local distance = dx * dx + dz * dz
		if distance < bestDistance then
			best, bestDistance = i, distance
		end
	end
	-- Newton steps along the tangent settle to well under a millimetre.
	local s = (best - 1) * path.step
	for _ = 1, 4 do
		local px, _, pz, h = Shapes.at(path, s, 0)
		local dx, dz = x - px, z - pz
		-- Outside a tight bend a step along the line moves the foot by less than that, inside it by more.
		local turn = path.bend / path.length * (1 - math.cos(2 * math.pi * s / path.length))
		local stretch = math.max(1 - turn * (dx * math.cos(h) - dz * math.sin(h)), 0.25)
		s = math.clamp(s + (dx * math.sin(h) + dz * math.cos(h)) / stretch, 0, path.length)
	end
	local px, _, pz, h = Shapes.at(path, s, 0)
	local dx, dz = x - px, z - pz
	local along = dx * math.sin(h) + dz * math.cos(h)
	return s, dx * math.cos(h) - dz * math.sin(h), s + along
end

return Shapes

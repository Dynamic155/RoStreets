--!strict
-- How the land lies beside the road in the scenic stretches: rock faces, cliffs over the sea, quays. Each lay is a list
-- of heights at the same distances from the road's edge, so two of them can be mixed and one runs into the next. Between
-- the distances the ground is straight, as the meshes are; what is seen and what the wheels feel is the same.
local Profiles = require("./Profiles")
local Shapes = require("./Shapes")

local Lays = {}

local PLAIN, EDGE = Profiles.PLAIN, Profiles.EDGE
Lays.SEA = -0.30 -- the level of the water
local BED = -1.4 -- the ground under it

-- Metres from the road's edge, then shares of the rest of the way out.
local NEAR = { 0, 1.2, 2.4, 3.6, 4.8, 6 }
local FAR = { 0.12, 0.25, 0.38, 0.50, 0.60, 0.70, 0.80, 0.90, 1 }
Lays.count = #NEAR + #FAR

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

function Lays.offset(i: number, room: number): number
	return if i <= #NEAR then NEAR[i] else 6 + (room - 6) * FAR[i - #NEAR]
end

-- A steep face that ends in a flat top, and comes down to the open country behind.
local function ridge(high: number, i: number, y: number): number
	if i <= #NEAR then
		return high * ({ 0, 0, 0.42, 0.72, 0.90, 1 })[i]
	end
	local out = FAR[i - #NEAR]
	return if out <= 0.5 then high * (1 + 0.10 * math.sin(out * 9)) else (high + 0.02) + (PLAIN - y - high) * smooth((out - 0.5) / 0.5)
end

-- Height at point i of a lay, above the road's own line, which is y above the world's zero. room: from the road's edge
-- to where the land ends. knoll: where the middle of a hairpin is, above the line, and how much of that counts here. full: the room there would be
-- beside a straight road.
local LAYS: { [string]: (i: number, y: number, room: number, knoll: number?, share: number?, full: number?) -> number } = {
	Fall = function(i, y, room)
		return (PLAIN - y) * smooth((Lays.offset(i, room) - 3) / (room - 3))
	end,
	Wall = function(i, y)
		return ridge(9, i, y)
	end,
	High = function(i, y)
		return ridge(12, i, y)
	end,
	Sea = function(i, y)
		if i <= #NEAR then
			return (BED - y) * ({ 0, 0, 0.10, 0.22, 0.38, 0.55 })[i]
		end
		return (BED - y) * math.min(1, 0.55 + FAR[i - #NEAR] * 1.6)
	end,
	-- Level ground for a house or two, or for a yard.
	Shelf = function(i, y)
		if i <= #NEAR or FAR[i - #NEAR] <= 0.7 then
			return 0
		end
		return (PLAIN - y) * (FAR[i - #NEAR] - 0.7) / 0.3
	end,
	Quay = function(i, y)
		return if i <= #NEAR or FAR[i - #NEAR] <= 0.6 then 0 else BED - y
	end,
	Knoll = function(i, y, room, knoll, share, full)
		-- Where the hairpin begins and ends this is the same as Fall, cut off where the other arm's begins.
		local out = Lays.offset(i, room)
		local fall = (PLAIN - y) * smooth((out - 3) / ((full or room) - 3))
		return fall + ((knoll or 0) * smooth((out - 1.2) / (room - 1.2)) - fall) * (share or 0)
	end,
}
LAYS.Yard = LAYS.Shelf

-- What each is made of, close to the road and further out.
Lays.materials = {
	Fall = { "Grass", "Grass" }, Wall = { "Rock", "Grass" }, High = { "Rock", "Grass" }, Sea = { "Rock", "Rock" }, Shelf = { "Grass", "Grass" },
	Yard = { "Plaza", "Plaza" }, Quay = { "Plaza", "Plaza" }, Knoll = { "Grass", "Grass" },
} :: { [string]: { string } }

export type Side = { from: string, to: string }

-- share: how far from the lay it begins with to the one it ends with, 0 to 1.
function Lays.height(side: Side, share: number, i: number, y: number, room: number, knoll: number?, weight: number?, full: number?): number
	local a = LAYS[side.from](i, y, room, knoll, weight, full)
	if side.from == side.to or share <= 0 then
		return a
	end
	return a + (LAYS[side.to](i, y, room, knoll, weight, full) - a) * math.min(share, 1)
end

-- The same at any distance out.
function Lays.at(side: Side, share: number, out: number, y: number, room: number, knoll: number?, weight: number?, full: number?): number
	if out <= 0 then
		return 0
	end
	local before, low = 0, 0
	for i = 2, Lays.count do
		local far = Lays.offset(i, room)
		if out <= far then
			low = Lays.height(side, share, i - 1, y, room, knoll, weight, full)
			return low + (Lays.height(side, share, i, y, room, knoll, weight, full) - low) * (out - before) / math.max(far - before, 1e-6)
		end
		before = far
	end
	return Lays.height(side, share, Lays.count, y, room, knoll, weight, full)
end

-- How far the land goes out beside the road at s. On the inside of a tight bend there is less room than elsewhere: no
-- further than the middle of the circle, nor past the half that belongs to the road coming back.
function Lays.reach(path: Shapes.Path, s: number, side: number): number
	if path.straight or side * path.bend < 0 or math.abs(path.bend) < 1 then
		return EDGE
	end
	local turn = math.abs(path.bend) / path.length * (1 - math.cos(2 * math.pi * s / path.length))
	local most = if turn < 1e-6 then EDGE else math.min(EDGE, 0.88 / turn)
	local x, _, z, h = Shapes.at(path, s, 0)
	local mx, _, mz, mh = Shapes.at(path, path.length / 2, 0)
	local away = (x - mx) * math.sin(mh) + (z - mz) * math.cos(mh)
	local toward = side * math.cos(h) * math.sin(mh) - side * math.sin(h) * math.cos(mh)
	if math.abs(toward) > 1e-4 and -away / toward > 0 then
		most = math.min(most, -away / toward * 0.985)
	end
	return most
end

return Lays

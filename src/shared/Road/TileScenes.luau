--!strict
-- The meshes of the scenic stretches: the land on either side, tunnels, and what holds up the big bridges.
local Lays = require("./Lays")
local Profiles = require("./Profiles")
local Route = require("./Route")
local Shapes = require("./Shapes")
local Surface = require("./Surface")

local TileScenes = {}
local v = vector.create
local NEAR_POINTS = 6 -- of a lay

-- From the module that builds everything else.
type Tools = {
	meshOf: (any, string) -> any,
	sweep: (any, string, Shapes.Path, number, number, number, (number) -> { { number } }) -> (),
	box: (any, string, number, number, number, number, number, number, number) -> (),
	guardRail: (any, Shapes.Path, number, number, number) -> (),
	slopeAt: (Shapes.Path, number, number) -> number,
}

local ROCKS = { Wall = true, High = true }
local DROPS = { Fall = true, Sea = true, Quay = true }

-- A flat piece of anything that faces the way it is told to.
local function plate(tools: Tools, tile: any, material: string, way: vector, ...: vector)
	local points = { ... }
	local normal = vector.zero
	for i = 3, #points do
		normal += vector.cross(points[i - 1] - points[1], points[i] - points[1])
	end
	if vector.magnitude(normal) < 1e-6 then
		return
	end
	normal = vector.normalize(normal)
	local isTurned = vector.dot(normal, way) < 0
	if isTurned then
		normal = -normal
	end
	local mesh = tools.meshOf(tile, material)
	local base = #mesh.positions
	for i, p in points do
		mesh.positions[base + i], mesh.normals[base + i] = p, normal
	end
	for i = 3, #points do
		if vector.magnitude(vector.cross(points[i - 1] - points[1], points[i] - points[1])) > 1e-6 then
			table.insert(mesh.faces, if isTurned then { base + 1, base + i, base + i - 1 } else { base + 1, base + i - 1, base + i })
		end
	end
end

-- A square bar from one point to another.
local function beam(tools: Tools, tile: any, material: string, a: vector, b: vector, thick: number, deep: number?)
	local along = vector.normalize(b - a)
	local side = vector.cross(along, if math.abs(along.y) > 0.98 then v(0, 0, 1) else v(0, 1, 0))
	side = vector.normalize(side) * (thick / 2)
	local up = vector.normalize(vector.cross(side, along)) * ((deep or thick) / 2)
	local function ring(p: vector): { vector }
		return { p + side + up, p + side - up, p - side - up, p - side + up }
	end
	local p, q = ring(a), ring(b)
	for i = 1, 4 do
		local j = i % 4 + 1
		plate(tools, tile, material, (p[i] + p[j]) / 2 - a, p[i], p[j], q[j], q[i])
	end
end

-- A skin along the road between s0 and s1. outline: {across, up} from the right foot over the top to the left one, to be
-- seen from inside.
local function shell(tools: Tools, tile: any, material: string, path: Shapes.Path, s0: number, s1: number, outline: { { number } })
	local count = if path.straight then math.max(1, math.ceil((s1 - s0) / 40)) else math.ceil((s1 - s0) / 5)
	local mesh = tools.meshOf(tile, material)
	local before: { number }? = nil
	for k = 0, count do
		local s = s0 + (s1 - s0) * k / count
		local ids = {}
		for i = 1, #outline - 1 do
			local a, b = outline[i], outline[i + 1]
			local run, rise = b[1] - a[1], b[2] - a[2]
			local long = math.sqrt(run * run + rise * rise)
			local ax, y, az, h = Shapes.at(path, s, a[1])
			local bx, _, bz = Shapes.at(path, s, b[1])
			local across, up = -rise / long, run / long
			local normal = v(across * math.cos(h), up, -across * math.sin(h))
			local n = #mesh.positions
			mesh.positions[n + 1], mesh.normals[n + 1] = v(ax, y + a[2], az), normal
			mesh.positions[n + 2], mesh.normals[n + 2] = v(bx, y + b[2], bz), normal
			table.insert(ids, n + 1)
			table.insert(ids, n + 2)
		end
		if before then
			for i = 1, #ids, 2 do
				local a, b, c, d = before[i], before[i + 1], ids[i], ids[i + 1]
				local p = mesh.positions
				for _, f in { { a, b, c }, { b, d, c } } do
					local cross = vector.cross(p[f[2]] - p[f[1]], p[f[3]] - p[f[1]])
					if vector.magnitude(cross) > 1e-6 then
						table.insert(mesh.faces, if vector.dot(cross, mesh.normals[a]) < 0 then { f[1], f[3], f[2] } else f)
					end
				end
			end
		end
		before = ids
	end
end

-- Something solid beside the road, in lengths that follow its bends.
local function solids(tools: Tools, tile: any, path: Shapes.Path, s0: number, s1: number, d: number, y: number, sx: number, sy: number, isWanted: ((number) -> boolean)?)
	local count = if path.straight and path.rise == 0 and not isWanted then math.max(1, math.ceil((s1 - s0) / 60)) else math.ceil((s1 - s0) / (if path.straight then 9 else 5))
	local span = (s1 - s0) / count
	for i = 1, count do
		local s = s0 + span * (i - 0.5)
		if isWanted and not isWanted(s) then
			continue
		end
		local x, h0, z, h = Shapes.at(path, s, d)
		table.insert(tile.boxes, { pitch = tools.slopeAt(path, s, span), x = x, y = h0 + y, z = z, heading = h, sx = sx, sy = sy, sz = span * (1 + math.abs(path.bend) * 0.2) + 0.3, isGround = false })
	end
end

local function land(tools: Tools, tile: any, piece: Route.Piece, profile: Profiles.Profile, step: number)
	local path = piece.path
	local outer = Profiles.outer(profile)
	for _, side in { -1, 1 } do
		local isInside = piece.part == "Hairpin" and side * path.bend > 0
		local lay = if side < 0 then piece.left :: Lays.Side else piece.right :: Lays.Side
		local stuff = Lays.materials[if lay.to == "Fall" then lay.from else lay.to]
		-- High up the earth does not hold on so steep a slope.
		local isSteep = lay.to == "Fall" and lay.from == "Fall" and piece.frame.y > 9
		local function strip(material: string, from: number, to: number)
			tools.sweep(tile, material, path, 0, path.length, step, function(s: number)
				local room = Lays.reach(path, s, side) - outer
				local list = {}
				for i = from, to do
					local out = math.max(Lays.offset(i, room), 0.001) -- under a bridge's edge, not on it
					local point = { side * (outer + out), Surface.land(piece, profile, s, side * (outer + out)) :: number }
					table.insert(list, if side > 0 then #list + 1 else 1, point)
				end
				return list
			end)
		end
		strip(stuff[1], 1, NEAR_POINTS)
		strip(if isSteep then "Rock" else stuff[2], NEAR_POINTS, Lays.count)

		if isInside then
			-- The middle of the hairpin, closed with a fan.
			local rim: { vector } = {}
			local middle = vector.zero
			for i = 0, math.ceil(path.length / 2.5) do
				local s = path.length * i / math.ceil(path.length / 2.5)
				local reach = Lays.reach(path, s, side)
				local x, _, z = Shapes.at(path, s, side * reach)
				rim[i + 1] = v(x, Shapes.height(path, s) + (Surface.land(piece, profile, s, side * reach) :: number), z)
				middle += rim[i + 1]
			end
			middle /= #rim
			for i = 1, #rim do
				plate(tools, tile, "Turf", v(0, 1, 0), middle, rim[i], rim[i % #rim + 1])
			end
		end

		-- A car stops at a rock face, and a rail keeps it from the edge.
		local function isRock(s: number): boolean
			return (Surface.land(piece, profile, s, side * (outer + 4)) :: number) > 1.0
		end
		if ROCKS[lay.from] or ROCKS[lay.to] then
			-- Its foot is where the rock begins to rise, or a car would climb it first.
			solids(tools, tile, path, 0, path.length, side * (outer + 1.25 + 1), 3, 2, 8, isRock)
		end
		local isEdge = isInside or (DROPS[lay.from] and DROPS[lay.to])
		if profile.median == 0 and isEdge and (piece.frame.y > 2 or path.rise ~= 0) then
			tools.guardRail(tile, path, side * (outer - 0.2), 0, path.length)
		end
	end
end

-- Where the road goes in under the mountain, and where it comes out.
local function tunnel(tools: Tools, tile: any, piece: Route.Piece, profile: Profiles.Profile)
	local path = piece.path
	local outer = Profiles.outer(profile)
	local isIn, isOut = piece.part == "TunnelIn", piece.part == "TunnelOut"
	local s0, s1 = if isIn then path.length * 0.66 else 0, if isOut then path.length * 0.34 else path.length
	local w = outer + 0.25
	local high = 12
	local crown = { { w, 4.4 }, { w - 1.2, 6.2 }, { w - 3.2, 7.3 }, { 0, 7.7 }, { 3.2 - w, 7.3 }, { 1.2 - w, 6.2 }, { -w, 4.4 } }
	shell(tools, tile, "TunnelTile", path, s0, s1, { { w, 0 }, { w, 3.0 } })
	shell(tools, tile, "TunnelTile", path, s0, s1, { { -w, 3.0 }, { -w, 0 } })
	shell(tools, tile, "TunnelRoof", path, s0, s1, { { w, 3.0 }, crown[1], crown[2], crown[3], crown[4], crown[5], crown[6], crown[7], { -w, 3.0 } })
	-- The mountain over it.
	tools.sweep(tile, "Turf", path, s0, s1, if path.straight then s1 - s0 else 5, function()
		return { { -outer - 6, high }, { -outer * 0.4, high + 1.4 }, { outer * 0.4, high + 1.4 }, { outer + 6, high } }
	end)
	for _, side in { -1, 1 } do
		solids(tools, tile, path, s0, s1, side * (w + 0.5), 2.5, 1, 5)
	end
	solids(tools, tile, path, s0, s1, 0, 8.2, w * 2, 1)

	if isIn or isOut then
		local s = if isIn then s0 else s1
		local way = if isIn then v(0, 0, -1) else v(0, 0, 1) -- these pieces are straight
		local far, top = outer + 6.6, high + 1.9
		local z = s + way.z * 0.5
		local function p(d: number, y: number): vector
			return v(d, y, z)
		end
		plate(tools, tile, "Portal", way, p(w, 0), p(far, 0), p(far, top), p(w, top))
		plate(tools, tile, "Portal", way, p(-w, 0), p(-far, 0), p(-far, top), p(-w, top))
		for i = 1, #crown - 1 do
			local a, b = crown[i], crown[i + 1]
			plate(tools, tile, "Portal", way, p(a[1], a[2]), p(b[1], b[2]), p(b[1], top), p(a[1], top))
		end
		-- As thick as it looks, with a lip round the opening.
		local ring = { { w, 0 }, crown[1], crown[2], crown[3], crown[4], crown[5], crown[6], crown[7], { -w, 0 } }
		shell(tools, tile, "Portal", path, math.min(s, z), math.max(s, z), ring)
		tools.box(tile, "Portal", 0, top + 0.15, s, 0, far * 2 + 0.6, 0.5, 1.8)
		for i = 1, #ring - 1 do
			beam(tools, tile, "TunnelTile", p(ring[i][1], ring[i][2]) + way * 0.08, p(ring[i + 1][1], ring[i + 1][2]) + way * 0.08, 0.35, 0.35)
		end
		for _, side in { -1, 1 } do
			table.insert(tile.boxes, { x = side * (w + far) / 2, y = 5, z = z, heading = 0, sx = far - w, sy = 10, sz = 1, isGround = false })
		end
	end
end

local function bridge(tools: Tools, tile: any, piece: Route.Piece, profile: Profiles.Profile)
	local path, y = piece.path, piece.frame.y
	local long, outer = path.length, Profiles.outer(profile)
	-- The river's bed under the road.
	tools.sweep(tile, "Bed", path, 0, long, 5, function(s: number)
		local bank = math.min(s, long - s)
		local h = -1.7 + (0.3 - y) * math.min(1, bank / 25)
		return { { -outer - 0.5, h }, { outer + 0.5, h } }
	end)
	tools.box(tile, "Barrier", 0, -0.80, long / 2, 0, outer * 2 + 0.5, 1.5, long)
	for _, side in { -1, 1 } do
		tools.box(tile, "Barrier", side * (outer + 0.15), 0.12, long / 2, 0, 0.3, 0.36, long)
		if profile.median == 0 then
			tools.guardRail(tile, path, side * (outer - 0.2), 0, long)
		end
	end
	local foot = -y - 1.5
	local edge = outer + 1.0

	local function tower(z: number, top: number, material: string, thick: number)
		for _, side in { -1, 1 } do
			tools.box(tile, material, side * edge, (top + foot) / 2, z, 0, thick, top - foot, thick * 1.5)
			tools.box(tile, "Barrier", side * edge, foot + 1.6, z, 0, thick * 2.2, 3.2, thick * 3)
			table.insert(tile.boxes, { x = side * edge, y = 3, z = z, heading = 0, sx = thick, sy = 8, sz = thick * 1.5, isGround = false })
		end
	end

	if piece.part == "BridgeHung" then
		local z0, z1, top, low = long * 0.23, long * 0.77, 25, 3.2
		for _, z in { z0, z1 } do
			tower(z, top + 1, "SteelRed", 1.5)
			for _, h in { 9.5, 17, 24 } do
				tools.box(tile, "SteelRed", 0, h, z, 0, edge * 2, 1.3, 1.1)
			end
		end
		local function sag(z: number): number
			if z < z0 then
				return 1 + (top - 1) * (z / z0) ^ 1.25
			elseif z > z1 then
				return 1 + (top - 1) * ((long - z) / (long - z1)) ^ 1.25
			end
			local t = (z - (z0 + z1) / 2) / ((z1 - z0) / 2)
			return low + (top - low) * t * t
		end
		for _, side in { -1, 1 } do
			local count = 36
			for i = 0, count - 1 do
				local a, b = long * i / count, long * (i + 1) / count
				beam(tools, tile, "SteelRed", v(side * edge, sag(a), a), v(side * edge, sag(b), b), 0.42)
				if i > 0 and sag(a) > 1.8 then
					beam(tools, tile, "Cable", v(side * edge, 0, a), v(side * edge, sag(a), a), 0.09)
				end
			end
		end
	elseif piece.part == "BridgeArched" then
		local z0, z1, top = long * 0.10, long * 0.90, 19
		local function rise(z: number): number
			local t = (z - (z0 + z1) / 2) / ((z1 - z0) / 2)
			return -1 + (top + 1) * (1 - t * t)
		end
		for _, z in { z0, z1 } do
			tower(z, 0.6, "Barrier", 2)
		end
		local count = 22
		for _, side in { -1, 1 } do
			for i = 0, count - 1 do
				local a, b = z0 + (z1 - z0) * i / count, z0 + (z1 - z0) * (i + 1) / count
				beam(tools, tile, "SteelGreen", v(side * edge, rise(a), a), v(side * edge, rise(b), b), 0.8, 1.1)
				if i > 0 and rise(a) > 1 then
					beam(tools, tile, "SteelGreen", v(side * edge, 0, a), v(side * edge, rise(a), a), 0.18)
				end
			end
		end
		for i = 0, count do
			local a = z0 + (z1 - z0) * i / count
			if rise(a) > 8.5 then
				beam(tools, tile, "SteelGreen", v(-edge, rise(a), a), v(edge, rise(a), a), 0.45)
				local b = a + (z1 - z0) / count
				if rise(b) > 8.5 then
					beam(tools, tile, "SteelGreen", v(-edge, rise(a), a), v(edge, rise(b), b), 0.25)
				end
			end
		end
	elseif piece.part == "BridgePlain" then
		-- Nothing above the road: only what holds it up.
		for k = 1, 3 do
			tower(long * (k - 0.5) / 3, -0.8, "Barrier", 1.8)
			tools.box(tile, "Barrier", 0, -2.4, long * (k - 0.5) / 3, 0, edge * 2 + 1.8, 1.8, 2.6)
		end
	else
		-- One tall frame in the middle, and a fan of cables either way.
		local z, top = long / 2, 38
		for _, side in { -1, 1 } do
			beam(tools, tile, "Barrier", v(side * (edge + 0.6), foot, z), v(side * (edge + 0.6), 9, z), 1.9, 2.8)
			beam(tools, tile, "Barrier", v(side * (edge + 0.6), 8.5, z), v(side * 1.0, top, z), 1.7, 2.4)
			table.insert(tile.boxes, { x = side * (edge + 0.6), y = 3, z = z, heading = 0, sx = 1.9, sy = 8, sz = 2.8, isGround = false })
			for i = 1, 9 do
				for _, way in { -1, 1 } do
					beam(tools, tile, "SteelWhite", v(side * (1.1 + (9 - i) * 0.12), top - 1 - (9 - i) * 1.3, z), v(side * (outer + 0.4), 0.2, z + way * (6 + i * 8.6)), 0.16)
				end
			end
		end
		tools.box(tile, "Barrier", 0, top - 3, z, 0, 3.2, 8, 2.2)
		tools.box(tile, "Barrier", 0, 9, z, 0, edge * 2 + 1.2, 1.3, 1.8)
		for _, k in { 0.22, 0.78 } do
			tower(long * k, -0.8, "Barrier", 1.6)
		end
	end
	for _, side in if piece.isLaid then {} else { -1, 1 } do
		table.insert(tile.water, { x = side * 280, y = Lays.SEA - y, z = long / 2, heading = 0, sx = 560, sz = long - 30 })
	end
end

local WIDE = 560 -- m a sheet of water goes out

local function sea(tile: any, piece: Route.Piece, profile: Profiles.Profile)
	local path, side = piece.path, piece.sceneSide
	local lay = if side < 0 then piece.left :: Lays.Side else piece.right :: Lays.Side
	local y = Lays.SEA - piece.frame.y
	local outer = Profiles.outer(profile)
	if lay.from == "Fall" or lay.to == "Fall" then
		-- The shore comes in to the road at a slant, or goes away from it again.
		local isStart = lay.from == "Fall"
		local x, _, z, h = Shapes.at(path, if isStart then path.length else 0, side * (outer + 12))
		local slant = h - side * math.rad(48) * (if isStart then 1 else -1)
		local back = if isStart then -1 else 1
		local fx, fz = math.sin(slant), math.cos(slant)
		-- Out to sea is to the side of that line.
		local ox, oz = math.cos(slant) * side, -math.sin(slant) * side
		table.insert(tile.water, { x = x + fx * back * WIDE / 2 + ox * WIDE / 2, y = y, z = z + fz * back * WIDE / 2 + oz * WIDE / 2, heading = slant, sx = WIDE, sz = WIDE })
		return
	end
	local count = if path.straight then 1 else 4
	local span = path.length / count
	for i = 1, count do
		local s = span * (i - 0.5)
		local x, _, z, h = Shapes.at(path, s, side * (outer + 5 + WIDE / 2))
		-- Round the outside of a bend the far end has a longer way to go.
		local extra = if side * path.bend < 0 then WIDE * math.abs(path.bend) / count * 1.3 else 6
		table.insert(tile.water, { x = x, y = y, z = z, heading = h, sx = WIDE, sz = math.min(span + extra, WIDE) })
	end
end

function TileScenes.build(tools: Tools, tile: any, piece: Route.Piece, profile: Profiles.Profile)
	local path, part = piece.path, piece.part or ""
	local left, right = piece.left :: Lays.Side, piece.right :: Lays.Side
	local isEven = path.straight and path.rise == 0 and left.from == left.to and right.from == right.to and string.sub(part, 1, 6) ~= "Bridge"
	land(tools, tile, piece, profile, if isEven then path.length elseif part == "Hairpin" then 2.5 else 5)
	if string.sub(part, 1, 6) == "Tunnel" then
		tunnel(tools, tile, piece, profile)
	elseif string.sub(part, 1, 6) == "Bridge" then
		bridge(tools, tile, piece, profile)
	elseif piece.scene == "Coast" then
		sea(tile, piece, profile)
	end
end

return TileScenes

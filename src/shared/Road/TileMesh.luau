--!strict
-- Turns a piece of road into meshes and collision boxes. Car frame, metres, relative to the piece's start.
local Profiles = require("./Profiles")
local Route = require("./Route")
local Shapes = require("./Shapes")
local Surface = require("./Surface")
local TileScenes = require("./TileScenes")

export type Mesh = { positions: { vector }, normals: { vector }, faces: { { number } } }
export type Box = { x: number, y: number, z: number, heading: number, sx: number, sy: number, sz: number, isGround: boolean, pitch: number? }
export type Sheet = { x: number, y: number, z: number, heading: number, sx: number, sz: number }
export type Tile = { meshes: { [string]: Mesh }, boxes: { Box }, water: { Sheet } }

local TileMesh = {}
local v = vector.create
local PAINT_LIFT = 0.02
local KERB, EDGE = Profiles.KERB_WIDTH, Profiles.EDGE

local function meshOf(tile: Tile, material: string): Mesh
	local mesh = tile.meshes[material]
	if not mesh then
		mesh = { positions = {}, normals = {}, faces = {} }
		tile.meshes[material] = mesh
	end
	return mesh
end

-- A flat triangle or quad. Faces that lie on the ground always end up facing the sky.
local function face(tile: Tile, material: string, isGround: boolean, ...: vector)
	local points = { ... }
	local normal = vector.cross(points[2] - points[1], points[3] - points[1])
	if vector.magnitude(normal) < 1e-6 and #points == 4 then
		normal = vector.cross(points[3] - points[1], points[4] - points[1])
	end
	if vector.magnitude(normal) < 1e-6 then
		return
	end
	normal = vector.normalize(normal)
	if isGround and normal.y < 0 then
		normal = -normal
		local flipped: { vector } = {}
		for i = #points, 1, -1 do
			table.insert(flipped, points[i])
		end
		points = flipped
	end
	local mesh = meshOf(tile, material)
	local base = #mesh.positions
	for i, p in points do
		mesh.positions[base + i], mesh.normals[base + i] = p, normal
	end
	for i = 3, #points do
		local a, b, c = points[1], points[i - 1], points[i]
		if vector.magnitude(vector.cross(b - a, c - a)) > 1e-6 then
			table.insert(mesh.faces, { base + 1, base + i - 1, base + i })
		end
	end
end

local function box(tile: Tile, material: string, x: number, y: number, z: number, heading: number, sx: number, sy: number, sz: number)
	local s, c = math.sin(heading), math.cos(heading)
	local function p(a: number, b: number, d: number): vector
		local lx, lz = a * sx / 2, d * sz / 2
		return v(x + lx * c + lz * s, y + b * sy / 2, z - lx * s + lz * c)
	end
	face(tile, material, false, p(-1, 1, -1), p(-1, 1, 1), p(1, 1, 1), p(1, 1, -1))
	face(tile, material, false, p(-1, -1, 1), p(-1, 1, 1), p(-1, 1, -1), p(-1, -1, -1))
	face(tile, material, false, p(1, -1, -1), p(1, 1, -1), p(1, 1, 1), p(1, -1, 1))
	face(tile, material, false, p(-1, -1, -1), p(-1, 1, -1), p(1, 1, -1), p(1, -1, -1))
	face(tile, material, false, p(1, -1, 1), p(1, 1, 1), p(-1, 1, 1), p(-1, -1, 1))
end

-- Sweeps lines along a path. rows(s) gives the points across the road at s as {d, height above the line}.
-- Neighbouring stations share smooth normals along the road, so hills and bends shade evenly.
local function sweep(tile: Tile, material: string, path: Shapes.Path, from: number, to: number, step: number, rows: (number) -> { { number } })
	local count = math.max(1, math.ceil((to - from) / step - 1e-6))
	local mesh = meshOf(tile, material)
	local previous: { number }? = nil
	for i = 0, count do
		local s = from + (to - from) * i / count
		local across = rows(s)
		local slope = (Shapes.height(path, s + 0.5) - Shapes.height(path, s - 0.5))
		local ids = {}
		for j = 1, #across - 1 do
			local a, b = across[j], across[j + 1]
			local ax, y, az, h = Shapes.at(path, s, a[1])
			local bx, _, bz = Shapes.at(path, s, b[1])
			local run, rise = b[1] - a[1], b[2] - a[2]
			local length = math.max(math.sqrt(run * run + rise * rise), 1e-6)
			local up, out = run / length, -rise / length
			if run < 0 then
				up, out = -up, -out
			end
			local normal = vector.normalize(v(out * math.cos(h) - slope * math.sin(h) * up, up + 1e-4, -out * math.sin(h) - slope * math.cos(h) * up))
			local n = #mesh.positions
			mesh.positions[n + 1], mesh.normals[n + 1] = v(ax, y + a[2], az), normal
			mesh.positions[n + 2], mesh.normals[n + 2] = v(bx, y + b[2], bz), normal
			table.insert(ids, n + 1)
			table.insert(ids, n + 2)
		end
		if previous then
			for j = 1, #ids, 2 do
				local a, b, c, d = previous[j], previous[j + 1], ids[j], ids[j + 1]
				local first: { number }, second: { number } = { a, c, b }, { b, c, d }
				if across[(j + 1) // 2 + 1][1] < across[(j + 1) // 2][1] then
					first, second = { a, b, c }, { b, d, c }
				end
				for _, f in { first, second } do
					local p, q, r = mesh.positions[f[1]], mesh.positions[f[2]], mesh.positions[f[3]]
					if vector.magnitude(vector.cross(q - p, r - p)) > 1e-5 then
						table.insert(mesh.faces, f)
					end
				end
			end
		end
		previous = ids
	end
end

-- A painted line at distance d, solid or dashed.
local function line(tile: Tile, material: string, path: Shapes.Path, d: (number) -> number?, width: number, from: number, to: number, on: number, off: number)
	local s = from
	while s < to - 0.2 do
		local stop = if off > 0 then math.min(s + on, to) else to
		local a, b = d(s), d(stop)
		if a and b then
			sweep(tile, material, path, s, stop, 4, function(t: number)
				local x = d(t) or b
				return { { x - width / 2, PAINT_LIFT }, { x + width / 2, PAINT_LIFT } }
			end)
		end
		s = stop + off
	end
end

-- How steeply the line climbs across a span around s, in radians.
local function slopeAt(path: Shapes.Path, s: number, span: number): number
	return math.atan((Shapes.height(path, s + span / 2) - Shapes.height(path, s - span / 2)) / span)
end

local function guardRail(tile: Tile, path: Shapes.Path, d: number, from: number, to: number)
	local out = math.sign(d)
	sweep(tile, "Rail", path, from, to, 4, function()
		local f = d - out * 0.06
		if out > 0 then
			return { { f, 0.42 }, { f - 0.05, 0.47 }, { f, 0.54 }, { f - 0.05, 0.61 }, { f, 0.68 }, { f - 0.05, 0.73 }, { f, 0.78 }, { d, 0.78 } }
		end
		return { { d, 0.78 }, { f, 0.78 }, { f + 0.05, 0.73 }, { f, 0.68 }, { f + 0.05, 0.61 }, { f, 0.54 }, { f + 0.05, 0.47 }, { f, 0.42 } }
	end)
	-- The side facing away from the road.
	sweep(tile, "Rail", path, from, to, 4, function()
		return if out > 0 then { { d, 0.78 }, { d + 0.001, 0.42 } } else { { d - 0.001, 0.42 }, { d, 0.78 } }
	end)
	local posts = math.max(1, math.floor((to - from) / 4))
	for i = 0, posts do
		local s = from + (to - from) * i / posts
		if i < posts or to < path.length - 0.1 then
			local x, y, z, h = Shapes.at(path, s, d + out * 0.05)
			box(tile, "Rail", x, y + 0.32, z, h, 0.1, 0.9, 0.12)
		end
	end
	local spans = math.max(1, math.ceil((to - from) / 9))
	for i = 1, spans do
		local s = from + (to - from) * (i - 0.5) / spans
		local x, y, z, h = Shapes.at(path, s, d)
		table.insert(tile.boxes, { pitch = slopeAt(path, s, (to - from) / spans), x = x, y = y + 0.4, z = z, heading = h, sx = 0.25, sy = 0.9, sz = (to - from) / spans + 0.2, isGround = false })
	end
end

local function groundBoxes(tile: Tile, path: Shapes.Path, half: number, drop: number)
	local spans = if path.straight and path.rise == 0 then 1 else math.ceil(path.length / 9)
	for i = 1, spans do
		local s, span = path.length * (i - 0.5) / spans, path.length / spans
		local x, y, z, h = Shapes.at(path, s, 0)
		local middle = (Shapes.height(path, s + span / 2) + Shapes.height(path, s - span / 2)) / 2
		-- Between the ends of a span the road bows up to a few centimetres away from the straight box.
		y = math.min(y, middle)
		table.insert(tile.boxes, { pitch = slopeAt(path, s, span), x = x, y = y - 1 - drop, z = z, heading = h, sx = half * 2, sy = 2, sz = span + 0.6, isGround = true })
	end
end

local function buildRoad(tile: Tile, piece: Route.Piece)
	local path = piece.path
	local isChange = piece.kind == "Change"
	local from, to = Profiles.list[piece.profile], Profiles.list[piece.toProfile]
	local function at(s: number): Profiles.Profile
		return if isChange then Profiles.blend(from, to, math.clamp(s / path.length, 0, 1)) else from
	end
	local step = if path.straight and path.rise == 0 and not isChange then path.length elseif isChange then 4 elseif piece.part == "Hairpin" then 2.5 else 5
	local y0 = piece.frame.y

	-- Splits a change of road in the middle, where the ground beside it changes too.
	local halves = if isChange then { { 0, path.length / 2, piece.profile }, { path.length / 2, path.length, piece.toProfile } } else { { 0, path.length, piece.profile } }
	sweep(tile, "Asphalt", path, 0, path.length, step, function(s: number)
		local a = Profiles.asphalt(at(s))
		return { { -a, 0 }, { 0, 0 }, { a, 0 } }
	end)
	for _, half in halves do
		local name = half[3] :: any
		local isCity = name == "City"
		for _, side in { -1, 1 } do
			local function strip(material: string, points: (Profiles.Profile, number) -> { { number } })
				sweep(tile, material, path, half[1] :: any, half[2] :: any, step, function(s: number)
					local list = points(at(s), y0 + Shapes.height(path, s))
					if side < 0 then
						local mirrored = {}
						for i = #list, 1, -1 do
							table.insert(mirrored, { -list[i][1], list[i][2] })
						end
						return mirrored
					end
					return list
				end)
			end
			if from.kerb > 0 or to.kerb > 0 then
				strip("Kerb", function(p)
					local a = Profiles.asphalt(p)
					return { { a, 0 }, { a + 0.05, p.kerb }, { a + KERB, p.kerb } }
				end)
			end
			strip(if isCity then "Walk" else "Gravel", function(p)
				local a = Profiles.asphalt(p) + (if from.kerb > 0 or to.kerb > 0 then KERB else 0)
				return { { a, p.kerb }, { Profiles.outer(p), p.kerb } }
			end)
			if piece.kind ~= "Exit" and not piece.scene then
				strip(if isCity then "Plaza" else "Grass", function(p, y)
					local o = Profiles.outer(p)
					if isCity then
						return { { o, p.kerb }, { EDGE, p.kerb } }
					end
					local list = {}
					for i = 0, 6 do
						local d = o + (EDGE - o) * i / 6
						table.insert(list, { d, Surface.section(p, d, y, false) })
					end
					return list
				end)
			end
		end
	end

	-- Paint.
	local highway = piece.profile == "Highway" and not isChange
	local width = if highway then 0.18 else 0.13
	for _, side in { -1, 1 } do
		if piece.profile == "Ramp" or not isChange or from.median == 0 then
			line(tile, "PaintYellow", path, function(s)
				local p = at(s)
				return side * (Profiles.asphalt(p) - math.min(p.shoulder, 2.4) + (if p.kerb > 0.06 then 1.9 else 0.1))
			end, width, 0, path.length, 1, 0)
		else
			line(tile, "PaintYellow", path, function(s)
				local p = at(s)
				return side * (Profiles.asphalt(p) - p.shoulder + 0.1)
			end, width, 0, path.length, 1, 0)
		end
		local lanes = math.max(from.lanes, to.lanes)
		for lane = 1, math.ceil(lanes) - 1 do
			line(tile, "PaintWhite", path, function(s)
				local p = at(s)
				-- A lane that is still opening has no line yet.
				return if p.lanes > lane + 0.6 then side * (p.median / 2 + lane * p.laneWidth) else nil
			end, width, 1.5, path.length, 3, 6)
		end
		if highway or (isChange and math.max(from.median, to.median) > 0) then
			line(tile, "PaintWhite", path, function(s)
				local p = at(s)
				return if p.median > 0.8 then side * (p.median / 2 - 0.3) else nil
			end, width, 0, path.length, 4, 0)
		end
	end
	if piece.profile == "City" and not isChange then
		for _, d in { -0.12, 0.12 } do
			line(tile, "PaintWhite", path, function() return d end, 0.1, 0, path.length, 1, 0)
		end
	elseif piece.profile == "Rural" and not isChange then
		-- No overtaking over hills and through tight bends.
		if path.rise ~= 0 or math.abs(path.bend) > 0.6 then
			line(tile, "PaintWhite", path, function() return 0 end, 0.13, 0, path.length, 1, 0)
		else
			line(tile, "PaintWhite", path, function() return 0 end, 0.13, 1.5, path.length, 3, 6)
		end
	end

	-- Barrier between the directions, and rails.
	if highway then
		sweep(tile, "Barrier", path, 0, path.length, step, function()
			return { { -0.32, 0 }, { -0.29, 0.08 }, { -0.14, 0.28 }, { -0.08, 0.84 }, { 0.08, 0.84 }, { 0.14, 0.28 }, { 0.29, 0.08 }, { 0.32, 0 } }
		end)
		local spans = if path.straight and path.rise == 0 then 1 else math.ceil(path.length / 9)
		for i = 1, spans do
			local x, y, z, h = Shapes.at(path, path.length * (i - 0.5) / spans, 0)
			table.insert(tile.boxes, { pitch = slopeAt(path, path.length * (i - 0.5) / spans, path.length / spans), x = x, y = y + 0.42, z = z, heading = h, sx = 0.5, sy = 0.84, sz = path.length / spans + 0.2, isGround = false })
		end
		local d = Profiles.outer(from) - 0.35
		local hand = if piece.side then math.sign((piece :: any).sideX) else 0
		local isTunnel = piece.part ~= nil and string.sub(piece.part, 1, 6) == "Tunnel"
		for _, side in { -1, 1 } do
			if side ~= hand and not isTunnel then
				guardRail(tile, path, side * d, 0, path.length)
			end
		end
	elseif piece.profile == "Rural" and path.rise ~= 0 and not piece.scene then
		for _, side in { -1, 1 } do
			guardRail(tile, path, side * (Profiles.outer(from) - 0.2), 0, path.length)
		end
	end

	if piece.scene then
		TileScenes.build({ meshOf = meshOf, sweep = sweep, box = box, guardRail = guardRail, slopeAt = slopeAt }, tile, piece, from)
	end
	-- Beside a cliff there is nothing to rest on.
	groundBoxes(tile, path, if piece.scene then Profiles.outer(from) + 0.8 else EDGE, if piece.scene then 0.10 else 0.06)
end

local function buildExit(tile: Tile, piece: Route.Piece)
	buildRoad(tile, piece)
	local side = piece.side :: Shapes.Path
	local sideX = (piece :: any).sideX :: number
	local highway, ramp = Profiles.list.Highway, Profiles.list.Ramp
	local wide = Profiles.asphalt(ramp)
	local hand = math.sign(sideX)
	local local_: Tile = { meshes = {}, boxes = {}, water = {} }

	sweep(local_, "Asphalt", side, 0, side.length, 5, function()
		return { { -wide, 0.006 }, { wide, 0.006 } }
	end)
	for _, s in { -1, 1 } do
		-- Starts where the slip road has left the highway's own lanes and shoulder.
		local start = 0
		for t = 0, side.length, 2 do
			local x = Shapes.at(side, t, s * (wide - ramp.shoulder))
			if math.abs(x + sideX) > Profiles.asphalt(highway) - highway.shoulder + 0.3 then
				start = t
				break
			end
		end
		line(local_, "PaintYellow", side, function() return s * (wide - ramp.shoulder + 0.1) end, 0.14, start, side.length, 1, 0)
	end
	for material, mesh in local_.meshes do
		local target = meshOf(tile, material)
		local base = #target.positions
		for i, p in mesh.positions do
			target.positions[base + i] = p + v(sideX, 0, Route.EXIT_START)
			target.normals[base + i] = mesh.normals[i]
		end
		for _, f in mesh.faces do
			table.insert(target.faces, { base + f[1], base + f[2], base + f[3] })
		end
	end

	-- The ground beside an exit follows the real surface, tucked just under the slip road.
	local outer = Profiles.outer(highway)
	for _, s in { -1, 1 } do
		sweep(tile, "Grass", piece.path, 0, piece.path.length, 3, function(z: number)
			local list = {}
			for i = 0, 24 do
				local d = s * (outer + (EDGE - outer) * i / 24)
				local sample = Surface.sample(piece, d, math.clamp(z, 0.01, piece.path.length - 0.01)) :: Surface.Sample
				local h = sample.height - piece.frame.y - (if sample.isRoad then 0.05 else 0)
				table.insert(list, if s > 0 then #list + 1 else 1, { d, h })
			end
			return list
		end)
	end
	local d = Profiles.outer(highway) - 0.35
	guardRail(tile, piece.path, hand * d, 0, 18)
	guardRail(tile, piece.path, hand * d, 128, piece.path.length)
end

local function buildCross(tile: Tile, piece: Route.Piece, leftHand: boolean)
	local profile = Profiles.list[piece.profile]
	local hw, half, r = Profiles.asphalt(profile), piece.half, piece.corner
	local isCity = piece.profile == "City"

	-- a runs across, b along, both from the middle; k turns an arm to its place.
	local function spot(k: number, a: number, h: number, b: number): vector
		for _ = 1, k do
			a, b = b, -a
		end
		return v(a, h, b + half)
	end
	local function flat(material: string, k: number, h: number, a0: number, a1: number, b0: number, b1: number)
		face(tile, material, true, spot(k, a0, h, b0), spot(k, a0, h, b1), spot(k, a1, h, b1), spot(k, a1, h, b0))
	end

	flat("Asphalt", 0, 0, -hw, hw, -hw, hw)
	for k = 0, 3 do
		flat("Asphalt", k, 0, -hw, hw, hw, half)

		-- One corner: the rounded edge, a kerb and the pavement behind it.
		local ring: { { number } } = { { half, hw } }
		for i = 0, 10 do
			local t = i / 10 * math.pi / 2
			table.insert(ring, { hw + r - r * math.sin(t), hw + r - r * math.cos(t) })
		end
		table.insert(ring, { hw, half })
		local function inset(i: number, by: number): (number, number)
			local p = ring[i]
			if i == 1 then
				return half, hw + by
			elseif i == #ring then
				return hw + by, half
			end
			local dx, dz = hw + r - p[1], hw + r - p[2]
			return p[1] + dx / r * by, p[2] + dz / r * by
		end
		local walkTo = if isCity then nil else KERB + profile.walk
		for i = 1, #ring - 1 do
			local a, b = ring[i], ring[i + 1]
			face(tile, "Asphalt", true, spot(k, hw, 0, hw), spot(k, a[1], 0, a[2]), spot(k, b[1], 0, b[2]))
			local function band(material: string, d0: number, h0: number, d1: number, h1: number)
				local a0x, a0z = inset(i, d0)
				local b0x, b0z = inset(i + 1, d0)
				local a1x, a1z = inset(i, d1)
				local b1x, b1z = inset(i + 1, d1)
				face(tile, material, true, spot(k, a0x, h0, a0z), spot(k, b0x, h0, b0z), spot(k, b1x, h1, b1z), spot(k, a1x, h1, a1z))
			end
			local innerX, innerZ, nextX, nextZ
			if isCity then
				band("Kerb", 0, 0, 0.05, profile.kerb)
				band("Kerb", 0.05, profile.kerb, KERB, profile.kerb)
				innerX, innerZ = inset(i, KERB)
				nextX, nextZ = inset(i + 1, KERB)
				face(tile, "Walk", true, spot(k, half, profile.kerb, half), spot(k, innerX, profile.kerb, innerZ), spot(k, nextX, profile.kerb, nextZ))
			else
				band("Gravel", 0, 0, walkTo :: number, 0)
				innerX, innerZ = inset(i, walkTo :: number)
				nextX, nextZ = inset(i + 1, walkTo :: number)
				face(tile, "Grass", true, spot(k, half, 0, half), spot(k, innerX, 0, innerZ), spot(k, nextX, 0, nextZ))
			end
		end

		-- Zebra stripes, and a line for traffic coming in to stop at.
		if isCity then
			local a = -hw + 0.6
			while a < hw - 0.7 do
				flat("PaintWhite", k, PAINT_LIFT, a, a + 0.5, half - 4.6, half - 1.8)
				a += 1.05
			end
		end
		if isCity or k % 2 == 1 then
			-- Seen from the middle looking out along the arm, traffic that keeps left comes in on the right.
			local inward = if leftHand then 1 else -1
			local a0, a1 = 0.2, hw - (if isCity then 0.4 else 1)
			flat("PaintWhite", k, PAINT_LIFT, inward * a0, inward * a1, half - 1.1, half - 0.65)
		end
	end
	table.insert(tile.boxes, { x = 0, y = -1.06, z = half, heading = 0, sx = half * 2, sy = 2, sz = half * 2, isGround = true })
end

function TileMesh.build(piece: Route.Piece, leftHand: boolean): Tile
	local tile: Tile = { meshes = {}, boxes = {}, water = {} }
	if piece.kind == "Cross" then
		buildCross(tile, piece, leftHand)
	elseif piece.kind == "Exit" then
		buildExit(tile, piece)
	else
		buildRoad(tile, piece)
	end
	return tile
end

return TileMesh

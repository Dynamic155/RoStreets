--!strict
-- The city around the road of the opening film: a district behind the houses of the street, and a sea of towers and lamps
-- down in the valley. It is all in a few big meshes, sorted by what lights them, so that tens of thousands of windows
-- cost no more than a handful of parts. No Roblox calls. Metres, in the frame of Track; heights are above the valley.
local Rng = require("../Road/Rng")
local Track = require("./Track")

local City = {}

export type Mesh = { positions: { vector }, normals: { vector }, faces: { { number } } }
-- kind: Wall1 or Wall2, or what shines: Warm or White.
export type Block = { kind: string, mesh: Mesh }

local v = vector.create
local CELL = 540 -- m; a mesh may not be larger than about 570
local MOST = 9000 -- faces in one mesh
local FLOOR = 3.4 -- m
local VALLEY = -0.4
local HIGH = Track.HIGH - 0.45

local function quad(mesh: Mesh, a: vector, b: vector, c: vector, d: vector, way: vector)
	local n = #mesh.positions
	mesh.positions[n + 1], mesh.positions[n + 2], mesh.positions[n + 3], mesh.positions[n + 4] = a, b, c, d
	mesh.normals[n + 1], mesh.normals[n + 2], mesh.normals[n + 3], mesh.normals[n + 4] = way, way, way, way
	if vector.dot(vector.cross(b - a, c - a), way) < 0 then
		table.insert(mesh.faces, { n + 1, n + 3, n + 2 })
		table.insert(mesh.faces, { n + 1, n + 4, n + 3 })
	else
		table.insert(mesh.faces, { n + 1, n + 2, n + 3 })
		table.insert(mesh.faces, { n + 1, n + 3, n + 4 })
	end
end

-- track: from Track. share: 0 to 1, how much of it. Returns the meshes, and where red lamps burn on the highest roofs.
function City.build(track: any, share: number): ({ Block }, { vector })
	local rng = Rng.new(4021, 5)
	local cells: { [string]: Mesh } = {}
	local order: { string } = {}
	local parts: { [string]: number } = {}
	local beacons: { vector } = {}
	local origin = track:at(track.out - 190, 0)
	local function meshFor(kind: string, x: number, z: number): Mesh
		local place = `{kind}/{math.floor((x - origin.x) / CELL)}/{math.floor((z - origin.z) / CELL + 0.5)}`
		local key = `{place}/{parts[place] or 0}`
		if cells[key] and #cells[key].faces > MOST then
			parts[place] = (parts[place] or 0) + 1
			key = `{place}/{parts[place]}`
		end
		local mesh: Mesh = cells[key] or { positions = {}, normals = {}, faces = {} }
		if not cells[key] then
			cells[key] = mesh
			table.insert(order, key)
		end
		return mesh
	end

	-- The line that is driven, to keep clear of and to measure from.
	local line: { any } = {}
	for s = -60, track.length + 90, 15 do
		local p: any = track:at(s, 0)
		table.insert(line, p)
	end
	local function away(x: number, z: number): (number, number)
		local best, at = math.huge, 0
		for i, p in line do
			local far = (p.x - x) ^ 2 + (p.z - z) ^ 2
			if far < best then
				best, at = far, i
			end
		end
		return math.sqrt(best), -60 + (at - 1) * 15
	end

	-- A tower. From far away only its lights are seen, so those that are far have fewer and larger ones.
	local function tower(x: number, z: number, turn: number, w: number, d: number, base: number, high: number, far: number)
		local s, c = math.sin(turn), math.cos(turn)
		local right, ahead = v(c, 0, -s), v(s, 0, c)
		local wall = `Wall{rng:int(1, 2)}`
		local mood = rng:next()
		local glow = if mood < 0.66 then "Warm" else "White"
		local busy = rng:range(0.16, 0.5) -- how many are still up
		local function box(cx: number, cz: number, bw: number, bd: number, from: number, to: number, hasWindows: boolean)
			local middle = v(cx, 0, cz)
			local mesh = meshFor(wall, x, z)
			local function corner(a: number, b: number, y: number): vector
				return middle + right * (a * bw / 2) + ahead * (b * bd / 2) + v(0, y, 0)
			end
			quad(mesh, corner(-1, -1, to), corner(1, -1, to), corner(1, 1, to), corner(-1, 1, to), v(0, 1, 0))
			for _, side in { { ahead, right, bw, bd }, { -ahead, -right, bw, bd }, { right, -ahead, bd, bw }, { -right, ahead, bd, bw } } do
				local out, along, long, deep = side[1] :: any, side[2] :: any, side[3] :: any, side[4] :: any
				local front = middle + out * (deep / 2)
				local a, b = front - along * (long / 2), front + along * (long / 2)
				quad(mesh, a + v(0, from, 0), b + v(0, from, 0), b + v(0, to, 0), a + v(0, to, 0), out)
				if not hasWindows then
					continue
				end
				-- Rows of windows. A lit one is often a few rooms wide.
				local step = if far > 520 then 2 else 1
				local tall, room = FLOOR * step, (if far > 520 then 5.5 elseif far > 260 then 3.6 else 2.6)
				local rows, columns = math.floor((to - from - 3) / tall), math.floor((long - 1.6) / room)
				for row = 0, rows - 1 do
					local column = 0
					while column < columns do
						local wide = if rng:chance(0.3) then rng:int(2, 4) else 1
						wide = math.min(wide, columns - column)
						if rng:next() < busy * share then
							local kind = if rng:chance(0.12) then "White" else glow
							local l0 = -long / 2 + 0.8 + column * room + room * 0.14
							local l1 = -long / 2 + 0.8 + (column + wide) * room - room * 0.14
							local y0 = from + 3 + row * tall + tall * 0.2
							local y1 = y0 + math.min(tall * 0.5, 2.6)
							local f = front + out * 0.12
							quad(meshFor(kind, x, z), f + along * l0 + v(0, y0, 0), f + along * l1 + v(0, y0, 0), f + along * l1 + v(0, y1, 0), f + along * l0 + v(0, y1, 0), out)
						end
						column += wide
					end
				end
			end
		end
		local steps = if high > 60 and rng:chance(0.5) then 2 else 1
		if steps == 2 then
			local cut = high * rng:range(0.55, 0.8)
			box(x, z, w, d, base, base + cut, true)
			box(x, z, w * 0.68, d * 0.68, base + cut, base + high, true)
		else
			box(x, z, w, d, base, base + high, true)
		end
		-- Something on the roof, and on the tallest a red lamp.
		box(x + rng:range(-3, 3), z + rng:range(-3, 3), 4, 4, base + high, base + high + 3, false)
		if high > 85 then
			box(x, z, 0.5, 0.5, base + high + 3, base + high + 9, false)
			table.insert(beacons, v(x, base + high + 9.4, z))
		end
	end

	-- Behind the houses of the street, on its own level. The way to the mountain is kept clear.
	for s = -20, track.into - 45, 34 do
		for _, side in { -1, 1 } do
			for row = 0, 2 do
				if math.abs(s - track.cross) < 24 or rng:next() > 0.35 + 0.65 * share then
					continue
				end
				local d = side * (60 + row * 46 + rng:range(-5, 5))
				local p = track:at(s + rng:range(-5, 5), d)
				local high = rng:range(24, 46) + row * 14 + (if rng:chance(0.25) then rng:range(20, 55) else 0)
				tower(p.x, p.z, p.h, rng:range(18, 27), rng:range(16, 24), HIGH, high, 120 + row * 60)
			end
		end
	end
	-- And at the far end of it, behind the garage.
	for d = -130, 130, 30 do
		local p = track:at(-46 - rng:range(0, 14), d)
		tower(p.x, p.z, p.h, rng:range(18, 26), rng:range(16, 24), HIGH, rng:range(26, 80), 150)
	end

	-- The valley, block by block, in streets that all run the same way. Tallest in the middle of town, ahead and to the
	-- left of the bridge.
	local bridge = track:at(track.out + 40, 0)
	local way = bridge.h
	local fx, fz, rx, rz = math.sin(way), math.cos(way), math.cos(way), -math.sin(way)
	local GRID, ROAD = 62, 16
	for a = -3, 16 do
		for b = -9, 8 do
			local along, across = a * GRID + 20, b * GRID + 31
			local x, z = bridge.x + fx * along + rx * across, bridge.z + fz * along + rz * across
			local near, s = away(x, z)
			-- Not into the hill, the works or the piers of the bridge.
			if (s < track.out + 6 and near < 330) or (s > track.corner - 42 and near < 118) or near < 84 or (a < -1 and math.abs(across) < 330) then
				continue
			end
			local far = math.sqrt(along * along + across * across)
			local core = math.exp(-((along - 420) ^ 2 + (across + 150) ^ 2) / 90000) + 0.7 * math.exp(-((along - 330) ^ 2 + (across - 330) ^ 2) / 40000)
			local count = if far < 380 and rng:chance(0.55) then 2 else 1
			if rng:next() > 0.45 + 0.55 * share then
				count = 0
			end
			for k = 1, count do
				local room = GRID - ROAD
				local w = if count == 2 then room / 2 - 2 else rng:range(24, room - 4)
				local off = if count == 2 then (k - 1.5) * (room / 2 + 1) else 0
				local high = rng:range(10, 30) + core * rng:range(30, 125) + (if rng:chance(0.05) then 40 * core else 0)
				-- Close by they stay below the road, so that it has its view.
				if near < 150 then
					high = math.min(high, 22 + (near - 84) * 0.3)
				end
				tower(x + rx * off, z + rz * off, way, w, rng:range(22, room - 4), VALLEY, high, far)
			end
		end
	end
	-- Street lamps, as one sees them from above: beads on strings.
	for a = -3, 16 do
		for across = -560, 540, 27 do
			local along = a * GRID - 11
			local x, z = bridge.x + fx * along + rx * across, bridge.z + fz * along + rz * across
			local near, s = away(x, z)
			if near > 26 and not (s < track.out + 6 and near < 330) and not (s > track.corner - 42 and near < 90) and rng:next() < 0.35 + 0.65 * share then
				local y, r = 6, 0.55
				quad(meshFor("Warm", x, z), v(x - r, y, z - r), v(x + r, y, z - r), v(x + r, y, z + r), v(x - r, y, z + r), v(0, 1, 0))
			end
		end
	end

	local out: { Block } = {}
	for _, key: string in order do
		table.insert(out, { kind = string.match(key, "^[^/]+") :: string, mesh = cells[key] })
	end
	return out, beacons
end

return City

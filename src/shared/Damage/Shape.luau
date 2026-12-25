--!strict
--!native
--!optimize 2
-- The numbers behind a mesh, in metres in the car's own frame (Roblox axes: forward is -z), so that it can be bent.
export type Shape = {
	positions: { vector },
	normals: { vector },
	faces: { { number } },
	low: vector,
	high: vector,
	uvs: { vector }?,
	corners: { { number } }?, -- which of the uvs each face uses
}

local Shape = {}
local HEADER = 32

-- Reads what tools/car_export.py writes.
function Shape.decode(data: buffer): Shape
	local corners, triangles = buffer.readu32(data, 0), buffer.readu32(data, 4)
	local low = vector.create(buffer.readf32(data, 8), buffer.readf32(data, 12), buffer.readf32(data, 16))
	local size = vector.create(buffer.readf32(data, 20), buffer.readf32(data, 24), buffer.readf32(data, 28))
	local positions: { vector }, normals: { vector }, faces: { { number } } = {}, {}, {}
	local at = HEADER
	local scale = size / 65535
	for i = 1, corners do
		positions[i] = low + scale * vector.create(buffer.readu16(data, at), buffer.readu16(data, at + 2), buffer.readu16(data, at + 4))
		at += 6
	end
	for i = 1, corners do
		normals[i] = vector.normalize(vector.create(buffer.readi8(data, at), buffer.readi8(data, at + 1), buffer.readi8(data, at + 2)))
		at += 3
	end
	for i = 1, triangles do
		faces[i] = { buffer.readu16(data, at) + 1, buffer.readu16(data, at + 2) + 1, buffer.readu16(data, at + 4) + 1 }
		at += 6
	end
	return { positions = positions, normals = normals, faces = faces, low = low, high = low + size, uvs = nil, corners = nil }
end

-- Splits long edges, because a big flat triangle cannot bend. Neighbours split a shared edge at the same spot,
-- so no cracks open up.
function Shape.refine(shape: Shape, longest: number, most: number): Shape
	local positions, normals, faces = table.clone(shape.positions), table.clone(shape.normals), shape.faces
	local limit = longest * longest
	for _ = 1, 5 do
		local middles: { [number]: number } = {}
		local function middle(a: number, b: number): number?
			local d = positions[a] - positions[b]
			if vector.dot(d, d) <= limit then
				return nil
			end
			local key = math.min(a, b) * 100000 + math.max(a, b)
			local found = middles[key]
			if not found then
				found = #positions + 1
				positions[found] = (positions[a] + positions[b]) / 2
				local n = normals[a] + normals[b]
				normals[found] = if vector.magnitude(n) > 0.1 then vector.normalize(n) else normals[a]
				middles[key] = found
			end
			return found
		end
		local out: { { number } } = {}
		local didSplit = false
		for _, f in faces do
			local a, b, c = f[1], f[2], f[3]
			local ab, bc, ca = middle(a, b), middle(b, c), middle(c, a)
			-- Turn the triangle so that the split edges come first.
			if not ab and (bc or ca) then
				if bc then
					a, b, c, ab, bc, ca = b, c, a, bc, ca, ab
				else
					a, b, c, ab, bc, ca = c, a, b, ca, ab, bc
				end
			end
			if ab and not bc and ca then
				a, b, c, ab, bc, ca = c, a, b, ca, ab, bc
			end
			if not ab then
				table.insert(out, f)
				continue
			end
			didSplit = true
			if bc and ca then
				table.insert(out, { a, ab, ca })
				table.insert(out, { ab, b, bc })
				table.insert(out, { ca, bc, c })
				table.insert(out, { ab, bc, ca })
			elseif bc then
				table.insert(out, { ab, b, bc })
				table.insert(out, { a, ab, bc })
				table.insert(out, { a, bc, c })
			else
				table.insert(out, { a, ab, c })
				table.insert(out, { ab, b, c })
			end
		end
		if #out > most then
			break
		end
		faces = out
		if not didSplit then
			break
		end
	end
	return { positions = positions, normals = normals, faces = faces, low = shape.low, high = shape.high, uvs = nil, corners = nil }
end

return Shape

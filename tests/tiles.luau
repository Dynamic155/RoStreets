-- Builds the mesh of every kind of road piece and compares it with the surface the wheels feel.
-- Run from the repo root: luau tests/tiles.luau
local Route = require("../src/shared/Road/Route")
local Rng = require("../src/shared/Road/Rng")
local Surface = require("../src/shared/Road/Surface")
local TileMesh = require("../src/shared/Road/TileMesh")

local seen, count, triangles, worst, worstKey, upside = {}, 0, 0, 0, "", 0
local GROUND = { Asphalt = true, Walk = true, Gravel = true, Plaza = true, Grass = true }
for world = 1, 40 do
	local rng = Rng.new(world, 5)
	local piece = Route.start(world)
	for _ = 1, 80 do
		if not seen[piece.key] then
			seen[piece.key] = true
			count += 1
			local tile = TileMesh.build(piece, true)
			local size = 0
			for material, mesh in tile.meshes do
				size += #mesh.faces
				assert(#mesh.positions < 60000 and #mesh.faces < 20000, piece.key .. " is over Roblox's mesh limits")
				for _, f in mesh.faces do
					local a, b, c = mesh.positions[f[1]], mesh.positions[f[2]], mesh.positions[f[3]]
					local n = vector.cross(b - a, c - a)
					if vector.dot(n, mesh.normals[f[1]]) <= 0 then
						upside += 1
					end
					if GROUND[material] then
						local m = (a + b + c) / 3
						local s = Surface.sample(piece, m.x, m.z)
						if s then
							local gap = math.abs(s.height - piece.frame.y - m.y)
							if gap > worst then worst, worstKey = gap, piece.key .. " " .. material end
						end
					end
				end
			end
			triangles += size
			print(string.format("     %-26s %6d triangles %3d boxes", piece.key, size, #tile.boxes))
		end
		piece = Route.next(piece.exits[if rng:chance(0.3) then rng:int(1, #piece.exits) else 1], true)
	end
end
print(`{count} tiles, {triangles} triangles`)
print("faces pointing the wrong way", upside)
print("largest gap between what is seen and felt, m", worst, worstKey)
assert(upside == 0 and worst < 0.16)
print("all checks passed")

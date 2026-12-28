-- Checks that nothing solid stands on the road and that placement is repeatable.
-- Run from the repo root: luau tests/dressing.luau
local Dressing = require("../src/shared/Road/Dressing")
local Kit = require("../src/shared/Road/Kit")
local Manifest = require("../src/shared/PropMesh/Manifest")
local Marks = { Alligator = 1, Crack = 1, Dirt = 1, Grit = 1, Oil = 1, Patch = 1, Pothole = 1, Puddle = 1, Skid = 1, WetLeaves = 1 }
local Rng = require("../src/shared/Road/Rng")
local Route = require("../src/shared/Road/Route")
local Surface = require("../src/shared/Road/Surface")

local props, marks, most, pieces, counts = 0, 0, 0, 0, {}
for _, style in Dressing.BUILDINGS do assert(style.width > 0) end
for name, style in Dressing.BUILDINGS do
	if name == "Station" or style.ground == 0 then continue end
	local box = Manifest[name .. "Ground"][1]
	assert(box[1] == style.width and box[3] == style.depth and box[2] == style.ground, name .. " does not match its model")
end
local blocked, scenes = {}, {}
for world = 1, 70 do
	local leftHand = world % 2 == 0
	local rng = Rng.new(world, 77)
	local piece, previous = Route.start(world), nil
	for _ = 1, 60 do
		local d = Dressing.build(piece, leftHand)
		local again = Dressing.build(piece, leftHand)
		assert(#d.props == #again.props and #d.marks == #again.marks, "placement is not repeatable")
		for i, p in d.props do assert(p.x == again.props[i].x and p.name == again.props[i].name) end
		pieces += 1
		if piece.scene then scenes[piece.scene] = (scenes[piece.scene] or 0) + 1 elseif piece.zone and piece.profile == "City" then scenes.Works = (scenes.Works or 0) + 1 end
		props += #d.props
		marks += #d.marks
		most = math.max(most, #d.props)
		for _, m in d.marks do assert(Marks[m.name], "no picture called " .. m.name) end
		-- Every solid part against this road, the one before and the ones after.
		local near = { piece }
		if previous then table.insert(near, previous) end
		for _, e in piece.exits do table.insert(near, Route.next(e, leftHand)) end
		if previous then
			for _, e in previous.exits do table.insert(near, Route.next(e, leftHand)) end
		end
		for _, p in d.props do
			local boxes = if Kit.props[p.name] then {} else Manifest[p.name]
			assert(boxes, "no model called " .. p.name)
			counts[p.name] = (counts[p.name] or 0) + 1
			local s, c = math.sin(p.heading), math.cos(p.heading)
			for _, b in boxes do
				if b[5] - b[2] / 2 > 4.5 then continue end
				for _, k in { { 0, 0 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 }, { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } } do
					local lx, lz = b[4] + k[1] * b[1] / 2, b[6] + k[2] * b[3] / 2
					local w = Route.toWorld(piece.frame, p.x + lx * c + lz * s, 0, p.z - lx * s + lz * c, 0)
					for _, other in near do
						local ox, oz = Route.toLocal(other.frame, w.x, w.z)
						local hit = Surface.sample(other, ox, oz)
						if hit and hit.isRoad then
							blocked[p.name .. " of " .. piece.key .. " on " .. other.key] = true
						end
					end
				end
			end
		end
		previous = piece
		piece = Route.next(piece.exits[if rng:chance(0.3) then rng:int(1, #piece.exits) else 1], leftHand)
	end
end
print(`{pieces} pieces: {math.floor(props / pieces)} props and {math.floor(marks / pieces * 10) / 10} marks each, {most} props at most`)
for name, count in scenes do print("     " .. name, count) end
local n = 0
for what in blocked do n += 1 print("on the road: " .. what) end
assert(n == 0, "solid props stand on the road")
print("all checks passed")

-- Drives a point through the real streaming code, with Roblox replaced by Lune's datatypes and a fake mesh maker.
-- Run from the repo root: lune run tests/world
local fake = require("./fake")
local load, task, workspace = fake.load, fake.task, fake.root
local World = load("src/client/World")
local Shapes = load("src/shared/Road/Shapes")
local Route = load("src/shared/Road/Route")
local Rng = load("src/shared/Road/Rng")

local worstGap, shifts, km, mostPieces, mostParts, holes, late, checked = 0, 0, 0, 0, 0, 0, 0, 0
for seed = 1, 3 do
	local w = World.new(seed * 1000, seed % 2 == 0)
	w:update(-1.7, 12)
	while not w:isReady() do task.wait() end
	local rng = Rng.new(seed, 1)
	local node, s = w.root, 12
	local turn = 1
	for _ = 1, 1500 do
		s += 12 -- about 200 km/h at four updates a second
		if s >= node.piece.path.length then
			s -= node.piece.path.length
			-- Sometimes follow a side road, from where it leaves the middle of the crossing or the highway.
			local exits = node.piece.exits
			turn = if #exits > 1 and rng:chance(0.25) then rng:int(2, #exits) else 1
			node = assert(node.children[turn], "the next piece was never planned")
			if turn > 1 then s = 6 end
		end
		local x, _, z = Shapes.at(node.piece.path, s, 0)
		local p = Route.toWorld(node.piece.frame, x, 0, z, 0)
		local px, pz = p.x - w.originX, p.z - w.originZ
		if w:shift(px, pz) then
			shifts += 1
			px, pz = p.x - w.originX, p.z - w.originZ
			assert(math.abs(px) < 2 and math.abs(pz) < 2)
		end
		w:update(px, pz)
		w:updateSignals(s)
		km += 0.012
		if not node.isReady then late += 1 end
		checked += 1
		assert(w.current == node or s < 0.1, `lost the car: on {node.piece.key}, thinks {w.current.piece.key}`)
		local _, grip, rolling = w:ground(px, pz)
		if grip < 0.45 or rolling > 0 then holes += 1 end
		-- Every part must still be where its piece is.
		local pieces, parts = 0, 0
		for n in w.active do
			pieces += 1
			if n.isReady then
				local first = n.folder:GetChildren()[1]
				parts += #n.folder:GetChildren()
				local want = w:frame(n.piece).Position
				worstGap = math.max(worstGap, (first.CFrame.Position - want).Magnitude)
			end
		end
		mostPieces, mostParts = math.max(mostPieces, pieces), math.max(mostParts, parts)
		for _ = 1, 4 do task.wait() end
	end
end
print(string.format("%.0f km driven, %d meshes made, %d shifts of the world", km, fake.made(), shifts))
print("most pieces at once", mostPieces, "most parts at once", mostParts)
print("moments off the asphalt", holes, " moments on an unfinished piece", late, "of", checked)
print("furthest a piece was from its place, studs", worstGap)
assert(holes == 0 and worstGap < 0.5 and late < checked / 500)
print("all checks passed")

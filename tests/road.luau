-- Drives random routes through many worlds and checks the plan. Run from the repo root: luau tests/road.luau
local Profiles = require("../src/shared/Road/Profiles")
local Rng = require("../src/shared/Road/Rng")
local Route = require("../src/shared/Road/Route")
local Shapes = require("../src/shared/Road/Shapes")
local Surface = require("../src/shared/Road/Surface")

local kinds, metres, worstStep, worstGrade, overlaps, pieces = {}, 0, 0, 0, 0, 0
local keys = {}

local function heightAt(piece, x, z)
	local lx, lz = Route.toLocal(piece.frame, x, z)
	return Surface.sample(piece, lx, lz)
end

for world = 1, 60 do
	local leftHand = world % 2 == 0
	local rng = Rng.new(world, 999)
	local piece = Route.start(world)
	local trail = {}
	for _ = 1, 150 do
		pieces += 1
		metres += piece.path.length
		if piece.scene then local k = "scene " .. piece.scene .. (if piece.part then " " .. piece.part else "") kinds[k] = (kinds[k] or 0) + 1 end
		kinds[piece.kind .. " " .. piece.profile] = (kinds[piece.kind .. " " .. piece.profile] or 0) + 1
		keys[piece.key] = true
		-- Same exit, same piece.
		local exit = piece.exits[1]
		local a, b = Route.next(exit, leftHand), Route.next(exit, leftHand)
		assert(a.key == b.key and a.id == b.id, "planning is not repeatable")

		-- Every joint is level and smooth across the whole road.
		for n, e in piece.exits do
			local child = Route.next(e, leftHand)
			local half = math.min(Profiles.asphalt(Profiles.list[e.profile]) - 0.2, 14)
			for _, d in { -half, 0, half } do
				local before = Route.toWorld(e.frame, d, 0, -0.05, 0)
				local after = Route.toWorld(e.frame, d, 0, 0.05, 0)
				local h1, h2 = heightAt(piece, before.x, before.z), heightAt(child, after.x, after.z)
				assert(h1 and h2, `hole at a joint: {piece.key} exit {n} to {child.key}`)
				assert(h1.isRoad and h2.isRoad, `no asphalt at a joint: {piece.key} exit {n} to {child.key}`)
				worstStep = math.max(worstStep, math.abs(h1.height - h2.height))
			end
		end
		for s = 0, piece.path.length - 1, 2 do
			worstGrade = math.max(worstGrade, math.abs(Shapes.height(piece.path, s + 1) - Shapes.height(piece.path, s)))
		end

		-- Pieces that can be loaded together must not lie on each other: the last 400 m and the side roads.
		local loaded = {}
		for i = math.max(1, #trail - 5), #trail do
			table.insert(loaded, trail[i])
			for j = 2, #trail[i].exits do
				if trail[i].exits[j] ~= trail[i].taken then
					table.insert(loaded, Route.next(trail[i].exits[j], leftHand))
				end
			end
		end
		local previous = trail[#trail]
		for _, other in loaded do
			if other == previous then continue end
			for s = 5, piece.path.length - 5, 10 do
				local x, _, z = Shapes.at(piece.path, s, 0)
				local w = Route.toWorld(piece.frame, x, 0, z, 0)
				local hit = heightAt(other, w.x, w.z)
				if hit and hit.isRoad then
					overlaps += 1
				end
			end
		end

		table.insert(trail, piece)
		local pick = if #piece.exits > 1 and rng:chance(0.35) then rng:int(2, #piece.exits) else 1
		piece.taken = piece.exits[pick]
		piece = Route.next(piece.exits[pick], leftHand)
	end
end

local function check(name, ok, value)
	print(string.format("%-4s %-48s %s", if ok then "ok" else "FAIL", name, value))
	assert(ok, name)
end
print(`{pieces} pieces, {math.floor(metres / 1000)} km`)
for kind, n in kinds do print("     " .. kind, n) end
local count = 0
for _ in keys do count += 1 end
check("different meshes needed", count < 260, count)
check("biggest step at a joint, mm", worstStep < 0.001, worstStep * 1000)
check("steepest hill, %", worstGrade < 0.14, math.floor(worstGrade * 1000) / 10)
check("roads lying on other loaded roads", overlaps == 0, overlaps)
print("all checks passed")

-- The livelier roadside with the real modules: props that fly when they are hit, trucks that lose their load, and what is
-- far away and overhead. Run from the repo root: lune run tests/life
local fake = require("./fake")
local load, task, roblox = fake.load, fake.task, fake.roblox
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local World = load("src/client/World")
local TrafficView = load("src/client/TrafficView")
local CrashEffects = load("src/client/CrashEffects")
local Smash, Chaos, Backdrop, Kits = load("src/client/Smash"), load("src/client/Chaos"), load("src/client/Backdrop"), load("src/client/Kits")
local Kit, Sky = load("src/shared/Road/Kit"), load("src/client/Sky")
local M, DT = 0.28, 1 / 60
pcall(roblox.implementMethod, "ParticleEmitter", "Emit", function() end)
pcall(roblox.implementMethod, "ParticleEmitter", "Clear", function() end)

local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, value or "")
	assert(ok, name)
end

-- Every prop can be made.
do
	local n, most, whose = 0, 0, ""
	for name in Kit.props do
		local list = Kits.of(name)
		n += 1
		if #list > most then most, whose = #list, name end
	end
	check("every prop is made of parts", n > 25 and most < 30, `{n}, at most {most} parts, {whose}`)
end

local effects = CrashEffects.new()
local spilt = 0
do
	local real = CrashEffects.spill
	CrashEffects.spill = function(self, parts, frames, velocity, ...)
		local root = real(self, parts, frames, velocity, ...)
		assert(root.Size.X > 0 and root.Size.Magnitude < 60 and velocity.Magnitude < 500, "something odd was let go of")
		spilt += 1
		return root
	end
end
local function find(folder, name)
	local n = 0
	for _, one in folder:GetChildren() do if one.Name == name then n += 1 end end
	return n
end

local check_ = false
local hits, strongest, wet, tested = 0, 0, 0, 0
local kinds = {}
for seed = 1, 3 do
	local w = World.new(seed * 700, true)
	w:update(-1.7, 12)
	while not w:isReady() do task.wait() end
	local chassis = { AssemblyLinearVelocity = Vector3.zero, CFrame = CFrame.identity }
	local smash = Smash.new({ effects = effects, chassis = chassis, onHit = function(s) hits += 1 strongest = math.max(strongest, s) end })
	local realNew = fake.newInstance
	-- Drives at everything that can be hit, from 8 m away and at 30 m/s.
	local all = {}
	for node in w.active do if node.isReady then for _, thing in node.breaks do table.insert(all, { node = node, thing = thing }) end end end
	for _, one in all do
		local thing, node = one.thing, one.node
		node.isNear = true
		if not table.find(node.breaks, thing) then continue end -- went with another
		local h = thing.heading
		local me = { x = thing.x - math.sin(h) * 8, y = thing.y, z = thing.z - math.cos(h) * 8, h = h, half = 2.2, width = 1.75 }
		chassis.CFrame = CFrame.new((me.x - w.originX) / M, me.y / M, -(me.z - w.originZ) / M) * CFrame.Angles(0, -h, 0)
		chassis.AssemblyLinearVelocity = Vector3.new(math.sin(h), 0, -math.cos(h)) * 30 / M
		-- What was put away because it is far off is there from nearby.
		for _, bit in thing.bits do for _, part in bit do part.Parent = part.Parent or node.folder end end
		-- Attachments to a made-up chassis are nobody's business here.
		smash.quietFor = 9
		local before = spilt
		for _ = 1, 40 do
			me.x += math.sin(h) * 30 * DT me.z += math.cos(h) * 30 * DT
			smash:update(DT, w, me, {})
			if not table.find(node.breaks, thing) then break end
		end
		tested += 1
		check_ = not table.find(node.breaks, thing) and spilt > before
		assert(check_, "drove through something and it stayed")
	end
	wet += #smash.jets
	for _ = 1, 700 do smash:update(DT, w, { x = 0, y = -50, z = 0, h = 0, half = 2, width = 1.7 }, {}) end
	assert(#smash.jets == 0, "the water never stops")
	-- What flew off is no longer the road's to put up or clear away.
	for node in w.active do for _, part in node.fine do assert(not part.Parent or part.Parent == node.folder) end end
	w:destroy()
end
check("whatever is hit flies", hits > 25 and strongest <= 0.6, `{tested} things, {hits} hits, {spilt} pieces`)
check("hydrants spray, and stop", wet > 0, wet)
check("old pieces are cleared away", #effects.parts <= 70, #effects.parts)

-- With traffic: a load is lost, an engine smokes.
local w = World.new(2100, true)
w:update(-1.7, 12)
while not w:isReady() do task.wait() end
local view = TrafficView.new(w, 2100, 1)
while not view.isReady do task.wait() end
local said = {}
local chassis = { AssemblyLinearVelocity = Vector3.new(0, 0, -90), CFrame = CFrame.identity }
local smash = Smash.new({ effects = effects, chassis = chassis })
local chaos = Chaos.new({ effects = effects, smash = smash, onSay = function(text) table.insert(said, text) end })
do
	local me = { x = -1.7, y = 0, z = 12, h = 0, v = 25, vx = 0, vz = 25, half = 2.24, width = 1.78, signal = 0, isPlayer = true }
	local before, smoked, seen, drops = spilt, 0, 0, 0
	local Shapes, Route = load("src/shared/Road/Shapes"), load("src/shared/Road/Route")
	local node, s = w.root, 12
	for i = 1, 60 * 200 do
		s += me.v * DT
		if s >= node.piece.path.length then s -= node.piece.path.length node = node.children[1] end
		local x, y, z, h = Shapes.at(node.piece.path, s, -1.7)
		local p = Route.toWorld(node.piece.frame, x, y, z, h)
		me.x, me.y, me.z, me.h, me.vx, me.vz = p.x, p.y, p.z, p.heading, math.sin(p.heading) * me.v, math.cos(p.heading) * me.v
		if w:shift(p.x - w.originX, p.z - w.originZ) then effects:shift(Vector3.zero) end
		if i % 6 == 0 then w:update(p.x - w.originX, p.z - w.originZ) task.wait() end
		chassis.CFrame = CFrame.new((p.x - w.originX) / M, p.y / M + 2, -(p.z - w.originZ) / M) * CFrame.Angles(0, -p.heading, 0)
		chassis.AssemblyLinearVelocity = Vector3.new(me.vx, 0, -me.vz) / M
		smash.quietFor = 9
		view:update(DT, i * DT, me, chassis.CFrame + Vector3.new(0, 8, 0), false)
		smash:update(DT, w, me, view.traffic.cars)
		local was = chaos.shedding
		chaos:update(DT, w, me, view.traffic.cars)
		if chaos.shedding and not was then drops += 1 end
		if chaos.smoking then smoked += 1 end
	end
	check("trucks lose their load now and then", drops >= 2 and drops < 12 and spilt > before, `{drops} in 200 s, {spilt - before} pieces`)
	check("the first time it says so", #said == 1, said[1])
	check("some car has engine trouble", smoked > 300, `{math.floor(smoked / 60)} s of it`)
end

-- Far away and overhead, by day and by night, chased or not.
do
	local birds, planes, shown, chased = 0, 0, 0, 0
	local here, going = Vector3.new(0, 3, 0), Vector3.new(0, 0, -120)
	local ox, oz = 0, 0
	for _, time in { Sky.DAY, Sky.NIGHT } do
		Sky.time = time
		for i = 1, 60 * 150 do
			here += going * DT
			if here.Z < -9000 then
				Backdrop.shift(Vector3.new(0, 0, 9000)) here += Vector3.new(0, 0, 9000) oz += 9000 * M
			end
			Backdrop.update(DT, here, going, ox, oz, false, i > 6000)
			if i % 60 == 0 then
				local folder = fake.root:FindFirstChild("Backdrop") or fake.backdrop
				local parts = folder:GetChildren()
				shown = math.max(shown, #parts)
				for _, part in parts do
					local at = part.CFrame.Position
					assert(at.X == at.X and (at - here).Magnitude < 9000, `{part.Name} is nowhere: {at}`)
				end
			end
		end
	end
	check("the sky and the far away stay with the car", shown > 150 and shown < 420, `{shown} parts`)
	Backdrop.hide()
end

print("all checks passed")

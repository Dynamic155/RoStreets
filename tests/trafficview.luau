-- Runs the traffic's drawing code on a real streamed road and rams it.
-- Run from the repo root: lune run tests/trafficview
local fake = require("./fake")
local load, task, roblox = fake.load, fake.task, fake.roblox
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local World = load("src/client/World")
local TrafficView = load("src/client/TrafficView")
local Shapes = load("src/shared/Road/Shapes")
local Route = load("src/shared/Road/Route")
local M, DT = 0.28, 1 / 60

local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, value or "")
	assert(ok, name)
end

local w = World.new(4000, true)
w:update(-1.7, 12)
while not w:isReady() do task.wait() end
local view = TrafficView.new(w, 4000, 1)
while not view.isReady do task.wait() end

local me = { x = -1.7, y = 0, z = 12, h = 0, v = 0, vx = 0, vz = 0, half = 2.24, width = 1.78, signal = 0, isPlayer = true }
-- Which side of the road is the wrong one, on every kind of road, for both driving sides.
do
	local Lanes = load("src/shared/Traffic/Lanes")
	local Traffic = load("src/shared/Traffic/Traffic")
	local wrong, tested, kinds = 0, 0, {}
	for _, leftHand in { true, false } do
		local piece = Route.start(4000)
		for _ = 1, 60 do
			local n = { piece = piece, parent = nil, entry = 0, children = {} }
			local t = Traffic.new({ current = n, active = { [n] = true }, leftHand = leftHand } :: any, 1)
			for _, lane in Lanes.of(n, leftHand) do
				if lane.isCross then continue end
				local x, _, z, h = Lanes.at(lane, lane.length * 0.5)
				local function going(way) return t:isAgainst({ x = x, y = 0, z = z, h = h, v = 20, vx = math.sin(h) * 20 * way, vz = math.cos(h) * 20 * way, half = 2.2, width = 1.8, signal = 0 }) end
				if going(1) or not going(-1) then wrong += 1 end
				tested += 1
				kinds[piece.profile] = true
			end
			piece = Route.next(piece.exits[1], leftHand)
		end
	end
	local names = {}
	for k in kinds do table.insert(names, k) end
	check(`the wrong side of the road is known on {table.concat(names, ", ")}`, wrong == 0 and tested > 200, `{wrong} of {tested}`)
end

local node, s, time = w.root, 12, 0
local worst, most, shifts, rolled = 0, 0, 0, 0
local function frame(speed)
	time += DT
	s += speed * DT
	if s >= node.piece.path.length then
		s -= node.piece.path.length
		node = w:child(node, 1)
	end
	local x, y, z, h = Shapes.at(node.piece.path, s, -1.7)
	local p = Route.toWorld(node.piece.frame, x, y, z, h)
	me.x, me.y, me.z, me.h = p.x, p.y, p.z, p.heading
	me.v, me.vx, me.vz = speed, math.sin(p.heading) * speed, math.cos(p.heading) * speed
	local move = w:shift(p.x - w.originX, p.z - w.originZ)
	if move then
		shifts += 1
		view:shift(move)
	end
	w:update(p.x - w.originX, p.z - w.originZ)
	local eye = CFrame.new((p.x - w.originX) / M, 9, -(p.z - w.originZ) / M) * CFrame.Angles(0, -p.heading, 0)
	view:update(DT, time, me, eye, time % 20 > 10)
	if w.isBuilding then task.wait() end
end

for i = 1, 60 * 90 do
	frame(38)
	for car, look in view.looks do
		local at = look.body[1].part.CFrame.Position
		local want = Vector3.new((car.x - w.originX) / M, car.y / M, -(car.z - w.originZ) / M)
		worst = math.max(worst, (at - want).Magnitude)
		-- Each car points the way it goes.
		if car.v > 2 then
			local look3 = look.body[1].part.CFrame.LookVector
			local v = Vector3.new(car.vx, 0, -car.vz).Unit
			if look3:Dot(v) < 0.97 then rolled += 1 end
		end
	end
	most = math.max(most, #view.traffic.cars)
	if i % 600 == 0 then
		local drawn = 0
		for _ in view.looks do drawn += 1 end
		assert(drawn == #view.traffic.cars, "cars drawn and cars driven differ")
	end
end
check("bodies sit where their cars are, studs off", worst < 0.3, worst)
check("cars face the way they drive", rolled == 0, rolled)
check("traffic keeps the player company, most cars", most > 25, most)
check("the world moved back and traffic with it", shifts >= 1, shifts)

-- Ram the nearest car.
local target, least = nil, math.huge
for _, car in view.traffic.cars do
	local d = (car.x - me.x) ^ 2 + (car.z - me.z) ^ 2
	if d < least then target, least = car, d end
end
local hits = {}
view.onHit = function(car, speed) table.insert(hits, { car, speed }) end
me.x, me.z, me.h = target.x - math.sin(target.h) * (target.half + 2.6), target.z - math.cos(target.h) * (target.half + 2.6), target.h
local speed = target.v + 25
me.vx, me.vz, me.y = math.sin(me.h) * speed, math.cos(me.h) * speed, target.y
view:beforePhysics(me, DT)
check("a car about to be hit becomes a real object", #hits == 1 and target.state == "Loose" and view.looks[target].hull ~= nil, #hits)
check("the closing speed is reported, m/s", math.abs(hits[1][2] - 25) < 0.01, hits[1][2])
local hull = view.looks[target].hull
local at = Vector3.new((target.x - w.originX) / M, 0, -(target.z - w.originZ) / M)
check("it starts exactly where the car was, studs", ((hull.CFrame.Position - at) * Vector3.new(1, 0, 1)).Magnitude < 0.2)
check("and moves as the car did", (hull.AssemblyLinearVelocity * M - Vector3.new(target.vx, 0, -target.vz)).Magnitude < 0.01)

-- Physics throws it about: the car should bend where it was hit.
roblox.implementMethod("ParticleEmitter", "Emit", function() end)
load("src/client/CarDamage").dress = function(_, piece) piece.isDressed = true end
hull.AssemblyAngularVelocity = Vector3.zero
local function tick(change)
	time += DT
	hull.AssemblyLinearVelocity += change / M
	view:update(DT, time, me, hull.CFrame * CFrame.new(0, 3, 20), false)
	task.wait()
end
tick(Vector3.zero)
local look = view.looks[target]
check("sliding on the road is not a hit", look.damage == nil)
local ahead = hull.CFrame.LookVector
for _ = 1, 3 do tick(ahead * 4) end
for _ = 1, 40 do tick(Vector3.zero) end
check("a shove from behind dents it", look.damage ~= nil and look.damage.paint ~= nil)
local rear, front = 0, 0
for _, piece in look.damage.pieces do
	local shape = fake.shape(piece.text)
	if piece.isBent and piece.positions then
		for i, p in shape.positions do
			if piece.hidden[i] then continue end
			local moved = vector.magnitude(piece.positions[i] - p)
			if p.z > 0.5 then rear = math.max(rear, moved) elseif p.z < -1 then front = math.max(front, moved) end
		end
	end
end
check("at the back and not at the front, m", rear > 0.1 and front < 0.02, rear)
local before = fake.bends.pictures
view:setDensity(0)
check("its picture goes with it", fake.bends.pictures == before - 1)
check("switching traffic off clears the road", #view.traffic.cars == 0 and next(view.looks) == nil)
print("all checks passed")

-- The highway that is nothing but highway: its road and walls, driving between the lanes, the events that turn up, and
-- points for what is wrecked. With the real modules. Run from the repo root: lune run tests/highway
local fake = require("./fake")
local load, task, roblox = fake.load, fake.task, fake.roblox
local CFrame, Vector3, Instance = roblox.CFrame, roblox.Vector3, roblox.Instance
local process = require("@lune/process")
pcall(roblox.implementMethod, "ParticleEmitter", "Emit", function() end)
pcall(roblox.implementMethod, "ParticleEmitter", "Clear", function() end)
pcall(roblox.implementProperty, "Part", "Destroying", function() return { Once = function() end } end)
pcall(roblox.implementMethod, "Frame", "GetPropertyChangedSignal", function() return { Connect = function() end } end)
fake.services.TweenService = { Create = function(_, target, _, goal) return { Play = function() for k, v in goal do target[k] = v end end } end }
local screens = Instance.new("Folder")
local storage = fake.services.ReplicatedStorage
fake.services.Players = { LocalPlayer = { WaitForChild = function() return screens end } }
local Style = load("src/client/Style")
Style.fit = function() end
local World, TrafficView, CrashEffects = load("src/client/World"), load("src/client/TrafficView"), load("src/client/CrashEffects")
local Events, Rules, Pops = load("src/client/Events"), load("src/shared/Scoring/Events"), load("src/client/Pops")
local Route, Shapes, Profiles, Score = load("src/shared/Road/Route"), load("src/shared/Road/Shapes"), load("src/shared/Road/Profiles"), load("src/shared/Scoring/Score")
local Kinds, Passes = load("src/shared/Traffic/Kinds"), load("src/shared/Scoring/Passes")
local M, DT = 0.28, 1 / 60
local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, value or "")
	assert(ok, name)
end

-- The road goes on for ever and never becomes anything else, nor crosses itself.
do
	local others, exits, scenes, hills = 0, 0, {}, 0
	for seed = 1, 60 do
		local p = Route.start(seed, "Highway")
		local spots = {}
		for i = 1, 150 do
			if p.profile ~= "Highway" or p.toProfile ~= "Highway" or p.kind ~= "Road" then others += 1 end
			if #p.exits ~= 1 then exits += 1 end
			if p.scene then scenes[p.scene] = true end
			if p.path.rise ~= 0 then hills += 1 end
			assert(p.frame.y >= -0.01 and p.frame.y < 40)
			for k, s in spots do
				if i - k > 2 then assert((s.x - p.middleX) ^ 2 + (s.z - p.middleZ) ^ 2 > 50 ^ 2, "it runs into itself") end
			end
			spots[i] = { x = p.middleX, z = p.middleZ }
			p = Route.next(p.exits[1], seed % 2 == 0)
		end
	end
	local n = 0 for _ in scenes do n += 1 end
	check("nothing but highway", others == 0 and exits == 0 and n >= 3 and hills > 20, `{n} sights, {hills} hills`)
end

local w = World.new(4100, true, nil, "Highway")
w:update(-1.7, 12)
while not w:isReady() do task.wait() end
for _ = 1, 400 do task.wait() end
-- The walls: a ray to either side, anywhere along the road, meets one just past the shoulder.
do
	local profile = Profiles.list.Highway
	local least, most, tried = 99, 0, 0
	local function reach(from, way)
		local best = math.huge
		for node in w.active do
			for _, part in if node.ground then node.ground:GetChildren() else {} do
				if part.Name ~= "Edge" then continue end
				local o, d, half = part.CFrame:PointToObjectSpace(from), part.CFrame:VectorToObjectSpace(way), part.Size / 2
				local t0, t1 = 0, math.huge
				for _, axis in { "X", "Y", "Z" } do
					if math.abs(d[axis]) < 1e-9 then
						if math.abs(o[axis]) > half[axis] then t1 = -1 end
					else
						local a, b = (-half[axis] - o[axis]) / d[axis], (half[axis] - o[axis]) / d[axis]
						t0, t1 = math.max(t0, math.min(a, b)), math.min(t1, math.max(a, b))
					end
				end
				if t0 <= t1 then best = math.min(best, t0) end
			end
		end
		return best * M
	end
	for node in w.active do
		if not node.isReady then continue end
		for s = 2, node.piece.path.length - 2, 3.7 do
			local x, y, z, h = Shapes.at(node.piece.path, s, 0)
			local frame = w:frame(node.piece) * CFrame.new(x / M, (y + 0.8) / M, -z / M) * CFrame.Angles(0, -h, 0)
			for _, side in { -1, 1 } do
				local d = reach(frame.Position, frame.RightVector * side)
				least, most, tried = math.min(least, d), math.max(most, d), tried + 1
			end
		end
	end
	local asphalt = Profiles.asphalt(profile)
	check("there is a wall on both sides, everywhere", tried > 200 and least > asphalt + 0.4 and most < Profiles.outer(profile) + 0.3, string.format("%.2f to %.2f m from the middle, %d tries", least, most, tried))
	local f = w:frame(w.root.piece)
	check("and one behind the start", reach((f * CFrame.new(5 / M, 1 / M, -12 / M)).Position, -f.LookVector) < 12)
end

-- Points: between two cars, and for wrecking things.
do
	local s = Score.new()
	local function go(seconds) for _ = 1, seconds * 60 do s:step(DT, { speed = 40, slide = 0, isGrounded = true, isOncoming = false, x = 0, z = s.metres, pay = 1 }) end end
	go(0.1)
	check("lane splits in a row", s:split(1) == 1 and s:split(1) == 2 and s.splits == 2 and s.combo == 2)
	go(7)
	check("after a while they start again", s:split(1) == 1)
	local a, b = s:smash(100, 1), s:smash(100, 1)
	check("wrecking pays, and more in a row", a >= 100 and b > a and s.wrecked == 2, `{a}, {b}`)
	go(4)
	check("and is added up", s.events[#s.events].kind == "Wrecked 2")
	local sum = 0 for _, v in s.parts do sum += v end
	check("it all adds up", math.abs(sum - s.total) < 1e-6)
end

-- Drives along the line between two lanes at 170 km/h through the traffic there is.
local view = TrafficView.new(w, 4100, 1)
while not view.isReady do task.wait() end
local effects = CrashEffects.new()
local score, passes = Score.new(), Passes.new()
local me = { x = -7.4, y = 0, z = 12, h = 0, v = 0, vx = 0, vz = 0, half = 2.24, width = 1.78, signal = 0, isPlayer = true }
local chassis = { AssemblyLinearVelocity = Vector3.zero, CFrame = CFrame.identity, Position = Vector3.zero }
local node, s, clock = w.root, 12, 0
-- Nobody slides: whatever moves sideways does it with its nose. was: where everybody was a frame ago.
local was, sideways, hop, moved = {}, 0, 0, 0
local function watch()
	for _, car in view.traffic.cars do
		local old = was[car]
		if old and car.state == "Drive" and old.v > 4 then
			local dx, dz = car.x - old.x, car.z - old.z
			local sin, cos = math.sin(car.h), math.cos(car.h)
			sideways = math.max(sideways, math.abs(dx * cos - dz * sin) / DT)
			hop = math.max(hop, math.abs(dx * sin + dz * cos - (car.v + old.v) / 2 * DT))
			moved = math.max(moved, math.abs(car.dodge))
		end
		was[car] = { x = car.x, z = car.z, h = car.h, v = car.v }
	end
end
local function drive(seconds, speed, lateral, each)
	for i = 1, seconds * 60 do
		clock += DT
		s += speed * DT
		while s >= node.piece.path.length do s -= node.piece.path.length node = node.children[1] end
		local x, y, z, h = Shapes.at(node.piece.path, s, if type(lateral) == "function" then lateral() else lateral)
		local p = Route.toWorld(node.piece.frame, x, y, z, h)
		me.x, me.y, me.z, me.h, me.v, me.vx, me.vz = p.x, p.y, p.z, p.heading, speed, math.sin(p.heading) * speed, math.cos(p.heading) * speed
		local move = w:shift(p.x - w.originX, p.z - w.originZ)
		if move then view:shift(move) effects:shift(move) end
		if i % 6 == 0 then w:update(p.x - w.originX, p.z - w.originZ) task.wait() end
		chassis.CFrame = CFrame.new((p.x - w.originX) / M, p.y / M + 2, -(p.z - w.originZ) / M) * CFrame.Angles(0, -p.heading, 0)
		chassis.Position, chassis.AssemblyLinearVelocity = chassis.CFrame.Position, Vector3.new(me.vx, 0, -me.vz) / M
		for _, look in view.looks do if look.hull then pcall(function() look.hull.AssemblyAngularVelocity = Vector3.zero end) end end
		view:update(DT, clock, me, chassis.CFrame + Vector3.new(0, 8, 0), false)
		watch()
		if each then each() end
	end
end
do
	local touched, splits, side, at = 0, 0, 0, 0
	drive(3, 25, -7.4)
	drive(90, 42, -(1.2 + 3.7), function()
		touched += #view.traffic:touching(me, DT)
		for _, car in view.traffic:touching(me, DT) do view.traffic:remove(car) end
		passes:step(DT, me, view.traffic.cars, function(_, _, car)
			local now = if (car.x - me.x) * math.cos(me.h) - (car.z - me.z) * math.sin(me.h) > 0 then 1 else -1
			if side == -now and clock - at < 1.1 then splits += 1 side = 0 else side, at = now, clock end
		end)
	end)
	check("people make room by steering, not by sliding", sideways < 1 and hop < 0.1 and moved > 0.4, string.format("%.2f m/s sideways, a hop of %.3f m, %.2f m aside", sideways, hop, moved))
	local ours, all = 0, 0
	for _, car in view.traffic.cars do all += 1 if math.cos(car.h - me.h) > 0.5 then ours += 1 end end
	print("cars", all, "going our way", ours, "touched in 90 s", touched, "splits", splits)
	check("one can drive between the lanes", splits >= 5 and touched <= 4)
	check("most of the traffic is on our side", ours > all * 0.6)
end

-- The money truck: it turns up, takes knocks, and bursts; the one after that gets away.
do
	local said, restored = {}, 0
	local score_ = Score.new()
	local runs = { state = "Driving", score = score_, board = { isMph = false } }
	local soft, jolts = 0, 0
	local events = Events.new({ hud = { say = function(_, text) table.insert(said, text) end }, runs = runs, effects = effects, onSoft = function() soft += 1 end, onJolt = function() jolts += 1 end })
	local function tick() events:update(DT, view, me, chassis, false) end
	local lane = -(1.2 + 3.7 * 1.5)
	drive(1, 25, lane, tick)
	check("nothing at first", events.on == nil and events.waits > 20)
	local tries = 0
	while not events:begin(Rules.find("Money"), view, me) and tries < 10 do drive(1, 25, lane, tick) tries += 1 end
	local car = events.car
	check("the truck is on the road ahead", car ~= nil and car.isTarget and car.kind == Kinds.money and view.traffic.cars[#view.traffic.cars] == car)
	local away0 = math.sqrt((car.x - me.x) ^ 2 + (car.z - me.z) ^ 2)
	drive(4, 30, lane, tick)
	check("it drives, and is marked", car.state == "Drive" and car.v > 8 and events.screen.pin.Parent ~= nil and events.screen.gui.Enabled and #events.dress > 10, string.format("%.0f m away at first, %.0f km/h", away0, car.v * 3.6))
	local base = view.looks[car].base
	check("the gold is on it", (events.dress[1].part.CFrame.Position - base.Position).Magnitude * M < 6)
	-- Knocks, as TrafficView tells of them.
	local n = 0
	while events.on and n < 8 do
		n += 1
		events:hit(car)
		car.hitAt = 11
		drive(0.5, math.max(car.v, 5), lane, tick)
	end
	local paid = false for _, e in score_.events do paid = paid or e.kind == "Money truck" and e.points == 8000 end
	check("a few knocks and it bursts", events.on == nil and n >= 3 and n <= 5 and soft == n and paid, n)
	check("it stays behind as a wreck, and money flies", car.state == "Loose" and not car.isTarget and #events.notes > 10 and events.screen.gui.Enabled == false, #events.notes)
	drive(6, 30, lane, tick)
	check("until all of it is home", #events.notes == 0 and events.screen.wall.Parent == nil)
	-- One that is lost.
	tries = 0
	while not events:begin(Rules.find("Runner"), view, me) and tries < 10 do drive(1, 25, lane, tick) tries += 1 end
	events.left = 1
	local fled = events.car
	drive(1.2, 25, lane, tick)
	check("out of time, they are gone", events.on == nil and fled.state == "Gone" and said[#said] == "They got away" and not table.find(view.traffic.cars, fled))
	-- And one without anybody in it.
	events:begin(Rules.find("Smash"), view, me)
	score_.wrecked += 12
	drive(0.1, 25, lane, tick)
	check("things to wreck", events.on == nil and score_.events[#score_.events].kind == "Demolition")
	-- By themselves.
	events.waits = 0.5
	drive(6, 25, lane, tick)
	check("another comes by itself", events.on ~= nil, events.on and events.on.id)
	runs.state = "Over"
	drive(0.1, 25, lane, tick)
	check("the end of a run ends it", events.on == nil and events.car == nil)
	for i = 1, 400 do local last = Rules.list[i % 4 + 1].id assert(Rules.pick((i - 0.5) / 400, last).id ~= last) end
	Pops.show(Vector3.zero, "+100") for _ = 1, 90 do Pops.update(DT, Vector3.zero) end
	events:hide()
end
-- A knock sends it off its line; it must come back onto the road and drive on.
do
	local car, tries = nil, 0
	while not car and tries < 10 do car = view.traffic:addTarget(me, Kinds.money, 60, 260, 1) drive(1, 20, -3) tries += 1 end
	view.traffic:loosen(car, 3)
	car.isUp, car.loose, car.vx, car.vz = true, 1, math.sin(car.h) * 15, math.cos(car.h) * 15
	car.x += 1.5
	check("after a knock it drives on", view.traffic:recover(car) and car.state == "Drive" and car.v > 10)
	drive(2, 20, -3)
	check("on its lane", car.state == "Drive" and math.abs(car.dodge) < 1 and car.change == nil or car.change.done > 5)
end
print("all checks passed")

-- Two players on one server: the first runs the game's own main script on the real road, the second is driven by this
-- test along the same road. In real time. Run from the repo root: lune run tests/online
local process = require("@lune/process")
local fake, line = require("./fake"), require("./line")
local load, task, roblox = fake.load, fake.task, fake.roblox
local Instance, CFrame, Vector3 = roblox.Instance, roblox.CFrame, roblox.Vector3
local STUD, G = 0.28, 9.81 / 0.28
local function check(name, ok, value) print((if ok then "ok   " else "FAIL ") .. name, if value == nil then "" else value) if not ok then process.exit(1) end end

pcall(roblox.implementMethod, "ParticleEmitter", "Emit", function() end)
pcall(roblox.implementMethod, "ParticleEmitter", "Clear", function() end)
pcall(roblox.implementMethod, "Trail", "Clear", function() end)
pcall(roblox.implementProperty, "Part", "Destroying", function() return { Once = function() end } end)
for _, class in { "Folder", "Model", "Part" } do roblox.implementMethod(class, "WaitForChild", function(self, name) return self:FindFirstChild(name) end) end
fake.services.EncodingService = { Base64Decode = function(_, b) return fake.decode(buffer.tostring(b)) end }
fake.services.TweenService = { Create = function() return { Play = function() end } end }
load("src/client/CarDamage").dress = function(_, piece) piece.isDressed = true end

-- ---------------------------------------------------------------- The server
local players = {}
fake.newInstance = function(class)
	if class ~= "Part" then return line.instance(class) end
	local part = Instance.new("Part")
	part.AssemblyLinearVelocity, part.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	return part
end
local Catalog, Cars, Rules = load("src/shared/Garage/Catalog"), load("src/shared/Garage/Cars"), load("src/shared/Net/Rules")
local records = {}
fake.preset("src/server/Save", { get = function(p) return records[p] end, change = function(p, edit) if records[p] then edit(records[p]) end end, keep = function() return true end })
local one, two = line.join(players, 1, "One"), line.join(players, 2, "Two")
one.WaitForChild = function() return nil end
for _, p in { one, two } do records[p] = { cash = 0, earned = 0, wins = 0, car = "coupe", garage = Catalog.new("coupe"), plate = "" } end
records[two].car, records[two].garage = "truck", Catalog.new("truck")
-- Both have something in tow.
records[two].garage.parts.trailer = "trailer.carrier"
fake.services.Players = setmetatable({ LocalPlayer = one }, { __index = players })
one.Parent, two.Parent = fake.services.Players, fake.services.Players

local shared = fake.node("src/shared")
local me = one -- whose device is asking
fake.services.ReplicatedStorage = { Shared = shared, WaitForChild = function(_, name)
	if name == "Shared" then return shared elseif name == "LiveryArt" then return fake.art elseif name == "StockChanged" then return { OnClientEvent = { Connect = function() end } } end
	return line.stub(me, name)
end }
local camera = { CFrame = CFrame.new(), FieldOfView = 70, ViewportSize = roblox.Vector2.new(1280, 720) }
fake.world_ = { Gravity = G, CurrentCamera = camera, FindFirstChild = function() return nil end, GetServerTimeNow = function() return line.now() end, GetPartBoundsInRadius = function() return {} end, Raycast = function() return nil end,
	GetAttribute = function(_, name) return ({ RoadSeed = 4000, DriveOnLeft = true })[name] end }
Rules.WAIT = 4 -- s for the slower one
load("src/server/Rooms").start()

-- ---------------------------------------------------------------- The first player
local function blank(extra) return setmetatable(extra or {}, { __index = function() return function() end end }) end
local stock: any = blank({ car = "van", garages = { van = Catalog.new("van") }, settings = load("src/shared/Garage/Options").read(nil), plate = "", chances = 0, cash = 0 })
stock.wear = function(self) return load("src/shared/Garage/Wear").seen(self.garage.wear, self.settings.harm == 1) end
stock.garage = stock.garages.van
stock.garage.parts.trailer = "trailer.utility"
local parts, open, went = nil, true, nil
local menu: any
local keys = { forward = 0, backward = 0, handbrake = 0, steer = 0, nitro = 0, analog = false }
local said, results = {}, 0
local score = { total = 0, combo = 1 }
local runs: any
local swipe: any = { isBusy = false, tell = function() end }
swipe.run = function(change) if swipe.isBusy then return end swipe.isBusy = true local ok, problem = pcall(change) swipe.isBusy = false if not ok then print(problem) process.exit(1) end end
for name, module in {
	Stock = { new = function() return stock end }, Swipe = swipe,
	Menu = { new = function(p)
		parts = p
		menu = blank({ gui = {}, visuals = p.visuals, screens = setmetatable({}, { __index = function() return { say = {} } end }), isOpen = function() return open end, room = "Main",
			open = function(_, name, isJoined) open, went, menu.isJoined = true, name, isJoined end, close = function() open = false end,
			drive = function(_, isRoom, ride) swipe.run(function() open = false local ok, problem = p.play(isRoom, ride) if ok == false then print("sent back:", problem) open = true end end) end })
		return menu
	end },
	Deliveries = { new = function() return blank() end },
	Hud = { new = function() return blank({ help = {}, telemetry = {}, say = function(_, text) table.insert(said, text) end }) end },
	Runs = { new = function(p) runs = blank({ closed = 0, isBuying = false, isOffering = false, parts = p, state = "Driving", score = score, board = { board = {}, reset = function() end }, isLocked = function() return false end, close = function() runs.closed += 1 end, leave = function() p.restart() p.garage() end }) return runs end },
	ModeHud = { new = function() return blank() end }, RaceHud = { new = function() return blank() end }, CourseHud = { new = function() return blank() end }, EngineCard = { new = function(mend) local b = blank({ isOpen = false, mend_ = mend }) b.ask = function(self, offer, go) self.offer, self.go = offer, go end return b end },  NightHud = { new = function(on) local b = blank() b.on = on return b end }, EventHud = { new = function() return blank({ folder = {}, age = 0 }) end }, Controls = { touch = false, read = function() return keys end, shown = function() return "H" end },
	Sky = blank({ NIGHT = 2, time = 0, names = { [0] = "Day", "Sunset", "Night", "Morning" } }),
	SpeedEffects = { new = function() return blank() end }, CarSounds = { new = function(vehicle) return blank({ vehicle = vehicle }) end },
	PartyHud = { new = function() return blank({ show = function() results += 1 end }) end },
	Market = blank(), Progress = blank(), TrafficSounds = { new = function() return blank() end }, AdminMenu = blank(),
} do fake.preset("src/client/" .. name, module) end
local sounds = load("src/client/Sounds")
sounds.files = function() return {} end
local Builder = load("src/shared/CarBuilder")
local build = Builder.build
-- What Lune's parts lack: mass and movement. As in Roblox, whatever is anchored weighs infinitely much.
local massOf = fake.massOf
local function body(car)
	local chassis: any = car.PrimaryPart
	chassis.AssemblyLinearVelocity, chassis.AssemblyAngularVelocity, chassis.Position = Vector3.zero, Vector3.zero, chassis.CFrame.Position
	return car
end
local mine
Builder.build = function(spec) local car = body(build(spec)) mine = mine or car return car end
local Shape = load("src/shared/CarShape")
local shape = Shape.apply
Shape.apply = function(car, spec) shape(car, spec) end
roblox.implementMethod("Model", "PivotTo", function(self, to) self.PrimaryPart.CFrame, self.PrimaryPart.Position = to, to.Position end)
local step, frame, typed
local radio: any = { where = "", station = 1, tune = function() end, dip = function() end, has = function() return true end }
radio.update = function(_, where) radio.where = where end
radio.turn = function() radio.station = (radio.station + 1) % 5 return radio.station end
fake.preset("src/client/Radio", radio)
-- The opening film, which a new player sees first. Itself it is looked at in tests/film.
local film: any = { shots = 0 }
fake.preset("src/client/Film/Film", { version = 1, isDue = function(seen) return seen < 1 end, clear = function() end, new = function(rig, camera, onEnd)
	assert(rig.visuals and rig.vehicle and rig.chassis and camera.hold)
	film.shots += 1
	film.isOn, film.frames, film.onEnd = false, 0, onEnd
	film.start = function() film.isOn = true end
	film.play = function() film.isPlaying = true end
	film.update = function() film.frames += 1 end
	film.skip = function() film.isOn = false onEnd(true) end
	film.isTitled = function() return film.frames > 0 end
	return film
end })
fake.services.RunService = { BindToSimulation = function(_, fn) step = fn end, BindToRenderStep = function(_, _, _, fn) frame = fn end }
fake.services.ContentProvider = { PreloadAsync = function() end }
fake.services.UserInputService = { TouchEnabled = false, KeyboardEnabled = true, MouseEnabled = false, InputEnded = { Connect = function() end }, InputBegan = { Connect = function(_, fn) typed = fn end }, IsMouseButtonPressed = function() return false end, GetMouseLocation = function() return roblox.Vector2.zero end, GetLastInputType = function() return roblox.Enum.UserInputType.Keyboard end }
local Party = load("src/client/Party")
local first
local newParty = Party.new
Party.new = function(...) local p = newParty(...) first = first or p return p end
load("src/client/World").warm = function() end
local extras: any
local Extras = load("src/client/Extras")
local newExtras = Extras.new
Extras.new = function(...) extras = newExtras(...) return extras end
local sets = {}
stock.set = function(_, id, value) stock.settings[id] = value sets[id] = value end
load("src/client/Main.client")
do
	local function check(name, ok) print((if ok then "ok   " else "FAIL ") .. name) assert(ok, name) end
	check("the first visit begins with the film, and it is written down", film.shots == 1 and film.isOn and sets.intro == 1 and menu.gui.Enabled == false and went == nil)
	frame(1 / 60) frame(1 / 60)
	check("nothing else runs meanwhile", film.frames == 2)
	check("the lesson has not begun behind the curtain", extras.isUp ~= true)
	check("the music comes in with the title", radio.where == "menu")
	typed({ KeyCode = roblox.Enum.KeyCode.W }, false)
	check("a key that drives does not end it", film.isOn)
	film.isOn = false film.onEnd(false)
	check("it ends in the main menu, with the title in its place", went == "Main" and menu.isJoined == true)
	parts.film()
	for _ = 1, 5 do task.wait() end
	check("it can be seen again from the settings", film.shots == 2 and film.isOn and film.isPlaying)
	typed({ KeyCode = roblox.Enum.KeyCode.Space }, false)
	check("and skipped", not film.isOn and menu.isJoined == false)
	went = nil
end
local chassis: any = mine.PrimaryPart
check("the game starts", step and frame and parts and first and not chassis.Anchored == false)

-- ---------------------------------------------------------------- The second one
me = two
local World, TrafficView, Lanes = load("src/client/World"), load("src/client/TrafficView"), load("src/shared/Traffic/Lanes")
local friend: any = { party = newParty(Instance.new("Folder")), world = nil, view = nil, lane = nil, s = 0, v = 0, speed = 0, metres = 0, score = 0,
	body = { x = 0, y = 0, z = 0, h = 0, v = 0, vx = 0, vz = 0, half = 2.7, width = 1.9, signal = 0, isPlayer = true } }
for _, name in { "onSay", "onBonus", "onRide", "onRoom" } do friend.party[name] = function() end end
friend.party.effects = blank()
local function lay()
	local answer = friend.party:ask("drive")
	local room = friend.party.room
	if friend.world then friend.view:destroy() friend.world:destroy() end
	friend.world = World.new(room.seed, room.settings.left, if answer.place then answer.place else nil)
	if answer.hasOthers and answer.x ~= 0 then friend.world:seek(answer.x, answer.z) end
	friend.view = TrafficView.new(friend.world, room.seed, room.settings.density, room.me)
	friend.party:enter(friend.world, friend.view, answer.hasOthers and room.settings.mode ~= "Race")
	friend.lane = Lanes.of(friend.world.current, room.settings.left)[1]
	friend.s = if answer.x and answer.hasOthers and room.settings.mode ~= "Race" then math.clamp((Lanes.project(friend.lane, answer.x, answer.z)) - 40, 5, friend.lane.length) else 12
	friend.v, friend.metres = 0, 0
	return answer
end
local function moveFriend(dt)
	local f = friend
	if not f.world then return end
	local p, w = f.body, f.world
	local v = f.speed
	for _, c in f.view.traffic.cars do
		local dx, dz = c.x - p.x, c.z - p.z
		local along, side = dx * math.sin(p.h) + dz * math.cos(p.h), math.abs(dx * math.cos(p.h) - dz * math.sin(p.h))
		if along > 0 and along < 60 and side < 2.2 then v = math.min(v, math.max(0, c.vx * math.sin(p.h) + c.vz * math.cos(p.h)) + math.max(0, along - c.half - 7) * 0.5) end
	end
	f.v = math.max(0, if v < f.v then math.max(v, f.v - 9 * dt) else math.min(v, f.v + 6 * dt))
	f.s += f.v * dt
	f.metres += f.v * dt
	while f.s > f.lane.length do
		f.s -= f.lane.length
		local node = w:child(f.lane.node, 1)
		w.current = node
		local best
		for _, l in Lanes.of(node, w.leftHand) do if l.fromPort == 0 and l.fromLane > 0 and l.turn == "Straight" and (not best or l.fromLane < best.fromLane) then best = l end end
		f.lane = best
	end
	p.x, p.y, p.z, p.h = Lanes.at(f.lane, f.s)
	p.v, p.vx, p.vz = f.v, math.sin(p.h) * f.v, math.cos(p.h) * f.v
	w:update(p.x - w.originX, p.z - w.originZ)
	f.party:update(dt, p, function() return { x = p.x, y = p.y, z = p.z, turn = { x = 0, y = -math.sin(p.h / 2), z = 0, w = math.cos(p.h / 2) }, vx = p.vx, vy = 0, vz = p.vz, yaw = 0, steer = 0, throttle = 0.5, brake = 0, rpm = 3000, gear = 3, lights = false, springs = { 0.2, 0.2, 0.2, 0.2 }, doors = {}, score = f.score, metres = f.metres } end)
	f.view:update(dt, line.now(), p, CFrame.new((p.x - w.originX) / STUD, 5, -(p.z - w.originZ) / STUD) * CFrame.Angles(0, -p.h, 0), false)
end

-- ---------------------------------------------------------------- Time goes on
local slow, frames = 0, 0
local sums = { off = 0, offs = 0, both = 0, twice = 0, seen = 0 }
local function run(seconds, each)
	local start, last = os.clock(), os.clock()
	while os.clock() - start < seconds do
		task.wait(1 / 60)
		local dt = math.min(os.clock() - last, 0.1)
		last = os.clock()
		frames += 1
		if dt > 0.05 then slow += 1 end
		if each then each() end
		local left = dt
		while left > 1e-4 do
			local h = math.min(left, 1 / 60)
			left -= h
			step(h)
			local other = first.friends[2]
			if other and other.isSolid then
				-- What physics does with a friend's car that nothing touches.
				local c = other.chassis
				local w = c.AssemblyAngularVelocity * h
				c.CFrame = CFrame.new(c.CFrame.Position + c.AssemblyLinearVelocity * h) * (if w.Magnitude > 1e-9 then CFrame.fromAxisAngle(w.Unit, w.Magnitude) else CFrame.new()) * c.CFrame.Rotation
			end
			if not chassis.Anchored and mine.Parent then
				local force, torque = chassis:FindFirstChild("DriveForce"), chassis:FindFirstChild("DriveTorque")
				local velocity, spin, size = chassis.AssemblyLinearVelocity, chassis.AssemblyAngularVelocity, chassis.Size
				local mass = massOf(chassis)
				local inertia = Vector3.new(size.Y ^ 2 + size.Z ^ 2, size.X ^ 2 + size.Z ^ 2, size.X ^ 2 + size.Y ^ 2) * (mass / 12)
				for _ = 1, 4 do
					local d = h / 4
					velocity += (force.Force / mass - Vector3.new(0, G, 0)) * d
					local cf = chassis.CFrame
					spin += cf:VectorToWorldSpace(cf:VectorToObjectSpace(torque.Torque) / inertia) * d
					local w = spin * d
					local turned = if w.Magnitude > 1e-9 then CFrame.fromAxisAngle(w.Unit, w.Magnitude) else CFrame.new()
					chassis.CFrame = CFrame.new(cf.Position + velocity * d) * turned * (cf - cf.Position)
				end
				chassis.AssemblyLinearVelocity, chassis.AssemblyAngularVelocity, chassis.Position = velocity, spin, chassis.CFrame.Position
			end
		end
		frame(dt)
		moveFriend(dt)
		-- Do both see the same traffic?
		if first.view and friend.view and first.view.isReady then
			for _, car in first.view.traffic.cars do
				local same = friend.view.traffic.byId[car.id]
				sums.seen += 1
				if same then
					sums.both += 1
					if not same.isGuest and not car.isGuest then sums.twice += 1 end
					if same.state == "Drive" and car.state == "Drive" then sums.off += math.sqrt((car.x - same.x) ^ 2 + (car.z - same.z) ^ 2) sums.offs += 1 end
				end
			end
		end
	end
end
local function shown() local r = first.friends[friend.party.room.me] return r end
local function apart() local r = shown() return math.sqrt((r.x - friend.body.x) ^ 2 + (r.z - friend.body.z) ^ 2) end

check("the first one hosts a room", first:ask("create") == true)
run(0.3)
local code = first.room.code
check("the second one comes in", friend.party:ask("join", code) == true)
run(0.3)
check("the host sets off", first:ask("start") == true)
local function settled(isIn)
	local start = os.clock()
	while (open ~= (isIn == true) or swipe.isBusy) and os.clock() - start < 30 do run(0.05) end
	run(0.05)
end
settled()
check("the first one drives off, on the road of the room", not open and first.world and first.world.leftHand and not chassis.Anchored)
keys.forward = 0.35
run(5)
check("and it drives", chassis.AssemblyLinearVelocity.Magnitude * STUD > 5, chassis.AssemblyLinearVelocity.Magnitude * STUD * 3.6)
keys.forward = 0
keys.backward = 0.4
run(2)
local answer = lay()
check("the second one is told where to come in", answer.hasOthers and math.abs(answer.z) + math.abs(answer.x) > 10, `{math.floor(answer.x)}, {math.floor(answer.z)}`)
keys.backward, keys.handbrake = 0, 1
run(4)
check("their car stands on the first one's road, a pickup with all its parts", shown().visuals and shown().isShown and shown().spec.id == "truck" and #shown().visuals.body.groups.Body > 10)
check("in the right place", apart() < 0.3, apart())
local flat = shown().chassis.CFrame.LookVector
check("the right way round", math.abs(math.atan2(flat.X, -flat.Z) - friend.body.h) < 0.05, math.atan2(flat.X, -flat.Z))
local theirs, own = shown().visuals.trailer, parts.visuals.trailer
check("with what they have in tow behind it", theirs.id == "trailer.carrier" and theirs.towing.isHitched and theirs.hull == nil and math.abs(theirs.towing.fold) < 0.05 and shown().behind ~= nil, theirs.towing and theirs.towing.fold)
check("and one's own behind one's own", own.id == "trailer.utility" and own.towing.isHitched and own.hull.CanCollide and math.abs(own.towing.fold) < 0.3 and #first.view.traffic.others == 3, own.towing.fold)
local toBox = (own.hull.CFrame.Position - chassis.CFrame.Position).Magnitude * STUD
check("on the hook", toBox > 3.5 and toBox < 6.5, toBox)
check("one traffic for the two", #first.view.traffic.cars > 8 and sums.both / sums.seen > 0.3, `{sums.both} of {sums.seen}`)

-- The friend drives past.
friend.speed = 16
local offs = {}
run(6, function() if shown().isShown then table.insert(offs, apart()) end end)
table.sort(offs)
-- This test builds the road for both on one thread, so now and then everything stops for a moment.
check("it glides along with them", offs[math.floor(#offs * 0.9)] < 1.5 and friend.v > 5, `{offs[#offs // 2]}, at worst {offs[#offs]}`)
local box = theirs.pieces[1].part.CFrame.Position
local far = (box - shown().chassis.CFrame.Position).Magnitude * STUD
check("and their trailer with them", far > 1 and far < 11 and math.abs(theirs.towing.along - friend.v) < 3 and math.abs(theirs.towing.fold) < 0.6, `{far}, {theirs.towing.along} and {friend.v}`)
check("each car has one driver", sums.twice / math.max(sums.both, 1) < 0.05, `{sums.twice} of {sums.both}`)
check("and is in the same place for both", sums.off / sums.offs < 1.5, sums.off / sums.offs)

-- Contact.
friend.speed = 0
run(3)
local at = friend.body
chassis.CFrame = CFrame.new((at.x - math.sin(at.h) * 7 - first.world.originX) / STUD, chassis.CFrame.Position.Y, -(at.z - math.cos(at.h) * 7 - first.world.originZ) / STUD) * CFrame.Angles(0, -at.h, 0)
chassis.AssemblyLinearVelocity = Vector3.zero
run(2)
check("close by it can be touched", shown().isSolid and shown().model:FindFirstChild("Hull1").CanCollide and not shown().chassis.Anchored)
first:ask("set", "contact", false)
run(0.4)
check("unless the host does not want that", not shown().isSolid and shown().chassis.Anchored)
local dents = fake.bends.bent
first:ask("set", "contact", true)
friend.party:dent(vector.create(0, 0.5, -2.4), vector.create(0, 0, 1), 9, 0.6)
run(1.5)
check("their dents show here", fake.bends.bent > dents)
friend.party:mend()
run(0.3)

-- Riding along.
swipe.run(function() parts.camera:hold(nil) end)
friend.speed = 14
check("the way home is the way of the party", parts.camera ~= nil and runs.parts.onLeave() == true)
run(0.6)
check("the host goes in, back by the door of the room", open and went == "Lobby" and not first.room.isOn and not friend.party.room.isOn)
check("and is gone from the friend's road", not friend.party.friends[first.room.me].isShown)
check("a seat in their car, please", first:ask("ride", friend.party.room.me) == true)
friend.view:destroy() friend.world:destroy() friend.view, friend.world = nil, nil
check("off again", first:ask("start") == true)
task.spawn(function() task.wait(0.3) lay() end)
settled()
run(1)
check("in the seat beside them", first:driver() ~= nil and parts.camera.chassis == shown().chassis and mine.Parent == nil and not open)
local before = Vector3.new(friend.body.x, 0, friend.body.z)
run(5)
local eye = camera.CFrame.Position
local seat = Vector3.new((friend.body.x - first.world.originX) / STUD, eye.Y, -(friend.body.z - first.world.originZ) / STUD)
check("the picture goes with them", (Vector3.new(friend.body.x, 0, friend.body.z) - before).Magnitude > 20 and (eye - seat).Magnitude < 70, (eye - seat).Magnitude)
check("a passenger drives no traffic", first.view.traffic.onlyWatches and #first.view.traffic:news() == 0 and #first.view.traffic.cars > 5, #first.view.traffic.cars)
friend.party:ask("park")
friend.party:quit()
friend.view:destroy() friend.world:destroy() friend.view, friend.world = nil, nil
run(0.3)
settled()
run(1)
check("when they go in, one takes one's own car", not open and first:driver() == nil and mine.Parent ~= nil and parts.camera.chassis == chassis and not chassis.Anchored)
first:ask("home")
run(0.6)
settled(true)

-- A race.
check("the host wants a race", first:ask("set", "mode", "Race") == true and first:ask("set", "distance", 2000) == true and first:ask("set", "density", 0) == true)
keys.handbrake = 0
check("and starts it", first:ask("start") == true)
run(0.2)
local tries = os.clock()
while (open or swipe.isBusy) and os.clock() - tries < 20 do task.wait(0.05) end
task.wait(0.1)
lay()
friend.party.event:FireServer("ready")
friend.speed = 0
keys.forward = 1
run(1)
check("lined up, nobody moves", first.room.phase == "Count" and chassis.AssemblyLinearVelocity.Magnitude * STUD < 0.5, chassis.AssemblyLinearVelocity.Magnitude * STUD)
run(Rules.COUNT + 1)
local function standing()
	local at = chassis.CFrame.Position
	local side, up = at.X * STUD + first.world.originX, at.Y * STUD
	return math.abs(side) < 6 and up > 0.2 and up < 1 and chassis.CFrame.UpVector.Y > 0.99, `{side} m from the middle, {up} m up`
end
check("on the asphalt and on its wheels", standing())
check("then they are off", first.room.phase == "Racing" and chassis.AssemblyLinearVelocity.Magnitude * STUD > 3, chassis.AssemblyLinearVelocity.Magnitude * STUD)
friend.speed = 60
run(2)
check("how far one is comes from the road", first.scores[first.room.me].metres > 3 and first.scores[first.room.me].metres < 120, first.scores[first.room.me].metres)
friend.metres = 1990
keys.forward = 0
run(20, function() if friend.metres > 500 and friend.metres < 1980 then friend.metres = 1980 end end)
local winner = first:member(friend.party.room.me)
check("the friend wins", winner.finished ~= nil and winner.prize > 0, winner.finished)
-- Whatever loses the car, it comes back.
fake.quiet = true
chassis.CFrame = CFrame.new(0 / 0, 0 / 0, 0 / 0)
run(0.5)
check("a car that is nowhere is put back on the road", standing())
chassis.CFrame = CFrame.new(0, -400, 0)
run(0.5)
check("so is one that fell out of the world", standing())
fake.quiet = nil
run(5)
check("results for both", first.room.phase == "Results" and results > 0)
-- Another one, straight from the first.
friend.view:destroy() friend.world:destroy() friend.view, friend.world = nil, nil
check("the next race", first:ask("start") == true)
run(0.2)
tries = os.clock()
while (open or swipe.isBusy or first.room.phase == "Results") and os.clock() - tries < 20 do task.wait(0.05) end
friend.party.event:FireServer("ready")
run(2)
check("lined up again on a new road", standing())
check("both of its lanes are asphalt", (function() for lane = 1, 2 do local at = first.world:spawn(0, 12, 0, lane) local up, grip = first.world:ground(at.X * STUD, -at.Z * STUD) if math.abs(up) > 0.12 or grip < 0.9 then return false end end return true end)())
-- Somebody else is the host, and a race is on when one comes in.
first:ask("leave")
run(0.5)
check("leaving the room leads indoors", open and went == "Rooms" and runs.closed > 0)
friend.party:ask("leave")
friend.party:ask("create")
friend.party:ask("set", "mode", "Race")
friend.party:ask("start")
lay()
friend.party.event:FireServer("ready")
friend.speed = 15
run(Rules.COUNT + 1.5)
check("a race without the first one", friend.party.room.phase == "Racing", friend.party.room.phase)
check("comes in by the code", first:ask("join", friend.party.room.code) == true)
settled()
run(2)
check("and looks on until the next one", not open and first:me().isWatching and first:driver() == shown() and parts.camera.chassis == shown().chassis and mine.Parent == nil)
friend.party:ask("home")
friend.party:quit()
friend.view:destroy() friend.world:destroy() friend.view, friend.world = nil, nil
run(0.6)
settled(true)
check("when that host goes in, so does everybody", open and went == "Lobby" and mine.Parent ~= nil)
friend.party:ask("set", "mode", "Cruise")
friend.party:ask("start")
run(0.3)
settled()
run(0.5)
check("and out again with them", not open and first.world ~= nil and not chassis.Anchored and standing())
runs.parts.onLeave()
run(1)
settled(true)
check("a guest goes to the garage and keeps their place", first:isIn() and open and went == "Lobby" and #friend.party.room.members == 2 and not first:me().isDriving)
run(2)
check("and is left in peace there", open and first:isIn())
parts.join()
run(0.4)
settled()
run(0.5)
check("until they join the others again", not open and first:me().isDriving and not chassis.Anchored and standing())
runs.parts.onLeave()
run(1)
settled(true)
first:ask("leave")
run(0.5)
check("leaving the party is for the lobby", not first:isIn() and open and #friend.party.room.members == 1)
menu:drive()
run(1)
check("alone again, on the road of before", not first:isIn() and first.world == nil and not open and not chassis.Anchored)
check("nothing left over from the room", next(first.friends) == nil)

-- Other kinds of runs, with everything there is of the game around them.
friend.party.room = nil
moveFriend = function() end
runs.state = "Driving"
runs.isEnded, runs.isWreck, runs.escapes, runs.score = false, false, 0, { total = 0, misses = 0, slings = 0, sideways = 0, against = 0, wrecked = 0, bonus = function(self, _, points) self.total += points end }
local modes = extras.modes
menu.drive = function(_, kind, job) swipe.run(function() open = false parts.play(kind, job) end) end
local seenWorld: any
local seenView: any
local function seenTraffic() return seenView end
do
	local real = extras.update
	extras.update = function(self, dt, now) seenWorld, seenView = now.world, now.traffic return real(self, dt, now) end
end
local function world_() return seenWorld end
menu:drive("Clock")
keys.forward = 0.5
run(3)
check("against the clock, on the real road", modes.kind == "Clock" and modes.clock and modes.clock.left < 39 and modes.clock.far > modes.clock.from + 5, modes.clock and modes.clock.left)
modes.clock.from = modes.clock.far - 799
run(0.6)
check("through a gate", modes.clock.gates == 1 and runs.score.total == 250)
runs.score = table.clone(runs.score)
runs.smash = function() return 50 end
runs.board = runs.board or {}
menu:drive("Highway")
run(3)
local modesView = extras.events
check("onto a road that is only highway", modes.kind == "Highway" and world_().only == "Highway" and world_():profile() == "Highway" and not modes.clock, world_().root.piece.key)
modesView.waits = 0
run(5)
check("where something turns up by itself", modesView.on ~= nil, modesView.on and modesView.on.id)
local old = world_()
runs.score = table.clone(runs.score)
menu:drive("Chase")
run(1)
check("and back on the ordinary one", world_() ~= old and world_().only == nil and modesView.on == nil)
check("from the police", modes.kind == "Chase" and modes.chase and not modes.clock)
run(9)
modes.chase.restFor = 0
-- They come from behind along a lane, and on some roads there is none free for a moment.
for _ = 1, 12 do
	run(1.5)
	-- (One that runs into other traffic at once is replaced by the next.)
	if #modes.chase.units > 0 then run(1) end
	if #modes.chase.units > 0 then break end
end
if #modes.chase.units == 0 then print(modes.kind, modes.chase.heat, modes.chase.restFor, runs.state, chassis.AssemblyLinearVelocity.Magnitude * 0.28, modes.view and #modes.view.traffic.cars) end
if #modes.chase.units == 0 then print("then", modes.chase.heat, modes.chase.restFor, modes.chase.taken, modes.chase.isCaught, runs.state) end
check("who come", modes.chase.heat >= 1 and #modes.chase.units >= 1 and (modes.chase.units[1].car.v > 5 or modes.chase.units[1].car.state == "Loose"), #modes.chase.units)
local replay = extras.replay
replay.gui, replay.bars = {}, {}
check("the last seconds are remembered", #replay.frames > 30 and next(replay.frames[#replay.frames].cars) ~= nil, #replay.frames)
replay:mark("hit", Vector3.zero, vector.create(0, 0.5, -2), vector.create(0, 0, 1), 16, 0.6, nil)
replay:crash()
run(1.3)
local over = false
task.spawn(function() runs.parts.replay() over = true end)
run(0.5)
check("a crash is shown once more", replay.isOn and chassis.Anchored)
run(7)
check("and then it is over", over and not replay.isOn and not chassis.Anchored)
-- Night Shift: a race against somebody who is not there, and a ride for somebody who is not either.
do
	local Night = load("src/client/StoryLine")
	local sent, cards, lines = {}, {}, {}
	Night.ask = function(action, a, b) table.insert(sent, `{action} {a} {b}`) return if action == "take" then true else { earned = 5, cash = 5, done = {} } end
	local night = extras.night
	night.screen.say = function(_, text) table.insert(lines, text) end
	night.screen.finish = function(_, job, stars, goals, says, pay) table.insert(cards, { job = job, stars = stars, says = says, pay = pay() }) end
	runs.halt = function() runs.state = "Over" end
	runs.close = function() runs.state = "Driving" end
	menu.play = parts.play
	runs.isTest = false
	runs.isEnded = false
	modes:quit()
	runs.state = "Driving"
	menu.drive(menu, "Story", "slash")
	check("a race needs its own road", modes.kind == "Story" and night.job.id == "slash" and world_() ~= nil)
	run(0.3)
	check("Slash is there, beside me", night.rival and night.friend and night:body() and night.rival.way < 30 and #lines >= 1, night.rival.way)
	keys.forward = 1
	run(6)
	local friend_ = night.friend
	local car = friend_.chassis
	check("in a car of his own", car ~= nil and friend_.isShown and friend_.spec.id == "coupe" and friend_.look.paint.wrap == "wrap.Slash" and night.rival.way > 60, night.rival.way)
	local at = car.CFrame * friend_.visuals.origin
	local up = world_():ground(at.X * 0.28, -at.Z * 0.28)
	check("on the road, facing down it", math.abs(at.Y * 0.28 - up) < 0.4 and math.abs(at.LookVector.X * STUD * 0 + math.atan2(at.LookVector.X, -at.LookVector.Z) - night.rival.h) < 0.4, at.Y * 0.28 - up)
	local counted = false
	for _, other in extras.modes and seenTraffic().traffic.others do counted = counted or other == friend_.body end
	check("and the traffic sees him", counted)
	night.rival.way = night.shift.from + night.shift.metres + 1
	run(0.4)
	check("he can win", #cards == 1 and cards[1].stars == 0 and runs.state == "Over" and night.isShown, cards[1] and cards[1].says)
	local road = world_()
	check("the card has keys", night:key(roblox.Enum.KeyCode.R))
	run(0.5)
	check("once more, on another road", world_() ~= road and night.job.id == "slash" and not night.isShown and night.friend ~= friend_ and friend_.isGone)
	night.shift.metres = 40 night.metres = 40
	night.rival.pace = 5
	for _ = 1, 20 do run(1) if #cards > 1 then break end end
	check("and I can", #cards == 2 and cards[2].stars >= 1 and sent[#sent]:find("done slash"), sent[#sent])
	night.isShown = false
	runs.state = "Driving"
	keys.forward = 0.6
	menu.drive(menu, "Story", "sea")
	run(4)
	check("a passenger, and nobody to race", night.job.id == "sea" and not night.friend and not night:body() and night.shift and night.shift.left < night.shift.metres and world_():profile() == "Rural", night.shift.mood)
	night:near() night:knock(0.8)
	check("who feels every bump", night.shift.mood < 60 and night.shift.passes == 1, night.shift.mood)
	runs.parts.garage()
	check("back to the phone", went == "Story" and not night.job)
	open = false
	keys.forward = 0.5
	menu:drive("Chase")
	run(1)
	runs.score = table.clone(runs.score)
	run(1)
end
-- The courses: no road, no traffic, and back again.
do
	for _, id in { "Drift", "Gymkhana" } do
		runs.state = "Driving"
		keys.forward = 0
		menu.drive(menu, id)
		run(0.1)
		local world = world_()
		check(`{id}: a place of its own`, world.plan and world.plan.id == id and world:isReady() and seenTraffic().isQuiet and modes.kind == id, world.problem)
		local start = world:start()
		local help = menu.visuals.vehicle.assists
		check("without any helpers but the one against spins", help.steering == 0 and help.drift == 0 and help.traction == 0 and help.brakes == 0 and help.counter == 1)
		check("the car stands at the start of it", (chassis.CFrame.Position - start.Position).Magnitude * 0.28 < 3)
		keys.forward = 1
		run(3)
		check("and drives on it", chassis.AssemblyLinearVelocity.Magnitude * 0.28 > 4 and math.abs(chassis.CFrame.Position.Y * 0.28 - 0.5) < 0.5 and modes.course ~= nil, chassis.AssemblyLinearVelocity.Magnitude * 0.28 * 3.6)
		keys.forward = 0
	end
	menu.drive(menu, "Endless")
	run(0.1)
	check("with the helpers back on", menu.visuals.vehicle.assists.steering > 0 and menu.visuals.vehicle.assists.drift > 0)
	check("and the road is there again", not world_().plan and not seenTraffic().isQuiet)
	menu.drive(menu, "Chase")
	run(1)
end
runs.isWreck = true
run(1)
local worn = menu.visuals.vehicle
for _, wheel in worn.wheels do wheel.tire.temperature, wheel.bent = 170, 2 end
worn.assists = { steering = 0, traction = 0, drift = 0, brakes = 0 }
runs.parts.restart()
local fresh = menu.visuals.vehicle
check("after a wreck there is another car, not the old one", fresh ~= worn and not chassis.Anchored)
check("on its own tires, with straight wheels and the driver's helpers on", fresh.wheels[1].tire.temperature < 60 and fresh.wheels[4].bent == 0 and fresh.assists.steering > 0, fresh.wheels[1].tire.temperature)
extras.modes:quit()
local cops = 0
for _, car in load("src/client/TrafficView") and modes.view.traffic.cars do cops += if car.isPolice then 1 else 0 end
check("nobody is left behind", cops == 0)
print(`{frames} frames, {slow} of them slow; {math.floor(line.sent / 1000)} kB over the line`)
print("all checks passed")
process.exit(0)

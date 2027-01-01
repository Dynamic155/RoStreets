-- Two cars in one garage: buying one, switching, fitting it out, loading it and driving it, with the real client and
-- server code. Run from the repo root: lune run tests/cars
local fs = require("@lune/fs")
local fake = require("./fake")
local load, task, roblox = fake.load, fake.task, fake.roblox
local Instance, CFrame, Vector3 = roblox.Instance, roblox.CFrame, roblox.Vector3

local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, if value == nil then "" else value)
	assert(ok, name)
end

-- What Lune leaves out.
pcall(roblox.implementMethod, "ParticleEmitter", "Emit", function() end)
pcall(roblox.implementMethod, "ParticleEmitter", "Clear", function() end)
pcall(roblox.implementMethod, "Trail", "Clear", function() end)
pcall(roblox.implementProperty, "Part", "Destroying", function() return { Once = function() end } end)
for _, class in { "TextButton", "TextBox" } do
	for _, name in { "Activated", "MouseEnter", "MouseLeave", "InputBegan", "FocusLost" } do pcall(roblox.implementProperty, class, name, function() return { Connect = function() end } end) end
end
fake.services.TweenService = { Create = function(_, target, _, goal)
	return { Play = function() for k, v in goal do target[k] = v end end, Completed = { Wait = function() task.wait() end } }
end }
fake.services.Lighting = { FindFirstChildOfClass = function() return nil end, ClockTime = 14.6, Brightness = 3.1 }
fake.services.EncodingService = { Base64Decode = function(_, b) return fake.decode(buffer.tostring(b)) end }
fake.services.UserInputService = { TouchEnabled = false, KeyboardEnabled = true, InputChanged = { Connect = function() end }, InputEnded = { Connect = function() end }, GetFocusedTextBox = function() return nil end, IsMouseButtonPressed = function() return false end }
load("src/client/Style").fit = function() end
load("src/client/Swipe").run = function(change) change() end
load("src/client/CarDamage").dress = function(_, piece) piece.isDressed = true end
local screens = Instance.new("Folder")
local players = { LocalPlayer = { WaitForChild = function() return screens end } }
fake.services.Players = players
local stored = {}
fake.services.DataStoreService = { GetDataStore = function() return {
	GetAsync = function(_, key) return stored[key] end, UpdateAsync = function(_, key, edit) local new = edit(if type(stored[key]) == "table" then table.clone(stored[key]) else stored[key]) if new ~= nil then stored[key] = new end end,
} end }
local remote = {}
remote.InvokeServer = function(self, ...) task.wait() return self.OnServerInvoke(remote.player, ...) end
local function file(path)
	return setmetatable({ __path = path }, { __index = function(_, k)
		if k == "WaitForChild" then return function(_, n) return file(path .. "/" .. n) end end
		if k == "FindFirstChild" then return function(_, n) return if fs.isFile(`{path}/{n}.luau`) then file(path .. "/" .. n) else nil end end
		return file(path .. "/" .. k)
	end })
end
fake.services.ReplicatedStorage = { Shared = file("src/shared"), WaitForChild = function(self, n) return if n == "Shared" then self.Shared elseif n == "LiveryArt" then fake.art else remote end }

local Catalog, Cars, Cargo = load("src/shared/Garage/Catalog"), load("src/shared/Garage/Cars"), load("src/shared/Vehicle/Cargo")
local Settings, Vehicle, Panels = load("src/shared/Vehicle/Settings"), load("src/shared/Vehicle/Vehicle"), load("src/shared/Vehicle/Panels")
local Key = roblox.Enum.KeyCode

-- ---------------------------------------------------------------- What comes with a car makes room for what is bought
local cab = Catalog.new("taxi")
for id in Catalog.book("taxi").items do cab.owned[id] = true end
check("a taxi comes with its sign", cab.parts.top == "top.taxi")
check("and with checkers down its sides", cab.parts.band == "band.squares" and Catalog.mounted("taxi", cab.parts)["band.squares"] == true)
assert(Catalog.fit(cab, "topper", "topper.duck"))
check("which makes room for a duck", cab.parts.top == "top.none" and cab.parts.topper == "topper.duck")
assert(Catalog.fit(cab, "top", "top.taxi"))
check("and the other way round", cab.parts.top == "top.taxi" and cab.parts.topper == "")
local stage = Catalog.new("rally")
for id in Catalog.book("rally").items do stage.owned[id] = true end
check("the rally hatch comes with lamps and a scoop", stage.parts.pod == "pod.four" and stage.parts.top == "top.scoop")
assert(Catalog.fit(stage, "mascot", "mascot.cat"))
check("the cat wants the hood for itself", stage.parts.pod == "pod.none")
check("no roof, no roof toys and no cage", Catalog.book("roadster").slots.topper == nil and Catalog.book("roadster").slots.cage == nil)

-- ---------------------------------------------------------------- What goes with what on the pickup
local g = Catalog.new("truck")
for id in Catalog.book("truck").items do g.owned[id] = true end
check("a pickup comes with its own parts", g.car == "truck" and g.parts.wheels == "wheels.stock" and g.parts.nose == "face.stock" and g.parts.bar == nil)
check("parts of the other car do not fit", not Catalog.fit(g, "wheels", "wheels.drift") and not Catalog.fit(g, "bar", "bar.v") and not Catalog.buy(g, 1e6, "wheels.drift"))
assert(Catalog.fit(g, "load", "load.barrels") and Catalog.fit(g, "bed", "bed.cover"))
check("a cover empties the bed", g.parts.load == "")
assert(Catalog.fit(g, "load", "load.logs"))
check("and a load takes the cover off", g.parts.bed == "")
assert(Catalog.fit(g, "harness", "belts.race"))
check("race belts bring the buckets", g.parts.seats == "seats.bucket")
assert(Catalog.fit(g, "exhaust", "pipes.stacks") and Catalog.fit(g, "bed", "bed.box"))
check("stacks and a tool box fight over the same spot", g.parts.exhaust == "pipes.stock")
assert(Catalog.fit(g, "hood", "hood.cowl") and Catalog.fit(g, "charger", "blower.roots"))
local on = Catalog.mounted("truck", g.parts)
check("a blower replaces the hood and the air box", g.parts.hood == "" and on["panel.cut"] and not on["panel.whole"] and not on["air.stock"])
assert(Catalog.fit(g, "nose", "nose.bull"))
check("a bull bar goes over the bumper", Catalog.mounted("truck", g.parts)["face.stock"] and (Catalog.fit(g, "nose", "nose.winch") and not Catalog.mounted("truck", g.parts)["face.stock"]))

-- ---------------------------------------------------------------- The server
local Save = load("src/server/Save")
fake.newInstance = function(class) return if class == "RemoteFunction" then remote else nil end
local Shop = load("src/server/Shop")
Shop.start()
fake.newInstance = nil
local shaped = {}
Shop.onDrive = function(player) table.insert(shaped, Save.get(player).car) end
local function newPlayer(id) return setmetatable({ UserId = id, Name = "P" .. id, Parent = players, attributes = {} }, { __index = { SetAttribute = function(self, k, v) self.attributes[k] = v end } }) end
local player = newPlayer(7)
remote.player = player
local old = Catalog.new()
old.owned["wheels.steel"], old.owned.mixer, old.parts.wheels = true, true, "wheels.steel"
stored.Player_7 = { cash = 21000, garage = { parts = old.parts, paint = old.paint, owned = old.owned } } -- from before there was a second car
Save.load(player)
local record = Save.get(player)
check("an old garage becomes the coupe's", record.car == "coupe" and record.garage == record.garages.coupe and record.garage.parts.wheels == "wheels.steel" and record.garages.truck == nil)
check("a car that is not owned cannot be driven", remote:InvokeServer("drive", "truck").ok == false and record.car == "coupe")
check("nor one that does not exist be bought", remote:InvokeServer("buyCar", "tank").ok == false and remote:InvokeServer("buyCar", 5).ok == false and record.cash == 21000)

-- ---------------------------------------------------------------- The cars themselves
local stock = load("src/client/Stock").new()
local model = Instance.new("Model")
local chassis = Instance.new("Part")
chassis.Parent = model
model.PrimaryPart = chassis
model:SetAttribute("DriverSide", 1)
local CarVisuals = load("src/client/CarVisuals")
local rigs = {}
local menu
local shown
local function showCar(id)
	if not rigs[id] then
		local spec = Cars.find(id)
		local garage = stock.garages[id] or Catalog.new(id)
		rigs[id] = CarVisuals.new(model, spec, Vehicle.new(nil, spec.settings(garage.parts), Settings.fullAssists()), Panels.new(id), garage)
	end
	for other, visuals in rigs do visuals:hide(other ~= id) end
	shown = rigs[id]
	if menu then
		shown.stage = menu.visuals.stage
		menu.visuals = shown
		menu:place()
	end
end
showCar("coupe")
local seen, lensNow
menu = load("src/client/Menu").new({ stock = stock, visuals = shown, camera = { hold = function(_, frame, lens) seen, lensNow = frame, lens end }, showCar = showCar, play = function() end })
menu:open("Main")
for _ = 1, 3 do menu:key(Key.Down) end menu:key(Key.Return)
check("the menu leads to the cars", menu.room == "Cars" and menu.screens.Cars.title.Text == "COUPE" and menu.screens.Cars.label.Text == "CUSTOMIZE")
do
	local roll = menu.screens.Cars.roll
	menu.screens.Cars.key(Key.Up)
	local function isSeen() local y = (menu.screens.Cars.list.at - 1) * 70 return y >= roll.CanvasPosition.Y and y + 64 <= roll.CanvasPosition.Y + roll.Size.Y.Offset end
	check("the list rolls down to its end", roll.CanvasPosition.Y > 0 and isSeen(), roll.CanvasPosition.Y)
	for _ = 1, 40 do menu.screens.Cars.key(Key.Up) assert(isSeen(), "the chosen car is out of sight") end
	for _ = 1, 40 do menu.screens.Cars.key(Key.Down) assert(isSeen(), "the chosen car is out of sight") end
	check("whatever is chosen is always in sight", true)
	menu.screens.Cars.key(Key.Down)
	check("and back up again", roll.CanvasPosition.Y == 0 and menu.screens.Cars.title.Text == "COUPE")
end
menu:key(Key.Down)
for _ = 1, 400 do if rigs.truck and menu.screens.Cars.label.Text:find("BUY") then break end task.wait() end
check("the pickup rolls in to be looked at", menu.visuals == rigs.truck and menu.screens.Cars.label.Text == "BUY   $20,000" and rigs.coupe.body.folder.Parent == nil, menu.screens.Cars.lines[1].Text)
menu:key(Key.Return)
for _ = 1, 100 do if stock.car == "truck" then break end task.wait() end
task.wait(0.1)
check("and is bought", stock.car == "truck" and stock.cash == 1000 and record.car == "truck" and stock.garage.car == "truck" and shaped[#shaped] == "truck")
check("the colour mixer came along", stock.garage.owned.mixer == true and not stock.garage.owned["wheels.steel"])
check("the coupe is as it was", record.garages.coupe.parts.wheels == "wheels.steel" and record.garage == record.garages.truck)

-- ---------------------------------------------------------------- Working on it
menu:key(Key.Return)
check("then worked on", menu.room == "Customize" and #menu.screens.Customize.list.rows == 11)
local truck = rigs.truck
local function count(group, pattern)
	local n = 0
	for _, piece in truck.body.groups[group] or {} do if piece.part.Name:find(pattern) then n += 1 end end
	return n
end
check("it stands on six-spoke wheels with a chrome bumper", count("WheelFrontLeft", "wheels_stock") >= 2 and count("Body", "face_stock") >= 2 and count("Body", "seats_bench") >= 2)
menu:turnPage(6)
menu:choose(2)
task.wait(0.3)
check("a load can be looked at first", truck.cargo.cargo.load == "load.crates" and #truck.cargo.cargo.items == 7 and stock.garage.parts.load == "")
menu:key(Key.Return)
for _ = 1, 100 do if stock.garage.parts.load == "load.crates" then break end task.wait() end
check("then paid for", stock.cash == 900 and stock.garage.parts.load == "load.crates")
menu:choose(6) task.wait(0.2) menu:turnPage(1) task.wait(0.3)
check("one that was not paid for is taken out again", truck.cargo.cargo.load == "load.crates" and #truck.cargo.cargo.items == 7)
for page = 1, 9 do
	menu:turnPage(page)
	for tab = 1, 6 do menu:turnTab(tab) for pick = 1, 17 do menu:choose(pick) end end
	truck:update(1 / 60)
end
task.wait(1)
check("every shelf can be reached", true)
menu:turnPage(6) menu:turnTab(4) menu:choose(1)
check("trailers are looked at in a hall of their own", truck.trailer.isOut and truck.trailer.id == "" and stock.garage.parts.trailer == "")
local stood = truck.stage
menu:choose(5)
for _ = 1, 300 do if truck.trailer.id == "trailer.carrier" then break end task.wait() end
truck:update(1 / 60)
local tow = truck.trailer
local there = tow.pieces[1].part.CFrame.Position - truck.stage.Position
check("the carrier stands behind the pickup", tow.id == "trailer.carrier" and #tow.pieces > 50 and there.Magnitude * 0.28 < 12 and truck.stage == stood and menu.screens.Customize.note.Text:find("2.5 t, $450", 1, true) ~= nil, menu.screens.Customize.note.Text)
check("and it can be bought", stock.garage.parts.trailer == "" and menu.screens.Customize.button.Visible)
menu:turnTab(1) task.wait(0.2)
check("put back when one looks at something else", not tow.isOut and tow.id == "" and #tow.pieces == 0)
menu:key(Key.Backspace)
task.wait(0.5)
menu:go("Shop") menu:key(Key.Down) task.wait(0.4)
check("VIP shows its own things on a pickup", truck.body.paint.wrap ~= "wrap.Royal" and count("WheelFrontLeft", "wheels_saw") >= 2)
menu:go("Main") task.wait(0.4)
check("and nothing of it stays", count("WheelFrontLeft", "wheels_saw") == 0 and truck.body.paint.wrap == "")

-- ---------------------------------------------------------------- What moves underneath
local function part(name) return truck.underbody.axles[2][name] end
truck:update(1 / 60)
check("the solid axle joins the rear wheels", truck.underbody.axles[2].live and part("tubes")[1].CFrame.Position.Y < part("leaves")[1].CFrame.Position.Y + 1)
local tie = truck.underbody.axles[1].ties[1]
local before = tie.CFrame.Position
truck.stage = nil
chassis.CFrame = CFrame.new(0, 3, 0)
local front = truck.vehicle.wheels[1]
truck:update(1 / 60)
for _ = 1, 30 do truck:update(1 / 60) end
local straight = tie.CFrame.Position
for _ = 1, 60 do front.steerAngle, truck.vehicle.wheels[2].steerAngle = 25, 25 truck:update(1 / 60) end
check("the steering rods move with the wheels", (tie.CFrame.Position - straight).Magnitude * 0.28 > 0.03, (tie.CFrame.Position - straight).Magnitude * 0.28)
local shaft = part("shaft").weight
local first = shaft.CFrame
for _, wheel in truck.vehicle.wheels do wheel.shownAngularVelocity = 9 end
truck:update(1 / 60)
check("the shaft turns with them", (shaft.CFrame.Position - first.Position).Magnitude > 0.01)
local arm = truck.underbody.axles[1].arms[1]
local level = arm.CFrame.Position.Y
front.springLength -= 0.08
for _ = 1, 30 do truck:update(1 / 60) end
check("the anti-roll bar's arm follows its wheel", (arm.CFrame.Position.Y - level) * 0.28 > 0.02, (arm.CFrame.Position.Y - level) * 0.28)
local parts = table.clone(truck.parts)
parts.drive, parts.ride = "drive.all", "ride.lift"
truck:fit(parts)
check("four driven wheels get a second shaft", truck.underbody.axles[1].shaft ~= nil and truck.vehicle.wheels[1].axle.driveShare > 0)
check("a lift kit lifts it", truck.vehicle.wheels[1].axle.rest > 0.44)
local coupe = rigs.coupe
coupe:hide(false) coupe:update(1 / 60)
check("the coupe has its bars, rack and shaft as well", coupe.underbody.axles[1].bar and coupe.underbody.axles[1].rack and coupe.underbody.axles[2].shaft and not coupe.underbody.axles[2].tubes and coupe.wheels[4].links.shaft ~= nil)

-- Nothing under the pickup may hang in the road or stick out past the wheels.
truck:fit(Catalog.new("truck").parts)
truck.stage = CFrame.new()
for _ = 1, 60 do truck:update(1 / 60) end
local lowest, widest = math.huge, 0
for _, one in truck.body.folder:GetChildren() do
	if one.Name == "Link" then
		local p, s = one.CFrame, one.Size / 2
		local reach = Vector3.new(math.abs(p.RightVector.X) * s.X + math.abs(p.UpVector.X) * s.Y + math.abs(p.LookVector.X) * s.Z, math.abs(p.RightVector.Y) * s.X + math.abs(p.UpVector.Y) * s.Y + math.abs(p.LookVector.Y) * s.Z, 0)
		lowest = math.min(lowest, (p.Position.Y - reach.Y) * 0.28)
		widest = math.max(widest, (math.abs(p.Position.X) + reach.X) * 0.28)
	end
end
check("nothing underneath drags on the road", lowest > 0.15, lowest)
check("nor sticks out", widest < 0.90, widest)

-- The light under it runs along the underside.
local Shape, under = load("src/shared/Damage/Shape"), {}
for _, name in fs.readDir("src/shared/TruckMesh") do
	if name:find("^Body_Paint") or name:find("^Body_Trim") then
		local shape = Shape.decode(fake.decode(fs.readFile("src/shared/TruckMesh/" .. name):match('"(.-)"')))
		for _, f in shape.faces do table.insert(under, { shape.positions[f[1]], shape.positions[f[2]], shape.positions[f[3]] }) end
	end
end
local off = 0
for _, tube in Cars.find("truck").tubes do
	for _, share in { 0.02, 0.35, 0.65, 0.98 } do
		local at, y = tube[1] + (tube[2] - tube[1]) * share, math.huge
		for _, f in under do
			local a, b, c = f[1], f[2], f[3]
			local d = (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
			if math.abs(d) > 1e-9 then
				local u = ((b.z - c.z) * (at.x - c.x) + (c.x - b.x) * (at.z - c.z)) / d
				local w = ((c.z - a.z) * (at.x - c.x) + (a.x - c.x) * (at.z - c.z)) / d
				if u >= 0 and w >= 0 and u + w <= 1 then y = math.min(y, u * a.y + w * b.y + (1 - u - w) * c.y) end
			end
		end
		print(string.format("     tube at %.2f %.3f %.2f, underside %.3f", at.x, at.y, at.z, y))
		off = math.max(off, math.abs(at.y - y))
	end
end
check("the tubes touch its underside", off < 0.004, off)

-- What a crash can knock off it.
do
	local Loose, sources = load("src/shared/Damage/Loose"), {}
	for i, piece in truck.body.damage.pieces do sources[i] = { material = piece.material, group = piece.group, shape = fake.shape(piece.text) } end
	local by, names = {}, {}
	for _, one in Loose.find(sources, Cars.find("truck").wide) do by[one.name] = true table.insert(names, one.name) end
	for _, name in { "Mirror Left", "Mirror Right", "Plate Front", "Plate Back", "TailLight Left Back", "TailLight Right Back", "Headlight Left Front", "Headlight Right Front" } do assert(by[name], "the pickup has no " .. name) end
	check("mirrors, plates and lamps can fall off", #names <= 18, table.concat(names, ", "))
end
-- Its doors and lids.
do
	local panels = Panels.new("truck")
	local still = { position = vector.zero, right = vector.create(1, 0, 0), up = vector.create(0, 1, 0), forward = vector.create(0, 0, 1), velocity = vector.zero, angularVelocity = vector.zero }
	local function wait(seconds) for _ = 1, seconds * 60 do panels:simulate(still, 9.81, 1 / 60) end end
	for name in panels.list do panels:toggle(name) end
	wait(5)
	for name, panel in panels.list do check(`{name} opens and stays open`, panel.angle > panel.spec.open * 0.85, math.deg(panel.angle)) end
	for name in panels.list do panels:toggle(name) end
	wait(5)
	for name, panel in panels.list do check(`{name} shuts`, panel.isLatched, math.deg(panel.angle)) end
	-- The way it turns on screen is the way it turns in the physics: the gate falls back, away from the bed.
	truck.stage = CFrame.new()
	truck.opened = { Boot = math.rad(90) }
	truck.body.groups.Boot[1].offset = CFrame.new(Vector3.new(0, 1.1, 2.76) / 0.28)
	truck:update(1 / 60)
	local at = truck.showing:PointToObjectSpace(truck.body.groups.Boot[1].part.CFrame.Position) * 0.28
	check("the tailgate folds down behind the bed", at.Z > 3.1 and math.abs(at.Y - 0.712) < 0.03, at)
	truck.opened = {}
end

-- ---------------------------------------------------------------- The six that came later
do
	local Loose = load("src/shared/Damage/Loose")
	local mine = stock.garage
	-- These garages are only made up, so the server is not asked about them.
	local askServer = stock.ask
	stock.ask = function() return true end
	for _, spec in Cars.list do
		if spec.id == "coupe" or spec.id == "truck" then continue end
		showCar(spec.id)
		stock.car, stock.garage = spec.id, Catalog.new(spec.id)
		menu:go("Customize")
		local it = rigs[spec.id]
		-- Every part of every shelf, on the car.
		local n = 0
		for name, slot in Catalog.book(spec.id).slots do
			for _, thing in slot.items do
				local parts = table.clone(it.parts)
				parts[name] = thing.id
				Catalog.settle(spec.id, parts, name)
				it:fit(parts)
				n += 1
			end
		end
		do -- lamps, flames, smoke and the light underneath
			local parts = Catalog.new(spec.id).parts
			parts.lamps, parts.flame, parts.smoke, parts.underfx = "lamps.pink", "flame.green", "smoke.blue", "underfx.breathe"
			it:light({ 60, 220, 230 })
			it:fit(parts)
			it.stage, it.demo = CFrame.new(), "lamps"
			for _ = 1, 60 do it:update(1 / 60) end
			local lens = it.body.byMaterial.Headlight[1]
			assert(lens.Color.G < 0.7 and lens.Color.R > 0.95 and it.beams[1].Enabled and it.beams[1].Color.G < 0.8, "pink lamps")
			assert(it.flames[1].Color.Keypoints[1].Value.G > 0.95 and it.wheels[3].smoke.Color.Keypoints[1].Value.B > 0.95, "green flames and blue smoke")
			local least, most = 9, 0
			for _ = 1, 260 do it:update(1 / 60) local b = it.under.lights[1].Brightness least, most = math.min(least, b), math.max(most, b) end
			assert(least < 1.2 and most > 4.6, "breathing")
			it.demo = "flame" it:update(1 / 60)
			assert(it.flames[1].Enabled, "flames for show")
			parts.underfx, parts.flame, parts.smoke = "underfx.rainbow", "flame.rainbow", "smoke.rainbow"
			it:fit(parts)
			it.demo = "smoke"
			for _ = 1, 30 do it:update(1 / 60) end
			assert(it.under.tubes[1].Color ~= it.under.tubes[3].Color and it.wheels[3].smoke.Rate > 0, "rainbow")
			it.demo = nil
			it:fit(Catalog.new(spec.id).parts)
			it:light({ 0, 0, 0 })
			it:update(1 / 60)
			assert(it.under.tubes[1].Transparency == 1 and it.lampColor.G > 0.95 and it.smokeColor.R > 0.8, "and all of it plain again")
		end
		it:fit(Catalog.new(spec.id).parts)
		it.stage = CFrame.new()
		for _ = 1, 40 do it:update(1 / 60) end
		local lowest, widest, plates = math.huge, 0, 0
		for _, one in it.body.folder:GetChildren() do
			local p, h = one.CFrame, one.Size / 2
			local function reach(axis) return math.abs(p.RightVector[axis]) * h.X + math.abs(p.UpVector[axis]) * h.Y + math.abs(p.LookVector[axis]) * h.Z end
			if one.Name == "Link" then lowest = math.min(lowest, (p.Position.Y - reach("Y")) * 0.28) widest = math.max(widest, (math.abs(p.Position.X) + reach("X")) * 0.28) end
			if one.Name:find("Plate$") then plates += 1 end
		end
		check(`{spec.name}: {n} parts go on and off`, plates == 2 and #it.body.signs == 2, plates)
		check(`{spec.name}: nothing underneath drags or sticks out`, lowest > 0.07 and widest < spec.wide + 0.03, `{lowest} {widest}`)
		local by, sources = {}, {}
		for i, piece in it.body.damage.pieces do sources[i] = { material = piece.material, group = piece.group, shape = fake.shape(piece.text) } end
		for _, one in Loose.find(sources, spec.wide) do by[one.name] = true end
		for _, name in { "Mirror Left", "Mirror Right", "Plate Front", "Plate Back" } do assert(by[name], `{spec.id} has no {name}`) end
		local panels = Panels.new(spec.id)
		local still = { position = vector.zero, right = vector.create(1, 0, 0), up = vector.create(0, 1, 0), forward = vector.create(0, 0, 1), velocity = vector.zero, angularVelocity = vector.zero }
		local function wait(seconds) for _ = 1, seconds * 60 do panels:simulate(still, 9.81, 1 / 60) end end
		for name in panels.list do panels:toggle(name) end
		wait(5)
		for name, panel in panels.list do assert(panel.angle > panel.spec.open * 0.85, `{spec.id}: {name} opens only {math.deg(panel.angle)}`) end
		for name in panels.list do panels:toggle(name) end
		wait(5)
		for name, panel in panels.list do assert(panel.isLatched, `{spec.id}: {name} does not shut, {math.deg(panel.angle)}`) end
		check(`{spec.name}: doors and lids open and shut`, true)
		for page = 1, #Catalog.book(spec.id).pages do menu:turnPage(page) for tab = 1, 5 do menu:turnTab(tab) menu:choose(2) end end
		-- However one turns about it, the camera stays between the walls and out of the car.
		local Garage = load("src/client/Garage")
		local looks, tight, widest_ = 0, 1, 0
		local function peek(name, isTowing)
			for turn = 0, 11 do for _, tilt in { -0.9, 0, 1.3 } do
				menu.spin, menu.tilt = turn * math.pi / 6, tilt
				menu:look(true)
				local set = Garage.setOf(name, spec.far, isTowing)
				local p, room = set:at(0, 0, 0):PointToObjectSpace(seen.Position) * 0.28, set.room
				assert(math.abs(p.X) < room.w / 2 - 0.3 and p.Z > -room.d / 2 + 0.3 and p.Z < room.d / 2 + 2.5 and p.Y > 0.1 and p.Y < room.h - 0.3, `{spec.id} {name} {menu.page} {menu.tab}: camera in the wall at {p}`)
				local q = it.stage:PointToObjectSpace(seen.Position) * 0.28
				assert(not (math.abs(q.X) < spec.wide and math.abs(q.Z - spec.middle.z * -1) < spec.shell.z and q.Y < spec.middle.y + spec.shell.y), `{spec.id} {name} {menu.page} {menu.tab}: camera in the car at {q}`)
				looks += 1
				widest_ = math.max(widest_, lensNow)
			end end
			menu.spin, menu.tilt = 0, 0
		end
		for page, one in Catalog.book(spec.id).pages do
			menu:turnPage(page)
			for tab = 1, 5 do menu:turnTab(tab) peek("Customize", it.trailer.isOut) end
		end
		for _, name in { "Cars", "Shop", "Main", "Play" } do
			menu:open(name)
			it.trailer.isOut = false
			peek(name)
		end
		check(`{spec.name}: the camera stays between the walls`, true, `{looks} looks, widest lens {widest_}`)
		menu:open("Customize")
		menu:go("Main")
	end
	stock.car, stock.garage = "truck", mine
	stock.ask = askServer
	showCar("truck")
end

-- ---------------------------------------------------------------- Losing a load
local spilled = 0
truck.parts.load = "load.barrels"
truck:reload()
local cargo = truck.cargo.cargo
local upside = { position = vector.create(0, 2, 0), right = vector.create(-1, 0, 0), up = vector.create(0, -1, 0), forward = vector.create(0, 0, 1), velocity = vector.zero, angularVelocity = vector.zero }
for _ = 1, 120 do
	cargo:simulate(upside, vector.create(0, 0.66, 0.26), 9.81, 0, 1 / 60)
	spilled += truck.cargo:shed(CFrame.new(), Vector3.zero, { spill = function(_, meshes, frames, velocity)
		assert(#meshes == 3 and #frames == 3 and velocity.Magnitude < 200)
	end })
end
check("on its roof it loses everything", spilled == 6 and #cargo.items == 0 and next(truck.cargo.shown) == nil and cargo:left() == 0, spilled)
truck:reload()
check("a new run loads it again", #cargo.items == 6)

-- ---------------------------------------------------------------- Kept
local until_ = os.clock() + 20
while next(stock.waiting) and os.clock() < until_ do task.wait(0.2) end
Save.leave(player)
check("saved for both cars, without the passes", stored.Player_7.car == "truck" and stored.Player_7.garages.truck.parts.load == "load.crates" and stored.Player_7.garages.coupe.parts.wheels == "wheels.steel" and stored.Player_7.garages.truck.passes == nil)
local again = newPlayer(7)
Save.load(again)
check("and read back", Save.get(again).car == "truck" and Save.get(again).garage.parts.load == "load.crates" and Save.get(again).garages.coupe.owned["wheels.steel"])
remote.player = again
check("the coupe can be taken again", remote:InvokeServer("drive", "coupe").ok and Save.get(again).garage.parts.wheels == "wheels.steel")
Save.leave(again)
stored.Player_7.car, stored.Player_7.garages.truck = "truck", nil
Save.load(again)
check("a save that names a car it lacks falls back to the first", Save.get(again).car == "coupe")
print("all checks passed")

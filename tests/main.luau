-- Runs the client's main script itself on a flat floor: sets off in the coupe, changes to the pickup, loads it and drives
-- that. The screens, sounds and the server's shop are stand-ins. Run from the repo root: lune run tests/main
local fake = require("./fake")
local load, task, roblox = fake.load, fake.task, fake.roblox
local Instance, CFrame, Vector3 = roblox.Instance, roblox.CFrame, roblox.Vector3
local STUD, G = 0.28, 9.81 / 0.28

local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, if value == nil then "" else value)
	assert(ok, name)
end
pcall(roblox.implementMethod, "ParticleEmitter", "Emit", function() end)
pcall(roblox.implementMethod, "ParticleEmitter", "Clear", function() end)
pcall(roblox.implementMethod, "Trail", "Clear", function() end)
pcall(roblox.implementProperty, "Part", "Destroying", function() return { Once = function() end } end)
fake.services.EncodingService = { Base64Decode = function(_, b) return fake.decode(buffer.tostring(b)) end }
load("src/client/CarDamage").dress = function(_, piece) piece.isDressed = true end

local changed
local shared = fake.node("src/shared")
fake.services.ReplicatedStorage = { Shared = shared, WaitForChild = function(_, name) return if name == "Shared" then shared else { OnClientEvent = { Connect = function(_, fn) changed = fn end } } end }
-- Something that takes anything.
local function blank(extra)
	return setmetatable(extra or {}, { __index = function() return function() end end })
end
local Catalog, Cars = load("src/shared/Garage/Catalog"), load("src/shared/Garage/Cars")
local stock: any = blank({ car = "coupe", garages = { coupe = Catalog.new("coupe"), truck = Catalog.new("truck") }, settings = load("src/shared/Garage/Options").read(nil), plate = "", chances = 0, cash = 0 })
stock.wear = function(self) return load("src/shared/Garage/Wear").seen(self.garage.wear, self.settings.harm == 1) end
stock.garage = stock.garages.coupe
stock.garages.truck.parts.load = "load.crates"
local menuParts, open = nil, true
local menu: any
local keys = { forward = 0, backward = 0, handbrake = 0, steer = 0, nitro = 0, analog = false }
local said, shapes = {}, {}
local stand = {
	Stock = { new = function() return stock end },
	Menu = { new = function(parts)
		menuParts = parts
		menu = blank({ visuals = parts.visuals, isOpen = function() return open end, open = function() open = true parts.visuals.stage = CFrame.new(0, 3000, 0) end })
		return menu
	end },
	Hud = { new = function() return blank({ help = {}, telemetry = {}, say = function(_, text) table.insert(said, text) end }) end },
	Runs = { new = function() return blank({ state = "Driving", board = { board = {}, reset = function() end }, isLocked = function() return false end }) end },
	ModeHud = { new = function() return blank() end }, RaceHud = { new = function() return blank() end }, CourseHud = { new = function() return blank() end }, EngineCard = { new = function(mend) local b = blank({ isOpen = false, mend_ = mend }) b.ask = function(self, offer, go) self.offer, self.go = offer, go end return b end },  NightHud = { new = function(on) local b = blank() b.on = on return b end }, EventHud = { new = function() return blank({ folder = {}, age = 0 }) end }, Controls = { touch = false, read = function() return keys end, shown = function() return "H" end },
	Sky = blank({ NIGHT = 2, time = 0, names = { [0] = "Day", "Sunset", "Night", "Morning" } }),
	SpeedEffects = { new = function() return blank() end }, Rain = blank({ rain = 0, outside = 0, wet = 0, grip = function() return 1 end, pay = function() return 1 end }), CarSounds = { new = function(vehicle) return blank({ vehicle = vehicle }) end },
	Deliveries = { new = function() return blank() end }, PartyHud = { new = function() return blank() end }, Market = blank(), Progress = blank(), World = blank(), TrafficView = blank(), TrafficSounds = blank(), AdminMenu = { new = function() return blank({ on = {}, isAdmin = true }) end }, Radio = blank(),
}
for name, module in stand do fake.preset("src/client/" .. name, module) end
load("src/client/Sounds").files = function() return {} end

local car = load("src/shared/CarBuilder").build(Cars.find("coupe"))
local chassis: any = car.PrimaryPart
-- The one that the script is about to build.
load("src/shared/CarBuilder").build = function() return car end
-- What Lune's parts lack: mass and movement.
-- Position is a value of its own there, so it is kept in step by hand.
local function put(to) chassis.CFrame, chassis.Position = to, to.Position end
local function weigh() put(chassis.CFrame) end
weigh()
chassis.AssemblyLinearVelocity, chassis.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
local CarShape = load("src/shared/CarShape")
local shape = CarShape.apply
CarShape.apply = function(...) shape(...) weigh() end
roblox.implementMethod("Model", "PivotTo", function(_, to) put(to) end)
for _, class in { "Folder", "Model", "Part" } do roblox.implementMethod(class, "WaitForChild", function(self, name) return self:FindFirstChild(name) end) end

local step, frame
fake.services.RunService = { PreSimulation = { Connect = function() end }, BindToSimulation = function(_, fn) step = fn end, BindToRenderStep = function(_, _, _, fn) frame = fn end }
fake.services.ContentProvider = { PreloadAsync = function() end }
local player = { UserId = 1, WaitForChild = function() return nil end, GetAttribute = function(_, name) return name == "IsAdmin" end }
fake.services.Players = { LocalPlayer = player }
fake.services.UserInputService = { TouchEnabled = false, KeyboardEnabled = true, MouseEnabled = false, InputEnded = { Connect = function() end }, InputBegan = { Connect = function() end }, IsMouseButtonPressed = function() return false end, GetMouseLocation = function() return roblox.Vector2.zero end, GetLastInputType = function() return roblox.Enum.UserInputType.Keyboard end }
local camera = { CFrame = CFrame.new(), FieldOfView = 70, ViewportSize = roblox.Vector2.new(1280, 720) }
fake.world_ = { Gravity = G, CurrentCamera = camera, FindFirstChild = function() return nil end,
	GetAttribute = function(_, name) return if name == "Spawn" then CFrame.new() else nil end, GetServerTimeNow = function() return 0 end, GetPartBoundsInRadius = function() return {} end,
	Raycast = function(_, from, way)
		local t = -from.Y / way.Y
		return if t >= 0 and t <= 1 then { Position = from + way * t, Normal = Vector3.new(0, 1, 0), Material = roblox.Enum.Material.Asphalt, Distance = way.Magnitude * t } else nil
	end }

fake.quiet = true
load("src/client/Main.client")
check("it starts", step ~= nil and frame ~= nil and menuParts ~= nil)

local force, torque = chassis:FindFirstChild("DriveForce"), chassis:FindFirstChild("DriveTorque")
local function run(seconds, each)
	for i = 1, seconds * 60 do
		if each then each() end
		step(1 / 60)
		local velocity, spin = chassis.AssemblyLinearVelocity, chassis.AssemblyAngularVelocity
		local size = chassis.Size
		local mass = size.X * size.Y * size.Z
		local inertia = Vector3.new(size.Y ^ 2 + size.Z ^ 2, size.X ^ 2 + size.Z ^ 2, size.X ^ 2 + size.Y ^ 2) * (mass / 12)
		for _ = 1, 4 do
			local h = 1 / 240
			velocity += (force.Force / mass - Vector3.new(0, G, 0)) * h
			local cf = chassis.CFrame
			spin += cf:VectorToWorldSpace(cf:VectorToObjectSpace(torque.Torque) / inertia) * h
			local w = spin * h
			local turned = if w.Magnitude > 1e-9 then CFrame.fromAxisAngle(w.Unit, w.Magnitude) else CFrame.new()
			put(CFrame.new(cf.Position + velocity * h) * turned * (cf - cf.Position))
		end
		chassis.AssemblyLinearVelocity, chassis.AssemblyAngularVelocity = velocity, spin
		frame(1 / 60)
		if i % 20 == 0 then task.wait() end
	end
end
local function kmh() return -chassis.AssemblyLinearVelocity.Z * STUD * 3.6 end
local function hull(i) return car:FindFirstChild("Hull" .. i) end

open = false
menuParts.play()
check("the coupe has its own size", car:GetAttribute("Car") == "coupe" and math.abs(hull(1).Size.X * STUD - 1.74) < 0.01)
run(1)
keys.forward = 1
run(4)
check("and drives", kmh() > 65 and kmh() < 95, kmh())
keys.forward = 0

-- Into the garage for the other one.
menu:open()
menuParts.showCar("truck")
run(0.5)
check("the pickup stands on the stage", menu.visuals.spec.id == "truck" and menu.visuals.cargo.cargo.load == "load.crates")
stock.car, stock.garage = "truck", stock.garages.truck
stock.garage.parts.drive = "drive.all"
menu.visuals:fit(stock.garage.parts)
menu.visuals.stage = nil
open = false
menuParts.play()
check("it takes over the body on the road", car:GetAttribute("Car") == "truck" and math.abs(hull(1).Size.X * STUD - 1.90) < 0.01 and math.abs(chassis.Size.Z * STUD - 5.1) < 0.01)
local weld = hull(2):FindFirstChildOfClass("Weld")
check("with the cab above the middle of its weight", math.abs(weld.C0.Position.Y * STUD - (1.42 - 0.66)) < 0.01)
run(1.5)
local truck = menu.visuals
check("it stands on its springs", math.abs(chassis.CFrame.Position.Y * STUD - 0.62) < 0.05 and chassis.AssemblyLinearVelocity.Magnitude < 0.4, chassis.CFrame.Position.Y * STUD)
check("with the load on them", #truck.cargo.cargo.items == 7 and truck.vehicle.loadForce.y < -2800, truck.vehicle.loadForce.y)
check("the body is where the physics is", math.abs(truck.body.groups.Body[1].part.CFrame.Position.Z - chassis.CFrame.Position.Z) < 14)
keys.forward = 1
run(5)
check("and it drives", kmh() > 50 and kmh() < 90, kmh())
check("level enough", chassis.CFrame.UpVector.Y > 0.99, chassis.CFrame.UpVector.Y)
check("all four pull", truck.vehicle.wheels[1].axle.driveShare > 0 and truck.vehicle.wheels[1].driveTorque > 0)
check("nothing took that for a crash", fake.bends.bent == 0, fake.bends.bent)
-- Swerve until something falls out.
for i = 1, 10 do
	keys.steer = if i % 2 == 0 then 1 else -1
	run(0.8)
end
print("lost in the slalom:", 7 - #truck.cargo.cargo.items, "of 7;", said[1] or "nothing said")
check("still on its wheels", chassis.CFrame.UpVector.Y > 0.9, chassis.CFrame.UpVector.Y)

-- An admin takes it away again.
stock.ask = function() stock.car, stock.garage = "coupe", stock.garages.coupe end
keys.forward, keys.steer = 0, 0
changed()
run(1)
check("back in the coupe", car:GetAttribute("Car") == "coupe" and math.abs(chassis.Size.Z * STUD - 4.0) < 0.01 and truck.body.folder.Parent == nil)

-- The six others, one after another, with the real client.
for _, spec in Cars.list do
	if spec.id == "coupe" or spec.id == "truck" then continue end
	menu:open()
	stock.garages[spec.id] = Catalog.new(spec.id)
	stock.car, stock.garage = spec.id, stock.garages[spec.id]
	menuParts.showCar(spec.id)
	menu.visuals.stage = nil
	open = false
	menuParts.play()
	run(1.5)
	local mass = spec.settings().centerOfMass.y
	check(`{spec.name} stands on its springs`, math.abs(chassis.CFrame.Position.Y * STUD - (mass - 0.03)) < 0.06 and chassis.AssemblyLinearVelocity.Magnitude < 0.5, chassis.CFrame.Position.Y * STUD - mass)
	keys.forward = 1
	run(5)
	check(`{spec.name} drives`, kmh() > 40 and kmh() < 145 and chassis.CFrame.UpVector.Y > 0.98, kmh())
	keys.forward, keys.backward = 0, 0
end

-- With something in tow: it hangs on the hook, follows, and holds the car back.
local Trailers = load("src/shared/Garage/Trailers")
for car_, trailer in { van = "trailer.utility", truck = "trailer.carrier", hatch = "trailer.boat", offroad = "trailer.box", lorry = "semi.tank" } do
	menu:open()
	local garage = Catalog.new(car_)
	garage.parts.trailer = trailer
	stock.garages[car_], stock.car, stock.garage = garage, car_, garage
	menuParts.showCar(car_)
	local visuals = menu.visuals
	visuals:fit(garage.parts)
	for _ = 1, 400 do task.wait() end
	local hung = visuals.trailer
	check(`{Cars.find(car_).name} has it on the hook`, hung.id == trailer and #hung.pieces > 10 and hung.hull ~= nil and not hung.hull.CanCollide, #hung.pieces)
	visuals.stage = nil
	open = false
	menuParts.play()
	local dents = fake.bends.bent
	run(2)
	check("it stands still with it", chassis.AssemblyLinearVelocity.Magnitude < 0.6 and hung.towing.isHitched, chassis.AssemblyLinearVelocity.Magnitude)
	keys.forward = 1
	run(6)
	local spec = Trailers.find(trailer)
	local tail = hung.hull.CFrame.Position
	local back = (tail - chassis.CFrame.Position).Magnitude * STUD
	check("it pulls away", kmh() > 14 and kmh() < 100 and hung.hull.CanCollide, kmh())
	check("and the trailer is right behind", tail.Z > chassis.CFrame.Position.Z and math.abs(back - (spec.tail + 0.5) / 2 - 2.5) < 2 and math.abs(hung.towing.fold) < 0.03, back)
	check("as fast as the car", math.abs(hung.towing.along * 3.6 - kmh()) < 2, hung.towing.along * 3.6 - kmh())
	keys.steer = 0.4
	run(1.5)
	keys.steer, keys.forward, keys.handbrake = 0, 0, 0
	run(1)
	keys.backward = 1
	for _ = 1, 40 do if kmh() * -1 < 0 and chassis.AssemblyLinearVelocity.Magnitude * STUD > 0.8 then run(0.1) end end
	check("round a bend and to a stop upright", chassis.CFrame.UpVector.Y > 0.95 and math.abs(hung.towing.fold) < 1, hung.towing.fold)
	keys.backward = 0
	check("none of which counts as a crash", fake.bends.bent == dents, fake.bends.bent - dents)
	garage.parts.trailer = ""
	visuals:fit(garage.parts)
	task.wait()
	check("and off again without a trace", #hung.pieces == 0 and hung.hull == nil and #visuals.body.signs <= 3, #visuals.body.signs)
end
print("all checks passed")

--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cars = require(Shared.Garage.Cars)
local CarShape = require(Shared.CarShape)
local Panels = require(Shared.Vehicle.Panels)
local Catalog = require(Shared.Garage.Catalog)
local Tune = require(Shared.Vehicle.Tune)
local Deliveries = require("./Deliveries")
local Draft = require(Shared.Scoring.Draft)
local EventRules = require(Shared.Scoring.Events)
local Modes = require(Shared.Scoring.Modes)
local Nitro = require(Shared.Vehicle.Nitro)
local Pedals = require(Shared.Vehicle.Pedals)
local RobloxBody = require(Shared.RobloxBody)
local Banks = require(Shared.Vehicle.Banks)
local Settings = require(Shared.Vehicle.Settings)
local Setup = require(Shared.Garage.Setup)
local Fits = require(Shared.Garage.Fits)
local Wear = require(Shared.Garage.Wear)
local Vehicle = require(Shared.Vehicle.Vehicle)
local Units = require(Shared.Units)
local Config = require(Shared.Config)
local ContentProvider = game:GetService("ContentProvider")
local AdminMenu = require("./AdminMenu")
local CarBuilder = require(Shared.CarBuilder)
local CarSounds = require("./CarSounds")
local CarVisuals = require("./CarVisuals")
local ChaseCamera = require("./ChaseCamera")
local Controls = require("./Controls")
local Course = require("./Course")
local Crash = require("./Crash")
local EngineCard = require("./EngineCard")
local Extras = require("./Extras")
local Film = require("./Film/Film")
local ForceLines = require("./ForceLines")
local Hud = require("./Hud")
local Market = require("./Market")
local Menu = require("./Menu")
local Jobs = require(Shared.Scoring.Jobs)
local Offers = require(Shared.Garage.Offers)
local Party = require("./Party")
local PartyHud = require("./PartyHud")
local Rules = require(Shared.Net.Rules)
local Story = require(Shared.Story.Jobs)
local Way = require(Shared.Story.Way)
local Progress = require("./Progress")
local Radio = require("./Radio")
local Runs = require("./Runs")
local Quiet = require("./Quiet")
local Sky = require("./Sky")
local Sounds = require("./Sounds")
local SpeedEffects = require("./SpeedEffects")
local Lens = require("./Lens")
local Motion = require("./Motion")
local Style = require("./Style")
local Swipe = require("./Swipe")
local Stock = require("./Stock")
local TrafficSounds = require("./TrafficSounds")
local TrafficView = require("./TrafficView")
local Tunnel = require("./Tunnel")
local World = require("./World")

Progress.step("Rolling the car out", 0.04, 0.10)
local cars = Instance.new("Folder")
cars.Name = "Cars"
cars.Parent = workspace
local car = CarBuilder.build(Cars.list[1])
local chassis = car.PrimaryPart :: BasePart
chassis.Anchored = true
car.Parent = cars

-- Without a seed the server has laid out the test track instead. In a room this is not the road that is driven on.
local ownSeed = workspace:GetAttribute("RoadSeed") :: number?
local ownLeft = workspace:GetAttribute("DriveOnLeft") ~= false
local seed = ownSeed
local world: any, traffic: any = nil, nil
local laid = "" -- which road that is
local lastX, lastZ = 0, 12 -- where the car last was on it; metres that never shift
local ground: RobloxBody.Ground? = nil
local busy = Config.traffic
local wireTraffic: () -> () = function() end

-- Takes up the road that is there and lays another. from, x, z: where the others are, for somebody who comes later.
-- Yields until one can drive on it.
local function lay(name: string, newSeed: number, isLeft: boolean, serial: number?, from: any?, x: number?, z: number?, onProgress: ((number) -> ())?, only: string?)
	chassis.Anchored = true
	if traffic then
		traffic:destroy()
	end
	if world then
		world:destroy()
	end
	local isCourse = Modes.isCourse(only)
	local ok, road = pcall(if isCourse then Course.new :: any else World.new, if isCourse then only else newSeed, isLeft, from, only)
	if not ok then
		-- Whatever came over the line was no road. The beginning always is.
		warn(`Slipstream Streets: {road}`)
		road = World.new(newSeed, isLeft, nil, only)
	end
	world, seed, laid = road, newSeed, name
	lastX, lastZ = x or 0, z or 12
	if x and z then
		road:seek(x, z)
	end
	local at = road:spawn((x or 0) - road.originX, (z or 12) - road.originZ)
	-- The hull is welded to it and comes along. PivotTo would keep each part as far off as it was.
	chassis.CFrame = at * CFrame.new(0, 1.6, 0)
	local p = Units.toCar(at.Position)
	road:update(p.x, p.z)
	-- The street the car stands in has to be there. The next ones should be, but nobody waits for them forever.
	local start = os.clock()
	while not road:isReady() or (road:share() < 1 and os.clock() - start < (if onProgress then 25 else 9)) do
		if onProgress then
			onProgress(road:share())
		end
		task.wait()
	end
	traffic = if isCourse then Quiet.new() else TrafficView.new(road, newSeed, busy, serial)
	wireTraffic()
end
local stock: any = nil
if ownSeed then
	ground = function(x: number, z: number): (number, number, number)
		-- Less of it to hold on to in the wet.
		local height, grip, rolling = world:ground(x, z)
		return height, Fits.hold(stock.garage.parts.rubber, grip, Extras.grip(rolling)), rolling
	end
	lay("own", ownSeed, ownLeft, nil, nil, nil, nil, function(share)
		Progress.step("Laying the road", 0.10, 0.42, share)
	end)
	World.warm()
end
Progress.step("Looking up your garage", 0.42, 0.46)
stock = Stock.new()
Style.setAccent(stock.settings.accent or 0)
-- The opening film, for whoever has not seen it and does not start on the road. It is built after all the rest.
local film: any = nil
local isFilmDue = ownSeed ~= nil and Film.isDue(stock.settings.intro) and stock.settings.opens ~= 1
local isBuilding = isFilmDue -- until it is there nothing of the road runs, or the driving lesson would begin behind the curtain
if isFilmDue then
	Progress.squeeze(0.46, 0.72)
end
local nitro = Nitro.new(0)
local noTank = Nitro.new(0)
local draft = Draft.new()
local pedals = Pedals.new()

-- One of the player's cars, or one that is only being looked at: its springs and engine, its doors and how it looks.
type Rig = { spec: Cars.Car, vehicle: any, panels: any, visuals: any }
local rigs: { [string]: Rig } = {}
local building: { [string]: boolean } = {}
local shownLast: { string } = {}
local GARAGE = if game:GetService("UserInputService").TouchEnabled then 2 else 4 -- cars kept built at once; each takes a lot of memory
local function rigOf(id: string, onProgress: ((number) -> ())?): Rig
	while building[id] do
		task.wait()
	end
	if not rigs[id] then
		building[id] = true
		local spec = Cars.find(id)
		local garage = stock.garages[id] or Catalog.new(id)
		local new = Vehicle.new(nil :: any, Setup.apply(spec.settings(garage.parts), garage.setup), Settings.fullAssists())
		local doors = Panels.new(id)
		local ok, looks = pcall(CarVisuals.new, car, spec, new, doors, garage, onProgress)
		building[id] = nil
		if not ok then
			error(looks)
		end
		rigs[id] = { spec = spec, vehicle = new, panels = doors, visuals = looks }
	end
	local before = table.find(shownLast, id)
	if before then
		table.remove(shownLast, before)
	end
	table.insert(shownLast, id)
	return rigs[id]
end
car:SetAttribute("DriverSide", if ownLeft then 1 else -1)
local rig = rigOf(stock.car, function(share)
	Progress.step("Bolting the car together", 0.46, 0.80, share)
end)
local vehicle, panels, visuals = rig.vehicle, rig.panels, rig.visuals
CarShape.apply(car, rig.spec)
vehicle.body = RobloxBody.new(chassis, car, vehicle.settings, ground)
local camera = ChaseCamera.new(chassis, rig.spec, visuals.driverX)
local ears = CarSounds.new(vehicle, panels)
local others = if ownSeed then TrafficSounds.new() else nil
local rushing = SpeedEffects.new()
local keys = Controls.read()

-- The car as traffic sees it, in metres that never shift.
local me = { x = 0, y = 0, z = 0, h = 0, v = 0, vx = 0, vz = 0, half = 2.24, width = 1.78, signal = 0, isPlayer = true }
local function lookAtMe()
	local ox, oz = if world then world.originX else 0, if world then world.originZ else 0
	local state = vehicle.body:read()
	local f, v = state.forward, state.velocity
	local ahead = rig.spec.middle.z
	me.x = state.position.x + ox + f.x * ahead
	me.y = state.position.y
	me.z = state.position.z + oz + f.z * ahead
	me.h = math.atan2(f.x, f.z)
	me.v = v.x * f.x + v.z * f.z
	me.vx, me.vz = v.x, v.z
	me.signal = if visuals.left == visuals.right then 0 elseif visuals.left then -1 else 1
end

local extras: any = nil -- weather, lesson, photo mode and other kinds of runs
local partyHud: any = nil

-- Busier roads are worth more, and empty ones hardly anything. The night pays a tenth on top.
local function payFor(density: number): number
	local base = if density <= 0 then 0.25 elseif density < 1 then 0.8 elseif density > 1 then 1.25 else 1
	-- So does whatever is still in the bed: up to a fifth for a full load.
	local view = visuals.cargo
	local cargo = if view then 1 + 0.2 * view.cargo:left() else 1
	if traffic and traffic.isQuiet then
		base = 1
	end
	if extras.modes then
		base *= extras.modes:pay()
	end
	return base * (if Sky.time == Sky.NIGHT then 1.1 else 1) * Extras.pay() * cargo * Jobs.bonus(visuals.trailer.spec)
end

-- The room, if there is one. isOut: on its road. rider: in somebody else's car.
local party = if ownSeed then Party.new(cars) else nil
local isOut = false
local isWatching = false -- of somebody who races
local outAs = "" -- the room and the round one was last called out for
local rider: any = nil
local startedAt = 0 -- m, where this player began the race
local function isRace(mode: string?): boolean -- or whether it is this kind of contest
	return isOut and party.room ~= nil and Rules.isContest(party.room.settings.mode) and (mode == nil or party.room.settings.mode == mode)
end
-- Lined up, or past the flag: nobody drives.
local function isHeld(): boolean
	if not isRace() then
		return false
	end
	local phase = party.room.phase
	return phase == "Loading" or phase == "Results" or (phase == "Count" or phase == "Racing") and party:now() < party.room.startAt
end
local function raced(): number
	return if isRace() then math.max(world:progress(me.x - world.originX, me.z - world.originZ) - startedAt, 0) else 0
end

local crash: any = nil
local dressCar: () -> ()
local runs: any = nil
local jobs: any = nil
local menu: any = nil
local admin: any = nil
local forces: any = nil -- lines for the admins

-- Standing in the garage.
local LEVEL = {
	position = vector.zero, right = vector.create(1, 0, 0), up = vector.create(0, 1, 0), forward = vector.create(0, 0, 1),
	velocity = vector.zero, angularVelocity = vector.zero,
}

-- Whether the car is anywhere at all: a place that is a number, and not deep under the road.
local function isLost(): boolean
	local at = chassis.CFrame.Position
	local far = math.abs(at.X) + math.abs(at.Y) + math.abs(at.Z)
	return far ~= far or far > 1e5 or at.Y * 0.28 < -15
end

-- Inside a hill for a while: nothing gets it out of there but starting again.
local buried = 0
local function isBuried(dt: number): boolean
	local at = Units.toCar(chassis.CFrame.Position)
	buried = if world and (world:ground(at.x, at.z)) > at.y + 1.2 then buried + dt else 0
	return buried > 0.8
end

local function flat(): (number, number, number)
	return 0, 1, 0
end

-- Physics, at a fixed rate. Input is read once per frame below, not here.
local function step(dt: number)
	if party and isOut then
		party:push(workspace.Gravity)
	elseif extras then
		extras:push(world, workspace.Gravity)
	end
	if rider or isLost() or Extras.photo.isOn or extras and extras.replay.isOn then
		return
	end
	pedals:update(vehicle, keys, dt)
	if crash then
		crash:step(dt)
	end
	local state = vehicle.body:read()
	local view = visuals.cargo
	if view then
		-- What lies in the bed moves first, and the springs feel it in the same step.
		local cargo, com = view.cargo, vehicle.settings.centerOfMass
		if menu and menu:isOpen() then
			cargo:simulate(LEVEL, com, vehicle.body.gravity, visuals.opened.Boot or 0, dt)
		else
			cargo:simulate(state, com, vehicle.body.gravity, panels.list.Boot.angle, dt)
			vehicle.loadForce, vehicle.loadTorque = cargo:pushOn(state)
		end
	end
	if visuals.trailer.towing and not (menu and menu:isOpen()) then
		local force, torque = visuals.trailer:pull(state, vehicle, vehicle.input.brake, ground or flat, vehicle.body.gravity, dt)
		if not view then
			vehicle.loadForce, vehicle.loadTorque = vector.zero, vector.zero
		end
		vehicle.loadForce += force
		vehicle.loadTorque += torque
	end
	vehicle:simulate(dt)
	panels:simulate(state, vehicle.body.gravity, dt)
end

-- The fixed step needs Workspace.UseFixedSimulation. Without it, step with the frame instead.
local fixedSteps = 0
pcall(function()
	(RunService :: any):BindToSimulation(function(dt: number)
		fixedSteps += 1
		step(dt)
	end)
end)
task.delay(1, function()
	if fixedSteps > 0 then
		return
	end
	warn("Slipstream Streets: turn on Workspace.UseFixedSimulation for the smoothest car physics.")
	RunService.PreSimulation:Connect(function(dt)
		step(math.clamp(dt, 1 / 240, 1 / 30))
	end)
end)

-- The gearbox and the wear, for a car that is new or settings that are. With friends everybody's tires wear.
local function fitDriver()
	local set = stock.settings
	local wears = set.wear == 1 or isOut
	vehicle.drive.isManual, vehicle.drive.wears = set.gearbox == 1, set.harm == 1
	for _, wheel in vehicle.wheels do
		wheel.tire.wears = wears
	end
	-- It is as worn as it was when it was last parked.
	local wear = if wears then stock.garage.wear else Wear.read(nil)
	vehicle.drive.health = 1 - stock:wear().engine
	for i, axle in vehicle.axles do
		axle.left.tire.wear, axle.right.tire.wear = if i == 1 then wear.front else wear.rear, if i == 1 then wear.front else wear.rear
	end
end
-- What the car has been through, for the garage to remember.
local function keepWear()
	if stock.car ~= rig.spec.id or menu and menu:isOpen() then
		return
	end
	local front, rear = vehicle.axles[1], vehicle.axles[#vehicle.axles]
	stock:wearOut({ front = math.max(front.left.tire.wear, front.right.tire.wear), rear = math.max(rear.left.tire.wear, rear.right.tire.wear), engine = 1 - vehicle.drive.health })
end
local function reset(to: CFrame?)
	extras.replay:stop() -- it puts the car back where it lay, so before anything else
	local p = Units.toCar(chassis.CFrame.Position)
	if world and isLost() then
		p = vector.create(lastX - world.originX, 0, lastZ - world.originZ)
	end
	local tail = if visuals.trailer.spec then visuals.trailer.spec.tail else 0
	if world and tail > 0 and math.abs(p.x + world.originX) < 30 and math.abs(p.z + world.originZ) < 14 + tail then
		p = vector.create(p.x, 0, 14 + tail - world.originZ) -- where the road begins there has to be some of it behind the car
	end
	local spawnPoint = to or (if world then world:spawn(p.x, p.z) else workspace:GetAttribute("Spawn") :: CFrame)
	if world and traffic then
		traffic.traffic:clearAround(spawnPoint.X * 0.28 + world.originX, -spawnPoint.Z * 0.28 + world.originZ, 14 + tail)
	end
	chassis.AssemblyLinearVelocity = Vector3.zero
	chassis.AssemblyAngularVelocity = Vector3.zero
	chassis.CFrame = spawnPoint * CFrame.new(0, vehicle.settings.centerOfMass.y / 0.28 + 0.2, 0)
	keepWear()
	vehicle:reset()
	fitDriver()
	panels:reset()
	nitro:refill()
	draft:clear()
	extras.replay:clear()
	pedals = Pedals.new()
	crash:repair()
	visuals:reload()
	visuals.trailer:reset()
	jobs:drop("That was the end of that delivery")
	ears:start()
	chassis.Anchored = false
end

-- Ends the run and starts a new one.
local changeSeat: (boolean?) -> ()
local function again()
	if rider then
		task.spawn(changeSeat, true)
	elseif isRace("Last") then
		partyHud:say("One car is all you get")
	elseif extras:job() then
		extras.night:again()
	elseif runs then
		runs:again()
	end
end

local hud: any
local function toggle(...: string): () -> ()
	local names = { ... }
	return function()
		for _, name in names do
			panels:toggle(name)
			if panels.list[name].isBroken then
				hud:say("The latch is broken. It will not stay shut")
			end
		end
	end
end

local function changeTraffic()
	if not traffic then
		return
	elseif isOut then
		hud:say("The host sets the traffic")
		return
	elseif extras:job() then
		hud:say("Not during a job")
		return
	elseif traffic.isQuiet then
		hud:say("Nobody else drives here")
		return
	end
	local levels = { { 1, "normal" }, { 2, "heavy" }, { 0, "off" }, { 0.45, "light" } }
	local at = 1
	for i, level in levels do
		if level[1] == busy then
			at = i
		end
	end
	local chosen = levels[at % #levels + 1]
	busy = chosen[1] :: number
	traffic:setDensity(busy)
	hud:say(`Traffic {chosen[2]}`)
end
local comeIn: () -> ()
local feelWear: (number) -> ()
local replayFilm: () -> ()
local goIndoors: () -> ()
local function changeGear(way: number)
	local drive = vehicle.drive
	if drive.isManual and not drive:change(way, vehicle.speedForward) then
		Sounds.play("click", "Engine", 0.5, 0.7) -- the lever does not go in
	end
end
-- By their names in Shared/Garage/Keys, which knows the key for each.
local actions: { [string]: () -> () } = {
	again = again,
	garage = function()
		comeIn()
	end,
	view = function()
		camera:next()
	end,
	lights = function()
		visuals.headlights = not visuals.headlights
	end,
	signalLeft = function()
		visuals.left, visuals.right = not (visuals.left and not visuals.right), false
	end,
	signalRight = function()
		visuals.left, visuals.right = false, not (visuals.right and not visuals.left)
	end,
	hazard = function()
		local on = not (visuals.left and visuals.right)
		visuals.left, visuals.right = on, on
	end,
	helpers = function()
		-- All off, or back to what the settings say.
		local set, isOn = stock.settings, vehicle.assists.steering > 0
		local all = { steering = set.steering, traction = set.traction, drift = set.drift, brakes = set.brakes, counter = set.counter }
		-- On a course "off" still leaves the one that steers against a spin.
		vehicle.assists = if not isOn then all elseif traffic and traffic.isQuiet then extras:assists(set) else { steering = 0, traction = 0, drift = 0, brakes = 0, counter = 0 }
	end,
	doorLeft = toggle("DoorLeft"),
	doorRight = toggle("DoorRight"),
	hood = toggle("Hood"),
	boot = toggle("Boot"),
	traffic = changeTraffic,
	job = function()
		jobs:take()
	end,
	telemetry = function()
		hud:toggleTelemetry()
	end,
	time = function()
		if isOut then
			hud:say("The host sets the time of day")
			return
		end
		if extras:job() then
			hud:say("Not during a job")
			return
		end
		stock:set("time", (stock.settings.time + 1) % 5)
		Sky.set(extras:outside(stock.settings.time, stock.settings.weather), 1.6)
		visuals.headlights = Sky.time == Sky.NIGHT
		hud:say(Sky.names[stock.settings.time] .. (if Sky.time == Sky.NIGHT then "   pays x1.1" else ""))
	end,
	radio = function()
		if Radio.has() then
			stock:set("station", Radio.turn())
		end
	end,
	photo = function()
		if isOut or runs:isLocked() then
			hud:say(if isOut then "Not while the others are driving" else "Drive first")
			return
		end
		extras:shoot(chassis, function(isHidden)
			hud:hide(isHidden)
			runs.board.board.Visible = not isHidden
			rushing:hide(true)
		end)
	end,
	bug = function()
		if vehicle.speedForward > 3 and not rider then
			hud:say("Stop first, then tell us what broke")
		else
			extras.bugs:open()
		end
	end,
	hints = function()
		hud.help.Visible = not hud.help.Visible
	end,
	gearUp = function()
		changeGear(1)
	end,
	gearDown = function()
		changeGear(-1)
	end,
}
hud = Hud.new(Controls.touch, changeGear, {
	{ text = "Lights", run = actions.lights },
	{ text = "Doors", run = toggle("DoorLeft", "DoorRight") },
	{ text = "Hood", run = toggle("Hood") },
	{ text = "Boot", run = toggle("Boot") },
	{ text = "Horn", run = function()
		ears.isHorn = true
		task.delay(0.45, function()
			ears.isHorn = false
		end)
	end },
	{ text = "View", run = actions.view },
	{ text = "Traffic", run = changeTraffic },
	{ text = "Radio", run = actions.radio },
	{ text = "Photo", run = actions.photo },
	{ text = "New run", run = again },
	{ text = "Garage", run = actions.garage },
	{ text = "Bug", run = actions.bug },
})

jobs = Deliveries.new({ hud = hud, onPaid = function(cash)
	stock.cash = cash
	menu:count()
	extras:want()
end })

-- Back in the workshop, by the door of the room if one has been out with others.
function goIndoors()
	local wasOut, isIn = isOut, party ~= nil and party:isIn()
	isOut, isWatching = false, false
	extras:quit()
	if wasOut then
		party:quit()
		partyHud:hide()
	end
	if isIn and party.room.isOn then
		task.spawn(party.ask, party, "park") -- the others are still out
	end
	chassis.Anchored = true
	jobs:drop()
	menu:open(if isIn then "Lobby" elseif wasOut then "Rooms" elseif extras.modes.kind == "Story" then "Story" else "Main")
	hud:hide(true)
	runs.board.board.Visible = false
end
crash = Crash.new({ car = rig.spec, vehicle = vehicle, chassis = chassis, visuals = visuals, camera = camera, panels = panels, hud = hud })
runs = Runs.new({ hud = hud, camera = camera, restart = function(isNew: boolean?)
	extras.renew(isNew)
end, garage = function()
	goIndoors()
end, onLeave = function(): boolean
	if isOut then
		comeIn()
	end
	return isOut
end, penalty = function(): number?
	return if isRace("Race") then Rules.RESPAWN else nil
end, staysOut = function(): boolean
	return isRace("Last")
end, replay = function()
	if not isOut and world then
		extras.replay:play(rig, traffic, function(at: Vector3): number
			return (world:ground(at.X * 0.28, -at.Z * 0.28)) / 0.28
		end)
		camera:show(true)
	end
end, holds = function(go: () -> ()): boolean
	return extras.holds(go)
end, isRaining = Extras.isRaining, onPaid = function(cash)
	stock.cash = cash
	menu:count()
	extras:want()
end, onNear = function(gap, car)
	-- Air slaps against the doors, and now and then somebody minds.
	Sounds.play(if car and car.kind and car.kind.isBig then "flyby" else "passing", "World", if gap < 0.45 then 0.8 else 0.5, 0.92 + math.random() * 0.2)
	rushing:flash(if gap < 0.45 then 1 else 0.6)
	camera:jolt(if gap < 0.45 then 0.24 else 0.15)
	if traffic and car and car.driver then
		traffic.traffic:spook(car)
	end
	extras.modes:near(gap)
	extras:near(gap, car)
	extras.night:near()
	-- Daring fills the tank.
	nitro:reward(if gap < 0.45 then 0.16 else 0.08)
end, onSplit = function(inRow)
	-- Between two of them, that is something.
	extras:split()
	Sounds.play("gust", "World", 0.55, 1.1 + math.min(inRow, 8) * 0.05)
	rushing:flash(1)
	nitro:reward(0.12)
end, helped = function(): boolean
	return admin ~= nil and (admin.on.safe or admin.on.nitro)
end, chance = {
	left = function()
		return stock.chances
	end,
	price = function()
		return if Market.isOnSale("chance") then Market.price("chance") else nil
	end,
	buy = function()
		return Market.buy("chance")
	end,
	use = function()
		return stock:useChance()
	end,
} })

-- What the player has set, wherever it matters.
local function applySettings()
	local set = stock.settings
	Controls.settings = set
	fitDriver()
	hud:setKeys(Controls, set.gearbox == 1)
	Style.setAccent(set.accent or 0, Players.LocalPlayer:WaitForChild("PlayerGui"))
	vehicle.assists = extras:assists(set)
	Motion.isCalm, camera.isCalm = set.motion == 0, set.motion == 0
	hud.isMph, runs.board.isMph, jobs.isMph = set.mph == 1, set.mph == 1, set.mph == 1
	hud.help.Visible = set.hints == 1 and not UserInputService.TouchEnabled
	camera.shaking, camera.wide = set.shake, set.wide
	rushing.amount = set.rush
	Lens.amount = set.blur
	Sounds.setVolumes(set.sound, set.engine, set.music)
	Radio.tune(set.station)
	extras:settings(set)
	-- In a room the host decides about the light and the traffic.
	local rules = if isOut and party.room then party.room.settings else nil
	local night = Sky.time == Sky.NIGHT
	Sky.set(extras:outside(if rules then rules.time else set.time, if rules then rules.weather else set.weather))
	if not menu:isOpen() and night ~= (Sky.time == Sky.NIGHT) then
		visuals.headlights = not night
	end
	local density = if rules then rules.density elseif extras:job() then extras:job().traffic else set.traffic
	if traffic and busy ~= density then
		busy = density
		traffic:setDensity(busy)
	end
	if partyHud then
		partyHud.isMph = hud.isMph
	end
end
-- Shows one of the cars, on the road or on the stage. Yields while it is built.
local wantedCar = rig.spec.id
local function showCar(id: string)
	wantedCar = id
	local new = rigOf(id)
	if wantedCar ~= id or new == rig then
		return
	end
	rig.visuals:hide(true)
	new.visuals.stage, new.visuals.headlights = rig.visuals.stage, rig.visuals.headlights
	new.visuals:hide(false)
	rig = new
	vehicle, panels, visuals = new.vehicle, new.panels, new.visuals
	vehicle.body = vehicle.body or RobloxBody.new(chassis, car, vehicle.settings, ground)
	menu.visuals = visuals
	-- Where it stands depends on how long it is.
	menu:place()
	dressCar()
	ears.vehicle, ears.panels = vehicle, panels
	ears:take(rig.spec.id)
	camera:take(rig.spec, visuals.driverX)
	-- The one that was looked at longest ago goes, if there are too many.
	while #shownLast > GARAGE do
		local old
		for i, other in shownLast do
			if other ~= id and other ~= stock.car and not building[other] then
				old = i
				break
			end
		end
		if not old then
			break
		end
		local gone = table.remove(shownLast, old) :: string
		if rigs[gone] then
			rigs[gone].visuals:destroy()
			rigs[gone] = nil
		end
	end
end

-- Puts the car that is shown on the road in earnest: its size, weight, springs and everything that was changed on it.
local function wire()
	CarShape.apply(car, rig.spec)
	local settings = Setup.apply(rig.spec.settings(stock.garage.parts), stock.garage.setup)
	vehicle = Vehicle.new(RobloxBody.new(chassis, car, settings, ground), settings, vehicle.assists)
	rig.vehicle = vehicle
	if ground then
		local shell, middle = rig.spec.shell, rig.spec.middle
		vehicle.corners = Banks.corners(rig.spec.wide, shell.z + middle.z, middle.z - shell.z)
	end
	visuals:rig(vehicle)
	ears.vehicle = vehicle
	crash:take(rig.spec, vehicle, visuals, panels)
	me.half, me.width = rig.spec.shell.z, rig.spec.wide * 2 + 0.04
	wireTraffic()
end

-- What is bolted to the engine, from the garage's shelf to the road.
local function fitNitro()
	nitro:fit(if admin and admin.on.nitro then 6 else Catalog.tanks[stock.garage.parts.nitro] or 0, if stock.garage.passes.vip then 1.25 else 1)
end
-- What shows on the outside: the light under the car and the plates.
function dressCar()
	visuals.plate = {
		text = if stock.garage.passes.plate and stock.plate ~= "" then stock.plate else Offers.plateFor(Players.LocalPlayer.UserId),
		isGold = stock.garage.passes.vip == true,
	}
	visuals:letter()
	visuals:light(stock.garage.paint.under)
end
stock.onPlate = dressCar
local function fitEngine()
	local tune = Tune.of(stock.garage.parts)
	vehicle.drive:fit(tune)
	fitDriver()
	ears.crackle = tune.pops
	ears:take(rig.spec.id, tune.pops / 3)
	fitNitro()
	dressCar()
end

-- Which side the driver sits on goes with the side of the road.
local function sit(isLeft: boolean)
	car:SetAttribute("DriverSide", if isLeft then 1 else -1)
	for _, other in rigs do
		other.visuals.driverX = other.spec.driver * (if isLeft then 1 else -1) / 0.28
	end
	camera:take(rig.spec, visuals.driverX)
end

local function setOff(to: CFrame?)
	showCar(stock.car)
	wire()
	fitEngine()
	applySettings()
	extras:want()
	reset(to)
	visuals.headlights = Sky.time == Sky.NIGHT
	visuals:clearMarks()
	runs.board:reset()
	hud:hide(false)
end

-- Into the seat beside a friend, or only to look at how they do. Yields until their car is there; returns whether it is.
local function getIn(friend: any): boolean
	rider = friend
	friend.isRidden = true
	rig.visuals:hide(true)
	chassis.Anchored = true
	car.Parent = nil
	local start = os.clock()
	while party:driver() ~= friend and os.clock() - start < 2 do
		task.wait()
	end
	while not (friend.chassis and friend.isShown) and party:driver() == friend and os.clock() - start < 25 do
		friend:update(1 / 60, party:now(), world, nil, false)
		task.wait()
	end
	if not (friend.chassis and friend.isShown) then
		return false
	end
	camera.chassis = friend.chassis
	camera:take(friend.spec, -friend.visuals.driverX)
	camera:show(false)
	ears.vehicle, ears.panels = friend.vehicle, friend.panels
	ears:take(friend.spec.id, 0.3)
	ears.isDead = false
	runs.board.board.Visible = false
	runs.state = "Waiting"
	hud:hide(false)
	partyHud:say(if isWatching then `Watching {friend.name} until the next race   R for somebody else` else `Riding with {friend.name}   R for your own car`, 6)
	return true
end
-- And out of it again, into one's own car.
local function getOut()
	local friend = rider
	rider = nil
	friend.isRidden = false
	if friend.visuals then
		friend.visuals.isInside = false
	end
	car.Parent = cars
	camera.chassis = chassis
	ears.vehicle, ears.panels = vehicle, panels
	ears:take(rig.spec.id, ears.crackle / 3)
	camera:take(rig.spec, visuals.driverX)
	rig.visuals:hide(false)
end

-- Out onto the road of the room: in one's own car, in the seat one has asked for, or, in the middle of a race, to look
-- on. isOwn: in one's own car in any case. isNext: looks at somebody else. Returns false and why if that is not to be.
-- Yields.
local goOut: (boolean?, boolean?) -> (boolean, string?)
function goOut(isOwn: boolean?, isNext: boolean?): (boolean, string?)
	local mine = if party then party:me() else nil
	if not mine then
		return false, "You are not in a room"
	end
	local isContest = Rules.isContest(party.room.settings.mode)
	isWatching = isContest and (not mine.isRacing or (party.room.settings.mode == "Last" and mine.finished ~= nil))
	local answer: any, problem = nil, nil
	local ride: number? = nil
	if isWatching then
		answer, problem = party:ask("watch", isNext)
		ride = if answer then answer.serial else nil
	elseif mine.rides and not isOwn then
		ride = mine.rides
		answer, problem = party:ask("ride", ride)
	end
	if not answer and not isWatching then
		ride = nil
		answer, problem = party:ask("drive")
	end
	local room = party.room
	if not answer or not room then
		return false, problem
	end
	local rules = room.settings
	local x, z, place = nil :: number?, nil :: number?, nil :: any
	local friend = if ride then party.friends[ride] else nil
	if friend then
		-- Where they are now, or as near as one knows.
		local fresh = party:ask("where", ride)
		if type(fresh) == "table" and (fresh.x ~= 0 or fresh.z ~= 0) then
			local at: any = fresh
			place, x, z = at.place, at.x, at.z
		end
	elseif type(answer) == "table" and answer.hasOthers then
		place, x, z = answer.place, answer.x, answer.z
		if x == 0 and z == 0 then
			x, z = nil, nil
		end
	end
	extras:set("Endless")
	Swipe.tell("Laying the road")
	busy = rules.density
	isOut = true
	lay(`{room.code} {room.round}`, room.seed, rules.left, room.me, place, x, z, nil, if rules.road == "Highway" then "Highway" else nil)
	if not party:isIn() then
		isOut = false
		return false, "The room is gone"
	end
	sit(rules.left)
	Swipe.tell("")
	traffic.traffic.onlyWatches = friend ~= nil
	party.effects = crash.effects
	party:enter(world, traffic, type(answer) == "table" and answer.hasOthers == true and not isContest)
	if friend then
		applySettings()
		if getIn(friend) then
			return true, nil
		end
		getOut()
		if isWatching or not party:isIn() then
			return false, "Lost sight of them"
		end
		party:quit()
		return goOut(true)
	end
	-- Two abreast, the first ones in front; or a little way behind the others.
	local place_, drivers = 1, 0
	for _, m in room.members do
		if (not isContest or m.isRacing) and not m.rides then
			drivers += 1
			if m.serial == room.me then
				place_ = drivers
			end
		end
	end
	local lane, back = (place_ - 1) % 2 + 1, 26 + place_ // 2 * 9
	if isContest or not x then
		x, z, back = 0, 12 + ((math.max(drivers, 1) - 1) // 2 - (place_ - 1) // 2) * 9, 0
	end
	local spawnPoint = world:spawn((x or 0) - world.originX, (z or 12) - world.originZ, back, lane)
	setOff(spawnPoint)
	lookAtMe()
	startedAt = if isContest then world:progress(me.x - world.originX, me.z - world.originZ) else 0
	if isContest then
		party.event:FireServer("ready")
	end
	return true, nil
end

-- Leaves whatever one was doing, for something else behind the swipe.
local function drop()
	if menu:isOpen() then
		menu:close()
		return
	end
	runs:close()
	if rider then
		getOut()
	end
	partyHud:hide()
	if isOut then
		party:quit()
	end
end

local function goOutOrBack(isOwn: boolean?, isNext: boolean?)
	local ok, problem = goOut(isOwn, isNext)
	if not ok then
		goIndoors()
		if menu.screens[menu.room].say then
			menu.screens[menu.room].say.Text = problem or ""
		end
	end
end

-- Keeps this player where the room is: out when the host sets off, in when the host goes in. Whatever happens
-- meanwhile is seen to afterwards.
local isUp, isTending = false, false
local function tend()
	if isTending or not isUp then
		return
	end
	isTending = true
	while true do
		while Swipe.isBusy or runs.isBuying do
			task.wait()
		end
		local room, mine = party.room, party:me()
		if room and room.isOn and mine then
			local name = `{room.code} {room.round}`
			local isLeftOut = isRace() and not mine.isRacing and not isWatching
			if name == outAs and not isLeftOut then
				break
			end
			outAs = name
			if film and film.isOn then
				film:skip() -- the others are waiting
			end
			Swipe.run(function()
				drop()
				goOutOrBack()
			end)
		else
			outAs = ""
			if not isOut then
				break
			end
			Swipe.run(function()
				drop()
				goIndoors()
			end, true)
		end
	end
	isTending = false
end

-- Somebody in the seat beside a driver wants another place, or needs one because the driver has gone. isAsked: by the
-- player.
local isChanging = false
function changeSeat(isAsked: boolean?)
	if isChanging or isTending or Swipe.isBusy or not rider or not party:isIn() or not party.room.isOn then
		return
	end
	isChanging = true
	if isWatching and party.room.phase == "Results" then
		partyHud:say("You are in for the next one")
	elseif isWatching and isAsked and #party.room.members < 3 then
		partyHud:say("There is nobody else")
	else
		Swipe.run(function()
			getOut()
			party:quit()
			goOutOrBack(not isWatching, isAsked)
		end)
	end
	isChanging = false
end

-- Off the road. The host of a party takes everybody along. Anyone else goes to the garage by themselves and keeps their
-- place: they can work on their car, or take another, and join the rest again from the lobby.
local askedAt = -math.huge
function comeIn()
	if not isOut then
		if not runs.isOffering then
			runs:leave()
		end
		return
	elseif Swipe.isBusy or isTending or not party:isIn() then
		return
	end
	local room, mine = party.room, party:me()
	if party:isHost() and not room.isPublic then
		task.spawn(party.ask, party, "home")
	elseif isRace() and mine and mine.isRacing and not mine.finished and os.clock() - askedAt > 4 then
		askedAt = os.clock()
		partyHud:say("Once more to give up this race", 4)
	else
		askedAt = -math.huge
		-- Until the next round, nobody calls this player out.
		outAs = `{room.code} {room.round}`
		Swipe.run(function()
			drop()
			goIndoors()
		end, true)
	end
end

partyHud = PartyHud.new(function()
	task.spawn(party.ask, party, "start")
end, function()
	comeIn()
end)

menu = Menu.new({ film = function()
	task.spawn(replayFilm)
end, isNew = function(): boolean
	return extras.lesson ~= nil
end, stock = stock, visuals = visuals, camera = camera, settle = applySettings, showCar = showCar, party = party, join = function()
	outAs = ""
	task.spawn(tend)
end, report = function()
	extras.bugs:open()
end, learn = function()
	extras:learn()
	applySettings()
end, holds = function(go: () -> ()): boolean
	return extras.holds(go)
end, play = function(kind: string?, job: string?)
	extras:set(kind or "Endless")
	if party and party:isIn() then
		party:ask("leave")
	end
	local isHighway = extras.modes.kind == "Highway"
	local course = if Modes.isCourse(kind) then kind else nil
	local shift = if ownSeed and kind == "Story" then Story.find(job) else nil
	if shift then
		Swipe.tell("On the way")
		busy = shift.traffic
		local from, metres = Way.find(shift.road, shift.sight, shift.metres, ownLeft, math.random(1, 2 ^ 30))
		lay("story", from, ownLeft, nil, nil, nil, nil, nil, shift.road)
		sit(ownLeft)
		extras.night:take(shift.id, metres, ownLeft)
	elseif ownSeed and course then
		if laid ~= course then
			Swipe.tell(if course == Modes.DRIFT then "Sweeping the track" else "Setting out the cones")
			lay(course, ownSeed, ownLeft, nil, nil, nil, nil, nil, course)
			sit(ownLeft)
		end
	elseif ownSeed and laid ~= (if isHighway then "highway" else "own") then
		Swipe.tell("Laying the road")
		busy = stock.settings.traffic
		-- Another stretch of highway every time.
		if isHighway then
			lay("highway", math.random(1, 2 ^ 30), ownLeft, nil, nil, nil, nil, nil, "Highway")
		else
			lay("own", ownSeed, ownLeft)
		end
		sit(ownLeft)
	end
	if course then
		task.delay(1.2, function()
			if extras.modes.kind == course and not menu:isOpen() then
				hud:say(if stock.settings.counter > 0 then "Assists are off here, except counter-steer help" else "Assists are off here", 3.5)
			end
		end)
	end
	setOff(if ownSeed then (if course then world:start() else nil) else workspace:GetAttribute("Spawn") :: CFrame)
end })

extras = Extras.new({ onSoft = function()
	crash.softFor = 0.8
end, onJolt = function(strength: number)
	camera:jolt(strength)
	Extras.hit(strength)
end, onSmash = function(strength: number)
	camera:jolt(strength * 0.5)
	Extras.hit(strength * 0.5)
end, onJob = function(id: string)
	-- The same job once more, on another road.
	local function go()
		if Swipe.isBusy then
			return
		end
		Swipe.run(function()
			runs:close()
			menu.play("Story", id)
		end)
	end
	if not extras.holds(go) then
		go()
	end
end, onPhone = function()
	runs:leave()
end, onGarage = function()
	extras.modes.kind = "Endless"
	runs:leave()
end, stock = stock, hud = hud, runs = runs, chassis = chassis, effects = crash.effects, isNew = ownSeed ~= nil and Players.LocalPlayer:GetAttribute("lesson") == 0, onCash = function()
	menu:count()
end, onLearned = function()
	applySettings()
end, facts = function()
	local eye = workspace.CurrentCamera
	return {
		car = rig.spec.id, run = `{extras.modes.kind}, {runs.state}{if isOut then ", in a room" else ""}`, at = string.format("%d, %d", me.x, me.z),
		road = `{seed or "none"} {if world then world:profile() else "test"}`, speed = string.format("%d km/h", vehicle.speedForward * 3.6), damage = string.format("%d%%", crash.harm * 100),
		device = if UserInputService.TouchEnabled then "phone or tablet" elseif UserInputService.GamepadEnabled then "computer with a pad" else "computer",
		fps = math.floor(1 / math.max(RunService.RenderStepped:Wait(), 1e-3)), memory = string.format("%d MB", game:GetService("Stats"):GetTotalMemoryUsageMb()),
		screen = if eye then string.format("%d x %d", eye.ViewportSize.X, eye.ViewportSize.Y) else nil,
	}
end, onQuality = function()
	if traffic then
		traffic:setDensity(busy)
	end
end })

-- After a wreck: not the old car swept clean, but another one just like it. Tires, springs, weight and the helpers of the
-- driver are all as they would be coming out of the garage.
extras.renew = function(isNew: boolean?)
	chassis.Anchored = true
	local set = stock.settings
	vehicle.assists = extras:assists(set)
	wire()
	fitEngine()
	reset(if isNew and world and world.plan then world:start() else nil)
end

-- On the job card: what the run has cost the car.
runs.board.offer = function()
	local tires, engine = stock:repairCost()
	return { words = Wear.words(stock:wear()), cost = tires + engine, canPay = stock.cash >= tires + engine, isPoor = Wear.isPoor(stock:wear()) }
end
-- Nobody sets off with an engine that is nearly done for without knowing it. Returns whether they are being asked.
extras.holds = function(go: () -> ()): boolean
	if extras.engineCard.isOpen then
		return true
	end
	keepWear()
	local wear = stock:wear()
	if not ownSeed or not Wear.isIll(wear) then
		return false
	end
	local offer = runs.board.offer()
	offer.health = 1 - wear.engine
	extras.engineCard:ask(offer, go)
	return true
end
extras.engineCard = EngineCard.new(function(isFree: boolean): boolean
	return runs.board.onMend(isFree)
end)
runs.board.onMend = function(isFree: boolean): boolean
	local isDone = stock:repair(isFree)
	if isDone then
		fitDriver()
		menu:count()
	end
	return isDone
end

-- Says so once when the tires or the engine have had enough.
local told = { tires = 0, engine = 0, keepIn = 4 }
function feelWear(dt: number)
	local worn = 0
	for _, wheel in vehicle.wheels do
		worn = math.max(worn, wheel.tire.wear)
	end
	local ill = 1 - vehicle.drive.health
	local tires = if worn > 0.9 then 2 elseif worn > 0.55 then 1 else 0
	local engine = if ill > 0.7 then 2 elseif ill > 0.3 then 1 else 0
	if engine > told.engine then
		hud:say(if engine == 2 then "The engine is nearly done for" else "The engine took a knock. Less power", 2.6)
	elseif tires > told.tires then
		hud:say(if tires == 2 then "The tires are bald" else "The tires are wearing down. Less grip", 2.6)
	end
	told.tires, told.engine = tires, engine
	told.keepIn -= dt
	if told.keepIn <= 0 then
		told.keepIn = 4
		keepWear()
	end
end

-- Out of it, while others still drive: into the seat beside one of them. round: the one it was about.
local function lookOn(round: number)
	while Swipe.isBusy or isTending do
		task.wait()
	end
	local room, mine = party.room, party:me()
	if isRace("Last") and room.round == round and room.phase == "Racing" and mine and mine.finished and not rider then
		Swipe.run(function()
			drop()
			goOutOrBack()
		end)
	end
end

if party then
	party.onRoom = function(room, before)
		menu:onRoom(room, before)
		task.spawn(tend)
		if not room then
			return
		end
		if isOut then
			if before and (before.settings.time ~= room.settings.time or before.settings.weather ~= room.settings.weather or before.settings.density ~= room.settings.density) then
				applySettings()
			end
			if room.phase == "Results" and Rules.isContest(room.settings.mode) then
				partyHud:show(party)
			end
			if Rules.isContest(room.settings.mode) and before then
				local was, is = nil, party:me()
				for _, m in before.members do
					if m.serial == room.me then
						was = m
					end
				end
				if is and is.finished and was and not was.finished and room.settings.mode == "Last" then
					runs:halt()
					if is.rank == 1 then
						partyHud:say(`Last one driving!   +${Style.count(is.prize or 0)}`, 5)
						Sounds.play("buy")
						extras:cheer()
					else
						partyHud:say(`Out, as number {is.rank}   +${Style.count(is.prize or 0)}`, 4)
						task.delay(3.5, lookOn, room.round)
					end
				elseif is and is.finished and was and not was.finished then
					hud:say(`{({ "First", "Second", "Third" })[is.rank] or `Number {is.rank}`}!   +${Style.count(is.prize or 0)}`, 4)
					Sounds.play("buy")
					if is.rank <= 3 then
						extras:cheer()
					end
				end
			end
		end
	end
	party.onSay = function(text)
		if menu:isOpen() then
			local on = menu.screens[menu.room]
			if on and on.say then
				on.say.Text = text
			end
		else
			local screen: any = if isOut then partyHud else hud
			screen:say(text, 3)
		end
	end
	local function earned(cash: number)
		stock.cash += cash
		menu:count()
	end
	party.onBonus = function(cash, goal)
		earned(cash)
		hud:say(`{Style.count(goal)} together!   +${Style.count(cash)} each`, 4)
		Sounds.play("buy")
	end
	party.onRide = function(cash)
		earned(cash)
		hud:say(`Your half of the ride   +${Style.count(cash)}`, 4)
	end
	crash.onDent = function(point, push, speed, width)
		if isOut then
			party:dent(point, push, speed, width)
		end
	end
	crash.onMend = function()
		if isOut then
			party:mend()
		end
	end
end
crash.onWreck = function()
	if not isOut then
		extras.replay:crash()
	end
	extras.night:wreck()
	jobs:drop("The load is done for as well")
	runs:wreck()
	ears:die()
	Radio.dip(3.5)
end
crash.onNoise = function(strength)
	ears:crash(strength)
	jobs:knock(strength)
	extras.night:knock(strength)
	Extras.hit(strength)
end
crash.onMark = function(...)
	extras.replay:mark(...)
end
crash.onScrape = function(strength)
	ears:scrape(strength)
end
ears.onPop = function()
	visuals:backfire()
end
crash.onBump = function()
	draft:clear()
	runs:bump()
	extras.modes:bump()
end
-- Every time there is another road, or another car on it.
wireTraffic = function()
	if not traffic then
		return
	end
	traffic.effects = crash.effects
	traffic.onDent = function(...)
		extras.replay:dent(...)
	end
	traffic.massPerKg = chassis.Mass / Settings.sprungMass(vehicle.settings)
	traffic.traffic.onHonk = function(car, seconds)
		if others then
			others:honk(car, seconds)
		end
	end
	traffic.onHit = function(other, _, color)
		extras.events:hit(other)
		crash:meet(color)
		if others then
			others:honk(other, 1.4)
		end
	end
end
crash.nearby = function()
	local color = if traffic then traffic:looseNear(me) else nil
	return color or (if isOut then party:touching(me) else nil)
end

-- The nearest cars, for the admins' eyes.
local function near(): { any }
	local found = {}
	if traffic then
		for _, other in traffic.traffic.cars do
			if math.abs(other.x - me.x) + math.abs(other.z - me.z) < 160 then
				table.insert(found, other)
			end
		end
	end
	return found
end

-- The road, for whoever moves along it. at: where they are, in studs. Returns how far the world was moved.
local function follow(at: Vector3): Vector3?
	local p = Units.toCar(at)
	local move = world:shift(p.x, p.z)
	if move then
		traffic:shift(move)
		crash.effects:shift(move)
		if party then
			party:shift(move)
		end
		p = Units.toCar(at + move)
	end
	world:update(p.x, p.z)
	world:updateSignals(workspace:GetServerTimeNow())
	world:updateNight()
	return move
end

-- What the others need to know about this car.
local function report(): any
	local at = chassis.CFrame * visuals.origin
	local axis, angle = at.Rotation:ToAxisAngle()
	local s, v = math.sin(angle / 2), chassis.AssemblyLinearVelocity * 0.28
	local springs, isSliding = {}, false
	for i, wheel in vehicle.wheels do
		springs[i] = wheel.springLength
		isSliding = isSliding or wheel:slide() > 0.1
	end
	local list = panels.list
	return {
		x = at.X * 0.28 + world.originX, y = at.Y * 0.28, z = -at.Z * 0.28 + world.originZ,
		turn = { x = axis.X * s, y = axis.Y * s, z = axis.Z * s, w = math.cos(angle / 2) },
		vx = v.X, vy = v.Y, vz = -v.Z, yaw = chassis.AssemblyAngularVelocity.Y,
		steer = vehicle.wheels[1].steerAngle, throttle = vehicle.input.throttle, brake = vehicle.input.brake, rpm = vehicle.drive.rpm, gear = vehicle.drive.gear,
		lights = visuals.headlights, left = visuals.left, right = visuals.right, horn = ears.isHorn, nitro = vehicle.nitro > 0.2, sliding = isSliding, out = crash.isWrecked, parked = false,
		springs = springs, doors = { list.DoorLeft.angle / 1.2, list.DoorRight.angle / 1.2, list.Hood.angle / 1.2, list.Boot.angle / 1.2 },
		score = runs.score.total, metres = raced(),
	}
end

-- Sharp there, soft behind it.
local function focus(at: Vector3, radius: number, strength: number)
	local eye = workspace.CurrentCamera
	if eye and eye.CFrame:PointToObjectSpace(at).Z < 0 then
		Lens.look(eye.CFrame.Position, at, radius, strength)
	end
end

-- On the road, seen from behind the car. From the driver's seat there is nothing beside the camera but the car.
local function blur(moving: any, car: BasePart)
	local eye = workspace.CurrentCamera
	if camera.isShowing then
		focus(car.Position, 14, 0.35)
	elseif eye and not camera.views[camera.view].eye then
		-- Right up to the tail, or a little less far with something in tow.
		local gap = (eye.CFrame.Position - car.Position).Magnitude - 10 - (if camera.trailer then camera.trailer.tail / 0.28 else 0)
		Lens.rush(math.max(gap, 4), car.AssemblyLinearVelocity.Magnitude * 0.28, moving.nitro or 0)
	end
end

-- A frame in the seat beside somebody.
local function ride(dt: number)
	local friend = rider
	if party:driver() ~= friend or not friend.chassis then
		-- They have left, or are done.
		task.spawn(changeSeat, false)
		partyHud:update(dt, party, me, 0)
		return
	end
	jobs:hide()
	-- A moment ahead of the pictures, so that nothing trembles.
	party:update(dt, friend.body, nil)
	local move = follow(friend.chassis.CFrame.Position)
	if move then
		camera.last = friend.chassis.AssemblyLinearVelocity
	end
	friend.visuals.isInside = camera.isInside
	camera.trailer = friend.visuals.trailer.spec
	camera:update(dt)
	blur(friend.vehicle, friend.chassis)
	local view = workspace.CurrentCamera
	if view then
		traffic:update(dt, workspace:GetServerTimeNow(), friend.body, view.CFrame, world.isNight)
	end
	if others then
		others:update(dt, traffic.traffic, friend.body, world)
	end
	ears.isHorn = friend.state ~= nil and friend.state.horn
	ears:update(dt, camera.isInside, world:profile(), Sky.time == Sky.NIGHT, { scene = world:scene(), isUnder = Tunnel.isUnder, visuals = friend.visuals })
	Radio.update(dt, "road", camera.isInside)
	extras:update(dt, { world = world, traffic = traffic, visuals = friend.visuals, vehicle = friend.vehicle, chassis = friend.chassis, isInside = camera.isInside, score = runs.score, isLocked = true, isWatching = true })
	hud:update(friend.vehicle, dt, noTank, nil)
	partyHud:update(dt, party, friend.body, 0)
end

-- The main menu, after the film. isCut: it was skipped, so the menu comes in as it always does.
local function afterFilm(isCut: boolean)
	menu:open("Main", not isCut)
	hud:hide(true)
	runs.board.board.Visible = false
end
-- Builds the film. Yields. Returns whether there is one now.
local function shoot(report: ((number) -> ())?): boolean
	local ok, made: any = pcall(Film.new, { chassis = chassis, visuals = rig.visuals, vehicle = rig.vehicle, panels = rig.panels, spec = rig.spec }, camera, afterFilm, report)
	if not ok then
		warn(`Slipstream Streets: the opening film could not be built. {made}`)
		Film.clear()
		return false
	end
	film = made
	return true
end
-- Once more, from the settings.
function replayFilm()
	if Swipe.isBusy or not ownSeed or film and film.isOn then
		return
	end
	local isReady = false
	Swipe.run(function()
		Swipe.tell("Rolling the film")
		isReady = shoot()
		if isReady then
			menu.gui.Enabled = false
			ears:idle(1)
			film:start()
		end
	end)
	if isReady then
		film:play()
	end
end

RunService:BindToRenderStep("Lens", Enum.RenderPriority.Camera.Value + 2, Lens.update)
RunService:BindToRenderStep("Drive", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if isBuilding then
		return
	end
	if film and film.isOn then
		-- The music comes in with the title, and plays on in the menu.
		Radio.update(dt, if film:isTitled() then "menu" else "film")
		local ok, problem = pcall(film.update, film, dt)
		if not ok then
			warn(`Slipstream Streets: the opening film stopped. {problem}`)
			film:skip()
		end
		return
	end
	local isParked = menu:isOpen()
	if Extras.photo.isOn then
		Extras.photo.update(dt)
		focus(chassis.Position, 14, 0.3)
		return
	end
	if extras.replay.isOn then
		extras.replay:update(dt)
		focus(extras.replay.chassis.Position, 14, 0.5)
		return
	end
	if rider and not isParked then
		ride(dt)
		return
	end
	keys = if isHeld() then { forward = 0, backward = 0, handbrake = 1, steer = 0, nitro = 0, analog = false } elseif isParked or runs:isLocked() or extras.bugs.isOpen then { forward = 0, backward = 0, handbrake = 0, steer = 0, nitro = 0, analog = false } else Controls.read()
	if isParked then
		-- The road waits. The car is shown in the garage, whole and freshly painted.
		menu:update(dt)
		extras:idle()
		visuals.isInside = false
		ears:idle(dt)
		Radio.update(dt, "menu")
		if others then
			others:quiet()
		end
		rushing:hide(true)
		jobs:hide()
		if admin then
			admin:update(dt, {}, nil, Draft)
		end
		visuals:update(dt)
		visuals.body.damage:update()
		visuals.body.damage:update()
		camera:update(dt)
		if visuals.showing then
			focus(visuals.showing.Position, 11, 0.45)
		end
		return
	end
	if admin and admin.on.nitro then
		nitro.left, nitro.wasEmptied = 1, false
	end
	vehicle.nitro = nitro:step(keys.nitro > 0, vehicle.input.throttle > 0.2 and vehicle.speedForward > 2, dt)
	camera.rush = math.max(vehicle.nitro, vehicle.sling * 0.7, vehicle.wake * 0.25)
	local soft = 0
	for _, wheel in vehicle.wheels do
		soft += if wheel.isGrounded and wheel.surfaceRolling > 0.005 then 0.25 else 0
	end
	camera.rough = soft
	if vehicle.slideAngle > 15 and vehicle.speedForward > 8 then
		nitro:reward(0.05 * dt)
	end
	if world then
		if isLost() or isBuried(dt) then
			buried = 0
			warn(`Slipstream Streets: the car was lost at {chassis.CFrame.Position} and is put back on the road.`)
			chassis.Anchored = true
			wire()
			fitEngine()
			reset()
			camera:settle()
			runs:bump()
		end
		local move = follow(chassis.CFrame.Position)
		if move then
			chassis.CFrame += move
			visuals.trailer:shift(move)
			extras:shift(move)
			visuals:clearMarks()
		end
	end
	visuals.isInside = camera.isInside
	Tunnel.update(dt, if menu:isOpen() then nil else world, chassis.Position, visuals)
	extras:update(dt, { world = world, traffic = traffic, visuals = visuals, vehicle = vehicle, chassis = chassis, isInside = camera.isInside, score = runs.score, isLocked = runs:isLocked(), me = me, isOut = isOut, draft = draft })
	visuals:update(dt)
	crash:update(dt)
	if visuals.cargo then
		local view = visuals.cargo
		if view.cargo.knock > 1.2 then
			-- Something in the back has shifted.
			Sounds.play("drop", "World", math.clamp(view.cargo.knock * 0.16, 0.15, 0.8), if view.cargo.knockFrom == "Barrel" then 0.7 else 0.95)
		end
		if view:shed(chassis.CFrame * visuals.origin, chassis.AssemblyLinearVelocity, crash.effects) > 0 then
			hud:say("You are losing your load")
		end
	end
	if forces then
		forces:update(vehicle)
	end
	feelWear(dt)
	camera:update(dt)
	local view = workspace.CurrentCamera
	if world and traffic and view then
		lookAtMe()
		if vehicle.wheels[1].isGrounded then
			lastX, lastZ = me.x, me.z
		end
		if isOut then
			party:update(dt, me, report)
			partyHud:update(dt, party, me, raced())
		end
		local others_, behind = traffic.traffic.others, visuals.trailer:reckon(world)
		if not isOut then
			table.clear(others_)
		end
		if behind then
			table.insert(others_, behind)
		end
		if not isOut then
			local far = world:progress(me.x - world.originX, me.z - world.originZ)
			extras.modes:update(dt, world, traffic, me, far)
			extras.night:update(dt, world, traffic, me, far, ears.isHorn)
			extras:company(dt, { world = world, traffic = traffic, me = me }, far, ownLeft, ears.isHorn, others_)
		end
		if ears.isHorn then
			traffic.traffic:horn(me)
		end
		traffic:update(dt, workspace:GetServerTimeNow(), me, view.CFrame, world.isNight)
		if not isOut and not runs:isLocked() or extras.replay.hitAt then
			extras.replay:record(dt, rig, traffic)
		end
		-- This runs before the physics of the frame; look just past the end of it.
		traffic:beforePhysics(me, math.min(dt, 0.1) + 1 / 60)
		if behind then
			traffic:beforePhysics(behind, math.min(dt, 0.1) + 1 / 60, function(_, speed: number)
				local strength = math.clamp(speed / 14, 0.1, 1)
				ears:crash(strength)
				camera:jolt(strength * 0.4)
				jobs:knock(strength)
				runs:bump()
			end)
		end
		camera.trailer = visuals.trailer.spec
		jobs:update(dt, visuals.trailer, runs.state == "Driving" and not runs:isLocked() and not isRace() and extras.modes.kind == "Endless")
		-- Tucked in behind somebody, or just pulling out.
		if runs:isLocked() then
			draft:clear()
		else
			-- Behind a friend the air is as thin as behind anybody.
			local ahead = traffic.traffic.cars
			if isOut and #party.bodies > 0 then
				ahead = table.clone(ahead)
				for _, body in party.bodies do
					table.insert(ahead, body)
				end
			end
			local charge = draft:step(dt, me, ahead, vehicle.input.throttle > 0.2)
			if charge then
				runs:sling(charge)
				extras.modes:sling(charge)
				extras:sling(charge)
				nitro:reward(0.12 * charge)
				rushing:flash(0.6 + 0.4 * charge)
				camera:jolt(0.12 + 0.12 * charge)
				Sounds.play("sling", "World", 0.45 + 0.4 * charge, 0.92 + 0.12 * charge)
			end
		end
		vehicle.wake, vehicle.sling = draft.wake, draft.sling
		if admin then
			admin:update(dt, near(), world, Draft)
		end
		if others then
			others:update(dt, traffic.traffic, me, world)
		end
	end
	if not (world and traffic) then
		lookAtMe()
	end
	ears:update(dt, camera.isInside, if world then world:profile() else nil, Sky.time == Sky.NIGHT, {
		scene = if world then (world:scene()) else nil, isUnder = Tunnel.isUnder, visuals = visuals, charge = if draft.lead and not runs:isLocked() then draft.charge else 0,
	})
	Radio.update(dt, "road", camera.isInside)
	blur(vehicle, chassis)
	rushing:hide(camera.isShowing)
	rushing:update(if camera.isShowing then 0 else dt, chassis.Position, chassis.AssemblyLinearVelocity, math.max(vehicle.nitro, vehicle.sling * 0.8, vehicle.wake * 0.3), camera.isInside)
	runs:update(math.min(dt, 0.1), me, vehicle, if traffic then traffic.traffic else nil, payFor(busy))
	hud:update(vehicle, dt, nitro, if traffic then draft else nil)
end)

-- An admin has changed what this player owns.
local stockChanged = ReplicatedStorage:WaitForChild("StockChanged") :: RemoteEvent
stockChanged.OnClientEvent:Connect(function()
	local before = stock.garage
	stock:ask("look")
	if stock.garage.car ~= before.car then
		showCar(stock.car)
		if menu:isOpen() then
			menu:go("Main")
		else
			wire()
			reset()
		end
	end
	dressCar()
	if menu.trying then
		-- Something that belongs to a pass may have gone.
		if before.passes.vip and not stock.garage.passes.vip then
			visuals:fit(stock.garage.parts)
			visuals.body:respray(stock.garage.paint)
		end
		menu:putBack()
	else
		visuals:fit(stock.garage.parts)
		visuals.body:respray(stock.garage.paint)
	end
	if not menu:isOpen() then
		wire()
		fitEngine()
	end
end)

if Players.LocalPlayer:GetAttribute("IsAdmin") == true then
	-- Only while driving: in the garage the car stands on a stage.
	local function onRoad(run: () -> ()): () -> ()
		return function()
			if menu:isOpen() or runs:isLocked() then
				admin:say("Drive first")
			else
				run()
			end
		end
	end
	local function time(value: number)
		return { text = Sky.names[value], run = function()
			stock:set("time", value)
			Sky.set(value, 0.8)
			visuals.headlights = Sky.time == Sky.NIGHT
		end }
	end
	local function density(text: string, value: number)
		return { text = text, run = function()
			busy = value
			if traffic then
				traffic:setDensity(value)
			end
		end }
	end
	forces = ForceLines.new(chassis)
	admin = AdminMenu.new({
		actions = {
			{ text = "Repair", run = onRoad(function()
				crash:repair()
			end) },
			{ text = "Respawn", run = onRoad(function()
				extras.renew()
			end) },
			{ text = "Money truck", run = onRoad(function()
				extras.events.waits, extras.events.last = 0, "Runner"
				local event = EventRules.find("Money")
				if event and traffic and not extras.events.on then
					extras.events:begin(event, traffic, me)
				end
			end) },
			{ text = "150 km/h", run = onRoad(function()
				crash:jump()
				chassis.AssemblyLinearVelocity = chassis.CFrame.LookVector * (150 / 3.6 / 0.28)
			end) },
			{ text = "Wreck", run = onRoad(function()
				if runs.state ~= "Driving" then
					admin:say("Set off first")
					return
				end
				crash.isWrecked = true
				crash.onWreck()
			end) },
		},
		times = { time(0), time(1), time(2), time(3) },
		densities = { density("Empty", 0), density("Light", 0.45), density("Normal", 1), density("Heavy", 2) },
		onSwitch = function(id: string, isOn: boolean)
			if id == "safe" then
				crash.isSafe = isOn
			elseif id == "telemetry" then
				hud.telemetry.Visible = isOn
			elseif id == "nitro" then
				fitNitro()
			elseif id == "forces" then
				forces:show(isOn)
			end
		end,
		onLivery = function(number: string?)
			-- Only the look of it, on this device. Anything painted later goes over it.
			local paint = table.clone(stock.garage.paint)
			paint.wrap = if number then `image:{number}` else paint.wrap
			admin:say(if number then "Fetching it..." else "Back to your own paint")
			visuals.body:respray(paint)
		end,
		onBugs = function()
			extras.bugs:look()
		end,
		onMeet = function()
			extras:meet(2500)
		end,
		facts = function(): string
			local score = runs.score
			return table.concat({
				`Seed {seed or "none"}   {if world then world:profile() else "Test track"}`,
				string.format("At %d, %d", me.x, me.z),
				`Cars {if traffic then #traffic.traffic.cars else 0}   density {busy}`,
				string.format("%d km/h   gear %d   %d rpm", vehicle.speedForward * 3.6, vehicle.drive.gear, vehicle.drive.rpm),
				string.format("Slide %.1f   harm %d%%", vehicle.slideAngle, crash.harm * 100),
				string.format("Wake %.2f   charge %.2f   sling %.2f", draft.wake, draft.charge, draft.sling),
				string.format("Nitrous %.2f   push %.2f", nitro.left, vehicle.nitro),
				string.format("Run %s   %d points   x%g", runs.state, score.total, score.combo),
				string.format("Pay x%.2f   physics %s", payFor(busy), if fixedSteps > 0 then "fixed" else "per frame"),
			}, "\n")
		end,
	})
end

applySettings()
dressCar()
wire()

-- The sounds, so that the engine is not silent for the first run. Whatever takes too long arrives later.
Progress.step("Tuning the engine", 0.82, 0.92)
do
	local isLoaded = false
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(Sounds.files())
		end)
		isLoaded = true
	end)
	local start = os.clock()
	while not isLoaded and os.clock() - start < 8 do
		Progress.step("Tuning the engine", 0.82, 0.92, (os.clock() - start) / 8)
		task.wait()
	end
end
Progress.step("Switching on the lights", 0.94, 0.98)
-- In through the garage, or straight onto the road for those who would rather.
-- Somebody who has never driven is on the road at once.
local isInvited = party ~= nil and party:isIn()
if isFilmDue and not isInvited and shoot(function(share)
	Progress.free()
	Progress.step("Setting the scene", 0.72, 0.985, share)
end) then
	isBuilding = false
	-- Seen is seen, even if they leave in the middle of it.
	stock:set("intro", Film.version)
	menu.gui.Enabled = false
	hud:hide(true)
	runs.board.board.Visible = false
	film:start()
	-- When the loading screen has slid away.
	task.delay(1.25, film.play, film)
elseif stock.settings.opens == 1 or extras.lesson then
	fitEngine()
	extras:want()
	menu.gui.Enabled = false
	reset()
	visuals.headlights = Sky.time == Sky.NIGHT
else
	-- Whoever was invited goes straight to the room.
	menu:open(if party and party:isIn() and not party.room.isOn then "Lobby" else "Main")
	hud:hide(true)
	runs.board.board.Visible = false
end
isBuilding = false
-- A few frames for the first picture to be drawn behind the loading screen.
task.delay(0.6, Progress.done)
if party then
	isUp = true
	task.spawn(tend)
end

-- The same on a gamepad, where nothing can be changed.
local onPad: { [Enum.KeyCode]: () -> () } = {
	[Enum.KeyCode.ButtonY] = actions.view,
	[Enum.KeyCode.ButtonR3] = actions.job,
	[Enum.KeyCode.ButtonSelect] = again,
	[Enum.KeyCode.ButtonX] = actions.photo,
	[Enum.KeyCode.ButtonR1] = actions.gearUp,
	[Enum.KeyCode.ButtonL1] = actions.gearDown,
	[Enum.KeyCode.DPadUp] = actions.lights,
	[Enum.KeyCode.DPadDown] = toggle("DoorLeft", "DoorRight"),
	[Enum.KeyCode.DPadLeft] = actions.signalLeft,
	[Enum.KeyCode.DPadRight] = actions.signalRight,
}

local function isHorn(key: Enum.KeyCode): boolean
	return key == Enum.KeyCode.ButtonL3 or Controls.does(key) == "horn"
end
UserInputService.InputEnded:Connect(function(input)
	if isHorn(input.KeyCode) then
		ears.isHorn = false
	end
end)
-- Keys that end the film. Not just any, or nobody could take a picture of it.
local ENOUGH = { Space = true, Return = true, Backspace = true, ButtonA = true, ButtonB = true, ButtonX = true }
UserInputService.InputBegan:Connect(function(input, handled)
	if film and film.isOn then
		if ENOUGH[input.KeyCode.Name] then
			film:skip()
		end
		return
	end
	if extras.replay.isOn then
		extras.replay:stop()
		return
	end
	if extras.engineCard.isOpen then
		extras.engineCard:key(input.KeyCode)
		return
	end
	if extras.bugs.isOpen then
		extras.bugs:key(input.KeyCode)
		return
	end
	if Extras.photo.isOn then
		if not handled then
			Extras.photo.key(input.KeyCode)
		end
		return
	end
	if input.KeyCode == Enum.KeyCode.P and admin and not handled then
		admin:toggle()
		return
	end
	if input.KeyCode == Enum.KeyCode.B and runs.state == "Over" and not handled and not menu:isOpen() then
		extras.bugs:open() -- after a wreck there is time for it
		return
	end
	if isHorn(input.KeyCode) and not handled and not menu:isOpen() then
		ears.isHorn = true
	end
	if menu:isOpen() then
		menu:key(input.KeyCode)
		return
	end
	if rider then
		-- A passenger looks about, and can ask to be let out.
		local id = Controls.does(input.KeyCode)
		if id == "view" or input.KeyCode == Enum.KeyCode.ButtonY then
			camera:next()
		elseif id == "garage" then
			comeIn()
		elseif id == "again" or input.KeyCode == Enum.KeyCode.ButtonSelect then
			again()
		end
		return
	end
	if not handled and extras.night:key(input.KeyCode) then
		return
	end
	local action = onPad[input.KeyCode] or actions[Controls.does(input.KeyCode) or ""]
	if runs.isOffering then
		if input.KeyCode == Enum.KeyCode.C or input.KeyCode == Enum.KeyCode.ButtonA then
			task.spawn(runs.carryOn, runs)
		elseif input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.ButtonB then
			task.spawn(runs.decline, runs)
		end
	elseif runs.state == "Over" then
		-- Nothing left to do but start again.
		if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonX then
			task.spawn(runs.board.mend, runs.board)
		elseif input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.ButtonA or input.KeyCode == Enum.KeyCode.ButtonSelect then
			again()
		elseif input.KeyCode == Enum.KeyCode.G or input.KeyCode == Enum.KeyCode.M or input.KeyCode == Enum.KeyCode.ButtonB then
			runs:leave()
		end
	elseif action and not handled then
		action()
	end
end)

--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Panels = require(Shared.Vehicle.Panels)
local Catalog = require(Shared.Garage.Catalog)
local Tune = require(Shared.Vehicle.Tune)
local Draft = require(Shared.Scoring.Draft)
local Nitro = require(Shared.Vehicle.Nitro)
local Pedals = require(Shared.Vehicle.Pedals)
local RobloxBody = require(Shared.RobloxBody)
local Settings = require(Shared.Vehicle.Settings)
local Vehicle = require(Shared.Vehicle.Vehicle)
local Units = require(Shared.Units)
local Config = require(Shared.Config)
local ContentProvider = game:GetService("ContentProvider")
local AdminMenu = require("./AdminMenu")
local CarSounds = require("./CarSounds")
local CarVisuals = require("./CarVisuals")
local ChaseCamera = require("./ChaseCamera")
local Controls = require("./Controls")
local Crash = require("./Crash")
local Hud = require("./Hud")
local Market = require("./Market")
local Menu = require("./Menu")
local Offers = require(Shared.Garage.Offers)
local Progress = require("./Progress")
local Runs = require("./Runs")
local Sky = require("./Sky")
local Sounds = require("./Sounds")
local SpeedEffects = require("./SpeedEffects")
local Stock = require("./Stock")
local TrafficSounds = require("./TrafficSounds")
local TrafficView = require("./TrafficView")
local World = require("./World")

Progress.step("Rolling the car out", 0.04, 0.10)
local car = workspace:WaitForChild("Cars"):WaitForChild(`Car_{Players.LocalPlayer.UserId}`) :: Model
while not car.PrimaryPart or #car:GetDescendants() < (car:GetAttribute("PartCount") :: number) do
	task.wait()
end
local chassis = car.PrimaryPart :: BasePart
chassis:WaitForChild("DriveForce")
chassis:WaitForChild("DriveTorque")

local settings = Settings.coupe()
-- Without a seed the server has laid out the test track instead.
local seed = workspace:GetAttribute("RoadSeed") :: number?
local world = if seed then World.new(seed, workspace:GetAttribute("DriveOnLeft") ~= false) else nil
local ground: RobloxBody.Ground? = nil
local busy = Config.traffic
local traffic = if world then TrafficView.new(world, seed :: number, busy) else nil
if world then
	local road = world
	ground = function(x, z)
		return road:ground(x, z)
	end
	local p = Units.toCar(chassis.Position)
	road:update(p.x, p.z)
	-- The street the car stands in has to be there. The next ones should be, but nobody waits for them forever.
	local start = os.clock()
	while not road:isReady() or (road:share() < 1 and os.clock() - start < 25) do
		Progress.step("Laying the road", 0.10, 0.42, road:share())
		task.wait()
	end
	World.warm()
	local pad = workspace:FindFirstChild("StartPad")
	if pad then
		pad:Destroy()
	end
end
local vehicle = Vehicle.new(RobloxBody.new(chassis, car, settings, ground), settings, Settings.fullAssists())
Progress.step("Looking up your garage", 0.42, 0.46)
local stock = Stock.new()
local nitro = Nitro.new(0)
local draft = Draft.new()
local pedals = Pedals.new()
local panels = Panels.new()
local visuals = CarVisuals.new(car, vehicle, panels, stock.garage, function(share)
	Progress.step("Bolting the car together", 0.46, 0.80, share)
end)
local camera = ChaseCamera.new(chassis, visuals.driverX)
local ears = CarSounds.new(vehicle, panels)
local others = if traffic then TrafficSounds.new() else nil
local rushing = SpeedEffects.new()
local keys = Controls.read()

-- The car as traffic sees it, in metres that never shift.
local me = { x = 0, y = 0, z = 0, h = 0, v = 0, vx = 0, vz = 0, half = 2.24, width = 1.78, signal = 0, isPlayer = true }
if traffic then
	traffic.massPerKg = chassis.AssemblyMass / Settings.sprungMass(settings)
end
local function lookAtMe()
	local ox, oz = if world then world.originX else 0, if world then world.originZ else 0
	local state = vehicle.body:read()
	local f, v = state.forward, state.velocity
	me.x = state.position.x + ox + f.x * 0.1
	me.y = state.position.y
	me.z = state.position.z + oz + f.z * 0.1
	me.h = math.atan2(f.x, f.z)
	me.v = v.x * f.x + v.z * f.z
	me.vx, me.vz = v.x, v.z
	me.signal = if visuals.left == visuals.right then 0 elseif visuals.left then -1 else 1
end

-- Busier roads are worth more, and empty ones hardly anything. The night pays a tenth on top.
local function payFor(density: number): number
	local base = if density <= 0 then 0.25 elseif density < 1 then 0.8 elseif density > 1 then 1.25 else 1
	return base * (if Sky.time == Sky.NIGHT then 1.1 else 1)
end

local crash: any = nil
local runs: any = nil
local menu: any = nil
local admin: any = nil

-- Physics, at a fixed rate. Input is read once per frame below, not here.
local function step(dt: number)
	pedals:update(vehicle, keys, dt)
	if crash then
		crash:step(dt)
	end
	vehicle:simulate(dt)
	panels:simulate(vehicle.body:read(), vehicle.body.gravity, dt)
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

local function reset()
	local p = Units.toCar(chassis.Position)
	local spawnPoint = if world then world:spawn(p.x, p.z) else car:GetAttribute("Spawn") :: CFrame
	if world and traffic then
		traffic.traffic:clearAround(spawnPoint.X * 0.28 + world.originX, -spawnPoint.Z * 0.28 + world.originZ, 14)
	end
	chassis.AssemblyLinearVelocity = Vector3.zero
	chassis.AssemblyAngularVelocity = Vector3.zero
	car:PivotTo(spawnPoint * CFrame.new(0, settings.centerOfMass.y / 0.28 + 0.2, 0))
	vehicle:reset()
	panels:reset()
	nitro:refill()
	draft:clear()
	crash:repair()
	ears:start()
end

-- Ends the run and starts a new one.
local function again()
	if runs then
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
local actions: { [Enum.KeyCode]: () -> () } = {
	[Enum.KeyCode.R] = again,
	[Enum.KeyCode.M] = function()
		runs:leave()
	end,
	[Enum.KeyCode.C] = function()
		camera:next()
	end,
	[Enum.KeyCode.L] = function()
		visuals.headlights = not visuals.headlights
	end,
	[Enum.KeyCode.Q] = function()
		visuals.left, visuals.right = not (visuals.left and not visuals.right), false
	end,
	[Enum.KeyCode.E] = function()
		visuals.left, visuals.right = false, not (visuals.right and not visuals.left)
	end,
	[Enum.KeyCode.X] = function()
		local on = not (visuals.left and visuals.right)
		visuals.left, visuals.right = on, on
	end,
	[Enum.KeyCode.T] = function()
		-- All off, or back to what the settings say.
		local set, isOn = stock.settings, vehicle.assists.steering > 0
		vehicle.assists = if isOn then { steering = 0, traction = 0, drift = 0, brakes = 0 } else { steering = set.steering, traction = set.traction, drift = set.drift, brakes = set.brakes }
	end,
	[Enum.KeyCode.One] = toggle("DoorLeft"),
	[Enum.KeyCode.Two] = toggle("DoorRight"),
	[Enum.KeyCode.Three] = toggle("Hood"),
	[Enum.KeyCode.Four] = toggle("Boot"),
	[Enum.KeyCode.V] = changeTraffic,
	[Enum.KeyCode.G] = function()
		hud:toggleTelemetry()
	end,
	[Enum.KeyCode.N] = function()
		stock:set("time", (stock.settings.time + 1) % 4)
		Sky.set(stock.settings.time, 1.6)
		visuals.headlights = Sky.time == Sky.NIGHT
		hud:say(Sky.names[Sky.time] .. (if Sky.time == Sky.NIGHT then "   pays x1.1" else ""))
	end,
	[Enum.KeyCode.H] = function()
		hud.help.Visible = not hud.help.Visible
	end,
}
hud = Hud.new(Controls.touch, {
	{ text = "Lights", run = actions[Enum.KeyCode.L] },
	{ text = "Doors", run = toggle("DoorLeft", "DoorRight") },
	{ text = "Hood", run = toggle("Hood") },
	{ text = "Boot", run = toggle("Boot") },
	{ text = "Horn", run = function()
		ears.isHorn = true
		task.delay(0.45, function()
			ears.isHorn = false
		end)
	end },
	{ text = "View", run = actions[Enum.KeyCode.C] },
	{ text = "Traffic", run = changeTraffic },
	{ text = "New run", run = again },
	{ text = "Garage", run = actions[Enum.KeyCode.M] },
})

crash = Crash.new({ vehicle = vehicle, chassis = chassis, visuals = visuals, camera = camera, panels = panels, hud = hud })
runs = Runs.new({ hud = hud, camera = camera, restart = reset, garage = function()
	menu:open("Main")
	hud:hide(true)
	runs.board.board.Visible = false
end, onPaid = function(cash)
	stock.cash = cash
	menu:count()
end, onNear = function(gap, car)
	-- Air slaps against the doors, and now and then somebody minds.
	Sounds.play("passing", "World", if gap < 0.45 then 0.8 else 0.5, 0.92 + math.random() * 0.2)
	rushing:flash(if gap < 0.45 then 1 else 0.6)
	camera:jolt(if gap < 0.45 then 0.24 else 0.15)
	if others and car and math.random() < 0.55 then
		others:honk(car)
	end
	-- Daring fills the tank.
	nitro:reward(if gap < 0.45 then 0.16 else 0.08)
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
	vehicle.assists = { steering = set.steering, traction = set.traction, drift = set.drift, brakes = set.brakes }
	hud.isMph, runs.board.isMph = set.mph == 1, set.mph == 1
	hud.help.Visible = set.hints == 1 and not UserInputService.TouchEnabled
	camera.shaking, camera.wide = set.shake, set.wide
	rushing.amount = set.rush
	Sounds.setVolumes(set.sound, set.engine)
	Sky.set(set.time)
	if traffic and busy ~= set.traffic then
		busy = set.traffic
		traffic:setDensity(busy)
	end
end
-- What is bolted to the engine, from the garage's shelf to the road.
local function fitNitro()
	nitro:fit(if admin and admin.on.nitro then 6 else Catalog.tanks[stock.garage.parts.nitro] or 0, if stock.garage.passes.vip then 1.25 else 1)
end
-- What shows on the outside: the light under the car and the plates.
local function dressCar()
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
	ears.crackle = tune.pops
	fitNitro()
	dressCar()
end
menu = Menu.new({ stock = stock, visuals = visuals, camera = camera, settle = applySettings, play = function()
	fitEngine()
	applySettings()
	reset()
	visuals.headlights = Sky.time == Sky.NIGHT
	visuals:clearMarks()
	runs.board:reset()
	hud:hide(false)
end })
crash.onWreck = function()
	runs:wreck()
	ears:die()
end
crash.onNoise = function(strength)
	ears:crash(strength)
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
end
if traffic then
	traffic.effects = crash.effects
	traffic.onHit = function(car, _, color)
		crash:meet(color)
		if others then
			others:honk(car, 1.4)
		end
	end
	crash.nearby = function()
		return traffic:looseNear(me)
	end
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

RunService:BindToRenderStep("Drive", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local isParked = menu:isOpen()
	keys = if isParked or runs:isLocked() then { forward = 0, backward = 0, handbrake = 0, steer = 0, nitro = 0, analog = false } else Controls.read()
	if isParked then
		-- The road waits. The car is shown in the garage, whole and freshly painted.
		menu:update(dt)
		visuals.isInside = false
		ears:idle(dt)
		if others then
			others:quiet()
		end
		rushing:hide(true)
		if admin then
			admin:update(dt, {}, nil, Draft)
		end
		visuals:update(dt)
		visuals.body.damage:update()
		visuals.body.damage:update()
		camera:update(dt)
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
		local p = Units.toCar(chassis.Position)
		local move = world:shift(p.x, p.z)
		if move then
			chassis.CFrame += move
			visuals:clearMarks()
			if traffic then
				traffic:shift(move)
			end
			crash.effects:shift(move)
			p = Units.toCar(chassis.Position)
		end
		world:update(p.x, p.z)
		world:updateSignals(workspace:GetServerTimeNow())
		world:updateNight()
	end
	visuals.isInside = camera.isInside
	visuals:update(dt)
	crash:update(dt)
	camera:update(dt)
	local view = workspace.CurrentCamera
	if world and traffic and view then
		lookAtMe()
		traffic:update(dt, workspace:GetServerTimeNow(), me, view.CFrame, world.isNight)
		-- This runs before the physics of the frame; look just past the end of it.
		traffic:beforePhysics(me, math.min(dt, 0.1) + 1 / 60)
		-- Tucked in behind somebody, or just pulling out.
		if runs:isLocked() then
			draft:clear()
		else
			local charge = draft:step(dt, me, traffic.traffic.cars, vehicle.input.throttle > 0.2)
			if charge then
				runs:sling(charge)
				nitro:reward(0.12 * charge)
				rushing:flash(0.6 + 0.4 * charge)
				camera:jolt(0.12 + 0.12 * charge)
				Sounds.play("gust", "World", 0.5 + 0.4 * charge, 0.85)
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
	ears:update(dt, camera.isInside, if world then world:profile() else nil, Sky.time == Sky.NIGHT)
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
	dressCar()
	if menu.trying then
		-- Something that belongs to a pass may have gone.
		if before.passes.vip and not stock.garage.passes.vip then
			visuals.body:fit(stock.garage.parts)
			visuals.body:respray(stock.garage.paint)
		end
		menu:putBack()
	else
		visuals.body:fit(stock.garage.parts)
		visuals.body:respray(stock.garage.paint)
	end
	if not menu:isOpen() then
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
	admin = AdminMenu.new({
		actions = {
			{ text = "Repair", run = onRoad(function()
				crash:repair()
			end) },
			{ text = "Respawn", run = onRoad(reset) },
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
			end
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
if stock.settings.opens == 1 then
	fitEngine()
	menu.gui.Enabled = false
	visuals.headlights = Sky.time == Sky.NIGHT
else
	menu:open("Main")
	hud:hide(true)
	runs.board.board.Visible = false
end
-- A few frames for the first picture to be drawn behind the loading screen.
task.delay(0.6, Progress.done)

actions[Enum.KeyCode.ButtonY] = actions[Enum.KeyCode.C]
actions[Enum.KeyCode.ButtonSelect] = again
actions[Enum.KeyCode.DPadUp] = actions[Enum.KeyCode.L]
actions[Enum.KeyCode.DPadDown] = toggle("DoorLeft", "DoorRight")
actions[Enum.KeyCode.DPadLeft] = actions[Enum.KeyCode.Q]
actions[Enum.KeyCode.DPadRight] = actions[Enum.KeyCode.E]

local function isHorn(key: Enum.KeyCode): boolean
	return key == Enum.KeyCode.F or key == Enum.KeyCode.ButtonL3
end
UserInputService.InputEnded:Connect(function(input)
	if isHorn(input.KeyCode) then
		ears.isHorn = false
	end
end)
UserInputService.InputBegan:Connect(function(input, handled)
	if input.KeyCode == Enum.KeyCode.P and admin and not handled then
		admin:toggle()
		return
	end
	if isHorn(input.KeyCode) and not handled and not menu:isOpen() then
		ears.isHorn = true
	end
	if menu:isOpen() then
		menu:key(input.KeyCode)
		return
	end
	local action = actions[input.KeyCode]
	if runs.isOffering then
		if input.KeyCode == Enum.KeyCode.C or input.KeyCode == Enum.KeyCode.ButtonA then
			task.spawn(runs.carryOn, runs)
		elseif input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.ButtonB then
			task.spawn(runs.decline, runs)
		end
	elseif runs.state == "Over" then
		-- Nothing left to do but start again.
		if input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.ButtonA or input.KeyCode == Enum.KeyCode.ButtonSelect then
			again()
		elseif input.KeyCode == Enum.KeyCode.G or input.KeyCode == Enum.KeyCode.M or input.KeyCode == Enum.KeyCode.ButtonB then
			runs:leave()
		end
	elseif action and not handled then
		action()
	end
end)

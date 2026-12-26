--!strict
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Panels = require(Shared.Vehicle.Panels)
local Catalog = require(Shared.Garage.Catalog)
local Nitro = require(Shared.Vehicle.Nitro)
local Pedals = require(Shared.Vehicle.Pedals)
local RobloxBody = require(Shared.RobloxBody)
local Settings = require(Shared.Vehicle.Settings)
local Vehicle = require(Shared.Vehicle.Vehicle)
local Units = require(Shared.Units)
local Config = require(Shared.Config)
local CarVisuals = require("./CarVisuals")
local ChaseCamera = require("./ChaseCamera")
local Controls = require("./Controls")
local Crash = require("./Crash")
local Hud = require("./Hud")
local Menu = require("./Menu")
local Runs = require("./Runs")
local Stock = require("./Stock")
local TrafficView = require("./TrafficView")
local World = require("./World")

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
	while not road:isReady() do
		task.wait()
	end
	World.warm()
	local pad = workspace:FindFirstChild("StartPad")
	if pad then
		pad:Destroy()
	end
end
local vehicle = Vehicle.new(RobloxBody.new(chassis, car, settings, ground), settings, Settings.fullAssists())
local stock = Stock.new()
local nitro = Nitro.new(0)
local pedals = Pedals.new()
local panels = Panels.new()
local visuals = CarVisuals.new(car, vehicle, panels, stock.garage)
local camera = ChaseCamera.new(chassis, visuals.driverX)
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

-- Busier roads are worth more, and empty ones hardly anything.
local function payFor(density: number): number
	return if density <= 0 then 0.25 elseif density < 1 then 0.8 elseif density > 1 then 1.25 else 1
end

local crash: any = nil
local runs: any = nil
local menu: any = nil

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
	warn("RoStreets: turn on Workspace.UseFixedSimulation for the smoothest car physics.")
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
	crash:repair()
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
		-- Afternoon, dusk, night, morning.
		local times = { 16.5, 18.1, 23, 7.2 }
		local now = 1
		for i, t in times do
			if math.abs(Lighting.ClockTime - t) < 0.6 then
				now = i
			end
		end
		TweenService:Create(Lighting, TweenInfo.new(0.8), { ClockTime = times[now % #times + 1] }):Play()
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
end, onNear = function(gap)
	-- Daring fills the tank.
	nitro:reward(if gap < 0.45 then 0.16 else 0.08)
end })

-- What the player has set, wherever it matters.
local function applySettings()
	local set = stock.settings
	vehicle.assists = { steering = set.steering, traction = set.traction, drift = set.drift, brakes = set.brakes }
	hud.isMph, runs.board.isMph = set.mph == 1, set.mph == 1
	hud.help.Visible = set.hints == 1 and not UserInputService.TouchEnabled
	camera.shaking, camera.wide = set.shake, set.wide
	if traffic and busy ~= set.traffic then
		busy = set.traffic
		traffic:setDensity(busy)
	end
end
menu = Menu.new({ stock = stock, visuals = visuals, camera = camera, settle = applySettings, play = function()
	nitro:fit(Catalog.tanks[stock.garage.parts.nitro] or 0)
	applySettings()
	reset()
	visuals:clearMarks()
	runs.board:reset()
	hud:hide(false)
end })
crash.onWreck = function()
	runs:wreck()
end
crash.onBump = function()
	runs:bump()
end
if traffic then
	traffic.effects = crash.effects
	traffic.onHit = function(_, _, color)
		crash:meet(color)
	end
	crash.nearby = function()
		return traffic:looseNear(me)
	end
end

RunService:BindToRenderStep("Drive", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local isParked = menu:isOpen()
	keys = if isParked or runs:isLocked() then { forward = 0, backward = 0, handbrake = 0, steer = 0, nitro = 0, analog = false } else Controls.read()
	if isParked then
		-- The road waits. The car is shown in the garage, whole and freshly painted.
		menu:update(dt)
		visuals.isInside = false
		visuals:update(dt)
		visuals.body.damage:update()
		visuals.body.damage:update()
		camera:update(dt)
		return
	end
	vehicle.nitro = nitro:step(keys.nitro > 0, vehicle.input.throttle > 0.2 and vehicle.speedForward > 2, dt)
	camera.rush = vehicle.nitro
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
	end
	if not (world and traffic) then
		lookAtMe()
	end
	runs:update(math.min(dt, 0.1), me, vehicle, if traffic then traffic.traffic else nil, payFor(busy))
	hud:update(vehicle, dt, nitro)
end)

-- In through the garage, or straight onto the road for those who would rather.
if stock.settings.opens == 1 then
	nitro:fit(Catalog.tanks[stock.garage.parts.nitro] or 0)
	menu.gui.Enabled = false
	applySettings()
else
	menu:open("Main")
	hud:hide(true)
	runs.board.board.Visible = false
end

actions[Enum.KeyCode.ButtonY] = actions[Enum.KeyCode.C]
actions[Enum.KeyCode.ButtonSelect] = again
actions[Enum.KeyCode.DPadUp] = actions[Enum.KeyCode.L]
actions[Enum.KeyCode.DPadDown] = toggle("DoorLeft", "DoorRight")
actions[Enum.KeyCode.DPadLeft] = actions[Enum.KeyCode.Q]
actions[Enum.KeyCode.DPadRight] = actions[Enum.KeyCode.E]

UserInputService.InputBegan:Connect(function(input, handled)
	if menu:isOpen() then
		menu:key(input.KeyCode)
		return
	end
	local action = actions[input.KeyCode]
	if runs.state == "Over" then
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

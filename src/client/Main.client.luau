--!strict
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Panels = require(Shared.Vehicle.Panels)
local Pedals = require(Shared.Vehicle.Pedals)
local RobloxBody = require(Shared.RobloxBody)
local Settings = require(Shared.Vehicle.Settings)
local Vehicle = require(Shared.Vehicle.Vehicle)
local Units = require(Shared.Units)
local CarVisuals = require("./CarVisuals")
local ChaseCamera = require("./ChaseCamera")
local Controls = require("./Controls")
local Hud = require("./Hud")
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
local ignore: { Instance } = {}
if world then
	local road = world
	ground = function(x, z)
		return road:ground(x, z)
	end
	table.insert(ignore, road.groundFolder)
	local p = Units.toCar(chassis.Position)
	road:update(p.x, p.z)
	while not road:isReady() do
		task.wait()
	end
	local pad = workspace:FindFirstChild("StartPad")
	if pad then
		pad:Destroy()
	end
end
local vehicle = Vehicle.new(RobloxBody.new(chassis, car, settings, ground, ignore), settings, Settings.fullAssists())
local pedals = Pedals.new()
local panels = Panels.new()
local visuals = CarVisuals.new(car, vehicle, panels)
local camera = ChaseCamera.new(chassis, visuals.driverX)
local keys = Controls.read()

-- Physics, at a fixed rate. Input is read once per frame below, not here.
local function step(dt: number)
	pedals:update(vehicle, keys, dt)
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
	chassis.AssemblyLinearVelocity = Vector3.zero
	chassis.AssemblyAngularVelocity = Vector3.zero
	car:PivotTo(spawnPoint * CFrame.new(0, settings.centerOfMass.y / 0.28 + 0.2, 0))
	vehicle:reset()
	panels:reset()
end

local function toggle(...: string): () -> ()
	local names = { ... }
	return function()
		for _, name in names do
			panels:toggle(name)
		end
	end
end

local hud: any
local actions: { [Enum.KeyCode]: () -> () } = {
	[Enum.KeyCode.R] = reset,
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
		local strength = if vehicle.assists.steering > 0 then 0 else 1
		vehicle.assists = { steering = strength, traction = strength, drift = strength, brakes = strength }
	end,
	[Enum.KeyCode.One] = toggle("DoorLeft"),
	[Enum.KeyCode.Two] = toggle("DoorRight"),
	[Enum.KeyCode.Three] = toggle("Hood"),
	[Enum.KeyCode.Four] = toggle("Boot"),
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
	{ text = "Reset", run = reset },
})

RunService:BindToRenderStep("Drive", Enum.RenderPriority.Camera.Value + 1, function(dt)
	keys = Controls.read()
	if world then
		local p = Units.toCar(chassis.Position)
		local move = world:shift(p.x, p.z)
		if move then
			chassis.CFrame += move
			visuals:clearMarks()
			p = Units.toCar(chassis.Position)
		end
		world:update(p.x, p.z)
		world:updateSignals(workspace:GetServerTimeNow())
		world:updateNight()
	end
	visuals:update(dt)
	camera:update(dt)
	hud:update(vehicle)
end)

actions[Enum.KeyCode.ButtonY] = actions[Enum.KeyCode.C]
actions[Enum.KeyCode.ButtonSelect] = reset
actions[Enum.KeyCode.DPadUp] = actions[Enum.KeyCode.L]
actions[Enum.KeyCode.DPadDown] = toggle("DoorLeft", "DoorRight")
actions[Enum.KeyCode.DPadLeft] = actions[Enum.KeyCode.Q]
actions[Enum.KeyCode.DPadRight] = actions[Enum.KeyCode.E]

UserInputService.InputBegan:Connect(function(input, handled)
	local action = actions[input.KeyCode]
	if action and not handled then
		action()
	end
end)

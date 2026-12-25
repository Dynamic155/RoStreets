--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarBuilder = require("./CarBuilder")
local Settings = require(ReplicatedStorage.Shared.Vehicle.Settings)
local TestTrack = require("./TestTrack")

-- Real gravity at 0.28 m per stud. Also set in the place; repeated here because the car depends on it.
workspace.Gravity = 9.81 / 0.28

local spawnPoint = TestTrack.build(workspace)
local cars = Instance.new("Folder")
cars.Name = "Cars"
cars.Parent = workspace

local function join(player: Player)
	local settings = Settings.coupe()
	local car = CarBuilder.build(settings)
	car.Name = `Car_{player.UserId}`
	car:SetAttribute("Owner", player.UserId)
	car:SetAttribute("Spawn", spawnPoint)
	car:SetAttribute("Paint", Color3.fromRGB(168, 20, 28))
	-- 1 puts the driver on the right, for driving on the left. The host will pick this later.
	car:SetAttribute("DriverSide", 1)
	-- Players have no character: they are always in their car.
	car:PivotTo(spawnPoint * CFrame.new(0, settings.centerOfMass.y / 0.28 + 0.2, 0))
	-- Lets the client wait until the whole car has arrived.
	car:SetAttribute("PartCount", #car:GetDescendants())
	car.Parent = cars
	player.ReplicationFocus = car.PrimaryPart
	-- The driver's own device runs the car, so there is no input lag.
	local chassis = car.PrimaryPart :: BasePart
	chassis:SetNetworkOwner(player)
end

Players.PlayerAdded:Connect(join)
for _, player in Players:GetPlayers() do
	task.spawn(join, player)
end
Players.PlayerRemoving:Connect(function(player)
	local car = cars:FindFirstChild(`Car_{player.UserId}`)
	if car then
		car:Destroy()
	end
end)

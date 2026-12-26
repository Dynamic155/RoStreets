--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PhysicsService = game:GetService("PhysicsService")

local Admin = require("./Admin")
local Boards = require("./Boards")
local CarBuilder = require("./CarBuilder")
local Config = require(ReplicatedStorage.Shared.Config)
local Runs = require("./Runs")
local Save = require("./Save")
local Shop = require("./Shop")
local Sounds = require("./Sounds")
local Store = require("./Store")
local Cars = require(ReplicatedStorage.Shared.Garage.Cars)
local CarShape = require(ReplicatedStorage.Shared.CarShape)
local TestTrack = require("./TestTrack")

-- Real gravity at 0.28 m per stud. Also set in the place; repeated here because the car depends on it.
workspace.Gravity = 9.81 / 0.28

-- What falls off in a crash lies on the road without getting under anyone's bumper.
PhysicsService:RegisterCollisionGroup("Cars")
PhysicsService:RegisterCollisionGroup("Bits")
PhysicsService:CollisionGroupSetCollidable("Cars", "Bits", false)
PhysicsService:CollisionGroupSetCollidable("Bits", "Bits", false)

local spawnPoint: CFrame
if Config.map == "TestTrack" then
	spawnPoint = TestTrack.build(workspace)
else
	-- Every device builds the same road from this number.
	workspace:SetAttribute("RoadSeed", Config.seed or math.random(1, 2 ^ 31 - 1))
	workspace:SetAttribute("DriveOnLeft", Config.driveOnLeft)
	-- In the first street, in the lane next to the middle. The pad holds the car until the road is there.
	local lane = 1.7 * (if Config.driveOnLeft then -1 else 1)
	spawnPoint = CFrame.new(lane / 0.28, 0, -12 / 0.28)
	local pad = Instance.new("Part")
	pad.Name = "StartPad"
	pad.Size = Vector3.new(60, 2, 60)
	pad.CFrame = spawnPoint * CFrame.new(0, -1.2, 0)
	pad.Transparency = 1
	pad.Anchored = true
	pad.Parent = workspace
end
local cars = Instance.new("Folder")
cars.Name = "Cars"
cars.Parent = workspace

Save.start()
Runs.start()
Shop.start()
Sounds.start()
Admin.start()
Store.start()
Boards.start()

-- Gives the car on the road the shape of the one the player has chosen.
local function dress(player: Player)
	local record = Save.get(player)
	local car = cars:FindFirstChild(`Car_{player.UserId}`) :: Model?
	if record and car and car:GetAttribute("Car") ~= record.car then
		CarShape.apply(car, Cars.find(record.car))
	end
end
Shop.onDrive = dress
Admin.onDrive = dress

local function join(player: Player)
	Admin.join(player)
	-- The first car until the save says otherwise.
	local first = Cars.list[1]
	local car = CarBuilder.build(first)
	car.Name = `Car_{player.UserId}`
	car:SetAttribute("Owner", player.UserId)
	car:SetAttribute("Spawn", spawnPoint)
	-- 1 puts the driver on the right, for driving on the left.
	car:SetAttribute("DriverSide", if Config.driveOnLeft then 1 else -1)
	-- Players have no character: they are always in their car.
	car:PivotTo(spawnPoint * CFrame.new(0, first.settings().centerOfMass.y / 0.28 + 0.2, 0))
	-- Lets the client wait until the whole car has arrived.
	car:SetAttribute("PartCount", #car:GetDescendants())
	car.Parent = cars
	player.ReplicationFocus = car.PrimaryPart
	-- The driver's own device runs the car, so there is no input lag.
	local chassis = car.PrimaryPart :: BasePart
	chassis:SetNetworkOwner(player)
	Save.load(player)
	dress(player)
end

Players.PlayerAdded:Connect(join)
for _, player in Players:GetPlayers() do
	task.spawn(join, player)
end
Players.PlayerRemoving:Connect(function(player)
	Runs.leave(player)
	Shop.leave(player)
	Store.leave(player)
	task.spawn(function()
		Save.leave(player)
		Boards.leave(player)
	end)
	local car = cars:FindFirstChild(`Car_{player.UserId}`)
	if car then
		car:Destroy()
	end
end)

--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PhysicsService = game:GetService("PhysicsService")

local Admin = require("./Admin")
local Boards = require("./Boards")
local Config = require(ReplicatedStorage.Shared.Config)
local Jobs = require("./Jobs")
local Rooms = require("./Rooms")
local Runs = require("./Runs")
local Save = require("./Save")
local Shop = require("./Shop")
local Sounds = require("./Sounds")
local Store = require("./Store")
local TestTrack = require("./TestTrack")

-- Real gravity at 0.28 m per stud. Also set in the place; repeated here because the car depends on it.
workspace.Gravity = 9.81 / 0.28

-- What falls off in a crash lies on the road without getting under anyone's bumper.
PhysicsService:RegisterCollisionGroup("Cars")
PhysicsService:RegisterCollisionGroup("Bits")
PhysicsService:CollisionGroupSetCollidable("Cars", "Bits", false)
PhysicsService:CollisionGroupSetCollidable("Bits", "Bits", false)

if Config.map == "TestTrack" then
	workspace:SetAttribute("Spawn", TestTrack.build(workspace))
else
	-- Every device builds the same road from this number.
	workspace:SetAttribute("RoadSeed", Config.seed or math.random(1, 2 ^ 31 - 1))
	workspace:SetAttribute("DriveOnLeft", Config.driveOnLeft)
end

Save.start()
Runs.start()
Jobs.start()
Shop.start()
Sounds.start()
Admin.start()
Store.start()
Boards.start()
Rooms.start()
Runs.onPaid = Rooms.share
Shop.onDrive = Rooms.redress
Admin.onDrive = Rooms.redress

-- Players have no character: they are always in their car, and that is built by their own device.
local function join(player: Player)
	Admin.join(player)
	Save.load(player)
	Rooms.arrive(player)
end

Players.PlayerAdded:Connect(join)
for _, player in Players:GetPlayers() do
	task.spawn(join, player)
end
Players.PlayerRemoving:Connect(function(player)
	Rooms.leave(player)
	Runs.leave(player)
	Jobs.leave(player)
	Shop.leave(player)
	Store.leave(player)
	task.spawn(function()
		Save.leave(player)
		Boards.leave(player)
	end)
end)

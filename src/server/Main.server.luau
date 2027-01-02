--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PhysicsService = game:GetService("PhysicsService")

local Admin = require("./Admin")
local Boards = require("./Boards")
local Config = require(ReplicatedStorage.Shared.Config)
local Jobs = require("./Jobs")
local Metrics = require("./Metrics")
local Reports = require("./Reports")
local Rewards = require("./Rewards")
local Rooms = require("./Rooms")
local Runs = require("./Runs")
local Save = require("./Save")
local Shop = require("./Shop")
local Sounds = require("./Sounds")
local Store = require("./Store")
local Art = require("./Art")
local Story = require("./Story")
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
Art.start()
Story.start()
Shop.start()
Sounds.start()
Admin.start()
Store.start()
Boards.start()
Rewards.start()
Reports.start()
Rooms.start()
Runs.onPaid = Rooms.share
Runs.onRun = Rewards.run
Rooms.onWin = function(player)
	if _G.Earnaldo then _G.Earnaldo.milestone(player, "Won a race") end
	Rewards.check(player)
end
Jobs.onDone = function(player, earned)
	local record = Save.get(player)
	if record then
		Metrics.cash(player, earned, record.cash, "Gameplay", "Delivery")
	end
	if _G.Earnaldo then _G.Earnaldo.milestone(player, "Made a delivery") end
	Rewards.check(player)
end
Story.onDone = function(player, earned, job)
	local record = Save.get(player)
	if record then
		Metrics.cash(player, earned, record.cash, "Gameplay", `Night Shift {job}`)
	end
	if _G.Earnaldo then _G.Earnaldo.milestone(player, "Did a Night Shift job") end
	Rewards.check(player)
end
Shop.onBuy = function(player, id, price)
	local record = Save.get(player)
	if record and price > 0 then
		local isCar = record.garages[id] ~= nil
		Metrics.step(player, if isCar then "Bought a car" else "Bought a part")
		Metrics.cash(player, -price, record.cash, "Shop", id)
		if isCar then
			if _G.Earnaldo then _G.Earnaldo.milestone(player, "Bought a car") end
		else
			if _G.Earnaldo then _G.Earnaldo.milestone(player, "Bought a part") end
		end
	end
	Rewards.check(player)
end
Shop.onDrive = Rooms.redress
Admin.onDrive = Rooms.redress

-- Players have no character: they are always in their car, and that is built by their own device.
local function join(player: Player)
	Admin.join(player)
	Save.load(player)
	Rewards.join(player)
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
	Art.leave(player)
	Story.leave(player)
	Shop.leave(player)
	Store.leave(player)
	Rewards.leave(player)
	Reports.leave(player)
	task.spawn(function()
		Save.leave(player)
		Boards.leave(player)
	end)
end)

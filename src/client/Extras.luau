--!strict
-- What goes on around the driving, in one place so that Main does not have to know all of it: the weather, the picture
-- quality, the photo mode, the first drive, the rumble, and good news from the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Weather = require(Shared.Day.Weather)
local Goal = require(Shared.Scoring.Goal)
local Offers = require(Shared.Garage.Offers)
local FirstDrive = require("./FirstDrive")
local Modes = require("./Modes")
local News = require("./News")
local Photo = require("./Photo")
local Quality = require("./Quality")
local Rain = require("./Rain")
local Replay = require("./Replay")
local Rumble = require("./Rumble")
local Sky = require("./Sky")
local Sounds = require("./Sounds")
local Tunnel = require("./Tunnel")

local Extras = {}
Extras.__index = Extras
Extras.photo = Photo

-- parts: stock, hud, runs, chassis, effects, onCash (the balance has changed), isNew (has never driven), onLearned (the first drive is over).
function Extras.new(parts: any)
	local event = ReplicatedStorage:WaitForChild("Rewards") :: RemoteEvent
	local self: any = setmetatable({
		stock = parts.stock, hud = parts.hud, runs = parts.runs, onLearned = parts.onLearned,
		modes = Modes.new({ hud = parts.hud, runs = parts.runs }), replay = Replay.new({ chassis = parts.chassis, effects = parts.effects }),
		lesson = nil :: any, wasRaining = false, wasNight = nil :: boolean?,
	}, Extras)
	event.OnClientEvent:Connect(function(told: any)
		parts.stock.cash = told.cash
		parts.onCash()
		self:want()
		for _, item in told.news do
			News.show(item)
		end
	end)
	self.tell = function(step: string)
		event:FireServer(step)
		if step == "First drive done" or step == "Skipped" then
			self.lesson = nil
			self.onLearned()
		end
	end
	if parts.isNew then
		self:learn()
	end
	Quality.onChange = parts.onQuality
	return self
end

-- The driving lesson, from the start.
function Extras.learn(self: any)
	if self.lesson then
		self.lesson.isOver = true
		self.lesson.gui:Destroy()
	end
	self.modes:set("Endless")
	self.lesson = FirstDrive.new(self.tell)
end

-- The first drive is by day and in the dry, whatever else is set. time, weather: as they would be.
function Extras.outside(self: any, time: number, weather: number): number
	Rain.set(if self.lesson then Weather.DRY else weather)
	return if self.lesson then 0 else time
end

function Extras.settings(self: any, set: any)
	self.replay.isWanted = set.replay == 1
	Quality.set(set.quality)
	Rumble.amount = set.rumble
end

-- What is being saved for, on the board of the run. Call it whenever cash or cars have changed.
function Extras.want(self: any)
	local stock = self.stock
	local goal = Goal.next(stock.garages, stock.garage)
	self.runs.board.wants = if goal then { name = goal.name, price = goal.price, cash = stock.cash, more = Offers.pay(stock.garage.passes) } else nil
end

-- What is left of the grip, and what the weather pays.
Extras.grip = Rain.grip
Extras.pay = Rain.pay
function Extras.isRaining(): boolean
	return Rain.rain > 0.2
end

function Extras.hit(strength: number)
	Rumble.hit(strength)
end

-- now: world, traffic, visuals, vehicle, chassis, isInside, score, isLocked. Every frame on the road.
function Extras.update(self: any, dt: number, now: any)
	Quality.update(dt)
	local vehicle, visuals, chassis = now.vehicle, now.visuals, now.chassis
	if now.world then
		Rain.update(dt, now.world, chassis.Position, chassis.AssemblyLinearVelocity, if now.traffic then now.traffic.traffic.cars else {}, Tunnel.isUnder, now.isInside)
	end
	visuals.wet = Rain.wet
	local isRaining = Rain.outside > (if self.wasRaining then 0.1 else 0.3)
	if isRaining ~= self.wasRaining then
		self.wasRaining = isRaining
		if isRaining then
			self.hud:say("Rain. Slippery, and it pays 15% more", 3)
		end
	end
	-- As it gets dark, or light again, on a passing day.
	local isNight = Sky.time == Sky.NIGHT
	if self.wasNight ~= nil and self.wasNight ~= isNight and not Tunnel.isUnder then
		visuals.headlights = isNight
		self.hud:say(if isNight then "It gets dark. The night pays 10% more" else "Morning", 2.5)
	end
	self.wasNight = isNight
	local slide, rough = 0, 0
	for _, wheel in vehicle.wheels do
		if wheel.isGrounded then
			slide = math.max(slide, wheel:slide())
			rough += if wheel.surfaceRolling > 0.005 then 0.25 else 0
		end
	end
	Rumble.update(dt, slide, rough, math.abs(vehicle.speedForward), vehicle.nitro)
	if self.lesson then
		if now.isLocked then
			self.lesson:hide()
		else
			self.lesson:unhide()
			self.lesson:update(dt, math.abs(vehicle.speedForward), now.score, vehicle.wake)
		end
	end
end

-- Every frame in the garage.
function Extras.idle(self: any)
	Rain.stop()
	Rumble.stop()
	self.wasRaining, self.wasNight = false, nil
	if self.lesson then
		self.lesson:hide()
	end
end

-- Everything stands still for a picture. hide: takes the screens away, or puts them back.
function Extras.shoot(self: any, chassis: BasePart, hide: (boolean) -> ())
	if Photo.isOn then
		return
	end
	local velocity, spin = chassis.AssemblyLinearVelocity, chassis.AssemblyAngularVelocity
	chassis.Anchored = true
	Rumble.stop()
	if self.lesson then
		self.lesson:hide()
	end
	hide(true)
	Sounds.setVolumes(0, 0)
	Photo.start(chassis.Position, function()
		chassis.Anchored = false
		chassis.AssemblyLinearVelocity, chassis.AssemblyAngularVelocity = velocity, spin
		hide(false)
		local set = self.stock.settings
		Sounds.setVolumes(set.sound, set.engine)
	end)
end

return Extras

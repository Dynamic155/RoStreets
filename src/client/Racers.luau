--!strict
-- The other racers on the road. They weave through the traffic at their own pace, play along with whoever catches up with
-- them, and race to a gate down the road when they are challenged. Who there is and what they pay is in
-- Shared/Scoring/Racers, and how they drive in Shared/Story/Rival. Only for whoever drives alone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared.Scoring.Racers)
local Rival = require(Shared.Story.Rival)
local Controls = require("./Controls")
local RaceHud = require("./RaceHud")
local Remote = require("./Remote")
local Sounds = require("./Sounds")
local Style = require("./Style")

local Racers = {}
Racers.__index = Racers

local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local MOST = if isPhone then 1 else 2 -- out at once
local FIRST, EVERY = 14, 22 -- s into a run, and between two
local BEHIND, AHEAD = 190, 380 -- m away they come from
local NEAR = 24 -- m, near enough for a word
local LEFT = 560 -- m away they are gone
local BORED = 75 -- s before they turn to other things
local ASTRAY = 2.5 -- s on another road, and the race is off
local POINTS = 3000

-- parts: hud, runs, modes, cheer().
function Racers.new(parts: any)
	local self: any = setmetatable({
		hud = parts.hud, runs = parts.runs, modes = parts.modes, cheer = parts.cheer, rng = Random.new(),
		cars = {} :: { any }, waits = FIRST, score = nil :: any, folder = nil :: Folder?, serial = 200,
		race = nil :: Rules.Race?, other = nil :: any, near = nil :: any, pieces = {} :: { [number]: boolean }, astray = 0, wasHorn = false, leftHand = true, isWanted = false,
	}, Racers)
	self.screen = RaceHud.new(function()
		self.isWanted = true
	end)
	return self
end

local function drop(self: any, car: any)
	car.friend:destroy()
	local i = table.find(self.cars, car)
	if i then
		table.remove(self.cars, i)
	end
	if self.near == car then
		self.near = nil
	end
end

local function off(self: any)
	if self.race then
		self.race, self.other = nil, nil
		self.modes:quit() -- the gate
	end
end

-- None of them, and nothing on the screen.
function Racers.quit(self: any)
	while #self.cars > 0 do
		drop(self, self.cars[#self.cars])
	end
	off(self)
	self.near, self.waits, self.isWanted = nil, FIRST, false
	self.screen:hide()
end

function Racers.isRacing(self: any): boolean
	return self.race ~= nil
end

-- One more, out of sight: from behind past somebody slow, or ahead of somebody fast. Returns whether there was a place.
local function come(self: any, world: any, me: any, progress: number): boolean
	local taken = {}
	for _, car in self.cars do
		taken[car.who.id] = car
	end
	local who = Rules.pick(math.max(self.runs.score.top, me.v) * 3.6, self.rng:NextNumber(), taken)
	if not who then
		return false
	end
	local isAhead = me.v > 24 and self.rng:NextNumber() < 0.6 or progress < BEHIND + 60
	local way = progress + (if isAhead then AHEAD else -BEHIND)
	local piece, s = world:stretch(way)
	if not piece then
		return false
	end
	if not self.folder then
		local folder = Instance.new("Folder")
		folder.Name = "Racers"
		folder.Parent = workspace
		self.folder = folder
	end
	local rival = Rival.new(piece, self.leftHand, me.v, way)
	rival.s = s
	rival:line(self.rng:NextInteger(1, 2))
	rival.v = math.max(me.v, 20)
	self.serial += 1
	local friend = Remote.new({ serial = self.serial, name = who.name, look = { car = who.car, plate = who.plate, isVip = false, parts = {}, paint = { wrap = who.wrap } } }, self.folder, self.leftHand)
	table.insert(self.cars, { who = who, rival = rival, friend = friend, clock = 0, age = 0, done = false, honk = 0 })
	return true
end

-- Tells the car where to be, as if it came over the line.
local function show(car: any, dt: number, world: any, me: any)
	local rival, friend = car.rival, car.friend
	car.clock += dt
	car.honk = math.max(0, car.honk - dt)
	local half = -rival.h / 2
	local gear = math.clamp(math.floor(rival.v / 11) + 1, 1, 5)
	local springs = { 0.3, 0.3, 0.3, 0.3 }
	if friend.vehicle then
		for i, wheel in friend.vehicle.wheels do
			springs[i] = wheel.axle.rest
		end
	end
	friend:hear({
		time = car.clock, x = rival.x, y = rival.y, z = rival.z, turn = { x = 0, y = math.sin(half), z = 0, w = math.cos(half) },
		vx = math.sin(rival.h) * rival.v, vy = 0, vz = math.cos(rival.h) * rival.v, yaw = -rival.yaw,
		steer = math.clamp(rival.yaw * 2.6 / math.max(rival.v, 4), -0.5, 0.5), throttle = if rival.a > 0.2 then 0.9 elseif rival.a < -1 then 0 else 0.4, brake = if rival.a < -1.5 then 0.6 else 0,
		rpm = 1100 + 5600 * math.clamp((rival.v - (gear - 1) * 11) / 13 + 0.12, 0, 1), gear = gear, lights = true, left = false, right = false, horn = car.honk > 0, nitro = rival.a > 2 and rival.v > 30,
		sliding = false, out = false, parked = false, springs = springs, doors = { 0, 0, 0, 0 }, score = 0, metres = 0,
	})
	friend:update(dt, car.clock, world, me, true)
end

local function begin(self: any, world: any, car: any, progress: number)
	off(self)
	self.race = Rules.race(progress, self.rng:NextInteger(Rules.SHORT // 100, Rules.LONG // 100) * 100)
	self.other, self.astray, self.pieces = car, 0, {}
	car.honk = 0.4
	-- The roads it goes along, from a little before both to well past the gate.
	local piece = world:stretch(math.max(math.min(progress, car.rival.way) - 60, 0))
	for _ = 1, 45 do
		if piece then
			self.pieces[piece.id] = true
			piece = Rival.after(piece, self.leftHand)
		end
	end
	self.screen:offer(nil)
end

local function decide(self: any, isWon: boolean)
	local car = self.other
	local who = car.who
	car.done = true
	if isWon then
		self.modes:boom()
		self.runs.score:bonus(`Beat {who.name}`, POINTS)
		table.insert(self.runs.beaten, who.id)
		self.hud:say(`{who.name}: "{who.lost}"   ${Style.count(who.cash)} on the job card`, 4)
		Sounds.play("buy")
		self.cheer()
	else
		self.hud:say(`{who.name}: "{who.won}"`, 3.5)
		Sounds.play("no")
	end
	self.screen:finish(isWon)
	off(self)
end

-- Every frame on the road alone. progress: m along the road. isOff: not in this kind of run, or something else is going
-- on. isBusy: no challenge just now. isHorn: is being pressed.
function Racers.update(self: any, dt: number, world: any, view: any, me: any, progress: number, isLeft: boolean, isOff: boolean, isBusy: boolean, isHorn: boolean)
	local runs, screen = self.runs, self.screen
	self.leftHand = isLeft
	if isOff or self.score ~= runs.score then
		if #self.cars > 0 or self.race or self.score ~= runs.score then
			self:quit()
		end
		self.score = runs.score
		if isOff then
			return
		end
	end
	local isDriving = runs.state == "Driving"
	if isDriving and view.isReady and not self.race and #self.cars < MOST then
		self.waits -= if me.v > 10 then dt else 0
		if self.waits <= 0 then
			self.waits = if come(self, world, me, progress) then EVERY * self.rng:NextNumber(0.8, 1.5) else 4
		end
	end
	local race = self.race
	local nearest: any, least = nil, NEAR
	for i = #self.cars, 1, -1 do
		local car = self.cars[i]
		local rival = car.rival
		local ahead = progress - rival.way
		local away = math.sqrt((rival.x - me.x) ^ 2 + (rival.z - me.z) ^ 2)
		local isRacing = race ~= nil and self.other == car
		local top = car.who.pace / 3.6
		car.age += dt
		if (away > LEFT or car.done and away > 330) and not isRacing or not isDriving and away > 200 then
			drop(self, car)
			continue
		end
		if isRacing and race.count <= 0 then
			rival.pace = top
		elseif car.done or car.age > BORED then
			rival.pace = top * 1.1 -- off to somewhere else
		else
			-- Plays along: catches up, or lets itself be caught, and then stays beside or just ahead.
			-- Whoever has spun round is going backwards, so never less than nothing.
			local theirs = math.max(me.v, 0)
			rival.pace = math.clamp(theirs + math.clamp((ahead + 6) * 0.15, -0.38 * theirs, 11), 15, math.max(top * 1.1, if ahead > 15 then theirs + 7 else 0))
		end
		local cars = table.clone(view.traffic.cars)
		table.insert(cars, me)
		for _, other in self.cars do
			if other ~= car and other.friend:isHere() then
				table.insert(cars, other.friend.body)
			end
		end
		rival:step(dt, if isRacing then ahead else 0, cars)
		show(car, dt, world, me)
		if not car.done and away < least then
			nearest, least = car, away
		end
	end
	local isPressed = isHorn and not self.wasHorn or self.isWanted
	self.wasHorn, self.isWanted = isHorn, false
	if race then
		if not isDriving then
			off(self)
			screen:hide()
			return
		end
		local theirs = self.other.rival.way
		-- Somebody who turns off somewhere is out of it.
		self.astray = if self.pieces[world.current.piece.id] then 0 else self.astray + dt
		if self.astray > ASTRAY then
			self.hud:say("You left the route. The race is off", 3)
			self.other.done = true
			off(self)
			screen:hide()
			return
		end
		local result = race:step(dt, progress, theirs)
		if result then
			decide(self, result == "Won")
		else
			self.modes:stand(world, race.goal)
			screen:race(race, progress, theirs, runs.board.isMph)
		end
		return
	end
	-- A little further away before the card goes, so that it does not flicker.
	local near = self.near
	if near and not near.done and table.find(self.cars, near) and math.sqrt((near.rival.x - me.x) ^ 2 + (near.rival.z - me.z) ^ 2) < NEAR * 1.7 then
		nearest = near
	end
	if not isDriving or isBusy or me.v < 8 then
		nearest = nil
	end
	self.near = nearest
	screen:offer(if nearest then nearest.who else nil, if isPhone then nil else Controls.shown("horn"))
	if nearest and isPressed then
		begin(self, world, nearest, progress)
	end
end

-- For the traffic to see.
function Racers.bodies(self: any, into: { any })
	for _, car in self.cars do
		if car.friend:isHere() then
			table.insert(into, car.friend.body)
		end
	end
end

-- Before every step of the physics.
function Racers.push(self: any, world: any, gravity: number)
	for _, car in self.cars do
		car.friend:push(car.clock, world, gravity)
	end
end

function Racers.shift(self: any, move: Vector3)
	for _, car in self.cars do
		car.friend:shift(move)
	end
end

return Racers

--!strict
-- What goes on around the driving, in one place so that Main does not have to know all of it: the weather, the picture
-- quality, the photo mode, the first drive, the rumble, and good news from the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Weather = require(Shared.Day.Weather)
local Goal = require(Shared.Scoring.Goal)
local Offers = require(Shared.Garage.Offers)
local Jobs = require(Shared.Story.Jobs)
local Rules = require(Shared.Scoring.Modes)
local Owner = require(Shared.Scoring.Owner)
local Backdrop = require("./Backdrop")
local Bugs = require("./Bugs")
local Coach = require("./Coach")
local Burst = require("./Burst")
local Chaos = require("./Chaos")
local Events = require("./Events")
local FirstDrive = require("./FirstDrive")
local Fx = require("./Fx")
local Meeting = require("./Meeting")
local Modes = require("./Modes")
local News = require("./News")
local Night = require("./Night")
local Photo = require("./Photo")
local Pops = require("./Pops")
local Quality = require("./Quality")
local Racers = require("./Racers")
local Rain = require("./Rain")
local Replay = require("./Replay")
local Rumble = require("./Rumble")
local Sky = require("./Sky")
local Sounds = require("./Sounds")
local Smash = require("./Smash")
local Style = require("./Style")
local Swipe = require("./Swipe")
local Tunnel = require("./Tunnel")

local Extras = {}
Extras.__index = Extras
Extras.photo = Photo

-- parts: stock, hud, runs, chassis, effects, onCash (the balance has changed), facts (for a bug report), isNew (has never driven), onLearned (the first drive is over).
function Extras.new(parts: any)
	local event = ReplicatedStorage:WaitForChild("Rewards") :: RemoteEvent
	local self: any = setmetatable({
		stock = parts.stock, hud = parts.hud, runs = parts.runs, onLearned = parts.onLearned,
		modes = Modes.new({ hud = parts.hud, runs = parts.runs }), replay = Replay.new({ chassis = parts.chassis, effects = parts.effects }),
		bugs = Bugs.new(parts.facts or function() return {} end), isUp = false, -- a first picture has been drawn
		lesson = nil :: any, coach = Coach.new(), wasRaining = false, wasNight = nil :: boolean?,
	}, Extras)
	self.night = Night.new({ hud = parts.hud, runs = parts.runs, modes = self.modes, stock = parts.stock, onCash = function()
		parts.onCash()
		self:want()
	end, again = parts.onJob, phone = parts.onPhone, garage = parts.onGarage })
	self.fx, self.effects = Fx.new(), parts.effects
	self.night.fx = self.fx
	self.modes.onGate = function(place: CFrame, half: number)
		self.fx:cheer(place, half)
	end
	self.modes.onCheer = function()
		self:cheer()
	end
	self.smash = Smash.new({ effects = parts.effects, chassis = parts.chassis, onHit = parts.onSmash, onSmash = function(thing: any, at: Vector3)
		self.modes:smashed(thing.name)
		local points = parts.runs:smash(thing.worth or 20)
		if points > 0 then
			Pops.show(at, `+{math.floor(points + 0.5)}`, if points >= 400 then Style.tape else nil, math.clamp(24 + points / 30, 26, 46))
		end
	end })
	self.events = Events.new({ hud = parts.hud, runs = parts.runs, effects = parts.effects, onSoft = parts.onSoft, onJolt = parts.onJolt })
	self.racers = Racers.new({ hud = parts.hud, runs = parts.runs, modes = self.modes, cheer = function()
		self:cheer()
	end })
	self.chaos = Chaos.new({ effects = parts.effects, smash = self.smash, onSay = function(text: string)
		parts.hud:say(text, 2.5)
	end })
	event.OnClientEvent:Connect(function(told: any)
		parts.stock.cash = told.cash
		parts.onCash()
		self:want()
		for _, item in told.news do
			if item.kind == "owner" then
				task.spawn(self.meet, self, item.cash)
			else
				News.show(item)
			end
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

-- Somebody has met the owner. The big moment waits until nobody has to look at the road. Yields.
function Extras.meet(self: any, cash: number)
	if self.runs.state == "Driving" then
		News.show({ kind = "owner", name = `{Owner.name}, who built this`, cash = 0 })
	end
	local quiet = 0
	while quiet < 0.8 do
		local runs = self.runs
		local isFree = self.isUp and runs.state ~= "Driving" and not runs.isOffering and (runs.state ~= "Over" or runs.isReported) and not self.replay.isOn and not self.lesson
			and not Photo.isOn and not Swipe.isBusy and not self.bugs.isOpen
		quiet = if isFree then quiet + task.wait() else 0
		if not isFree then
			task.wait(0.2)
		end
	end
	Meeting.play(cash)
end

-- Another kind of run, or none. A job of Night Shift is given to self.night after that.
function Extras.set(self: any, kind: string)
	self.racers:quit()
	self.night:quit()
	self.modes:set(kind)
end
function Extras.quit(self: any)
	self.racers:quit()
	self.night:quit()
	self.modes:quit()
end

-- The job of Night Shift that is being driven, if any: it has its own light and traffic.
function Extras.job(self: any): Jobs.Job?
	return self.night.job
end

-- The driving lesson, from the start.
function Extras.learn(self: any)
	if self.lesson then
		self.lesson:stop()
	end
	self:set("Endless")
	self.lesson = FirstDrive.new(self.tell, { hud = self.hud, coach = self.coach, fx = self.fx })
end

-- The first drive is by day and in the dry, whatever else is set. time, weather: as they would be.
function Extras.outside(self: any, time: number, weather: number): number
	local job = self:job()
	if job then
		Rain.set(Weather.DRY)
		return job.time
	end
	Rain.set(if self.lesson then Weather.DRY else weather)
	return if self.lesson then 0 else time
end

function Extras.settings(self: any, set: any)
	self.replay.isWanted = set.replay == 1
	Quality.set(set.quality)
	Rumble.amount = set.rumble
	self.fx.amount = set.rush
end

-- The helpers of the driver, as they are set. On a course they only get in the way: they end every slide. Only the one
-- that steers against a spin stays.
function Extras.assists(self: any, set: any): any
	if Rules.isCourse(self.modes.kind) then
		return { steering = 0, traction = 0, drift = 0, brakes = 0, counter = set.counter }
	end
	return { steering = set.steering, traction = set.traction, drift = set.drift, brakes = set.brakes, counter = set.counter }
end

-- What is being saved for, on the board of the run. Call it whenever cash or cars have changed.
function Extras.want(self: any)
	local stock = self.stock
	local goal = Goal.next(stock.garages, stock.garage)
	self.runs.board.wants = if goal then { name = goal.name, price = goal.price, cash = stock.cash, more = Offers.pay(stock.garage.passes) } else nil
end

-- The cars that are driven by nobody but are no traffic either, every frame on the road alone. into: the others, as traffic
-- sees them.
function Extras.company(self: any, dt: number, now: any, progress: number, isLeft: boolean, isHorn: boolean, into: { any })
	local isOpen = (self.modes.kind == "Endless" or self.modes.kind == "Highway") and not self.lesson and not self:job()
	self.racers:update(dt, now.world, now.traffic, now.me, progress, isLeft, not isOpen, self.events.on ~= nil, isHorn)
	self.racers:bodies(into)
	local rival = self.night:body()
	if rival then
		table.insert(into, rival)
	end
end
function Extras.push(self: any, world: any, gravity: number)
	self.night:push(world, gravity)
	if world then
		self.racers:push(world, gravity)
	end
end

-- What is left of the grip, and what the weather pays.
Extras.grip = Rain.grip
Extras.pay = Rain.pay
function Extras.isRaining(): boolean
	return Rain.rain > 0.2
end

-- Past somebody, by a hand's breadth.
function Extras.near(self: any, gap: number, car: any)
	local me = self.me
	if me and car then
		local aside = (car.x - me.x) * math.cos(me.h) - (car.z - me.z) * math.sin(me.h)
		self.fx:slivers(if aside > 0 then 1 else -1, if gap < 0.45 then 9 else 5, if gap < 0.45 then Style.tape else nil)
	end
end
function Extras.split(self: any)
	self.fx:slivers(-1, 8, Style.tape)
	self.fx:slivers(1, 8, Style.tape)
	self.fx:hoopla(Style.tape, 0.5)
end
-- Out of somebody's slipstream.
function Extras.sling(self: any, charge: number)
	self.fx:slivers(0, math.floor(6 + 12 * charge), nil)
	self.fx:hoopla(Color3.fromRGB(214, 232, 255), charge)
end
-- Something was won.
function Extras.cheer(self: any)
	self.fx:confetti(self.fx.at + Vector3.new(0, 6, 0), self.fx.velocity * 0.9, 50, 42)
	Burst.play(0.5, 0.3, 40)
end

function Extras.hit(strength: number)
	Rumble.hit(strength)
end

-- now: world, traffic, visuals, vehicle, chassis, isInside, score, isLocked. Every frame on the road.
function Extras.update(self: any, dt: number, now: any)
	self.isUp = true
	Quality.update(dt)
	local vehicle, visuals, chassis = now.vehicle, now.visuals, now.chassis
	if now.world then
		Rain.update(dt, now.world, chassis.Position, chassis.AssemblyLinearVelocity, if now.traffic then now.traffic.traffic.cars else {}, Tunnel.isUnder, now.isInside)
	end
	if now.world then
		-- Somebody who only watches runs nothing over.
		if now.me and not now.isWatching then
			local others = if now.traffic then now.traffic.traffic.cars else {}
			self.smash:update(dt, now.world, now.me, others)
			self.chaos:update(dt, now.world, now.me, others)
			-- In a room everybody would have to see the same truck, so there are none there.
			self.events:update(dt, now.traffic, now.me, chassis, now.isOut or self.lesson ~= nil or self:job() ~= nil or self.modes.kind == "Chase" or self.modes.kind == "Clock" or now.world.plan ~= nil or self.racers:isRacing())
		end
		self.me = now.me
		if not now.isWatching then
			local isCoast = now.world:scene() == "Coast"
			self.fx:update(dt, {
				chassis = chassis, visuals = visuals, vehicle = vehicle, isInside = now.isInside, profile = if isCoast then "Coast" else now.world:profile(), isUnder = Tunnel.isUnder, isRaining = Rain.rain > 0.2, isNight = Sky.time == Sky.NIGHT,
				combo = if now.score then now.score.combo or 1 else 1, isLocked = now.isLocked, effects = self.effects,
			})
		end
		Pops.update(dt, chassis.AssemblyLinearVelocity * 0.72)
		Backdrop.update(dt, chassis.Position, chassis.AssemblyLinearVelocity, now.world.originX, now.world.originZ, Tunnel.isUnder, self.modes.kind == "Chase" and self.modes.chase ~= nil and self.modes.chase.heat >= 2)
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
		if now.isLocked or self:job() or now.world and now.world.plan then
			self.lesson:hide()
		else
			self.lesson:unhide()
			self.lesson:update(dt, math.abs(vehicle.speedForward), now.score, vehicle.wake, if now.world and now.me and now.draft then now else nil)
		end
	elseif now.draft and now.me and now.world and now.traffic then
		self:help(dt, now)
	end
end

local ENOUGH = 3 -- slingshots after which somebody knows how it is done

-- The way in and out of a slipstream, drawn on the road until somebody has done it a few times. Not for whoever has the
-- hints switched off.
function Extras.help(self: any, dt: number, now: any)
	local draft = now.draft
	local done = Players.LocalPlayer:GetAttribute("slings")
	local isNew = (if type(done) == "number" then done else 0) + (if now.score then now.score.slings or 0 else 0) < ENOUGH
	local show = nil
	if isNew and self.stock.settings.hints == 1 and not now.isLocked and not now.isWatching and draft.lead and draft.charge > 0.06 then
		show = Coach.slip(draft, now.me, now.traffic.traffic, draft.lead)
	else
		draft.side = 0
	end
	self.coach:update(dt, show, now.me, now.world)
end

-- The world has moved, studs.
function Extras.shift(self: any, move: Vector3)
	self.replay:shift(move)
	Backdrop.shift(move)
	Pops.shift(move)
	self.events:shift(move)
	self.night:shiftWorld(move)
	self.racers:shift(move)
	self.fx:shift(move)
end

-- Every frame in the garage.
function Extras.idle(self: any)
	self.isUp = true
	Rain.stop()
	Backdrop.hide()
	Pops.clear()
	self.fx:clear()
	self.events:hide()
	self.racers:quit()
	self.coach:hide()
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
		Sounds.setVolumes(set.sound, set.engine, set.music)
	end)
end

return Extras

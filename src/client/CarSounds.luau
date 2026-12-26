--!strict
-- What the player's own car sounds like, and the air and the places it goes through.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Mix = require(ReplicatedStorage:WaitForChild("Shared").Sounds.Mix)
local Sounds = require("./Sounds")

local CarSounds = {}
CarSounds.__index = CarSounds

local POP_RPM = 4300 -- above this a closed throttle crackles
local THUMP = 1.1 -- m/s of a strut that is heard

function CarSounds.new(vehicle: any, panels: any)
	local engine = {}
	for _, bands in { Mix.on, Mix.off } do
		for _, band in bands do
			engine[band.name] = Sounds.loop(band.name, "Engine")
		end
	end
	local loops = {}
	for _, name in { "screech", "scrub", "dirt", "road", "wind", "scrape", "city", "country", "night", "workshop" } do
		loops[name] = Sounds.loop(name, "World")
	end
	loops.nitrous = Sounds.loop("nitrous", "Engine")
	loops.spool = Sounds.loop("spool", "Engine")
	loops.whine = Sounds.loop("whine", "Engine")
	loops.horn = Sounds.loop("horn1", "World")
	loops.wake = Sounds.loop("wind", "World")
	return setmetatable({
		vehicle = vehicle,
		panels = panels,
		latched = {} :: { [string]: boolean },
		engine = engine,
		loops = loops,
		mix = {},
		levels = {} :: { [string]: number },
		rpm = 1000,
		load = 0,
		gear = 1,
		dip = 0, -- the breath between two gears
		time = 0,
		pops = 0, -- still to come
		crackle = 0, -- more of them with a louder pipe
		boost = 0,
		popIn = 0,
		struts = {} :: { [any]: number },
		thumpIn = 0,
		scraping = 0,
		isHorn = false,
		isDead = false,
		onPop = function() end, -- a flame goes with every bang
	}, CarSounds)
end

-- Moves a level towards what it should be, fast up and slower down.
local function follow(self: any, name: string, wanted: number, dt: number, down: number?): number
	local now = self.levels[name] or 0
	now += (wanted - now) * (1 - math.exp(-(if wanted > now then 22 else down or 9) * dt))
	self.levels[name] = now
	return now
end

function CarSounds.scrape(self: any, strength: number)
	self.scraping = math.max(self.scraping, strength)
end

-- strength: 0 to 1. where: something at the spot.
function CarSounds.crash(_: any, strength: number, where: Instance?)
	local size = if strength < 0.14 then 1 elseif strength < 0.38 then 2 elseif strength < 0.72 then 3 else 4
	Sounds.play(`crash{size}`, "World", 0.35 + strength * 0.9, 0.92 + math.random() * 0.16, where, 40)
	if strength > 0.42 then
		Sounds.play("glass", "World", strength * 0.7, 0.9 + math.random() * 0.2, where, 30)
	end
end

function CarSounds.start(self: any)
	self.isDead = false
	Sounds.play("start", "Engine", 0.7)
end

function CarSounds.die(self: any)
	if not self.isDead then
		self.isDead = true
		Sounds.play("die", "Engine", 0.7)
	end
end

local function updateEngine(self: any, dt: number)
	local vehicle = self.vehicle
	local drive = vehicle.drive
	local throttle = if self.isDead then 0 else math.clamp(vehicle.input.throttle, 0, 1)
	local before = self.rpm
	-- The needle may jump, a flywheel may not.
	self.rpm += (drive.rpm - self.rpm) * (1 - math.exp(-(if drive.rpm > self.rpm then 15 else 11) * dt))
	self.load += (throttle - self.load) * (1 - math.exp(-14 * dt))
	self.dip = math.max(0, self.dip - dt)

	if drive.gear ~= self.gear then
		if math.abs(vehicle.speedForward) > 3 then
			Sounds.play("shift", "Engine", 0.35, 0.95 + math.random() * 0.1)
			if drive.gear > self.gear then
				self.dip = 0.16
				if throttle > 0.8 and before > 5200 then
					self.pops, self.popIn = 1, 0.03
				end
			end
		end
		self.gear = drive.gear
	end
	-- Lifting off at high speed: what was not burnt in the engine burns in the pipe.
	local wasOpen = self.wasOpen
	self.wasOpen = throttle > 0.6
	if wasOpen and throttle < 0.2 and self.rpm > POP_RPM and self.pops == 0 then
		self.pops, self.popIn = math.random(1, 4) + self.crackle, 0.06
	end
	if self.pops > 0 then
		self.popIn -= dt
		if self.popIn <= 0 then
			self.pops -= 1
			self.popIn = 0.05 + math.random() * 0.16
			Sounds.play(`pop{math.random(3)}`, "Engine", 0.30 + math.random() * 0.35, 0.9 + math.random() * 0.25)
			self.onPop()
		end
	end

	local load, rpm = self.load, self.rpm
	if self.vehicle.settings.engine.maxRpm < 3500 then
		rpm *= 1.5 -- a lorry's six turn slowly, but they are heard as often
	end
	if self.dip > 0 then
		load *= 0.25
	end
	local gain = if self.isDead then 0 else 1
	if drive.isAtLimiter and throttle > 0.5 then
		-- The limiter cuts the spark many times a second.
		local isCut = self.time * 17 % 1 < 0.45
		load *= if isCut then 0.25 else 1
		rpm *= if isCut then 0.985 else 1
	end
	-- Quiet when it idles, loud when it works.
	local loud = 0.42 + 0.58 * math.clamp((rpm - 900) / 4600, 0, 1)
	local on, off = math.sin(load * math.pi / 2), math.cos(load * math.pi / 2)
	local mix = self.mix
	Mix.engine(Mix.on, rpm, Sounds.has, mix, on * loud * 0.95 * gain)
	Mix.engine(Mix.off, rpm, Sounds.has, mix, off * loud * 0.80 * gain)
	-- Either kind alone will do if the other is missing.
	if not Sounds.has("off1") then
		Mix.engine(Mix.on, rpm, Sounds.has, mix, (0.35 + 0.65 * on) * loud * gain)
	end
	for name, loop in self.engine do
		loop:set(mix[name].volume, mix[name].speed)
	end
	self.loops.nitrous:set(follow(self, "nitrous", math.max(vehicle.nitro * 0.8, vehicle.sling * 0.4), dt), 1 + 0.25 * vehicle.sling * (1 - vehicle.nitro))
end

-- What blows into the engine: a turbo whistles up and lets go, a supercharger whines with the revs.
local function updateCharger(self: any, dt: number)
	local drive, loops = self.vehicle.drive, self.loops
	local charger = drive.charger
	local was = self.boost
	self.boost = if charger and not self.isDead then drive.boost else 0
	local isTurbo = charger ~= nil and charger.kind == "turbo"
	-- The valve opens when the foot comes off with the pipe full. Between gears it only flutters.
	self.full = math.max((self.full or 0) - dt * 3, was)
	if isTurbo and self.boost < was and self.full > 0.45 and self.boost < self.full - 0.2 then
		local isShift = drive.cut > 0
		Sounds.play(if isShift then "flutter" else "blowoff", "Engine", (0.25 + 0.4 * charger.gain) * self.full * (if isShift then 0.7 else 1), (if charger.gain > 0.3 then 0.88 else 1.08) + math.random() * 0.06)
		self.full = 0
	end
	local turning = if isTurbo then self.boost else 0
	loops.spool:set(follow(self, "spool", turning ^ 1.5 * 0.30, dt, 14), 0.62 + 0.55 * turning + 0.10 * self.rpm / 7000)
	local whine = if charger and charger.kind == "blower" and not self.isDead then 0.07 + 0.30 * self.load else 0
	loops.whine:set(follow(self, "whine", whine * math.clamp(self.rpm / 5000, 0.15, 1), dt, 10), 0.35 + 0.95 * self.rpm / 7000)
end

local function updateTires(self: any, dt: number)
	local vehicle, loops = self.vehicle, self.loops
	local speed = math.abs(vehicle.speedForward)
	local slide, grip, soft, down = 0, 0, 0, 0
	self.thumpIn -= dt
	for _, wheel in vehicle.wheels do
		if wheel.isGrounded then
			down += 1
			if wheel.surfaceRolling > 0.005 then
				soft += 1
			else
				slide = math.max(slide, wheel:slide())
				grip = math.max(grip, math.clamp((wheel.slip - 0.75) / 0.7, 0, 1))
			end
		end
		-- Kerbs and holes come up through the struts.
		local strut = self.struts[wheel] or wheel.springLength
		local press = (strut - wheel.springLength) / math.max(dt, 1e-3)
		if press > THUMP and self.thumpIn <= 0 and wheel.isGrounded then
			self.thumpIn = 0.09
			Sounds.play("bump", "World", math.clamp((press - THUMP) * 0.22, 0.06, 0.6), 0.9 + math.random() * 0.25)
		end
		self.struts[wheel] = wheel.springLength
	end
	local rolling = math.clamp(speed / 45, 0, 1)
	local moving = math.clamp(math.max(speed, slide * 12) / 8, 0, 1)
	loops.screech:set(follow(self, "screech", slide * 0.62 * moving, dt, 12), 0.84 + 0.16 * slide + 0.14 * rolling)
	loops.scrub:set(follow(self, "scrub", math.max(grip * 0.35, slide * 0.25) * moving, dt), 0.8 + 0.5 * rolling)
	loops.dirt:set(follow(self, "dirt", soft / 4 * math.clamp(speed / 16, 0, 1) * 0.8, dt), 0.75 + 0.6 * rolling)
	loops.road:set(follow(self, "road", (down - soft) / 4 * rolling ^ 1.2 * 0.42, dt), 0.7 + 0.7 * rolling)
	local air = math.clamp(speed / 62, 0, 1)
	loops.wind:set(follow(self, "wind", air * air * 0.75 * (1 - 0.55 * vehicle.wake), dt), 0.8 + 0.6 * air)
	-- Behind another car the wind goes quiet, and what is left of it is low and beats on the roof.
	local beat = 0.75 + 0.25 * math.sin(self.time * 31) * math.sin(self.time * 7.3)
	loops.wake:set(follow(self, "wake", vehicle.wake * 0.6 * beat, dt, 5), 0.5 + 0.2 * air)
	loops.scrape:set(follow(self, "scrape", self.scraping, dt, 14), 0.85 + 0.35 * rolling)
	self.scraping = 0
end

-- Every frame on the road. profile: of the road the car is on.
function CarSounds.update(self: any, dt: number, isInside: boolean, profile: string?, isNight: boolean)
	self.time += dt
	updateEngine(self, dt)
	updateCharger(self, dt)
	updateTires(self, dt)
	local loops = self.loops
	for name, panel in self.panels.list do
		local was = self.latched[name]
		if was ~= nil and was ~= panel.isLatched then
			Sounds.play(if panel.isLatched then "latch" else "unlatch", "World", 0.6, 0.94 + math.random() * 0.12)
		end
		self.latched[name] = panel.isLatched
	end
	loops.horn:set(if self.isHorn then 0.7 else 0, 1)
	local calm = 1 - 0.65 * math.clamp(math.abs(self.vehicle.speedForward) / 30, 0, 1)
	local isCity = profile == "City"
	loops.city:set(follow(self, "city", if isCity then 0.5 * calm else 0, dt, 1.2), if isNight then 0.92 else 1)
	loops.country:set(follow(self, "country", if isCity or isNight then 0 else 0.45 * calm, dt, 1.2), 1)
	loops.night:set(follow(self, "night", if isNight and not isCity then 0.5 * calm elseif isNight then 0.12 * calm else 0, dt, 1.2), 1)
	loops.workshop:set(follow(self, "workshop", 0, dt, 6), 1)
	Sounds.muffle(if isInside then 0.75 else 0)
end

-- Every frame in the garage: the car is off.
function CarSounds.idle(self: any, dt: number)
	for _, loop in self.engine do
		loop:set(0)
	end
	for name, loop in self.loops do
		if name ~= "workshop" then
			self.levels[name] = 0
			loop:set(0)
		end
	end
	self.rpm, self.load, self.pops, self.isHorn = 1000, 0, 0, false
	self.loops.workshop:set(follow(self, "workshop", 0.55, dt), 1)
	Sounds.muffle(0)
end

return CarSounds

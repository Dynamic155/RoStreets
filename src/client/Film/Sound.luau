--!strict
-- What the opening film sounds like. As everything in it, it follows from the time alone: how fast the engine turns, when
-- the door rattles, who goes by. Nothing plays that is not in the picture.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cast = require(Shared.Film.Cast)
local Timeline = require(Shared.Film.Timeline)
local EngineVoice = require("../EngineVoice")
local Sounds = require("../Sounds")
local TrafficSounds = require("../TrafficSounds")
local Title = require("./Title")

local Sound = {}
Sound.__index = Sound

local CRANK = 0.5 -- s, when the starter turns
local SKIP = 0.34 -- s of its beginning that there is no time for: it has to catch when the picture says so
local HOME = 16.62 -- the door comes down behind the car
local CUT = 16.98 -- and the engine is switched off
local TOPS = { 15, 26, 38, 50, 66 } -- m/s in each gear

-- How far up the revs, 0 to 1, while the car stands: it idles, is blipped twice, and is held for the start.
local standing = Timeline.line({ { 1.62, 0 }, { 1.80, 0.50, "out" }, { 2.08, 0.10 }, { 2.34, 0.72, "out" }, { 2.62, 0.60 }, { Cast.LAUNCH, 0.80 } })
local caught = Timeline.line({ { Cast.TAIL + 0.1, 0 }, { 1.45, 1 } })
local outside = Timeline.line({ { Cast.DOOR, 0.06 }, { 2.75, 0.75 }, { 3.3, 1 } })
local inside = Timeline.line({ { 16.1, 0 }, { 17.2, 1 } })

-- rig: of the player's car. actors: from Actors. amount: from Config.
function Sound.new(rig: any, actors: any)
	local loops = {}
	for _, name in { "screech", "scrub", "wetroad", "road", "wind", "city", "workshop", "rain", "tunnel", "shutter", "charge" } do
		loops[name] = Sounds.loop(name, "World")
	end
	loops.beat = Sounds.loop("wind", "World")
	local self: any = setmetatable({ rig = rig, actors = actors, loops = loops, levels = {} :: { [string]: number }, hero = EngineVoice.new("Engine"), rivals = {} :: { any }, others = TrafficSounds.new(), gear = 1, dip = 0, eye = nil :: vector?, reverb = "" }, Sound)
	self.hero:take(rig.spec.id, 0.5)
	self.others.isAll = true
	for i, other in actors.rivals do
		self.rivals[i] = EngineVoice.new("World", other.chassis, 14, 420, true)
		self.rivals[i]:take(other.spec.id, 0.8)
	end
	return self
end

-- The small things that happen once.
function Sound.mark(self: any, cues: any)
	local function at(t: number, name: string, volume: number, speed: number?, kind: string?)
		cues:on(t, function()
			Sounds.play(name, kind or "World", volume, speed)
		end)
	end
	at(0.22, "dash", 0.8)
	cues:on(CRANK, function()
		self.hero:start(0.85, SKIP)
	end)
	at(Cast.LAMPS, if self.rig.spec.id == "coupe" then "servo" else "relay", 0.6)
	at(2.76, "shutend", 0.35, 1.15)
	at(Cast.LAUNCH + 0.02, "handbrake", 0.35, 1.2)
	for _, tear in { Cast.TEAR, Cast.TEAR2 } do
		at(tear, "sling", if tear == Cast.TEAR then 0.7 else 0.9, if tear == Cast.TEAR then 1.04 else 0.94)
		at(tear + 0.14, "pop2", 0.5, nil, "Engine")
	end
	-- Whoever was overtaken has something to say about it.
	cues:on(Cast.TEAR + 0.42, function()
		self.others:honk(self.actors.list[1], 0.5)
	end)
	at(11.27, "swell", 0.75)
	at(13.52, "pop1", 0.35, 1.1, "Engine")
	at(13.86, "handbrake", 0.5, 1.05)
	at(17.24, "shutend", 0.75)
	cues:on(CUT, function()
		self.hero:die()
	end)
	-- The title: each word is heard when it lands.
	at(Title.SHADE + 0.02, "gust", 0.35, 1.1, "Screens")
	at(Title.FIRST + 0.17, "word", 0.75, 1.04, "Screens")
	at(Title.SECOND + 0.17, "word", 0.85, 0.94, "Screens")
	at(Title.LINE, "swipe", 0.6, 1.1, "Screens")
	at(Title.MENU - 0.04, "settle", 0.7, 1, "Screens")
end

local function follow(self: any, name: string, wanted: number, dt: number, quick: number?): number
	local now = self.levels[name] or 0
	now += (wanted - now) * (1 - math.exp(-(quick or 14) * dt))
	self.levels[name] = now
	return now
end

-- How far up the revs at a speed, and in which gear. A gear is only left when it has run out.
local function gearing(v: number, before: number): (number, number)
	local gear = before
	while gear < #TOPS and v > TOPS[gear] * 0.96 do
		gear += 1
	end
	while gear > 1 and v < TOPS[gear - 1] * 0.62 do
		gear -= 1
	end
	return math.clamp(v / TOPS[gear], 0.12, 1), gear
end

-- t: of the film. dt: s. u and rate: the time of the cars, and how fast it runs. eye, look: of the camera.
function Sound.update(self: any, t: number, dt: number, u: number, rate: number, eye: vector, look: vector)
	local loops, actors = self.loops, self.actors
	local hero = actors.now
	local track, cast = actors.cast.track, actors.cast
	local slow = 0.42 + 0.58 * rate -- everything sinks when time does
	local isUnder = hero.s > track.into + 3 and hero.s < track.out - 1
	local isHome = t > 16.25

	-- The place answers.
	local reverb = if isUnder then "StoneCorridor" elseif t < 3.2 or isHome then "Room" else "NoReverb"
	if reverb ~= self.reverb then
		self.reverb = reverb
		SoundService.AmbientReverb = (Enum.ReverbType :: any)[reverb]
	end
	Sounds.muffle((1 - rate) * 1.1)

	-- Where the ear is, and how fast it goes.
	local last = self.eye or eye
	local moving = if dt > 0 then (eye - last) / dt else vector.zero
	self.eye = eye
	if vector.magnitude(moving) > 90 then
		moving = vector.zero
	end
	local away = math.sqrt((hero.x - eye.x) ^ 2 + (hero.z - eye.z) ^ 2)

	-- The car itself.
	local engine = self.rig.vehicle.settings.engine
	local idle, top = engine.idleRpm, engine.maxRpm
	local share, load = 0, 0
	if u < Cast.LAUNCH + 0.05 then
		share = standing(t)
		load = if share > 0.15 then 0.8 else 0.1
	else
		local gear
		share, gear = gearing(hero.v, self.gear)
		if gear ~= self.gear then
			if t < CUT then
				Sounds.play("shift", "Engine", 0.3, 0.95)
			end
			if gear > self.gear then
				self.dip = 0.13
			end
			self.gear = gear
		end
		load = if hero.a > 0.6 or hero.power > 0.1 then 1 else 0.12
		-- Wheels that spin let it run up.
		share = math.max(share, hero.power * (0.80 + 0.10 * math.sin(u * 23)))
	end
	self.dip = math.max(self.dip - dt, 0)
	if self.dip > 0 then
		load *= 0.2
	end
	self.share = (self.share or 0) + (share - (self.share or 0)) * (1 - math.exp(-16 * dt))
	self.load = (self.load or 0) + (load - (self.load or 0)) * (1 - math.exp(-18 * dt))
	local gain = if t > CUT then 0 else caught(t) * (0.45 + 0.55 * math.clamp(self.share * 1.3, 0, 1)) / (1 + (away / 26) ^ 1.6) * 1.05
	self.hero:set((idle + (top - idle) * self.share) * slow, self.load, gain)

	-- Tires, water and air.
	local fast = math.clamp(hero.v / 60, 0, 1)
	local near = 1 / (1 + (away / 22) ^ 1.5)
	local slides = math.max(hero.power * (if u < 5 then 0.75 else 1), math.clamp(math.abs(hero.slip) * 1.5, 0, 1))
	local bites = if hero.a < -9 and hero.v > 4 then math.clamp(-hero.a / 30, 0, 1) else 0
	loops.screech:set(follow(self, "screech", math.max(slides * 0.55, bites * 0.25) * near, dt), (0.84 + 0.16 * slides) * slow)
	loops.scrub:set(follow(self, "scrub", math.max(slides * 0.3, bites * 0.4) * near, dt), 0.9 * slow)
	local dry = if isUnder or t < 3 or isHome then 1 else 0
	loops.wetroad:set(follow(self, "wetroad", fast * 0.42 * (1 - dry) * near, dt, 6), (0.75 + 0.5 * fast) * slow)
	loops.road:set(follow(self, "road", fast * (0.25 + 0.4 * dry) * near, dt, 6), (0.75 + 0.6 * fast) * slow)
	-- In the wake of another one the wind dies down, and beats on the roof instead.
	local _, close, torn = cast:wake(u)
	local wake = close * (1 - torn)
	loops.wind:set(follow(self, "wind", fast * fast * 0.62 * (1 - 0.7 * wake), dt, 8), (0.8 + 0.5 * fast) * slow)
	loops.beat:set(follow(self, "beat", wake * 0.5 * (0.75 + 0.25 * math.sin(t * 31) * math.sin(t * 7.3)), dt), 0.55)
	loops.charge:set(follow(self, "charge", wake * 0.24, dt, 7), 0.7 + 0.8 * wake)

	-- The places: through the gap of a door first, and at the end shut out again.
	local out = outside(t) * (1 - inside(t))
	loops.city:set(follow(self, "city", if isUnder then 0.05 else 0.6 * out, dt, 7), 0.95)
	loops.rain:set(follow(self, "rain", if isUnder then 0 else 0.34 * math.max(out, 0.12), dt, 8), 0.95 + 0.1 * out)
	loops.tunnel:set(follow(self, "tunnel", if isUnder then 0.75 else 0, dt, 9), 1.15)
	loops.workshop:set(follow(self, "workshop", if t < 3 then 0.5 * (1 - out) else inside(t) * 0.55, dt, 6), 1)
	local rattles = if t > Cast.DOOR and t < 2.74 then 0.5 elseif t > HOME and t < 17.22 then 0.6 else 0
	loops.shutter:set(follow(self, "shutter", rattles, dt, 22), if t > 10 then 1.3 else 1)

	-- The two others.
	for i, voice in self.rivals do
		local state = actors.others[i]
		if state and state.isShown then
			local dx, dz = state.x - eye.x, state.z - eye.z
			local far = math.max(math.sqrt(dx * dx + dz * dz), 1)
			local vx, vz = math.sin(state.way) * state.v, math.cos(state.way) * state.v
			local closing = ((moving.x - vx) * dx + (moving.z - vz) * dz) / far
			local at = gearing(state.v * (0.92 + 0.13 * i), 1)
			voice:set(1100 + 6000 * at, if state.a > -2 then 1 else 0.1, 0.8, 343 / (343 - math.clamp(closing * 1.4, -160, 160)) * slow)
		else
			voice:quiet()
		end
	end
	-- And everybody else.
	if t < 16.6 then
		local h = math.atan2(look.x - eye.x, look.z - eye.z)
		self.others:update(dt, { cars = actors.list }, { x = eye.x, z = eye.z, vx = moving.x, vz = moving.z, h = h }, { originX = 0, originZ = 0 })
	else
		self.others:quiet()
	end
end

function Sound.destroy(self: any)
	for _, loop in self.loops do
		loop.sound:Destroy()
	end
	for _, voice in self.rivals do
		voice:destroy()
	end
	self.others:destroy()
	local hero = self.hero
	hero:quiet()
	-- Its last breath may still be heard.
	task.delay(2, hero.destroy, hero)
	Sounds.muffle(0)
end

return Sound

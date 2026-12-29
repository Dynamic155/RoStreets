--!strict
-- Gives the nearest cars in traffic an engine, tires and a horn. There are only a few voices; they go to whoever is close.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Engines = require(Shared.Sounds.Engines)
local Mix = require(Shared.Sounds.Mix)
local Sounds = require("./Sounds")

local TrafficSounds = {}
TrafficSounds.__index = TrafficSounds

local M = 0.28
local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local VOICES = if isPhone then 3 else 7
local REACH = 95 -- m
local BESIDE = 7.5 -- m to the side at which somebody who goes by is felt
local CLOSE = 2.9 -- m, nearer than that the score has a sound of its own
local RUSH = 16 -- m/s of difference from which they are

local function where(folder: Instance): Part
	local part = Instance.new("Part")
	part.Name = "Voice"
	part.Size = Vector3.one
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Parent = folder
	return part
end

function TrafficSounds.new()
	local folder = Instance.new("Folder")
	folder.Name = "TrafficSounds"
	folder.Parent = workspace
	local voices = {}
	for i = 1, VOICES do
		local part = where(folder)
		voices[i] = {
			part = part, car = nil, level = 0, hornFor = 0, ahead = nil :: number?, own = nil :: Engines.Common?, loops = {} :: { [string]: any },
			tires = Sounds.loop("tires", "World", part, 12, 330),
		}
	end
	return setmetatable({ voices = voices, pickIn = 0, hornIn = 0, passIn = 0, isAll = false }, TrafficSounds)
end

-- One of the engines or horns of a voice, made when it is first needed.
local function loopOf(voice: any, name: string): any
	local loop = voice.loops[name]
	if not loop then
		local isHorn = name:sub(1, 4) == "horn"
		local isBig = name == "truck" or name == "clatter"
		loop = Sounds.loop(name, "World", voice.part, if isHorn then 30 elseif isBig then 18 else 14, if isHorn then 750 elseif isBig then 420 else 330)
		voice.loops[name] = loop
	end
	return loop
end

-- No two of a kind are quite alike.
local function own(car: any): number
	return 0.94 + 0.12 * ((car.id or math.floor(car.kind.length * 100)) * 0.618 % 1)
end

-- Somebody has had enough. car: who, or nil for the nearest ahead.
function TrafficSounds.honk(self: any, car: any, seconds: number?)
	if self.hornIn > 0 then
		return
	end
	for _, voice in self.voices do
		if voice.car and voice.car == car then
			self.hornIn = 1.1 + math.random() * 1.5
			voice.hornFor = seconds or (0.25 + math.random() * 0.7)
			return
		end
	end
end

-- me: the player's car in the same metres. world: for where the middle is now.
function TrafficSounds.update(self: any, dt: number, traffic: any, me: any, world: any)
	self.pickIn -= dt
	self.hornIn -= dt
	self.passIn -= dt
	if self.pickIn <= 0 then
		self.pickIn = 0.2
		local near: { { car: any, away: number } } = {}
		for _, car in traffic.cars do
			local away = (car.x - me.x) ^ 2 + (car.z - me.z) ^ 2
			if away < REACH * REACH then
				table.insert(near, { car = car, away = away })
			end
		end
		table.sort(near, function(a: any, b: any)
			return a.away < b.away
		end)
		local wanted: { [any]: boolean } = {}
		for i = 1, math.min(VOICES, #near) do
			wanted[near[i].car] = true
		end
		for _, voice in self.voices do
			if voice.car and wanted[voice.car] then
				wanted[voice.car] = nil
			elseif voice.level < 0.05 then
				voice.car = nil
			else
				voice.isLeaving = true
				continue
			end
			voice.isLeaving = false
		end
		for _, voice in self.voices do
			if not voice.car then
				local car = next(wanted)
				if car then
					wanted[car] = nil
					voice.car, voice.level, voice.ahead = car, 0, nil
					voice.own = Engines.traffic[(car :: any).kind.name] or (if (car :: any).kind.isBig then Engines.traffic.Truck else Engines.traffic.Sedan)
				end
			end
		end
	end
	for _, voice in self.voices do
		local car = voice.car
		voice.level += ((if car and not voice.isLeaving then 1 else 0) - voice.level) * (1 - math.exp(-8 * dt))
		voice.hornFor = math.max(0, voice.hornFor - dt)
		if not car then
			voice.tires:set(0)
			for _, loop in voice.loops do
				loop:set(0)
			end
			continue
		end
		voice.part.CFrame = CFrame.new((car.x - world.originX) / M, car.y / M + 2, -(car.z - world.originZ) / M)
		local dx, dz = car.x - me.x, car.z - me.z
		local away = math.max(math.sqrt(dx * dx + dz * dz), 0.5)
		local vx, vz = car.vx or math.sin(car.h) * car.v, car.vz or math.cos(car.h) * car.v
		local shift = Mix.doppler(((me.vx - vx) * dx + (me.vz - vz) * dz) / away)
		local fast = math.clamp(math.abs(car.v) / 32, 0, 1)
		local work = if (car.a or 0) > 0.4 then 1 else 0.7
		local isBig = car.kind.isBig == true
		-- Gears: the engine climbs and falls back as the car speeds up.
		local gear = 0.72 + 0.62 * ((math.abs(car.v) / 9.5) % 1) * (1 - fast * 0.4) + 0.25 * fast
		local level = voice.level
		local kind, own_ = voice.own, own(car)
		local loud = (if isBig then 0.42 + 0.2 * fast else 0.32 + 0.30 * fast) * kind.loud * work * level
		local horn = if voice.hornFor > 0 then kind.horn else nil
		loopOf(voice, kind.loop)
		if horn then
			loopOf(voice, horn)
		end
		for name, loop in voice.loops do
			if name == kind.loop then
				loop:set(loud, gear * shift * kind.speed * own_)
			else
				loop:set(if name == horn then 0.75 else 0, shift * kind.hornSpeed * own_)
			end
		end
		-- The slap of air as somebody goes by.
		local ahead = dx * math.sin(me.h or 0) + dz * math.cos(me.h or 0)
		local aside = math.abs(dx * math.cos(me.h or 0) - dz * math.sin(me.h or 0))
		local rush = math.sqrt((me.vx - vx) ^ 2 + (me.vz - vz) ^ 2)
		if voice.ahead and voice.ahead > 0 and ahead <= 0 and aside < BESIDE and (self.isAll or aside > CLOSE) and rush > RUSH and self.passIn <= 0 then
			self.passIn = 0.12
			local near = 1 - aside / BESIDE * 0.6
			Sounds.play(if isBig then "flyby" else "passing", "World", math.clamp(rush / 55, 0.25, 0.9) * near * (if isBig then 0.8 else 0.55), (0.85 + math.random() * 0.2) * (0.85 + rush / 160))
		end
		voice.ahead = ahead
		voice.tires:set(level * fast * 0.85, (0.75 + 0.5 * fast) * shift)
	end
end

function TrafficSounds.quiet(self: any)
	for _, voice in self.voices do
		voice.car, voice.level, voice.hornFor = nil, 0, 0
		voice.tires:set(0)
		for _, loop in voice.loops do
			loop:set(0)
		end
	end
end

function TrafficSounds.destroy(self: any)
	for _, voice in self.voices do
		voice.part.Parent:Destroy()
		break
	end
end

return TrafficSounds

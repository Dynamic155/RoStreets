--!strict
-- Gives the nearest cars in traffic an engine, tires and a horn. There are only a few voices; they go to whoever is close.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Mix = require(ReplicatedStorage:WaitForChild("Shared").Sounds.Mix)
local Sounds = require("./Sounds")

local TrafficSounds = {}
TrafficSounds.__index = TrafficSounds

local M = 0.28
local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local VOICES = if isPhone then 3 else 7
local REACH = 95 -- m
local HORNS = { "horn1", "horn2" }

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
			part = part, car = nil, level = 0, hornFor = 0, horn = "horn1",
			car_ = Sounds.loop("car", "World", part, 14, 330), truck = Sounds.loop("truck", "World", part, 18, 420), tires = Sounds.loop("tires", "World", part, 12, 330),
			horn1 = Sounds.loop("horn1", "World", part, 30, 700), horn2 = Sounds.loop("horn2", "World", part, 30, 700), horn3 = Sounds.loop("horn3", "World", part, 36, 800),
		}
	end
	return setmetatable({ voices = voices, pickIn = 0, hornIn = 0 }, TrafficSounds)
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
			voice.horn = if car.kind.isBig then "horn3" else HORNS[math.floor(car.kind.length * 100) % 2 + 1]
			return
		end
	end
end

-- me: the player's car in the same metres. world: for where the middle is now.
function TrafficSounds.update(self: any, dt: number, traffic: any, me: any, world: any)
	self.pickIn -= dt
	self.hornIn -= dt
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
					voice.car, voice.level = car, 0
				end
			end
		end
	end
	for _, voice in self.voices do
		local car = voice.car
		voice.level += ((if car and not voice.isLeaving then 1 else 0) - voice.level) * (1 - math.exp(-8 * dt))
		voice.hornFor = math.max(0, voice.hornFor - dt)
		if not car then
			voice.car_:set(0)
			voice.truck:set(0)
			voice.tires:set(0)
			voice.horn1:set(0)
			voice.horn2:set(0)
			voice.horn3:set(0)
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
		voice.car_:set(if isBig then 0 else level * (0.32 + 0.30 * fast) * work, gear * shift)
		voice.truck:set(if isBig then level * (0.55 + 0.25 * fast) * work else 0, gear * shift)
		voice.tires:set(level * fast * 0.85, (0.75 + 0.5 * fast) * shift)
		for _, horn in { "horn1", "horn2", "horn3" } do
			voice[horn]:set(if voice.hornFor > 0 and voice.horn == horn then 0.75 else 0, shift)
		end
	end
end

function TrafficSounds.quiet(self: any)
	for _, voice in self.voices do
		voice.car, voice.level, voice.hornFor = nil, 0, 0
		for _, loop in { voice.car_, voice.truck, voice.tires, voice.horn1, voice.horn2, voice.horn3 } do
			loop:set(0)
		end
	end
end

return TrafficSounds

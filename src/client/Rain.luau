--!strict
-- The weather around the car: drops, splashes, the spray that hangs behind every wheel, now and then a flash, and what
-- all of it sounds like. When it rains is up to Shared/Day/Weather.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Weather = require(ReplicatedStorage:WaitForChild("Shared").Day.Weather)
local Quality = require("./Quality")
local Sky = require("./Sky")
local Sounds = require("./Sounds")

local Rain = {}

local M = 0.28
local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local MOST = if isPhone then 90 else 400 -- drops a second from one cloud; Roblox does not make more
local ACROSS, HIGH = 96, 34 -- studs: how wide the cloud over the camera is, and how far up
local CLOUDS = if isPhone then 1 else 3
local TRAILS = if isPhone then 0 else 7 -- cars of others that throw up spray at the same time
local THROWS = 12 -- m/s from which a wheel does

Rain.rain, Rain.wet = 0, 0 -- where the car is
Rain.outside = 0 -- how hard it rains where there is no roof
local mode = Weather.CHANGING
local clouds: { { part: Part, drops: ParticleEmitter } } = {}
local splash: { part: Part, drops: ParticleEmitter }? = nil
local trails: { { part: Part, mist: ParticleEmitter } } = {}
local loops: { [string]: Sounds.Loop } = {}
local wait, flashIn, thunderIn, flash = 0, 40, 0, 0
local glare: any = nil

local folder = Instance.new("Folder")
folder.Name = "Weather"

local function air(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Parent = folder
	return part
end

local function build()
	folder.Parent = workspace
	for i = 1, CLOUDS do
		local part = air("Cloud", Vector3.new(ACROSS, 1, ACROSS))
		local drops = Instance.new("ParticleEmitter")
		drops.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		drops.EmissionDirection = Enum.NormalId.Bottom
		drops.Rate = 0
		drops.Speed = NumberRange.new(92, 118)
		drops.Lifetime = NumberRange.new(0.34, 0.42)
		drops.SpreadAngle = Vector2.new(1.5, 1.5)
		drops.Size = NumberSequence.new(0.55 + 0.12 * i)
		drops.Squash = NumberSequence.new(3)
		drops.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.85), NumberSequenceKeypoint.new(0.25, 0.45), NumberSequenceKeypoint.new(1, 0.6) })
		drops.Color = ColorSequence.new(Color3.fromRGB(206, 216, 230))
		drops.LightInfluence = 0.8
		drops.Parent = part
		clouds[i] = { part = part, drops = drops }
	end
	if not isPhone then
		local part = air("Splash", Vector3.new(80, 0.2, 80))
		local drops = Instance.new("ParticleEmitter")
		drops.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		drops.EmissionDirection = Enum.NormalId.Top
		drops.Rate = 0
		drops.Speed = NumberRange.new(2, 5)
		drops.Lifetime = NumberRange.new(0.09, 0.16)
		drops.SpreadAngle = Vector2.new(50, 50)
		drops.Size = NumberSequence.new(0.10, 0.34)
		drops.Transparency = NumberSequence.new(0.55, 1)
		drops.Color = ColorSequence.new(Color3.fromRGB(214, 222, 232))
		drops.LightInfluence = 0.9
		drops.Parent = part
		splash = { part = part, drops = drops }
	end
	for i = 1, TRAILS do
		local part = air("Spray", Vector3.new(5, 0.4, 1))
		local mist = Instance.new("ParticleEmitter")
		mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
		mist.EmissionDirection = Enum.NormalId.Back
		mist.Rate = 0
		mist.Speed = NumberRange.new(3, 9)
		mist.Lifetime = NumberRange.new(0.35, 0.8)
		mist.SpreadAngle = Vector2.new(24, 12)
		mist.Size = NumberSequence.new(1.6, 7)
		mist.Rotation = NumberRange.new(0, 360)
		mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.2, 0.8), NumberSequenceKeypoint.new(1, 1) })
		mist.Color = ColorSequence.new(Color3.fromRGB(208, 214, 222))
		mist.LightInfluence = 1
		mist.Parent = part
		trails[i] = { part = part, mist = mist }
	end
	for _, name in { "rain", "roof", "wetroad" } do
		loops[name] = Sounds.loop(name, "World")
	end
	glare = Instance.new("ColorCorrectionEffect")
	glare.Name = "Flash"
	glare.Parent = Lighting
end

function Rain.set(newMode: number)
	mode = newMode
end

-- What is left of the grip on some ground. rolling: as from World.ground.
function Rain.grip(rolling: number): number
	return if Rain.wet > 0 then Weather.grip(Rain.wet, rolling <= 0.005) else 1
end

function Rain.pay(): number
	return Weather.pay(Rain.rain, Rain.wet)
end

local function sprays(at: Vector3, world: any, cars: { any }, strength: number)
	-- The nearest ones that are quick enough, from the last fifth of a second on.
	local near: { { car: any, away: number } } = {}
	if strength > 0.15 then
		for _, car in cars do
			if car.v and math.abs(car.v) > THROWS then
				local dx, dz = (car.x - world.originX) / M - at.X, -(car.z - world.originZ) / M - at.Z
				local away = dx * dx + dz * dz
				if away < 330 * 330 then
					table.insert(near, { car = car, away = away })
				end
			end
		end
		table.sort(near, function(a: { away: number }, b: { away: number })
			return a.away < b.away
		end)
	end
	for i, trail in trails do
		local one = near[i]
		if one then
			local car = one.car
			local back = (car.half or 2.2) - 0.3
			local x, z = car.x - world.originX - math.sin(car.h) * back, car.z - world.originZ - math.cos(car.h) * back
			trail.part.CFrame = CFrame.new(x / M, (car.y or 0) / M + 0.9, -z / M) * CFrame.Angles(0, -car.h, 0)
			trail.mist.Rate = math.clamp((math.abs(car.v) - THROWS) * 1.6, 4, 40) * strength
		elseif trail.mist.Rate > 0 then
			trail.mist.Rate = 0
		end
	end
end

-- Every frame on the road. at: the car, in studs. velocity: of it. cars: the traffic. isUnder: in a tunnel.
function Rain.update(dt: number, world: any, at: Vector3, velocity: Vector3, cars: { any }, isUnder: boolean, isInside: boolean)
	if #clouds == 0 then
		build()
	end
	local rain, wet = Weather.at(mode, workspace:GetServerTimeNow())
	Sky.weather(rain, wet)
	Rain.outside = rain
	world.wet = wet
	-- Under the mountain it neither rains nor stays wet for long.
	local falls = if isUnder then 0 else rain
	Rain.rain += (falls - Rain.rain) * (1 - math.exp(-3 * dt))
	Rain.wet += ((if isUnder then wet * 0.25 else wet) - Rain.wet) * (1 - math.exp(-1.6 * dt))
	if math.abs(Rain.rain) < 0.004 then
		Rain.rain = 0
	end
	if math.abs(Rain.wet) < 0.004 then
		Rain.wet = 0
	end

	local camera = workspace.CurrentCamera
	local share = Quality.share
	local speed = velocity.Magnitude * M
	if camera and (Rain.rain > 0 or clouds[1].drops.Rate > 0) then
		-- The drops need a moment to come down, and the car is somewhere else by then. From the driver's seat it only
		-- rains outside.
		local ahead = velocity * 0.30 * Vector3.new(1, 0, 1)
		local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
		local forward = if look.Magnitude > 0.05 then look.Unit else Vector3.new(0, 0, -1)
		local middle = camera.CFrame.Position + ahead + forward * (if isInside then ACROSS / 2 + 9 else ACROSS * 0.3)
		for i, cloud in clouds do
			cloud.part.CFrame = CFrame.new(middle + Vector3.new(0, HIGH, 0)) * CFrame.Angles(0, i * 2.1, 0.05)
			cloud.drops.Rate = if (i - 1) / #clouds < share then MOST * Rain.rain * math.min(share + 0.3, 1) else 0
		end
		if splash then
			local here = camera.CFrame.Position + ahead * 0.4 + forward * 34
			local ground = world:ground(here.X * M, -here.Z * M)
			splash.part.CFrame = CFrame.new(here.X, ground / M + 0.1, here.Z)
			splash.drops.Rate = 260 * Rain.rain * share
		end
	end
	wait -= dt
	if wait <= 0 then
		wait = 0.1
		sprays(at, world, cars, if isUnder then 0 else Rain.wet * share)
	end

	-- A flash far off, and the thunder after it.
	flash = math.max(flash - dt * 5, 0)
	if Rain.rain > 0.75 then
		flashIn -= dt
		if flashIn <= 0 then
			flashIn = 30 + math.random() * 60
			flash, thunderIn = 1, 0.8 + math.random() * 2.5
		end
	end
	glare.Brightness = 0.10 * flash
	if thunderIn > 0 then
		thunderIn -= dt
		if thunderIn <= 0 then
			Sounds.play("thunder", "World", 0.5 + math.random() * 0.3, 0.85 + math.random() * 0.3)
		end
	end

	loops.rain:set(Rain.rain * (if isInside then 0.25 else 0.5), 0.95 + 0.1 * Rain.rain)
	loops.roof:set(if isInside then Rain.rain * 0.45 else 0, 1)
	loops.wetroad:set(Rain.wet * math.clamp(speed / 40, 0, 1) ^ 1.3 * 0.4, 0.8 + 0.4 * math.clamp(speed / 60, 0, 1))
end

-- In the garage.
function Rain.stop()
	if #clouds == 0 then
		return
	end
	for _, cloud in clouds do
		cloud.drops.Rate = 0
	end
	if splash then
		splash.drops.Rate = 0
	end
	for _, trail in trails do
		trail.mist.Rate = 0
	end
	for _, loop in loops do
		loop:set(0)
	end
	glare.Brightness, flash, thunderIn = 0, 0, 0
	Rain.rain, Rain.wet, Rain.outside = 0, 0, 0
end

return Rain

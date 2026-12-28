--!strict
-- Things that go wrong on the road without anybody's help: a truck that loses its load, a car with an engine on fire.
local Kits = require("./Kits")
local Quality = require("./Quality")
local Rng = Random.new()

local Chaos = {}
Chaos.__index = Chaos

local M = 0.28
local LOAD = { "BoxA", "BoxA", "BoxB", "BoxC", "Drum" }
local CARRIES = { Truck = true, Pickup = true }

-- parts: effects, smash, onSay(text).
function Chaos.new(parts: any)
	return setmetatable({ effects = parts.effects, smash = parts.smash, onSay = parts.onSay or function(_: string) end, shedIn = 18, shedding = nil :: any, left = 0, nextIn = 0, smokeIn = 10, smoking = nil :: any, smokeFor = 0, cloud = nil :: any, isKnown = false }, Chaos)
end

-- Where a car in traffic is, in studs, facing the way it goes.
local function frameOf(car: any, world: any): CFrame
	return CFrame.new((car.x - world.originX) / M, car.y / M, -(car.z - world.originZ) / M) * CFrame.Angles(0, -car.h, 0)
end

-- One that drives ahead of us, not too far, and the same way.
local function find(cars: { any }, me: any, near: number, far: number, isRight: (any) -> boolean): any
	local sin, cos = math.sin(me.h), math.cos(me.h)
	local found, n = nil, 0
	for _, car in cars do
		local dx, dz = car.x - me.x, car.z - me.z
		local ahead = dx * sin + dz * cos
		if car.state == "Drive" and car.v > 6 and ahead > near and ahead < far and math.abs(dx * cos - dz * sin) < 14 and math.cos(car.h - me.h) > 0.7 and isRight(car) then
			n += 1
			if Rng:NextInteger(1, n) == 1 then
				found = car
			end
		end
	end
	return found
end

local function drop(self: any, car: any, world: any)
	local tail = frameOf(car, world) * CFrame.new(Rng:NextNumber(-0.6, 0.6) / M, 1.5 / M, (car.half + 0.5) / M)
	local parts, frames = {}, {}
	local name = LOAD[Rng:NextInteger(1, #LOAD)]
	for _, item in Kits.of(name) do
		table.insert(parts, item.part:Clone())
		table.insert(frames, tail * item.offset)
	end
	local ahead = frameOf(car, world).LookVector
	local root = self.effects:spill(parts, frames, ahead * (car.v * 0.72 / M) + Vector3.new(Rng:NextNumber(-9, 9), Rng:NextNumber(4, 14), Rng:NextNumber(-9, 9)), Vector3.new(Rng:NextNumber(-9, 9), Rng:NextNumber(-9, 9), Rng:NextNumber(-9, 9)), name == "Drum")
	self.smash:watch(root)
end

local function smoke(self: any): any
	if not self.cloud or not self.cloud.spot.Parent then
		local spot = Instance.new("Part")
		spot.Name = "Trouble"
		spot.Anchored, spot.Transparency = true, 1
		spot.CanCollide, spot.CanQuery, spot.CanTouch = false, false, false
		spot.Size = Vector3.one
		local cloud = Instance.new("ParticleEmitter")
		cloud.Texture = "rbxasset://textures/particles/smoke_main.dds"
		cloud.Color = ColorSequence.new(Color3.fromRGB(66, 66, 70), Color3.fromRGB(150, 150, 154))
		cloud.LightInfluence = 1
		cloud.Lifetime = NumberRange.new(1.4, 2.8)
		cloud.Speed, cloud.SpreadAngle = NumberRange.new(4, 9), Vector2.new(20, 20)
		cloud.Rotation, cloud.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-40, 40)
		cloud.Size = NumberSequence.new(1.6, 11)
		cloud.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
		cloud.Rate = 0
		cloud.Parent = spot
		spot.Parent = self.effects.folder
		self.cloud = { spot = spot, cloud = cloud }
	end
	return self.cloud
end

-- Every frame on the road. me and cars: as traffic knows them.
function Chaos.update(self: any, dt: number, world: any, me: any, cars: { any })
	if me.v < 8 and not self.shedding and not self.smoking then
		return
	end
	local share = Quality.share
	if self.shedding then
		local car = self.shedding
		self.nextIn -= dt
		if car.state ~= "Drive" or self.left <= 0 then
			self.shedding = nil
		elseif self.nextIn <= 0 then
			self.nextIn = Rng:NextNumber(0.1, 0.3)
			self.left -= 1
			drop(self, car, world)
		end
	else
		self.shedIn -= dt * (0.5 + share * 0.5)
		if self.shedIn <= 0 then
			local car = find(cars, me, 30, 150, function(one)
				return CARRIES[one.kind.name] == true
			end)
			self.shedIn = if car then Rng:NextNumber(22, 48) else 2
			if car then
				self.shedding, self.left, self.nextIn = car, math.ceil(Rng:NextInteger(6, 11) * share), 0
				if not self.isKnown then
					self.isKnown = true
					self.onSay("That truck is losing its load")
				end
			end
		end
	end
	if self.smoking then
		local car = self.smoking
		self.smokeFor -= dt
		local cloud = smoke(self)
		if self.smokeFor <= 0 or car.state == "Gone" or (car.x - me.x) ^ 2 + (car.z - me.z) ^ 2 > 300 * 300 then
			self.smoking, self.smokeIn = nil, Rng:NextNumber(20, 45)
			cloud.cloud.Rate = 0
		else
			cloud.spot.CFrame = frameOf(car, world) * CFrame.new(0, 1 / M, -(car.half - 0.7) / M)
			cloud.cloud.Rate = 16 + 22 * share
		end
	else
		self.smokeIn -= dt
		if self.smokeIn <= 0 then
			self.smoking = find(cars, me, 25, 200, function(one)
				return not one.isPolice
			end)
			self.smokeIn, self.smokeFor = 3, Rng:NextNumber(14, 26)
		end
	end
end

return Chaos

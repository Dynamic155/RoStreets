--!strict
-- Everything about the car that is seen but not felt: wheels, lights, smoke and tire marks.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Units = require(ReplicatedStorage.Shared.Units)
local MathUtil = require(ReplicatedStorage.Shared.Vehicle.MathUtil)

local M = Units.METRES_PER_STUD
local STEER_SPEED = 200 -- deg/s, display only
local BLINK_TIME = 0.38

local CarVisuals = {}
CarVisuals.__index = CarVisuals

function CarVisuals.new(car: Model, vehicle: any)
	local chassis = car.PrimaryPart :: BasePart
	local wheels = {}
	local com = vehicle.settings.centerOfMass
	for _, axle in vehicle.axles do
		for _, wheel in { axle.left, axle.right } do
			local model = car:WaitForChild(axle.settings.name .. (if wheel.side < 0 then "Left" else "Right")) :: Model
			local smokePoint = Instance.new("Attachment")
			smokePoint.Parent = chassis
			local smoke = Instance.new("ParticleEmitter")
			smoke.Rate = 0
			smoke.Lifetime = NumberRange.new(0.6, 1.3)
			smoke.Speed = NumberRange.new(1, 3)
			smoke.SpreadAngle = Vector2.new(40, 40)
			smoke.Size = NumberSequence.new(1.2, 6)
			smoke.Transparency = NumberSequence.new(0.7, 1)
			smoke.Color = ColorSequence.new(Color3.fromRGB(215, 215, 218))
			smoke.LightInfluence = 1
			smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
			smoke.Parent = smokePoint

			local inner, outer = Instance.new("Attachment"), Instance.new("Attachment")
			inner.Parent, outer.Parent = chassis, chassis
			local mark = Instance.new("Trail")
			mark.Attachment0, mark.Attachment1 = inner, outer
			mark.Color = ColorSequence.new(Color3.fromRGB(14, 14, 15))
			mark.Transparency = NumberSequence.new(0.45, 1)
			mark.Lifetime = 8
			mark.MinLength = 0.4
			mark.LightInfluence = 1
			mark.Enabled = false
			mark.Parent = chassis

			local m = wheel.localMount
			table.insert(wheels, {
				wheel = wheel,
				model = model,
				mount = CFrame.new((m.x - com.x) / M, (m.y - com.y) / M, -(m.z - com.z) / M),
				spin = 0,
				steer = 0,
				spring = wheel.springLength,
				smokePoint = smokePoint,
				smoke = smoke,
				inner = inner,
				outer = outer,
				mark = mark,
			})
		end
	end

	local lamps: { [string]: { BasePart } } = {}
	for _, part in car:GetChildren() do
		if part:IsA("BasePart") then
			lamps[part.Name] = lamps[part.Name] or {}
			table.insert(lamps[part.Name], part)
		end
	end
	return setmetatable({
		chassis = chassis,
		vehicle = vehicle,
		wheels = wheels,
		lamps = lamps,
		headlights = false,
		left = false,
		right = false,
		blink = 0,
	}, CarVisuals)
end

local function light(self: any, name: string, color: Color3, on: boolean)
	for _, part in self.lamps[name] or {} do
		part.Color = color
		part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

local function updateLights(self: any, dt: number)
	local vehicle = self.vehicle
	-- Below walking pace the car holds itself, which should not show as braking.
	local braking = vehicle.input.brake > 0.05 and (math.abs(vehicle.speedForward) > 0.5 or vehicle.input.brake > 0.5)
	light(self, "Headlight", if self.headlights then Color3.fromRGB(255, 250, 235) else Color3.fromRGB(200, 205, 210), self.headlights)
	for _, part in self.lamps.Headlight or {} do
		(part:FindFirstChildOfClass("SpotLight") :: SpotLight).Enabled = self.headlights
	end
	light(
		self,
		"TailLight",
		if braking then Color3.fromRGB(255, 25, 20) elseif self.headlights then Color3.fromRGB(150, 10, 12) else Color3.fromRGB(95, 8, 12),
		braking or self.headlights
	)
	for _, part in self.lamps.TailLight or {} do
		local glow = part:FindFirstChildOfClass("SurfaceLight") :: SurfaceLight
		glow.Enabled = braking or self.headlights
		glow.Brightness = if braking then 4 else 1
	end
	local reversing = vehicle.drive.gear < 0
	light(self, "ReverseLight", if reversing then Color3.fromRGB(255, 255, 250) else Color3.fromRGB(180, 180, 180), reversing)

	self.blink = if self.left or self.right then (self.blink + dt) % (BLINK_TIME * 2) else 0
	local lit = self.blink < BLINK_TIME
	local sides: { [string]: boolean } = { IndicatorLeft = self.left and lit, IndicatorRight = self.right and lit }
	for name, active in sides do
		light(self, name, if active then Color3.fromRGB(255, 150, 20) else Color3.fromRGB(150, 80, 10), active)
	end
end

function CarVisuals.update(self: any, dt: number)
	local body = self.chassis.CFrame
	for _, w in self.wheels do
		local wheel = w.wheel
		-- Roblox pitches forward about -x, so rolling forwards is a negative angle.
		w.spin = (w.spin - wheel.shownAngularVelocity * dt) % (2 * math.pi)
		w.steer = MathUtil.moveTowards(w.steer, wheel.steerAngle, STEER_SPEED * dt)
		w.spring += (math.max(wheel.springLength, 0) - w.spring) * (1 - math.exp(-40 * dt))
		local hub = w.mount * CFrame.new(0, -w.spring / M, 0) * CFrame.Angles(0, -math.rad(w.steer), 0)
		w.model:PivotTo(body * hub * CFrame.Angles(w.spin, 0, 0))

		local slide = wheel:slide()
		local ground = hub * CFrame.new(0, -wheel.radius / M + 0.06, 0)
		w.smokePoint.CFrame = ground
		w.smoke.Rate = slide * 45
		w.inner.CFrame = ground * CFrame.new(-0.36, 0, 0)
		w.outer.CFrame = ground * CFrame.new(0.36, 0, 0)
		w.mark.Enabled = slide > 0.05
	end
	updateLights(self, dt)
end

return CarVisuals

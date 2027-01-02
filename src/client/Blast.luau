--!strict
-- Things that go up in smoke: an explosion, a fire that burns on a car, and a cloud that hangs behind it.
local TweenService = game:GetService("TweenService")
local Puffs = require("./Puffs")
local Quality = require("./Quality")

local Blast = {}

local key = NumberSequenceKeypoint.new
local rgb = Color3.fromRGB

local function spotAt(at: Vector3): Part
	local spot = Instance.new("Part")
	spot.Name = "Blast"
	spot.Anchored, spot.Transparency = true, 1
	spot.CanCollide, spot.CanQuery, spot.CanTouch, spot.CastShadow = false, false, false, false
	spot.Size = Vector3.one
	spot.CFrame = CFrame.new(at)
	return spot
end

local function emitter(parent: Instance, name: string, dress: (ParticleEmitter) -> ()): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Name = name
	dress(made)
	made.Enabled = false
	made.Parent = parent
	return made
end

-- One bang, studs. size: 1 for a car. move: how it was going, studs/s. parent: where it goes.
function Blast.at(parent: Instance, at: Vector3, size: number, move: Vector3)
	local spot = spotAt(at)
	local ball = emitter(spot, "Fireball", function(e)
		Puffs.flame(e)
		e.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(255, 236, 170)), ColorSequenceKeypoint.new(0.35, rgb(255, 150, 50)), ColorSequenceKeypoint.new(1, rgb(150, 40, 16)) })
		e.Lifetime = NumberRange.new(0.45, 0.85)
		e.Speed, e.SpreadAngle, e.Drag = NumberRange.new(10 * size, 42 * size), Vector2.new(180, 180), 4
		e.Size = NumberSequence.new({ key(0, 5 * size), key(0.3, 14 * size), key(1, 19 * size) })
		e.Transparency = NumberSequence.new({ key(0, 0), key(0.5, 0.25), key(1, 1) })
		e.Acceleration = Vector3.new(0, 16, 0)
		e.LightEmission, e.LightInfluence = 0.85, 0
		e.LockedToPart = false
	end)
	local cloud = emitter(spot, "Cloud", function(e)
		Puffs.smoke(e)
		e.Color = ColorSequence.new(rgb(58, 54, 52), rgb(120, 116, 112))
		e.Lifetime = NumberRange.new(1.6, 3.2)
		e.Speed, e.SpreadAngle, e.Drag = NumberRange.new(8 * size, 26 * size), Vector2.new(180, 180), 2.6
		e.Size = NumberSequence.new({ key(0, 5 * size), key(0.25, 16 * size), key(1, 27 * size) })
		e.Transparency = NumberSequence.new({ key(0, 0.6), key(0.12, 0.2), key(0.6, 0.5), key(1, 1) })
		e.Acceleration = Vector3.new(0, 9, 0)
		e.LightInfluence = 0.7
	end)
	local flash = emitter(spot, "Flash", function(e)
		Puffs.glow(e)
		e.Lifetime, e.Speed = NumberRange.new(0.16, 0.22), NumberRange.new(0)
		e.Size = NumberSequence.new({ key(0, 20 * size), key(0.3, 46 * size), key(1, 10 * size) })
		e.Color = ColorSequence.new(rgb(255, 232, 190), rgb(255, 150, 60))
		e.Transparency = NumberSequence.new(0.1, 1)
	end)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = rgb(255, 160, 70), 60, 9, false
	light.Parent = spot
	-- A ring that runs out over the road.
	local ring = Instance.new("Part")
	ring.Name, ring.Shape = "Ring", Enum.PartType.Cylinder
	ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.CastShadow = true, false, false, false, false
	ring.Material, ring.Color, ring.Transparency = Enum.Material.Neon, rgb(255, 190, 110), 0.55
	ring.Size = Vector3.new(0.12, 4 * size, 4 * size)
	ring.CFrame = CFrame.new(at.X, at.Y - 4.6, at.Z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = spot
	spot.Parent = parent
	local share = 0.4 + 0.6 * Quality.share
	flash:Emit(2)
	ball:Emit(math.ceil(16 * share))
	cloud:Emit(math.ceil(14 * share))
	TweenService:Create(light, TweenInfo.new(0.55, Enum.EasingStyle.Quad), { Brightness = 0 }):Play()
	TweenService:Create(ring, TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = Vector3.new(0.12, 46 * size, 46 * size), Transparency = 1 }):Play()
	-- What is in the air drifts on with the car.
	TweenService:Create(spot, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(at + move * 0.35) }):Play()
	task.delay(4, function()
		spot:Destroy()
	end)
end

-- Smoke and, later, fire for somebody who has had a few knocks. at: kept up to date with set.
function Blast.burning(parent: Instance): any
	local spot = spotAt(Vector3.new(0, -500, 0))
	local smoke = emitter(spot, "Smoke", function(e)
		Puffs.smoke(e)
		e.Color = ColorSequence.new(rgb(70, 68, 66), rgb(132, 130, 126))
		e.Size = NumberSequence.new({ key(0, 2), key(0.3, 6), key(1, 11) })
		e.Transparency = NumberSequence.new({ key(0, 0.8), key(0.1, 0.35), key(0.6, 0.6), key(1, 1) })
		e.Speed, e.Acceleration = NumberRange.new(5, 9), Vector3.new(0, 5, 0)
		e.EmissionDirection = Enum.NormalId.Top
	end)
	local fire = emitter(spot, "Fire", function(e)
		Puffs.flame(e)
		e.Color = ColorSequence.new(rgb(255, 200, 90), rgb(255, 84, 24))
		e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(0.25, 0.5), NumberRange.new(7, 13), Vector2.new(16, 16)
		e.Size = NumberSequence.new({ key(0, 2), key(0.4, 4.2), key(1, 1.2) })
		e.EmissionDirection = Enum.NormalId.Top
		e.LightInfluence = 0
	end)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Enabled = rgb(255, 140, 50), 22, 2.4, false
	light.Parent = spot
	spot.Parent = parent
	local time = 0
	return {
		-- harm: 0 to 1.
		set = function(frame: CFrame, harm: number, dt: number)
			time += dt
			spot.CFrame = frame
			smoke.Enabled = harm > 0.25
			smoke.Rate = (4 + 22 * harm) * (0.4 + 0.6 * Quality.share)
			fire.Enabled, light.Enabled = harm > 0.6, harm > 0.6
			fire.Rate = 30 * harm
			light.Brightness = 2.2 + math.noise(time * 9, 4) * 1.6
		end,
		stop = function()
			smoke.Enabled, fire.Enabled, light.Enabled = false, false, false
			task.delay(2.5, function()
				spot:Destroy()
			end)
		end,
	}
end

return Blast

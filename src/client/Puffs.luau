--!strict
-- Smoke and fire with our own moving pictures, and with the ones Roblox brings along for as long as ours are not there.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Pictures = require(ReplicatedStorage:WaitForChild("Shared").Interface.EffectPictures)

local Puffs = {}

local key = NumberSequenceKeypoint.new

-- Ours are bigger and last longer, so fewer are needed.
Puffs.share = if Pictures.smoke > 0 then 0.5 else 1

-- All 64 pictures, once from beginning to end.
local function play(emitter: ParticleEmitter, id: number)
	emitter.Texture = `rbxassetid://{id}`
	emitter.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
	emitter.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
end

-- From a tire.
function Puffs.smoke(smoke: ParticleEmitter)
	if Pictures.smoke == 0 then
		smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
		return
	end
	play(smoke, Pictures.smoke)
	smoke.Lifetime = NumberRange.new(1, 2)
	smoke.Size = NumberSequence.new({ key(0, 1.6), key(0.3, 5), key(1, 9.5) })
	smoke.Transparency = NumberSequence.new({ key(0, 0.75), key(0.1, 0.4), key(0.6, 0.62), key(1, 1) })
	-- It is lit from above, so it is never upside down.
	smoke.Rotation = NumberRange.new(-50, 50)
	smoke.RotSpeed = NumberRange.new(-15, 15)
	smoke.Speed = NumberRange.new(1.5, 4)
	smoke.Drag = 1.6
	smoke.Acceleration = Vector3.new(0, 1.4, 0)
end

-- Out of the exhaust, with nitrous or a bang.
function Puffs.flame(flame: ParticleEmitter)
	if Pictures.flame == 0 then
		flame.Texture = "rbxasset://textures/particles/fire_main.dds"
		return
	end
	play(flame, Pictures.flame)
	flame.Rate = 75
	flame.Lifetime = NumberRange.new(0.1, 0.19)
	flame.Speed = NumberRange.new(20, 34)
	flame.SpreadAngle = Vector2.new(3, 3)
	flame.Rotation = NumberRange.new(0, 360)
	flame.Size = NumberSequence.new({ key(0, 1), key(0.35, 2.3), key(1, 0.9) })
	flame.Transparency = NumberSequence.new(0.1, 0.55)
	flame.LightEmission = 0.8
end

-- A soft round light.
function Puffs.glow(glow: ParticleEmitter)
	glow.Texture = if Pictures.glow > 0 then `rbxassetid://{Pictures.glow}` else "rbxasset://textures/particles/sparkles_main.dds"
	glow.LightEmission, glow.LightInfluence = 1, 0
end

-- White with a breath of the flame's colour.
function Puffs.heart(color: Color3): ColorSequence
	return ColorSequence.new(Color3.new(1, 1, 1):Lerp(color, 0.35), color)
end

-- The bright middle right at the pipe. Without our picture there is none to see.
function Puffs.core(pipe: Instance): ParticleEmitter
	local core = Instance.new("ParticleEmitter")
	core.Name = "Core"
	core.Enabled = false
	core.Rate = if Pictures.glow > 0 then 40 else 0
	core.Lifetime = NumberRange.new(0.05, 0.07)
	core.Speed = NumberRange.new(4, 6)
	core.LockedToPart = true
	core.Size = NumberSequence.new({ key(0, 2), key(1, 3.6) })
	core.Transparency = NumberSequence.new(0.35, 1)
	core.LightEmission = 1
	core.LightInfluence = 0
	core.Color = Puffs.heart(Color3.fromRGB(120, 170, 255))
	if Pictures.glow > 0 then
		core.Texture = `rbxassetid://{Pictures.glow}`
	end
	core.Parent = pipe
	return core
end

return Puffs

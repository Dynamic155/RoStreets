--!strict
-- Sparks, dust and bits that fly off, and the smoke of an engine that has had enough.
local Debris = game:GetService("Debris")

local CrashEffects = {}
CrashEffects.__index = CrashEffects

local MOST_BITS = 40

local function emitter(parent: Instance, texture: string): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Enabled = false
	e.Rate = 0
	e.Parent = parent
	return e
end

function CrashEffects.new()
	local folder = Instance.new("Folder")
	folder.Name = "CrashEffects"
	folder.Parent = workspace
	-- An invisible part that jumps to wherever something is hit.
	local anchor = Instance.new("Part")
	anchor.Name = "Anchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.Parent = folder
	local spot = Instance.new("Attachment")
	spot.Parent = anchor

	local sparks = emitter(spot, "rbxasset://textures/particles/sparkles_main.dds")
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 220, 150), Color3.fromRGB(255, 110, 30))
	sparks.LightEmission = 1
	sparks.Brightness = 4
	sparks.Lifetime = NumberRange.new(0.15, 0.7)
	sparks.Speed = NumberRange.new(14, 55)
	sparks.SpreadAngle = Vector2.new(55, 55)
	sparks.Acceleration = Vector3.new(0, -60, 0)
	sparks.Drag = 1.5
	sparks.Size = NumberSequence.new(0.22, 0.05)
	sparks.EmissionDirection = Enum.NormalId.Front

	local dust = emitter(spot, "rbxasset://textures/particles/smoke_main.dds")
	dust.Color = ColorSequence.new(Color3.fromRGB(170, 165, 158))
	dust.LightInfluence = 1
	dust.Lifetime = NumberRange.new(0.5, 1.4)
	dust.Speed = NumberRange.new(2, 11)
	dust.SpreadAngle = Vector2.new(80, 80)
	dust.Drag = 3
	dust.Size = NumberSequence.new(1.4, 6)
	dust.Transparency = NumberSequence.new(0.55, 1)
	dust.EmissionDirection = Enum.NormalId.Front
	return setmetatable({ folder = folder, anchor = anchor, sparks = sparks, dust = dust, bits = 0 }, CrashEffects)
end

-- at: in studs. out: away from the car. velocity: of the car, studs/s.
function CrashEffects.sparkle(self: any, at: Vector3, out: Vector3, velocity: Vector3, amount: number)
	local way = out * 20 + velocity * 0.6
	self.anchor.CFrame = CFrame.lookAt(at, at + (if way.Magnitude > 0.1 then way else Vector3.yAxis))
	self.sparks:Emit(math.ceil(amount))
end

-- strength: 0 to 1. colors: what the bits are made of.
function CrashEffects.crash(self: any, at: Vector3, out: Vector3, velocity: Vector3, strength: number, colors: { Color3 })
	self:sparkle(at, out, velocity, 6 + strength * 60)
	self.dust:Emit(math.ceil(2 + strength * 14))
	for _ = 1, math.min(math.floor(strength * 14), MOST_BITS - self.bits) do
		local bit = Instance.new("Part")
		bit.Name = "Bit"
		bit.Size = Vector3.new(0.12 + math.random() * 0.5, 0.06, 0.1 + math.random() * 0.4)
		bit.Color = colors[math.random(#colors)]
		bit.Material = Enum.Material.SmoothPlastic
		bit.CanTouch = false
		bit.CanQuery = false
		bit.CastShadow = false
		bit.CustomPhysicalProperties = PhysicalProperties.new(0.05, 0.6, 0.2)
		bit.CFrame = CFrame.new(at + out * 0.8) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		bit.Parent = self.folder
		local spread = Vector3.new(math.random() - 0.5, math.random() * 0.9, math.random() - 0.5) * (18 + 40 * strength)
		bit.AssemblyLinearVelocity = velocity * 0.7 + out * (8 + 18 * strength) + spread
		bit.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 40
		self.bits += 1
		bit.Destroying:Once(function()
			self.bits -= 1
		end)
		Debris:AddItem(bit, 5 + math.random() * 3)
	end
end

-- Smoke that hangs from a part, for a broken engine. Set its Rate.
function CrashEffects.engineSmoke(parent: BasePart, offset: Vector3): ParticleEmitter
	local spot = Instance.new("Attachment")
	spot.Position = offset
	spot.Parent = parent
	local smoke = emitter(spot, "rbxasset://textures/particles/smoke_main.dds")
	smoke.Enabled = true
	smoke.Color = ColorSequence.new(Color3.fromRGB(110, 110, 112), Color3.fromRGB(170, 170, 172))
	smoke.LightInfluence = 1
	smoke.Lifetime = NumberRange.new(1.2, 2.6)
	smoke.Speed = NumberRange.new(4, 8)
	smoke.SpreadAngle = Vector2.new(18, 18)
	smoke.Size = NumberSequence.new(1.6, 8)
	smoke.Transparency = NumberSequence.new(0.5, 1)
	return smoke
end

-- The world has moved; loose bits move along.
function CrashEffects.shift(self: any, move: Vector3)
	for _, bit in self.folder:GetChildren() do
		(bit :: BasePart).CFrame += move
	end
end

return CrashEffects

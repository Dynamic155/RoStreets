--!strict
-- Sparks, dust and bits that fly off, and the smoke of an engine that has had enough.
local Debris = game:GetService("Debris")

local CrashEffects = {}
CrashEffects.__index = CrashEffects

local MOST_BITS = 40
local isPhone = game:GetService("UserInputService").TouchEnabled and not game:GetService("UserInputService").KeyboardEnabled
local MOST_PARTS = if isPhone then 34 else 70 -- fallen parts lying about
local M = 0.28
-- The floor that things land on lies this far below the road one sees, in studs, so everything that falls gets a
-- collider that is as much larger all round.
local SINK = 0.06 / M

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
	-- Long and thin, the way they fly.
	sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparks.Size = NumberSequence.new(0.26, 0.06)
	sparks.Squash = NumberSequence.new(1.8)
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
	return setmetatable({ folder = folder, anchor = anchor, sparks = sparks, dust = dust, bits = 0, parts = {} :: { BasePart } }, CrashEffects)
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
		local seen = Vector3.new(0.12 + math.random() * 0.5, 0.06, 0.1 + math.random() * 0.4)
		bit.Size = seen + Vector3.one * SINK * 2
		local shape = Instance.new("SpecialMesh")
		shape.MeshType = Enum.MeshType.Brick
		shape.Scale = seen / bit.Size
		shape.Parent = bit
		bit.CollisionGroup = "Bits"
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

-- One loose thing made of several meshes, in a box that falls and rolls, or a drum if it is round.
local function loosen(self: any, parts: { MeshPart }, frames: { CFrame }, isRound: boolean?): Part
	local base = frames[1]
	local low: Vector3, high: Vector3 = Vector3.one * math.huge, Vector3.one * -math.huge
	for i, part in parts do
		-- Half of what it takes up along the root's own axes, however it is turned.
		local own, size = base:ToObjectSpace(frames[i]), part.Size
		local r, u, l = own.RightVector * size.X, own.UpVector * size.Y, own.LookVector * size.Z
		local half = Vector3.new(math.abs(r.X) + math.abs(u.X) + math.abs(l.X), math.abs(r.Y) + math.abs(u.Y) + math.abs(l.Y), math.abs(r.Z) + math.abs(u.Z) + math.abs(l.Z)) / 2
		low = low:Min(own.Position - half) :: Vector3
		high = high:Max(own.Position + half) :: Vector3
	end
	local root = Instance.new("Part")
	root.Name = "Bit"
	root.Size = high - low + Vector3.one * SINK * 2
	root.CFrame = base * CFrame.new((low + high) / 2)
	if isRound then
		local size = root.Size
		root.Shape = Enum.PartType.Cylinder
		-- It rolls about its own axis: up, or sideways if that is how it was made.
		if math.abs(size.Y - size.Z) > 0.05 then
			root.Size = Vector3.new(size.Y, size.X, size.Z)
			root.CFrame *= CFrame.Angles(0, 0, math.rad(90))
		end
	end
	root.Transparency = 1
	root.CanTouch = false
	root.CanQuery = false
	root.CastShadow = false
	root.CollisionGroup = "Bits"
	root.CustomPhysicalProperties = PhysicalProperties.new(0.3, 0.55, 0.3)
	for i, part in parts do
		part.CFrame = frames[i]
		part.Anchored = false
		part.Massless = true
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = root, part
		weld.Parent = part
		part.Parent = root
	end
	root.Parent = self.folder
	table.insert(self.parts, root)
	if #self.parts > MOST_PARTS then
		(table.remove(self.parts, 1) :: BasePart):Destroy()
	end
	return root
end

-- Lets go of something that lay in a bed, as it was moving. velocity in studs/s, spin in rad/s.
function CrashEffects.spill(self: any, parts: { MeshPart }, frames: { CFrame }, velocity: Vector3, spin: Vector3, rolls: boolean?): BasePart
	local isRound = rolls == true
	for _, part in parts do
		isRound = isRound or part.Name == "Drum"
	end
	local root = loosen(self, parts, frames, isRound)
	root.CustomPhysicalProperties = PhysicalProperties.new(1.2, 0.5, 0.25)
	root.AssemblyLinearVelocity = velocity
	root.AssemblyAngularVelocity = spin
	return root
end

-- Lets go of a mirror, a lamp or a plate. parts and frames: its meshes and where they are. velocity: of the car.
function CrashEffects.drop(self: any, parts: { MeshPart }, frames: { CFrame }, velocity: Vector3, out: Vector3)
	local root = loosen(self, parts, frames)
	local spread = Vector3.new(math.random() - 0.5, math.random(), math.random() - 0.5) * 8
	root.AssemblyLinearVelocity = velocity * 0.85 + out * (6 + math.random() * 10) + spread
	root.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 24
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

-- Nothing lies about any more.
function CrashEffects.sweep(self: any)
	for _, bit in self.folder:GetChildren() do
		if bit ~= self.anchor then
			bit:Destroy()
		end
	end
	table.clear(self.parts)
end

-- The world has moved; loose bits move along.
function CrashEffects.shift(self: any, move: Vector3)
	for _, bit in self.folder:GetChildren() do
		(bit :: BasePart).CFrame += move
	end
end

return CrashEffects

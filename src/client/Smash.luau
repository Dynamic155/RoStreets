--!strict
-- Bins, signs, stalls, boxes: whatever is light enough gives way, and flies. Everybody sees their own mess.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Kit = require(Shared.Road.Kit)
local Quality = require("./Quality")
local Sounds = require("./Sounds")

-- What things sound like. Whatever is not here is sheet metal.
local SOUND: { [string]: string } = {}
for sound, names in {
	wood = { "StallA", "StallB", "StallC", "CafeA", "CafeB", "CafeC", "CrateStack", "PalletStack", "Bench", "Fence", "Post", "Scarecrow", "TreeSmall", "TreeBloom", "SmallBoard", "Barrel" },
	cone = { "Cone", "CourseCone", "BoxA", "BoxB", "BoxC", "PaperStandA", "PaperStandB", "PaperStandC", "Bin", "HayRoll", "HayStack", "Bush", "Planter" },
	splash = { "Hydrant" }, glass = { "BusStop" },
} :: { [string]: { string } } do
	for _, name in names do
		SOUND[name] = sound
	end
end

local Smash = {}
Smash.__index = Smash

local M = 0.28
local NEAR = 9 -- m
local LEAST = 1.5 -- m/s; slower than that it is only leant on
local JETS = 3 -- hydrants spraying at once
local SPRAY = 9 -- s

-- parts: effects, chassis, camera, onHit(strength).
function Smash.new(parts: any)
	return setmetatable({ effects = parts.effects, chassis = parts.chassis, onHit = parts.onHit or function(_: number) end, onSmash = parts.onSmash or function(_: any, _: Vector3) end, count = 0, quietFor = 0, jets = {} :: { any }, loose = {} :: { any } }, Smash)
end

-- Water, straight up, from where a hydrant stood.
local function gush(self: any, at: Vector3)
	if #self.jets >= JETS then
		return
	end
	local spot = Instance.new("Part")
	spot.Name = "Jet"
	spot.Anchored, spot.Transparency = true, 1
	spot.CanCollide, spot.CanQuery, spot.CanTouch = false, false, false
	spot.Size = Vector3.one
	spot.CFrame = CFrame.new(at)
	local water = Instance.new("ParticleEmitter")
	water.Texture = "rbxasset://textures/particles/smoke_main.dds"
	water.Color = ColorSequence.new(Color3.fromRGB(214, 232, 242))
	water.LightInfluence = 0.8
	water.EmissionDirection = Enum.NormalId.Top
	water.Speed, water.SpreadAngle = NumberRange.new(42, 56), Vector2.new(5, 5)
	water.Acceleration = Vector3.new(0, -62, 0)
	water.Lifetime = NumberRange.new(1.3, 1.7)
	water.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(0.5, 2.6), NumberSequenceKeypoint.new(1, 4.5) })
	water.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.6, 0.55), NumberSequenceKeypoint.new(1, 1) })
	water.Rate = 30 + 60 * Quality.share
	water.Parent = spot
	spot.Parent = self.effects.folder
	table.insert(self.jets, { part = spot, water = water, left = SPRAY })
end

-- Whether a car, seen from above, touches a thing. car: x, z, h (heading), half (its length), width.
local function touches(car: any, thing: any): (boolean, number)
	local dx, dz = thing.x - car.x, thing.z - car.z
	local sin, cos = math.sin(car.h), math.cos(car.h)
	local ahead, aside = dx * sin + dz * cos, dx * cos - dz * sin
	-- The thing's own size, turned the way the car goes.
	local turn = thing.heading - car.h
	local c, s = math.abs(math.cos(turn)), math.abs(math.sin(turn))
	local long, wide = thing.wide * s + thing.long * c, thing.wide * c + thing.long * s
	return math.abs(ahead) < car.half + long and math.abs(aside) < car.width / 2 + wide, aside
end

-- Lets go of a thing. velocity: of what hit it, studs/s. aside: where across its nose, m.
function Smash.burst(self: any, node: any, thing: any, velocity: Vector3, aside: number, right: Vector3)
	thing.isGone = true
	local speed = velocity.Magnitude
	for _, bit in thing.bits do
		local parts, frames = {}, {}
		for _, part in bit do
			if part.Parent then
				-- From now on it is no longer the road's.
				local i = table.find(node.fine, part)
				if i then
					node.fine[i] = node.fine[#node.fine]
					table.remove(node.fine)
					node.shown = 0
				end
				local gone = thing.gone :: any
				if gone then
					(gone :: (BasePart) -> ())(part)
				end
				table.insert(parts, part)
				table.insert(frames, part.CFrame)
			end
		end
		if #parts > 0 then
			local way = right * ((if aside >= 0 then 1 else -1) * (3 + speed * 0.10) * (0.3 + math.random()))
			local up = Vector3.new(0, 7 + speed * (0.10 + math.random() * 0.17), 0)
			self.effects:spill(parts, frames, velocity * (0.55 + math.random() * 0.6) + way + up, Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * (8 + speed * 0.12), thing.rolls)
		end
	end
	local signs = thing.signs :: any
	if signs then
		for _, sign in (signs :: () -> { BasePart })() do
			sign:Destroy()
		end
	end
end

-- world: with its pieces. me and cars: as traffic knows them, in metres that never shift.
function Smash.update(self: any, dt: number, world: any, me: any, cars: { any })
	self.quietFor = math.max(0, self.quietFor - dt)
	for i = #self.jets, 1, -1 do
		local jet = self.jets[i]
		jet.left -= dt
		if jet.left < 1.8 then
			jet.water.Enabled = false
		end
		if jet.left <= 0 or not jet.part.Parent then
			jet.part:Destroy()
			table.remove(self.jets, i)
		end
	end
	local chassis: BasePart = self.chassis
	local velocity = chassis.AssemblyLinearVelocity
	local speed = velocity.Magnitude * M
	local frame = chassis.CFrame
	local cost, strongest, wet = 0, 0, nil :: Vector3?
	local heavy = 0
	local what = "" -- the heaviest of them
	for node in world.active do
		local things = node.breaks
		if not things or not node.isNear then
			continue
		end
		for i = #things, 1, -1 do
			local thing = things[i]
			local dx, dz = thing.x - me.x, thing.z - me.z
			local hit = false
			if dx * dx + dz * dz < NEAR * NEAR and math.abs(thing.y - me.y) < 2.2 and speed > LEAST then
				local isHit, aside = touches(me, thing)
				if isHit then
					hit = true
					cost += thing.weight
					if what == "" or thing.weight > heavy then
						what, heavy = thing.name or "", thing.weight
					end
					strongest = math.max(strongest, math.clamp(thing.weight * 22, 0.12, 0.6) * math.clamp(speed / 25, 0.3, 1))
					if thing.isWet then
						wet = Vector3.new((thing.x - world.originX) / M, thing.y / M, -(thing.z - world.originZ) / M)
					end
					self:burst(node, thing, velocity, aside, frame.RightVector)
					self.onSmash(thing, Vector3.new((thing.x - world.originX) / M, thing.y / M, -(thing.z - world.originZ) / M))
				end
			end
			if not hit and thing.isOnRoad and dx * dx + dz * dz < 14400 then
				-- Everybody else drives through what lies on the road as well.
				for _, car in cars do
					if math.abs(car.x - thing.x) < NEAR and math.abs(car.z - thing.z) < NEAR and (car.v or 0) > LEAST then
						local isHit, aside = touches(car, thing)
						if isHit then
							hit = true
							local way = Vector3.new(math.sin(car.h), 0, -math.cos(car.h))
							self:burst(node, thing, way * (car.v / M), aside, Vector3.new(math.cos(car.h), 0, math.sin(car.h)))
							break
						end
					end
				end
			end
			if hit then
				table.remove(things, i)
			end
		end
	end
	-- What fell off a truck just now is kicked away.
	for i = #self.loose, 1, -1 do
		local one = self.loose[i]
		one.left -= dt
		local root: BasePart = one.root
		if one.left <= 0 or not root.Parent then
			table.remove(self.loose, i)
		elseif speed > LEAST then
			local at = frame:PointToObjectSpace(root.CFrame.Position)
			if math.abs(at.X) < me.width / 2 / M + 1.2 and math.abs(at.Z) < me.half / M + 1.2 and math.abs(at.Y) < 5 then
				root.AssemblyLinearVelocity = velocity * (0.8 + math.random() * 0.4) + Vector3.new(0, 10 + speed * 0.5, 0) + frame.RightVector * (at.X * 3)
				root.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 20
				table.remove(self.loose, i)
				strongest = math.max(strongest, 0.15)
			end
		end
	end
	if strongest > 0 then
		self.count += 1
		chassis.AssemblyLinearVelocity = velocity * (1 - math.min(cost, 0.08))
		self.onHit(strongest)
		if self.quietFor <= 0 then
			self.quietFor = 0.07
			local place = Instance.new("Attachment")
			place.Parent = chassis
			Sounds.play(SOUND[what] or (if strongest > 0.35 then "crash1" else "drop"), "World", 0.3 + strongest * 0.7, 0.9 + math.random() * 0.4, place)
			task.delay(2, function()
				place:Destroy()
			end)
		end
		if wet then
			gush(self, wet)
		end
	end
end

-- Things that only just fell onto the road.
function Smash.watch(self: any, root: BasePart)
	table.insert(self.loose, { root = root, left = 14 })
	if #self.loose > 30 then
		table.remove(self.loose, 1)
	end
end

Smash.breaks = Kit.breaks

return Smash

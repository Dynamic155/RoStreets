--!strict
-- What joins the two sides and the two ends of a car underneath: the anti-roll bars, the steering rack with its rods,
-- the differential, the propeller shaft and, on a pickup, a solid axle on leaf springs. All of it follows the wheels.
local Suspension = require("./Suspension")
local Underbody = {}
Underbody.__index = Underbody

local M = 0.28
local rgb = Color3.fromRGB
local rod, lay = Suspension.rod, Suspension.lay
local Metal, Plain = Enum.Material.Metal, Enum.Material.SmoothPlastic
local STEEL, DARK, BAR = rgb(112, 114, 118), rgb(58, 60, 64), rgb(150, 34, 30)

local function block(parent: Instance, x: number, y: number, z: number, color: Color3): Part
	local part = rod(parent, 0.1, 0.1, color, Metal)
	part.Shape = Enum.PartType.Block
	part.Size = Vector3.new(x, y, z) / M
	return part
end

-- The housing the shafts run into: a round belly with a cover behind it and a snout ahead.
local function differential(parent: Instance, size: number): any
	return { belly = rod(parent, 0.105 * size, 0.150 * size, DARK, Metal), cover = rod(parent, 0.090 * size, 0.030 * size, STEEL, Metal), snout = rod(parent, 0.045 * size, 0.120 * size, DARK, Metal) }
end

-- A turning shaft with a joint at each end. The joints and a balance weight show that it turns.
local function propeller(parent: Instance, length: number): any
	return { tube = rod(parent, 0.034, math.max(length - 0.10, 0.1), rgb(134, 136, 140), Metal), first = block(parent, 0.075, 0.095, 0.030, STEEL), second = block(parent, 0.075, 0.030, 0.095, STEEL), weight = block(parent, 0.05, 0.02, 0.03, rgb(210, 210, 212)) }
end

-- car: from Shared/Garage/Cars. wheels: as in CarVisuals, two for every axle, left first.
function Underbody.new(parent: Instance, car: any, vehicle: any, wheels: { any })
	local com = vehicle.settings.centerOfMass
	-- From the car's frame to the chassis part's, z backwards, studs.
	local function at(p: vector): Vector3
		return Vector3.new(p.x - com.x, p.y - com.y, com.z - p.z) / M
	end
	local self: any = setmetatable({ axles = {}, box = at(car.under.box) }, Underbody)
	for i, axle in vehicle.axles do
		local s = axle.settings
		local isRear = axle.isRear
		local half = s.trackWidth / 2
		local one: any = { left = wheels[i * 2 - 1], right = wheels[i * 2], isRear = isRear, half = half }
		one.live = isRear and car.under.live
		if s.antiRollRate > 0 then
			-- Across ahead of the rear wheels and behind the front ones, held by two rubber mounts.
			local z = s.position + (if isRear then 0.26 else -0.26)
			local y = s.mountHeight - s.rest - 0.075
			one.barLeft, one.barRight = at(vector.create(-half + 0.26, y, z)), at(vector.create(half - 0.26, y, z))
			one.bar = rod(parent, 0.0125, half * 2 - 0.52, BAR, Plain)
			one.arms = { rod(parent, 0.0125, 0.27, BAR, Plain), rod(parent, 0.0125, 0.27, BAR, Plain) }
			one.links = { rod(parent, 0.008, 0.09, STEEL, Metal), rod(parent, 0.008, 0.09, STEEL, Metal) }
			one.mounts = { block(parent, 0.035, 0.045, 0.05, rgb(24, 24, 26)), block(parent, 0.035, 0.045, 0.05, rgb(24, 24, 26)) }
		end
		if not isRear then
			one.rackAt = at(vector.create(0, s.mountHeight - s.rest + 0.01, s.position + 0.15))
			one.rack = rod(parent, 0.028, 0.46, DARK, Metal)
			one.slider = rod(parent, 0.012, 0.74, rgb(196, 198, 202), Metal)
			one.ties = { rod(parent, 0.0115, half - 0.44, STEEL, Metal), rod(parent, 0.0115, half - 0.44, STEEL, Metal) }
			one.boots = { rod(parent, 0.030, 0.10, rgb(24, 24, 26), Plain), rod(parent, 0.030, 0.10, rgb(24, 24, 26), Plain) }
		end
		if s.driveShare > 0 then
			one.diff = differential(parent, if one.live then 1.35 else 1)
			one.diffAt = at(vector.create(0, s.mountHeight - s.rest - (if one.live then 0 else 0.02), s.position))
			-- To the gearbox, or to the box that splits the drive.
			one.from = if isRear then self.box else at(vector.create(0.20, car.under.box.y - 0.02, car.under.box.z + 0.12))
			if not isRear then
				one.diffAt += Vector3.new(0.20 / M, 0, 0)
			end
			if isRear and car.under.middle then
				-- In two pieces, with a bearing under the floor between them.
				local middle = at(car.under.middle)
				one.ahead, one.aheadFrom, one.aheadTo = propeller(parent, (one.from - middle).Magnitude * M), one.from, middle
				one.bearing = block(parent, 0.13, 0.05, 0.05, rgb(24, 24, 26))
				one.from = middle
			end
			one.shaft = propeller(parent, (one.from - one.diffAt).Magnitude * M - 0.16)
		end
		if one.live then
			one.tubes = { rod(parent, 0.042, half - 0.10, DARK, Metal), rod(parent, 0.042, half - 0.10, DARK, Metal) }
			one.leaves, one.hangers = {}, {}
			for k = 1, 4 do
				one.leaves[k] = block(parent, 0.50, 0.040, 0.065, rgb(70, 72, 76))
			end
			for k, side in { -1, 1 } do
				one.hangers[k] = { at(vector.create(side * 0.47, 0.485, s.position + 0.60)), at(vector.create(side * 0.47, 0.485, s.position - 0.60)) }
			end
		end
		self.axles[i] = one
	end
	self.turn = 0
	return self
end

function Underbody.destroy(self: any)
	local function clear(value: any)
		if typeof(value) == "Instance" then
			(value :: Instance):Destroy()
		elseif type(value) == "table" then
			for _, inner in value do
				clear(inner)
			end
		end
	end
	for _, one in self.axles do
		one.left, one.right = nil, nil
		clear(one)
	end
end

-- hubs: the middle of each wheel within the chassis, in the order of the wheels. dt turns the shafts.
function Underbody.place(self: any, chassis: CFrame, hubs: { CFrame }, dt: number, parts: { BasePart }, frames: { CFrame })
	local function put(part: BasePart, frame: CFrame)
		table.insert(parts, part)
		table.insert(frames, chassis * frame)
	end
	local function join(part: BasePart, from: Vector3, to: Vector3)
		put(part, lay(from, to, from:Lerp(to, 0.5)))
	end
	for i, one in self.axles do
		local left, right = hubs[i * 2 - 1], hubs[i * 2]
		if one.bar then
			join(one.bar, one.barLeft, one.barRight)
			for k, hub in { left, right } do
				local side = if k == 1 then -1 else 1
				local base = if k == 1 then one.barLeft else one.barRight
				-- The end of each arm goes up and down with its wheel: when one side does and the other does not, the bar twists.
				local foot = Vector3.new(base.X + side * 0.045 / M, hub.Position.Y - 0.045 / M, hub.Position.Z)
				join(one.arms[k], base, foot)
				join(one.links[k], foot, foot + Vector3.new(side * 0.02, 0.085, 0) / M)
				put(one.mounts[k], CFrame.new(base + Vector3.new(-side * 0.09 / M, 0, 0)))
			end
		end
		if one.rack then
			-- The rods sit on an arm of each hub ahead of the wheel's middle, so turning the wheels pulls them across.
			local ends, shift = {}, 0
			for k, hub in { left, right } do
				local side = if k == 1 then -1 else 1
				local at = hub * Vector3.new(-side * 0.13 / M, 0.01 / M, -0.15 / M)
				ends[k] = at
				shift += (at.X - side * (one.half - 0.13) / M) / 2
			end
			put(one.rack, CFrame.new(one.rackAt))
			put(one.slider, CFrame.new(one.rackAt + Vector3.new(shift, 0, 0)))
			for k, at in ends do
				local side = if k == 1 then -1 else 1
				local inner = one.rackAt + Vector3.new(shift + side * 0.36 / M, 0, 0)
				join(one.ties[k], inner, at)
				put(one.boots[k], CFrame.new(one.rackAt + Vector3.new(side * 0.27 / M, 0, 0)))
			end
		end
		local diffAt: Vector3 = one.diffAt
		local lean = CFrame.identity
		if one.live then
			diffAt = left.Position:Lerp(right.Position, 0.5)
			local across = right.Position - left.Position
			lean = CFrame.Angles(0, 0, math.atan2(across.Y, across.X))
			for k, hub in { left, right } do
				join(one.tubes[k], hub.Position, diffAt)
				local side = if k == 1 then -1 else 1
				local pad = diffAt + lean * Vector3.new(side * 0.47 / M, 0.06 / M, 0)
				-- Two halves of a pack of leaves, from the axle to the frame ahead of it and behind it.
				for n, hanger in one.hangers[k] do
					local leaf = one.leaves[(k - 1) * 2 + n]
					leaf.Size = Vector3.new((hanger - pad).Magnitude, leaf.Size.Y, leaf.Size.Z)
					join(leaf, hanger, pad)
				end
			end
		end
		if one.diff then
			local to = one.from
			local nose = diffAt + (to - diffAt).Unit * 0.14 / M
			local base = CFrame.new(diffAt) * lean
			put(one.diff.belly, base)
			put(one.diff.cover, base * CFrame.new(0, 0, 0.075 / M) * CFrame.Angles(0, math.rad(90), 0))
			join(one.diff.snout, diffAt, nose)
			-- About three and a half times as fast as the wheels.
			local w = (one.left.wheel.shownAngularVelocity + one.right.wheel.shownAngularVelocity) / 2
			one.turned = ((one.turned or 0) + math.clamp(w * 3.6, -150, 150) * dt) % (2 * math.pi)
			local spin = CFrame.Angles(one.turned, 0, 0)
			local function turning(shaft: any, from: Vector3, till: Vector3)
				local line = lay(from, till, from:Lerp(till, 0.5)) * spin
				local half = (till - from).Magnitude / 2
				put(shaft.tube, line)
				put(shaft.first, line * CFrame.new(-half + 0.05 / M, 0, 0))
				put(shaft.second, line * CFrame.new(half - 0.05 / M, 0, 0))
				put(shaft.weight, line * CFrame.new(half * 0.6, 0.036 / M, 0))
			end
			turning(one.shaft, nose, to)
			if one.ahead then
				turning(one.ahead, one.aheadTo, one.aheadFrom)
				put(one.bearing, CFrame.new(one.aheadTo))
			end
		end
	end
end

return Underbody

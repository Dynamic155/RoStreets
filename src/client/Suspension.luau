--!strict
-- What holds the wheels: a strut with its spring, an arm and, at the back, a drive shaft. Seen through the arches and
-- past a bare nose. Everything hangs from the wheel that is shown, never from the physics.
local Suspension = {}
Suspension.__index = Suspension

local M = 0.28
local COILS = 5
local rgb = Color3.fromRGB
local LAY = CFrame.Angles(0, math.rad(90), 0) -- a cylinder lies along x, a look along -z

type Bar = { part: Part }

local function rod(parent: Instance, radius: number, length: number, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = "Link"
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(length, radius * 2, radius * 2) / M
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

Suspension.rod = rod

-- side: -1 left, 1 right. isDriven: has a shaft. isLive: hangs from a solid axle, which Underbody draws; only the damper
-- is left. rest: m, the strut's length with the car standing.
function Suspension.new(parent: Instance, side: number, isDriven: boolean, isLive: boolean?, rest: number?)
	local tall = (rest or 0.29) / 0.29
	if isLive then
		return setmetatable({
			side = side, coils = {},
			body = rod(parent, 0.030, 0.24, rgb(196, 162, 40), Enum.Material.SmoothPlastic),
			piston = rod(parent, 0.012, 0.24 * tall, rgb(196, 198, 202), Enum.Material.Metal),
			arm = nil, link = nil, shaft = nil,
		}, Suspension) :: any
	end
	local coils = {}
	for i = 1, COILS do
		coils[i] = rod(parent, 0.056 * tall ^ 0.4, 0.013, rgb(206, 158, 38), Enum.Material.SmoothPlastic)
	end
	return setmetatable({
		side = side,
		coils = coils,
		body = rod(parent, 0.027, 0.20 * tall, rgb(34, 35, 38), Enum.Material.SmoothPlastic),
		piston = rod(parent, 0.011, 0.26 * tall, rgb(196, 198, 202), Enum.Material.Metal),
		arm = rod(parent, 0.020 * tall ^ 0.6, 0.36, rgb(52, 52, 55), Enum.Material.Metal),
		link = rod(parent, 0.010, 0.34, rgb(112, 114, 118), Enum.Material.Metal),
		shaft = if isDriven then rod(parent, 0.021, 0.44, rgb(74, 75, 79), Enum.Material.Metal) else nil,
	}, Suspension) :: any
end

function Suspension.destroy(self: any)
	for _, part in self.coils do
		part:Destroy()
	end
	for _, name in { "body", "piston", "arm", "link", "shaft" } do
		if self[name] then
			self[name]:Destroy()
		end
	end
end

local function lay(from: Vector3, to: Vector3, middle: Vector3): CFrame
	return CFrame.lookAt(middle, middle + (to - from)) * LAY
end
Suspension.lay = lay

-- chassis: of the car. mount: where the wheel's strut meets it. hub: the wheel's middle, both within the chassis.
function Suspension.place(self: any, chassis: CFrame, mount: CFrame, hub: CFrame, parts: { BasePart }, frames: { CFrame })
	local inward = -self.side / M
	local function put(part: Part, from: Vector3, to: Vector3, share: number)
		table.insert(parts, part)
		table.insert(frames, chassis * lay(from, to, from:Lerp(to, share)))
	end
	local knuckle = hub.Position + Vector3.new(inward * 0.135, 0.02 / M, 0)
	local top = mount.Position + Vector3.new(inward * 0.20, 0.03 / M, 0)
	local length = (top - knuckle).Magnitude * M
	-- The damper's body stands on the knuckle, its piston hangs from the car; the spring fills the room between.
	put(self.body, knuckle, top, 0.10 / math.max(length, 0.2))
	put(self.piston, knuckle, top, 1 - 0.13 / math.max(length, 0.2))
	local low = math.min(0.13 / math.max(length, 0.2), 0.5)
	for i, coil in self.coils do
		put(coil, knuckle, top, low + (0.97 - low) * (i - 0.5) / COILS)
	end
	if not self.arm then
		return
	end
	local below = hub.Position + Vector3.new(inward * 0.13, -0.10 / M, 0)
	local pivot = Vector3.new(mount.Position.X + inward * 0.50, mount.Position.Y - 0.40 / M, mount.Position.Z)
	put(self.arm, below, pivot, 0.5)
	put(self.link, below + Vector3.new(0, 0.07, 0.11) / M, pivot + Vector3.new(0, 0.05, 0.13) / M, 0.5)
	if self.shaft then
		put(self.shaft, hub.Position + Vector3.new(inward * 0.10, 0, 0), Vector3.new(mount.Position.X + inward * 0.56, mount.Position.Y - 0.29 / M, mount.Position.Z), 0.5)
	end
end

return Suspension

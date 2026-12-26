--!strict
-- Neon tubes under the car, and the light they throw on the road.
local M = 0.28
local Underglow = {}
Underglow.__index = Underglow

local THICK = 0.024 -- m
-- From end to end in metres, in the car's own frame. The heights are those of the underside of the body right there,
-- so half of each tube is sunk into it. These places stay the same whatever bumper, skirts or diffuser is fitted.
local TUBES = {
	{ Vector3.new(-0.74, 0.187, -0.755), Vector3.new(-0.74, 0.193, 0.795) }, { Vector3.new(0.74, 0.187, -0.755), Vector3.new(0.74, 0.193, 0.795) },
	{ Vector3.new(-0.45, 0.173, -1.72), Vector3.new(0.45, 0.173, -1.72) }, { Vector3.new(-0.45, 0.196, 1.58), Vector3.new(0.45, 0.196, 1.58) },
}

-- body: a CarBody. The tubes move with it from then on.
function Underglow.new(body: any)
	local self = setmetatable({ tubes = {} :: { Part }, lights = {} :: { Light } }, Underglow)
	for i, tube in TUBES do
		local part = Instance.new("Part")
		part.Name = "Underglow"
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		local from, to = tube[1], tube[2]
		local way = to - from
		local isLong = math.abs(way.Z) > math.abs(way.X)
		part.Size = (if isLong then Vector3.new(THICK, THICK, way.Magnitude) else Vector3.new(way.Magnitude, THICK, THICK)) / M
		part.Material = Enum.Material.Neon
		part.Transparency = 1
		part.Parent = body.folder
		local light = Instance.new("PointLight")
		light.Range = if i <= 2 then 9 else 7
		light.Brightness = if i <= 2 then 5 else 3
		light.Shadows = false
		light.Enabled = false
		light.Parent = part
		table.insert(self.tubes, part)
		table.insert(self.lights, light)
		table.insert(body.groups.Body, { part = part, offset = CFrame.new((from + to) / 2 / M) * CFrame.Angles(if isLong then -math.atan2(way.Y, way.Z) else 0, 0, 0) })
	end
	return self
end

-- nil turns it off.
function Underglow.set(self: any, color: Color3?)
	for i, part in self.tubes do
		part.Transparency = if color then 0 else 1
		self.lights[i].Enabled = color ~= nil
		if color then
			part.Color, self.lights[i].Color = color, color
		end
	end
end

return Underglow

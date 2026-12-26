--!strict
-- Neon tubes under the car, and the light they throw on the road.
local M = 0.28
local Underglow = {}
Underglow.__index = Underglow

local LOW = 0.150 -- m over the ground
-- Middle and size in metres, in the car's own frame.
local TUBES = {
	{ Vector3.new(-0.70, LOW, 0.02), Vector3.new(0.022, 0.022, 1.55) }, { Vector3.new(0.70, LOW, 0.02), Vector3.new(0.022, 0.022, 1.55) },
	{ Vector3.new(0, LOW + 0.02, -1.98), Vector3.new(0.90, 0.022, 0.022) }, { Vector3.new(0, LOW + 0.03, 1.80), Vector3.new(0.90, 0.022, 0.022) },
}

-- body: a CarBody. The tubes move with it from then on.
function Underglow.new(body: any)
	local self = setmetatable({ tubes = {} :: { Part }, lights = {} :: { Light } }, Underglow)
	for i, tube in TUBES do
		local part = Instance.new("Part")
		part.Name = "Underglow"
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.Size = tube[2] / M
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
		table.insert(body.groups.Body, { part = part, offset = CFrame.new(tube[1] / M) })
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

--!strict
-- Neon tubes under the car, and the light they throw on the road.
local M = 0.28
local Underglow = {}
Underglow.__index = Underglow

local THICK = 0.024 -- m
-- Where they run comes from Shared/Garage/Cars. The heights there are those of the underside of the body right at that
-- spot, so half of each tube is sunk into it. The places stay the same whatever is fitted.

-- body: a CarBody. The tubes move with it from then on.
function Underglow.new(body: any)
	local self = setmetatable({ tubes = {} :: { Part }, lights = {} :: { Light }, color = nil :: Color3?, pattern = nil :: string?, clock = 0, beat = 0, wait = 0 }, Underglow)
	for i, tube in body.spec.tubes do
		local part = Instance.new("Part")
		part.Name = "Underglow"
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		local from, to = Vector3.new(tube[1].x, tube[1].y, tube[1].z), Vector3.new(tube[2].x, tube[2].y, tube[2].z)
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
	self.color = color
	for i, part in self.tubes do
		part.Transparency = if color then 0 else 1
		self.lights[i].Enabled = color ~= nil
		if color then
			part.Color, self.lights[i].Color = color, color
		end
	end
end

-- pattern: from the shelf "underfx" in Shared/Garage/Mods, or nil for a steady light.
function Underglow.show(self: any, pattern: string?)
	if pattern == self.pattern then
		return
	end
	self.pattern = pattern
	for i, light in self.lights do
		light.Brightness = if i <= 2 then 5 else 3
	end
	self:set(self.color)
end

-- Every frame. speed: m/s.
function Underglow.step(self: any, dt: number, speed: number)
	local pattern, color = self.pattern, self.color
	if not pattern or not color then
		return
	end
	self.clock += dt
	self.beat += dt * (0.7 + math.min(speed, 80) / 14)
	-- Twenty times a second is smooth enough.
	self.wait -= dt
	if self.wait > 0 then
		return
	end
	self.wait = 0.05
	local n = #self.tubes
	for i, part in self.tubes do
		local share, hue = 1, color
		if pattern == "underfx.breathe" then
			share = 0.18 + 0.82 * (0.5 - 0.5 * math.cos(self.clock * 1.9))
		elseif pattern == "underfx.chase" then
			-- The tubes are left, right, front and back; the light goes round.
			local place = ({ 0, 2, 1, 3 })[(i - 1) % 4 + 1] / 4
			share = 0.12 + 0.88 * math.max(0, 1 - 2.4 * ((self.clock * 1.1 - place) % 1))
		elseif pattern == "underfx.speed" then
			local t = self.beat % 1
			share = 0.2 + 0.8 * math.max(math.exp(-t * 9), 0.75 * math.exp(-math.abs(t - 0.24) * 14))
		elseif pattern == "underfx.rainbow" then
			hue = Color3.fromHSV((self.clock * 0.22 + i / n * 0.35) % 1, 0.85, 1)
		end
		local shown = Color3.new(0.03, 0.03, 0.03):Lerp(hue, share)
		part.Color = shown
		self.lights[i].Color = hue
		self.lights[i].Brightness = (if i <= 2 then 5 else 3) * share
	end
end

return Underglow

--!strict
-- The light of the lamps along the road. Far away they only shine by themselves, near by they light the ground, and
-- the few nearest throw shadows: a car that passes under them is swept by its own. What that costs is watched, and the
-- shadows go when a device cannot keep up.
local UserInputService = game:GetService("UserInputService")
local Quality = require("./Quality")

local Lamps = {}

local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local REACH = if isPhone then 260 else 640 -- studs: lit within
local SHADOWS = if isPhone then 0 else 3 -- how many throw them
local CLOSE = 150 -- studs: and from no further than this
local SLOW, FAST = 1 / 42, 1 / 54 -- s a frame: too slow for shadows, and fast enough to try again
local EVERY = 0.2

local all: { [Light]: BasePart } = {}
local shaded: { [Light]: boolean } = {}
local wait, pace, rest = 0, 1 / 60, 0
Lamps.shadows = SHADOWS

function Lamps.add(light: Light, part: BasePart)
	-- The bulb would stand in its own light.
	part.CastShadow = false
	light.Enabled, light.Shadows = false, false
	all[light] = part
end

function Lamps.remove(light: Light)
	all[light], shaded[light] = nil, nil
end

-- Every frame. at: what to light, the car.
function Lamps.update(dt: number, at: Vector3)
	pace += (math.min(dt, 0.1) - pace) * 0.02
	wait -= dt
	if wait > 0 then
		return
	end
	wait = EVERY
	rest -= EVERY
	local most = if Quality.share >= 1 then SHADOWS elseif Quality.share > 0.5 then math.min(SHADOWS, 1) else 0
	Lamps.shadows = math.min(Lamps.shadows, most)
	if pace > SLOW and Lamps.shadows > 0 then
		Lamps.shadows, rest = 0, 60
	elseif pace < FAST and Lamps.shadows < most and rest <= 0 then
		-- One at a time, to see how it goes.
		Lamps.shadows, rest = Lamps.shadows + 1, 5
	end
	local near: { { light: Light, away: number } } = {}
	for light, part in all do
		local away = (part.CFrame.Position - at).Magnitude
		-- A little further to go out than to come on, so that none flickers.
		local isOn = away < REACH + (if light.Enabled then 40 else 0)
		if light.Enabled ~= isOn then
			light.Enabled = isOn
		end
		if away < CLOSE then
			table.insert(near, { light = light, away = away - (if shaded[light] then 12 else 0) })
		end
	end
	table.sort(near, function(a: { away: number }, b: { away: number })
		return a.away < b.away
	end)
	local now: { [Light]: boolean } = {}
	for i = 1, math.min(Lamps.shadows, #near) do
		now[near[i].light] = true
	end
	for light in shaded do
		if not now[light] then
			light.Shadows = false
		end
	end
	for light in now do
		if not light.Shadows then
			light.Shadows = true
		end
	end
	shaded = now
end

return Lamps

--!strict
-- The light: the times of day, a day that passes, what rain does to it, and the lamps of the workshop.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Clock = require(ReplicatedStorage:WaitForChild("Shared").Day.Clock)

local Sky = {}
local rgb = Color3.fromRGB
local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

export type Look = { [string]: { [string]: any } }

Sky.NIGHT = 2
Sky.names = { [0] = "Day", [1] = "Sunset", [2] = "Night", [3] = "Morning", [4] = "Passing day" }

-- Shadows are lit by the sky itself (EnvironmentDiffuseScale), so the flat ambient on top is kept low: that is what
-- gives walls and cars their shape.
local LOOKS: { [number]: Look } = {
	[0] = {
		Lighting = { ClockTime = 15.4, Brightness = 3.3, ExposureCompensation = 0, ShadowSoftness = 0.15, Ambient = rgb(36, 39, 46), OutdoorAmbient = rgb(60, 65, 76), ColorShift_Top = rgb(22, 14, 2), EnvironmentDiffuseScale = 0.9, EnvironmentSpecularScale = 1 },
		Atmosphere = { Density = 0.31, Offset = 0.22, Haze = 0.9, Glare = 0.12, Color = rgb(196, 206, 220), Decay = rgb(112, 122, 140) },
		BloomEffect = { Intensity = 0.35, Size = 24, Threshold = 2.1 },
		ColorCorrectionEffect = { Brightness = 0, Contrast = 0.13, Saturation = 0.15, TintColor = rgb(255, 250, 241) },
		SunRaysEffect = { Intensity = 0.035, Spread = 0.45 },
		Clouds = { Cover = 0.52, Density = 0.62, Color = rgb(245, 247, 250) },
	},
	[1] = {
		Lighting = { ClockTime = 17.45, Brightness = 2.7, ExposureCompensation = 0.05, ShadowSoftness = 0.25, Ambient = rgb(38, 34, 40), OutdoorAmbient = rgb(70, 66, 88), ColorShift_Top = rgb(78, 36, 4), EnvironmentDiffuseScale = 0.8, EnvironmentSpecularScale = 1 },
		Atmosphere = { Density = 0.35, Offset = 0.15, Haze = 1.9, Glare = 0.5, Color = rgb(236, 176, 132), Decay = rgb(162, 84, 62) },
		BloomEffect = { Intensity = 0.55, Size = 30, Threshold = 1.9 },
		ColorCorrectionEffect = { Brightness = 0.01, Contrast = 0.16, Saturation = 0.18, TintColor = rgb(255, 236, 214) },
		SunRaysEffect = { Intensity = 0.13, Spread = 0.85 },
		Clouds = { Cover = 0.6, Density = 0.5, Color = rgb(255, 206, 176) },
	},
	[2] = {
		Lighting = { ClockTime = 21.5, Brightness = 1.7, ExposureCompensation = 0.4, ShadowSoftness = 0.3, Ambient = rgb(15, 18, 31), OutdoorAmbient = rgb(39, 48, 80), ColorShift_Top = rgb(0, 0, 0), EnvironmentDiffuseScale = 0.5, EnvironmentSpecularScale = 0.8 },
		Atmosphere = { Density = 0.32, Offset = 0.05, Haze = 1.2, Glare = 0, Color = rgb(58, 66, 102), Decay = rgb(28, 30, 54) },
		BloomEffect = { Intensity = 0.75, Size = 30, Threshold = 1.5 },
		ColorCorrectionEffect = { Brightness = 0.01, Contrast = 0.15, Saturation = 0.15, TintColor = rgb(238, 242, 255) },
		SunRaysEffect = { Intensity = 0, Spread = 0.5 },
		Clouds = { Cover = 0.36, Density = 0.35, Color = rgb(74, 82, 108) },
	},
	[3] = {
		Lighting = { ClockTime = 7.0, Brightness = 2.5, ExposureCompensation = 0.05, ShadowSoftness = 0.4, Ambient = rgb(38, 42, 50), OutdoorAmbient = rgb(74, 80, 92), ColorShift_Top = rgb(50, 26, 6), EnvironmentDiffuseScale = 0.9, EnvironmentSpecularScale = 1 },
		Atmosphere = { Density = 0.38, Offset = 0.1, Haze = 2.1, Glare = 0.35, Color = rgb(214, 214, 214), Decay = rgb(142, 126, 118) },
		BloomEffect = { Intensity = 0.5, Size = 28, Threshold = 1.9 },
		ColorCorrectionEffect = { Brightness = 0.01, Contrast = 0.11, Saturation = 0.12, TintColor = rgb(255, 244, 229) },
		SunRaysEffect = { Intensity = 0.10, Spread = 0.75 },
		Clouds = { Cover = 0.68, Density = 0.42, Color = rgb(250, 236, 226) },
	},
}

-- When a passing day looks like which of them; between two hours it goes from one to the other.
local HOURS: { { number } } = { { 0, 2 }, { 5.3, 2 }, { 6.5, 3 }, { 7.6, 3 }, { 10, 0 }, { 15.8, 0 }, { 16.9, 1 }, { 18, 1 }, { 18.9, 2 }, { 24, 2 } }

-- A sky full of rain: everything from here, shares of what it would be otherwise from there.
local GREY = { Atmosphere = rgb(150, 158, 168), Decay = rgb(96, 102, 112), Clouds = rgb(118, 124, 134) }

-- Lamps only: no sun, no sky, nothing that glows by itself but the tubes.
local INSIDE: Look = {
	Lighting = { ClockTime = 0, Brightness = 0, ExposureCompensation = 0, ShadowSoftness = 0.2, Ambient = rgb(72, 69, 66), OutdoorAmbient = rgb(84, 80, 76), ColorShift_Top = rgb(0, 0, 0), EnvironmentDiffuseScale = 0.1, EnvironmentSpecularScale = 0.55 },
	Atmosphere = { Density = 0, Offset = 0, Haze = 0, Glare = 0 },
	BloomEffect = { Intensity = 0.22, Size = 18, Threshold = 2.4 },
	ColorCorrectionEffect = { Brightness = 0, Contrast = 0.10, Saturation = 0.06, TintColor = rgb(255, 250, 242) },
	SunRaysEffect = { Intensity = 0, Spread = 0.5 },
}

Sky.INSIDE = INSIDE
Sky.time = 0 -- which of the four it is right now
Sky.isInside = false
-- In a room, or for a first drive, the time may be another one than the player has set.
local mode = 0 -- one of the four, or Clock.PASSING
local rain, wet = 0, 0
local since, takes, before = 0, 0, nil :: Look? -- a change that is going on: how long already, how long in all, and from what
local wait = 0
local EVERY = 0.12 -- s between two looks at the clock

-- What the eye adds to the exposure, see Sky.update.
local eye = 0
local OPEN = 0.6 -- as far as an eye opens in a tunnel by day

local function mix(a: any, b: any, t: number): any
	if type(a) == "number" then
		return a + (b - a) * t
	end
	return a:Lerp(b, t)
end

local function between(a: Look, b: Look, t: number): Look
	if t <= 0 then
		return a
	elseif t >= 1 then
		return b
	end
	local out: Look = {}
	for class, goal in a do
		local other, made = b[class], {}
		for name, value in goal do
			made[name] = mix(value, other[name], t)
		end
		out[class] = made
	end
	return out
end

Sky.between = between

local function now(): number
	return workspace:GetServerTimeNow()
end

-- What it should look like outside at this moment, before any rain.
local function clear(): Look
	if mode ~= Clock.PASSING then
		return LOOKS[mode]
	end
	local hour = Clock.hour(now())
	local look = LOOKS[2]
	for i = 1, #HOURS - 1 do
		local a, b = HOURS[i], HOURS[i + 1]
		if hour >= a[1] and hour <= b[1] then
			look = between(LOOKS[a[2]], LOOKS[b[2]], (hour - a[1]) / (b[1] - a[1]))
			break
		end
	end
	local passing = table.clone(look)
	passing.Lighting = table.clone(look.Lighting)
	passing.Lighting.ClockTime = hour
	return passing
end

local function wetter(look: Look): Look
	if rain < 0.01 and wet < 0.01 then
		return look
	end
	local cloud = math.max(rain, wet * 0.45)
	local isDark = look.Lighting.Brightness < 2
	local out: Look = {}
	for class, goal in look do
		out[class] = table.clone(goal)
	end
	local l, a, c, s = out.Lighting, out.Atmosphere, out.Clouds, out.SunRaysEffect
	l.Brightness *= 1 - 0.62 * cloud
	l.ShadowSoftness += (0.75 - l.ShadowSoftness) * cloud
	l.ExposureCompensation += (if isDark then 0.06 else 0.16) * cloud
	l.ColorShift_Top = l.ColorShift_Top:Lerp(rgb(0, 0, 0), cloud)
	a.Density += 0.13 * cloud
	a.Haze += 1.3 * cloud
	a.Glare *= 1 - cloud
	a.Offset *= 1 - 0.7 * cloud
	local gloom = if isDark then 0.25 else 0.8
	a.Color = a.Color:Lerp(GREY.Atmosphere, gloom * cloud)
	a.Decay = a.Decay:Lerp(GREY.Decay, gloom * cloud)
	c.Cover += (0.97 - c.Cover) * cloud
	c.Density += (0.92 - c.Density) * cloud
	c.Color = c.Color:Lerp(if isDark then rgb(48, 52, 64) else GREY.Clouds, cloud)
	s.Intensity *= 1 - cloud
	out.ColorCorrectionEffect.Saturation -= 0.13 * cloud
	-- Wet things glitter.
	out.BloomEffect.Intensity += 0.12 * wet
	return out
end

local function targetOf(class: string): any
	return if class == "Lighting" then Lighting elseif class == "Clouds" then workspace.Terrain:FindFirstChildOfClass("Clouds") else Lighting:FindFirstChildOfClass(class :: any)
end

local targets: { [string]: any } = {}
local shown: Look? = nil -- as it was last set, without the eye
local function apply(look: Look)
	local last = shown
	for class, goal in look do
		local target = targets[class] or targetOf(class)
		if target then
			targets[class] = target
			local old: any = if last then last[class] else nil
			for name, value in goal do
				if not old or old[name] ~= value then
					target[name] = value
				end
			end
		end
	end
	shown = look
	if eye ~= 0 then
		Lighting.ExposureCompensation = look.Lighting.ExposureCompensation + eye
	end
end

local function outside(): Look
	return wetter(clear())
end

-- Light of somebody's own making, until the next time indoors or outside. For the opening film.
function Sky.put(look: Look)
	eye, before = 0, nil
	apply(look)
end

-- time: as in Options. In the workshop it only counts from the next time outside.
function Sky.set(time: number, seconds: number?)
	local new = if LOOKS[time] or time == Clock.PASSING then time else 0
	if not Sky.isInside and new ~= mode and seconds and seconds > 0 then
		before, since, takes = shown or outside(), 0, seconds
	elseif new ~= mode then
		before = nil
	end
	mode = new
	Sky.time = if mode == Clock.PASSING then Clock.phase(Clock.hour(now())) else mode
	if not Sky.isInside and not before then
		apply(outside())
	end
end

-- How hard it rains and how wet everything is, 0 to 1.
function Sky.weather(newRain: number, newWet: number)
	rain, wet = newRain, newWet
end

function Sky.indoors(isInside: boolean)
	Sky.isInside = isInside
	eye, before = 0, nil
	shown = nil
	apply(if isInside then INSIDE else outside())
end

-- Every frame on the road. Out of the sun into a tunnel the eye takes a moment to open, and out again the day is
-- glaring until it has closed.
function Sky.update(dt: number, isUnder: boolean)
	if Sky.isInside then
		return
	end
	local goal = if isUnder and Sky.time ~= Sky.NIGHT then OPEN else 0
	local was = eye
	eye += (goal - eye) * (1 - math.exp(-(if goal > eye then 1.1 else 1.7) * dt))
	if math.abs(goal - eye) < 0.004 then
		eye = goal
	end
	wait -= dt
	since += dt
	if wait <= 0 or before then
		wait = EVERY
		if mode == Clock.PASSING then
			Sky.time = Clock.phase(Clock.hour(now()))
		end
		local look = outside()
		local from = before
		if from then
			local t = math.clamp(since / takes, 0, 1)
			look = between(from, look, t * t * (3 - 2 * t))
			if t >= 1 then
				before = nil
			end
		end
		apply(look)
	end
	if eye ~= was and shown then
		Lighting.ExposureCompensation = (shown :: Look).Lighting.ExposureCompensation + eye
	end
end

-- Phones do without what costs most.
if isPhone then
	for _, class in { "SunRaysEffect" } do
		local effect = Lighting:FindFirstChildOfClass(class :: any) :: any
		if effect then
			effect.Enabled = false
		end
	end
end

return Sky

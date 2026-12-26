--!strict
-- The light: four times of day outside, and the lamps of the workshop.
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Sky = {}
local rgb = Color3.fromRGB
local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

type Look = { [string]: { [string]: any } }

Sky.NIGHT = 2
Sky.names = { [0] = "Day", [1] = "Sunset", [2] = "Night", [3] = "Morning" }

-- Shadows are lit by the sky itself (EnvironmentDiffuseScale), so the flat ambient on top is kept low: that is what
-- gives walls and cars their shape.
local LOOKS: { [number]: Look } = {
	[0] = {
		Lighting = { ClockTime = 14.6, Brightness = 3.1, ExposureCompensation = 0, Ambient = rgb(46, 48, 54), OutdoorAmbient = rgb(66, 70, 80), ColorShift_Top = rgb(18, 12, 2), EnvironmentDiffuseScale = 0.9, EnvironmentSpecularScale = 1 },
		Atmosphere = { Density = 0.31, Offset = 0.22, Haze = 0.9, Glare = 0.12, Color = rgb(196, 206, 220), Decay = rgb(112, 122, 140) },
		BloomEffect = { Intensity = 0.35, Size = 24, Threshold = 2.1 },
		ColorCorrectionEffect = { Brightness = 0, Contrast = 0.09, Saturation = 0.12, TintColor = rgb(255, 251, 244) },
		SunRaysEffect = { Intensity = 0.035, Spread = 0.45 },
	},
	[1] = {
		Lighting = { ClockTime = 17.45, Brightness = 2.7, ExposureCompensation = 0.05, Ambient = rgb(46, 40, 44), OutdoorAmbient = rgb(80, 68, 74), ColorShift_Top = rgb(60, 28, 0), EnvironmentDiffuseScale = 0.8, EnvironmentSpecularScale = 1 },
		Atmosphere = { Density = 0.35, Offset = 0.15, Haze = 1.9, Glare = 0.5, Color = rgb(228, 180, 146), Decay = rgb(150, 88, 70) },
		BloomEffect = { Intensity = 0.55, Size = 30, Threshold = 1.9 },
		ColorCorrectionEffect = { Brightness = 0, Contrast = 0.10, Saturation = 0.10, TintColor = rgb(255, 240, 224) },
		SunRaysEffect = { Intensity = 0.09, Spread = 0.8 },
	},
	[2] = {
		Lighting = { ClockTime = 23.2, Brightness = 1.7, ExposureCompensation = 0.35, Ambient = rgb(20, 22, 32), OutdoorAmbient = rgb(42, 48, 70), ColorShift_Top = rgb(0, 0, 0), EnvironmentDiffuseScale = 0.5, EnvironmentSpecularScale = 0.8 },
		Atmosphere = { Density = 0.32, Offset = 0.05, Haze = 1.2, Glare = 0, Color = rgb(58, 66, 92), Decay = rgb(26, 30, 46) },
		BloomEffect = { Intensity = 0.75, Size = 30, Threshold = 1.5 },
		ColorCorrectionEffect = { Brightness = 0.01, Contrast = 0.10, Saturation = 0.08, TintColor = rgb(236, 241, 255) },
		SunRaysEffect = { Intensity = 0, Spread = 0.5 },
	},
	[3] = {
		Lighting = { ClockTime = 7.0, Brightness = 2.5, ExposureCompensation = 0.05, Ambient = rgb(44, 48, 56), OutdoorAmbient = rgb(74, 80, 92), ColorShift_Top = rgb(34, 20, 4), EnvironmentDiffuseScale = 0.9, EnvironmentSpecularScale = 1 },
		Atmosphere = { Density = 0.38, Offset = 0.1, Haze = 2.1, Glare = 0.35, Color = rgb(214, 214, 214), Decay = rgb(142, 126, 118) },
		BloomEffect = { Intensity = 0.5, Size = 28, Threshold = 1.9 },
		ColorCorrectionEffect = { Brightness = 0, Contrast = 0.06, Saturation = 0.06, TintColor = rgb(255, 247, 236) },
		SunRaysEffect = { Intensity = 0.07, Spread = 0.7 },
	},
}

-- Lamps only: no sun, no sky, nothing that glows by itself but the tubes.
local INSIDE: Look = {
	Lighting = { ClockTime = 0, Brightness = 0, ExposureCompensation = 0, Ambient = rgb(84, 80, 76), OutdoorAmbient = rgb(84, 80, 76), ColorShift_Top = rgb(0, 0, 0), EnvironmentDiffuseScale = 0.1, EnvironmentSpecularScale = 0.3 },
	Atmosphere = { Density = 0, Offset = 0, Haze = 0, Glare = 0 },
	BloomEffect = { Intensity = 0.22, Size = 18, Threshold = 2.4 },
	ColorCorrectionEffect = { Brightness = 0, Contrast = 0.10, Saturation = 0.06, TintColor = rgb(255, 250, 242) },
	SunRaysEffect = { Intensity = 0, Spread = 0.5 },
}

Sky.time = 0
Sky.isInside = false

local function apply(look: Look, seconds: number)
	for class, goal in look do
		local target: Instance? = if class == "Lighting" then Lighting else Lighting:FindFirstChildOfClass(class :: any)
		if not target then
			continue
		end
		if seconds > 0 then
			TweenService:Create(target, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), goal):Play()
		else
			for name, value in goal do
				(target :: any)[name] = value
			end
		end
	end
end

-- time: as in Options. In the workshop it only counts from the next time outside.
function Sky.set(time: number, seconds: number?)
	Sky.time = if LOOKS[time] then time else 0
	if not Sky.isInside then
		apply(LOOKS[Sky.time], seconds or 0)
	end
end

function Sky.indoors(isInside: boolean)
	Sky.isInside = isInside
	apply(if isInside then INSIDE else LOOKS[Sky.time], 0)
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

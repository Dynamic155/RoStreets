--!strict
-- The light of the opening film: a dark garage, a wet night, the glow of the last of the day over the city, and in the
-- end exactly what the main menu looks like.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Timeline = require(ReplicatedStorage:WaitForChild("Shared").Film.Timeline)
local Sky = require("../Sky")

local Light = {}
local rgb = Color3.fromRGB

type Look = Sky.Look

local DARK: Look = {
	Lighting = { ClockTime = 24, Brightness = 0, ExposureCompensation = -0.1, ShadowSoftness = 0.3, Ambient = rgb(19, 21, 29), OutdoorAmbient = rgb(24, 27, 38), ColorShift_Top = rgb(0, 0, 0), EnvironmentDiffuseScale = 0.12, EnvironmentSpecularScale = 0.7 },
	Atmosphere = { Density = 0.30, Offset = 0.1, Haze = 1.6, Glare = 0, Color = rgb(74, 74, 104), Decay = rgb(44, 40, 66) },
	BloomEffect = { Intensity = 0.42, Size = 22, Threshold = 1.7 },
	ColorCorrectionEffect = { Brightness = 0, Contrast = 0.16, Saturation = 0.04, TintColor = rgb(236, 242, 255) },
	SunRaysEffect = { Intensity = 0, Spread = 0.5 },
	Clouds = { Cover = 0.55, Density = 0.4, Color = rgb(70, 66, 96) },
}
local STREET: Look = {
	Lighting = { ClockTime = 20.5, Brightness = 1.3, ExposureCompensation = 0.32, ShadowSoftness = 0.3, Ambient = rgb(18, 20, 30), OutdoorAmbient = rgb(40, 45, 68), ColorShift_Top = rgb(0, 0, 0), EnvironmentDiffuseScale = 0.45, EnvironmentSpecularScale = 0.9 },
	Atmosphere = { Density = 0.33, Offset = 0.06, Haze = 1.7, Glare = 0, Color = rgb(74, 76, 108), Decay = rgb(40, 38, 62) },
	BloomEffect = { Intensity = 0.62, Size = 26, Threshold = 1.55 },
	ColorCorrectionEffect = { Brightness = 0.01, Contrast = 0.14, Saturation = 0.12, TintColor = rgb(240, 242, 255) },
	SunRaysEffect = { Intensity = 0, Spread = 0.5 },
	Clouds = { Cover = 0.55, Density = 0.4, Color = rgb(70, 66, 96) },
}
-- Under the mountain only the lamps count.
local UNDER: Look = {
	Lighting = { ClockTime = 20.0, Brightness = 0.9, ExposureCompensation = 0.18, ShadowSoftness = 0.25, Ambient = rgb(28, 25, 24), OutdoorAmbient = rgb(40, 38, 44), ColorShift_Top = rgb(0, 0, 0), EnvironmentDiffuseScale = 0.3, EnvironmentSpecularScale = 0.9 },
	Atmosphere = { Density = 0.30, Offset = 0.05, Haze = 1.6, Glare = 0, Color = rgb(120, 94, 100), Decay = rgb(60, 48, 70) },
	BloomEffect = { Intensity = 0.7, Size = 28, Threshold = 1.5 },
	ColorCorrectionEffect = { Brightness = 0.01, Contrast = 0.15, Saturation = 0.10, TintColor = rgb(255, 244, 228) },
	SunRaysEffect = { Intensity = 0, Spread = 0.5 },
	Clouds = { Cover = 0.5, Density = 0.4, Color = rgb(110, 84, 104) },
}
-- Deep blue and violet above, and a warm line along the horizon. Thinner air, to see how far it goes.
local WIDE: Look = {
	Lighting = { ClockTime = 18.5, Brightness = 1.35, ExposureCompensation = 0.36, ShadowSoftness = 0.4, Ambient = rgb(30, 28, 42), OutdoorAmbient = rgb(66, 60, 92), ColorShift_Top = rgb(26, 10, 0), EnvironmentDiffuseScale = 0.55, EnvironmentSpecularScale = 1 },
	Atmosphere = { Density = 0.21, Offset = 0.12, Haze = 1.9, Glare = 0.3, Color = rgb(98, 82, 120), Decay = rgb(50, 50, 106) },
	BloomEffect = { Intensity = 0.7, Size = 30, Threshold = 1.5 },
	ColorCorrectionEffect = { Brightness = 0.01, Contrast = 0.13, Saturation = 0.16, TintColor = rgb(255, 246, 246) },
	SunRaysEffect = { Intensity = 0, Spread = 0.5 },
	Clouds = { Cover = 0.5, Density = 0.4, Color = rgb(130, 96, 124) },
}
local WORKS: Look = {
	Lighting = { ClockTime = 19.4, Brightness = 1.3, ExposureCompensation = 0.32, ShadowSoftness = 0.3, Ambient = rgb(24, 22, 30), OutdoorAmbient = rgb(48, 46, 66), ColorShift_Top = rgb(0, 0, 0), EnvironmentDiffuseScale = 0.45, EnvironmentSpecularScale = 0.9 },
	Atmosphere = { Density = 0.30, Offset = 0.08, Haze = 1.9, Glare = 0.1, Color = rgb(94, 78, 110), Decay = rgb(52, 48, 84) },
	BloomEffect = { Intensity = 0.55, Size = 26, Threshold = 1.6 },
	ColorCorrectionEffect = { Brightness = 0, Contrast = 0.14, Saturation = 0.12, TintColor = rgb(255, 246, 236) },
	SunRaysEffect = { Intensity = 0, Spread = 0.5 },
	Clouds = { Cover = 0.5, Density = 0.4, Color = rgb(110, 84, 104) },
}

local line: Timeline.Line? = nil
local own: any = {}

function own.Lerp(a: any, b: any, t: number): any
	return setmetatable({ look = Sky.between(a.look, b.look, t) }, { __index = own })
end
local function of(look: Look): any
	return setmetatable({ look = look }, { __index = own })
end

-- t: the time of the film.
function Light.at(t: number): Look
	local way = line
	if not way then
		-- The menu has neither clouds nor air, and midnight at the other end of the day.
		local menu = table.clone(Sky.INSIDE)
		menu.Lighting = table.clone(menu.Lighting)
		menu.Lighting.ClockTime = 24
		menu.Clouds = DARK.Clouds
		menu.Atmosphere = table.clone(menu.Atmosphere)
		menu.Atmosphere.Color, menu.Atmosphere.Decay = DARK.Atmosphere.Color, DARK.Atmosphere.Decay
		way = Timeline.line({
			{ 1.2, of(DARK) }, { 3.7, of(STREET) }, { 9.9, of(STREET) }, { 10.6, of(UNDER) }, { 11.55, of(UNDER) }, { 12.25, of(WIDE) }, { 13.2, of(WIDE) }, { 14.1, of(WORKS) }, { 15.3, of(WORKS) }, { 16.7, of(menu) },
		})
		line = way
	end
	return (way :: Timeline.Line)(t).look
end

function Light.update(t: number)
	Sky.put(Light.at(t))
end

return Light

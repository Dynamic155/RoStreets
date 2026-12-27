--!strict
-- When it rains and how wet the road is. Worked out from the server's clock alone, so that everybody in a room gets
-- wet at the same moment. No Roblox calls.
local Weather = {}

Weather.DRY, Weather.CHANGING, Weather.RAIN = 0, 1, 2

local SPELL = 600 -- s: in each of these it rains once, or not at all
local SHARE = 0.6 -- of them in which it does
local RAMP = 25 -- s until it pours, and until it has stopped
local SOAK, DRYING = 40, 110 -- s until the road is wet, and until it is dry again

-- Any whole number to somewhere between 0 and 1.
local function dice(n: number, k: number): number
	local x = math.sin(n * 127.1 + k * 311.7) * 43758.5453
	return x - math.floor(x)
end

-- mode: one of the three above. now: the server's time. Returns how hard it rains and how wet the road is, 0 to 1.
function Weather.at(mode: number, now: number): (number, number)
	if mode == Weather.RAIN then
		return 0.78 + 0.22 * math.sin(now * 2 * math.pi / 97), 1
	elseif mode ~= Weather.CHANGING then
		return 0, 0
	end
	local spell = math.floor(now / SPELL)
	local t = now - spell * SPELL
	if dice(spell, 1) > SHARE then
		return 0, 0
	end
	local from = 60 + 120 * dice(spell, 2)
	local to = from + 150 + 130 * dice(spell, 3)
	local hard = 0.5 + 0.5 * dice(spell, 4)
	local rain = hard * math.clamp(math.min((t - from) / RAMP, (to - t) / RAMP), 0, 1)
	local soaked = math.clamp((math.min(t, to) - from) / SOAK, 0, 1) * (0.7 + 0.3 * hard)
	return rain, soaked * (1 - math.clamp((t - to) / DRYING, 0, 1))
end

-- What is left of the grip. isRoad: asphalt, not grass or gravel, which cannot get much worse.
function Weather.grip(wet: number, isRoad: boolean): number
	return 1 - (if isRoad then 0.22 else 0.12) * wet
end

-- What driving in it is worth on top.
function Weather.pay(rain: number, wet: number): number
	return if rain > 0.25 or wet > 0.6 then 1.15 else 1
end

return Weather

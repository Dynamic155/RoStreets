--!strict
-- A day that passes, by the server's clock. No Roblox calls.
local Clock = {}

Clock.PASSING = 4 -- as a time of day in Options and Rules
local LIGHT, DARK = 840, 420 -- s from six in the morning to half past six, and the rest

-- The hour of a passing day, 0 to 24.
function Clock.hour(now: number): number
	local t = now % (LIGHT + DARK)
	return if t < LIGHT then 6 + 12.5 * t / LIGHT else (18.5 + 11.5 * (t - LIGHT) / DARK) % 24
end

-- Which of the four times of day an hour belongs to: 0 day, 1 sunset, 2 night, 3 morning.
function Clock.phase(hour: number): number
	return if hour < 5.8 or hour >= 18.6 then 2 elseif hour < 9 then 3 elseif hour < 16.6 then 0 else 1
end

return Clock

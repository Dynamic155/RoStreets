--!strict
-- A day that passes, by the server's clock. No Roblox calls.
local Clock = {}

Clock.PASSING = 4 -- as a time of day in Options and Rules
-- When it is what time, in s: the two hours with the best light go by slowly, the middle of the day faster.
local TIMES: { { number } } = { { 0, 6 }, { 200, 8 }, { 500, 16 }, { 840, 18.5 }, { 1260, 30 } }
Clock.ROUND = 1260 -- s

-- The hour of a passing day, 0 to 24.
function Clock.hour(now: number): number
	local t = now % Clock.ROUND
	for i = 1, #TIMES - 1 do
		local a, b = TIMES[i], TIMES[i + 1]
		if t < b[1] then
			return (a[2] + (b[2] - a[2]) * (t - a[1]) / (b[1] - a[1])) % 24
		end
	end
	return 6
end

-- Which of the four times of day an hour belongs to: 0 day, 1 sunset, 2 night, 3 morning.
function Clock.phase(hour: number): number
	return if hour < 5.8 or hour >= 18.6 then 2 elseif hour < 9 then 3 elseif hour < 16.6 then 0 else 1
end

return Clock

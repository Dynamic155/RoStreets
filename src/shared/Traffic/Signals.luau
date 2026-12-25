--!strict
-- Traffic lights. Every crossing keeps the same time, so nothing has to be sent.
local Signals = {}

-- Green one way, then the other, with amber and a moment of red for all in between.
local CYCLE: { { any } } = { { "Green", 11 }, { "Amber", 3 }, { "Red", 1.5 } }
local HALF = 15.5

-- "Green", "Amber" or "Red" for traffic on an arm of a crossing. Arms 0 and 2 lie along the road.
function Signals.at(arm: number, now: number): string
	local t = now % (HALF * 2)
	if (t < HALF) ~= (arm % 2 == 0) then
		return "Red"
	end
	t %= HALF
	for _, c in CYCLE do
		if t < c[2] then
			return c[1]
		end
		t -= c[2]
	end
	return "Red"
end

return Signals

--!strict
-- The numbers Roblox gave our own effect pictures when they were uploaded. While one is 0, the effect looks the way it
-- did with the picture Roblox brings along. They are drawn by tools/effects.py.
return {
	smoke = 0, -- 64 pictures in one, 8 by 8: a puff that swells and thins out
	flame = 0, -- the same of a ball of fire that tears open
	glow = 0, -- a soft round light
} :: { [string]: number }

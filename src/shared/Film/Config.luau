--!strict
-- Everything about the opening film that somebody may want to change without reading the rest. Times are in seconds.
local Config = {
	seconds = 19.5, -- how long it takes. The film is drawn for 19.5; another number plays all of it faster or slower.
	playsByItself = true, -- once for every player, on their first visit
	version = 1, -- one higher, up to 9, shows it to everybody once more
	quality = 0, -- 0: as the device can, 1: everything, 2: the light version
	shake = 1, -- how much the camera shakes, 0 to 1. The player's own setting counts as well.
	lag = 1, -- how far the camera falls behind when the car leaps ahead
	skipAfter = 0.8, -- s until the button to skip it shows. Space works from the start.

	-- How many of everything, for a computer and for a phone.
	full = { rivals = true, arms = true, rain = 3, splash = 260, spray = 8, strands = 14, streaks = 34, dots = 90, drops = 46, smoke = 1, city = 1 },
	light = { rivals = false, arms = false, rain = 1, splash = 0, spray = 3, strands = 7, streaks = 10, dots = 30, drops = 0, smoke = 0.5, city = 0.45 },
}

export type Amount = typeof(Config.full)

return Config

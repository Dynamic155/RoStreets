--!strict
-- What to look for in Roblox's free library while a sound of our own is missing.
-- search: tried in order. words: good in a title, bad: rules it out. speed and volume: to make it fit.
local Engines = require("./Engines")

export type Find = { search: { string }, from: number, to: number, words: { string }, bad: { string }?, speed: number?, volume: number? }

local LOOP = { "start", "stop", "pass", "approach", "away", "door", "horn", "crash", "music", "song", "skid", "remix", "phonk", "voice" }
local ONCE = { "music", "song", "remix", "phonk", "voice", "loop", "ambience" }

local Finds: { [string]: Find } = {
	on3 = { search = { "car engine loop", "race car engine loop", "engine loop" }, from = 1.5, to = 90, words = { "engine", "loop", "car", "constant", "steady", "interior" }, bad = LOOP },
	off1 = { search = { "car engine idle loop", "car idle", "engine idle" }, from = 1.5, to = 120, words = { "idle", "loop", "car", "engine" }, bad = LOOP },
	start = { search = { "car engine start", "car ignition" }, from = 0.6, to = 6, words = { "start", "engine", "car", "ignition" }, bad = ONCE },
	screech = { search = { "tire screech loop", "tire screech", "tire skid" }, from = 1, to = 20, words = { "screech", "squeal", "skid", "tire", "loop" }, bad = { "crash", "music", "engine", "dirt", "gravel" } },
	dirt = { search = { "gravel driving loop", "tires on gravel", "gravel loop" }, from = 1.5, to = 90, words = { "gravel", "dirt", "tire", "loop" }, bad = { "footstep", "walk", "music", "run" } },
	road = { search = { "car interior driving loop", "road noise", "highway driving interior" }, from = 4, to = 180, words = { "interior", "driving", "road", "tire", "loop" }, bad = { "music", "horn", "siren" } },
	wind = { search = { "wind rushing loop", "wind loop", "strong wind" }, from = 3, to = 180, words = { "wind", "rush", "loop", "strong" }, bad = { "music", "chime", "bell", "howl" } },
	nitrous = { search = { "gas hiss loop", "air hiss", "jet loop" }, from = 0.8, to = 60, words = { "hiss", "gas", "air", "jet", "loop" }, bad = { "snake", "cat", "music" } },
	scrape = { search = { "metal scrape loop", "metal scraping", "metal drag" }, from = 0.8, to = 30, words = { "metal", "scrape", "scraping", "drag" }, bad = { "music", "sword", "knife" } },
	crash1 = { search = { "car bump impact", "metal impact small" }, from = 0.1, to = 3, words = { "impact", "bump", "metal", "car", "small" }, bad = ONCE },
	crash2 = { search = { "car crash small", "metal impact" }, from = 0.2, to = 4, words = { "crash", "car", "impact", "metal" }, bad = ONCE },
	crash3 = { search = { "car crash" }, from = 0.4, to = 6, words = { "crash", "car", "impact", "collision" }, bad = ONCE },
	crash4 = { search = { "car crash glass", "car crash big" }, from = 0.8, to = 9, words = { "crash", "car", "glass", "big", "debris" }, bad = ONCE },
	glass = { search = { "glass shatter" }, from = 0.3, to = 4, words = { "glass", "shatter", "break" }, bad = ONCE },
	drop = { search = { "metal drop", "metal clang" }, from = 0.2, to = 4, words = { "metal", "drop", "clang", "fall" }, bad = ONCE },
	pop2 = { search = { "exhaust backfire", "gunshot distant", "firecracker pop" }, from = 0.1, to = 2.5, words = { "backfire", "exhaust", "pop", "firecracker" }, bad = ONCE, volume = 0.7 },
	shift = { search = { "gear shift car", "metal click" }, from = 0.05, to = 1.5, words = { "gear", "shift", "click", "lever" }, bad = ONCE },
	latch = { search = { "car door close" }, from = 0.1, to = 2.5, words = { "door", "close", "car", "slam" }, bad = ONCE },
	unlatch = { search = { "car door open" }, from = 0.1, to = 2.5, words = { "door", "open", "car" }, bad = ONCE },
	passing = { search = { "car pass by fast", "whoosh" }, from = 0.3, to = 4, words = { "pass", "by", "car", "whoosh", "fast" }, bad = { "music", "song", "horn" } },
	gust = { search = { "whoosh" }, from = 0.2, to = 1.6, words = { "whoosh", "swoosh", "air" }, bad = ONCE },
	car = { search = { "car engine constant loop", "car driving loop", "car engine loop" }, from = 1.5, to = 90, words = { "engine", "driving", "loop", "car", "exterior" }, bad = LOOP, speed = 0.9 },
	truck = { search = { "truck engine idle loop", "diesel engine loop", "bus engine" }, from = 1.5, to = 120, words = { "truck", "diesel", "engine", "loop", "idle" }, bad = LOOP },
	horn1 = { search = { "car horn" }, from = 0.2, to = 3, words = { "horn", "car", "honk" }, bad = ONCE },
	horn3 = { search = { "truck horn" }, from = 0.3, to = 4, words = { "horn", "truck" }, bad = ONCE },
	city = { search = { "city traffic ambience", "city ambience" }, from = 10, to = 400, words = { "city", "traffic", "ambience", "ambient", "street", "loop" }, bad = { "music", "rain", "siren", "night" } },
	country = { search = { "birds ambience forest", "countryside birds" }, from = 10, to = 400, words = { "birds", "forest", "ambience", "countryside", "meadow", "loop" }, bad = { "music", "rain", "night" } },
	night = { search = { "crickets night ambience", "crickets loop" }, from = 8, to = 400, words = { "crickets", "night", "ambience", "loop" }, bad = { "music", "rain", "wolf", "owl" } },
	workshop = { search = { "garage workshop ambience", "fluorescent light hum", "room tone hum" }, from = 5, to = 400, words = { "garage", "workshop", "hum", "ambience", "room", "loop" }, bad = { "music", "rain" }, volume = 0.6 },
	click = { search = { "ui click", "button click" }, from = 0.02, to = 0.6, words = { "click", "button", "ui" }, bad = ONCE },
	hover = { search = { "ui hover tick", "soft tick" }, from = 0.02, to = 0.5, words = { "tick", "hover", "ui", "soft" }, bad = ONCE, volume = 0.4 },
	swipe = { search = { "swoosh short", "swipe" }, from = 0.1, to = 1.2, words = { "swoosh", "swipe", "whoosh" }, bad = ONCE, volume = 0.6 },
	buy = { search = { "coins", "cash register" }, from = 0.2, to = 2.5, words = { "coin", "cash", "money" }, bad = ONCE },
	fit = { search = { "ratchet wrench", "socket wrench" }, from = 0.3, to = 3, words = { "ratchet", "wrench", "socket", "tool" }, bad = ONCE },
	spray = { search = { "spray paint", "aerosol spray" }, from = 0.3, to = 3, words = { "spray", "paint", "aerosol" }, bad = ONCE },
	stamp = { search = { "rubber stamp", "heavy thud" }, from = 0.05, to = 1.5, words = { "stamp", "thud", "thump" }, bad = ONCE },
	bank = { search = { "ding short", "bell ding" }, from = 0.1, to = 1.5, words = { "ding", "bell", "short" }, bad = ONCE, volume = 0.6 },
}

-- What stands in for a sound that is not looked for by itself.
local Same: { [string]: string } = {
	pop1 = "pop2", pop3 = "pop2", horn2 = "horn1", back = "click", tick = "hover", no = "stamp", scrub = "screech", tires = "road", die = "off1", bump = "latch",
}

-- Newer sounds, made of others of our own for as long as their file has no number: which, how fast and how loud.
local Made: { [string]: { name: string, speed: number, volume: number } } = {
	spool = { name = "nitrous", speed = 2.1, volume = 0.45 },
	whine = { name = "tires", speed = 3.2, volume = 0.5 },
	blowoff = { name = "gust", speed = 1.7, volume = 1 },
	flutter = { name = "gust", speed = 2.3, volume = 1 },
	rain = { name = "nitrous", speed = 0.62, volume = 0.5 },
	roof = { name = "dirt", speed = 1.6, volume = 0.35 },
	wetroad = { name = "nitrous", speed = 0.9, volume = 0.5 },
	siren = { name = "horn1", speed = 1.35, volume = 0.6 },
	thunder = { name = "crash4", speed = 0.22, volume = 0.5 },
	small = { name = "car", speed = 1.28, volume = 0.9 }, sport = { name = "on3", speed = 0.85, volume = 0.8 }, burble = { name = "car", speed = 0.70, volume = 1.1 }, clatter = { name = "truck", speed = 1.2, volume = 0.9 },
	horn4 = { name = "horn1", speed = 1.22, volume = 0.9 }, horn5 = { name = "horn2", speed = 0.86, volume = 1 },
	shutter = { name = "scrape", speed = 0.5, volume = 0.45 }, shutend = { name = "stamp", speed = 0.7, volume = 1 }, servo = { name = "unlatch", speed = 1.3, volume = 0.8 }, dash = { name = "latch", speed = 1.5, volume = 0.7 }, relay = { name = "hover", speed = 0.8, volume = 1.4 },
	handbrake = { name = "fit", speed = 1.7, volume = 0.5 }, squeal = { name = "screech", speed = 1.9, volume = 0.35 }, airbrake = { name = "gust", speed = 1.5, volume = 0.9 },
	tunnel = { name = "wind", speed = 0.45, volume = 0.9 }, sea = { name = "wind", speed = 0.6, volume = 0.6 }, works = { name = "workshop", speed = 0.8, volume = 1.4 }, heights = { name = "wind", speed = 0.75, volume = 0.6 },
	flyby = { name = "passing", speed = 0.62, volume = 1.4 }, swell = { name = "gust", speed = 0.35, volume = 1.2 }, word = { name = "stamp", speed = 0.75, volume = 1.1 }, settle = { name = "stamp", speed = 0.5, volume = 1.2 },
	sling = { name = "gust", speed = 0.85, volume = 1.3 }, charge = { name = "wind", speed = 1.9, volume = 0.5 }, ready = { name = "tick", speed = 1.6, volume = 1.2 }, lose = { name = "no", speed = 0.8, volume = 1 },
	wood = { name = "crash1", speed = 1.4, volume = 0.9 }, cone = { name = "bump", speed = 1.9, volume = 0.9 }, splash = { name = "spray", speed = 0.7, volume = 1 }, station = { name = "spray", speed = 1.6, volume = 0.6 },
}
for name, one in Engines.made do
	Made[name] = one
end

return { list = Finds, same = Same, made = Made }

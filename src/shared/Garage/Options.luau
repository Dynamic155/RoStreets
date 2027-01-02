--!strict
-- The settings a player can change, and what each may be. No Roblox calls.
local Keys = require("./Keys")

export type Option = { id: string, name: string, about: string, start: number, choices: { { any } } } -- { shown, value }

local function off(name: string, id: string, about: string): Option
	return { id = id, name = name, about = about, start = 1, choices = { { "Off", 0 }, { "Half", 0.5 }, { "Full", 1 } } }
end

local numbers: { { any } } = {}
for i = 0, 200 do
	numbers[i + 1] = { tostring(i), i }
end

local Options = {}

Options.list = {
	{ id = "opens", name = "Game opens in", about = "Where you start when you join", start = 0, choices = { { "Garage", 0 }, { "Road", 1 } } },
	{ id = "traffic", name = "Traffic", about = "Busier roads pay more", start = 1, choices = { { "Off", 0 }, { "Light", 0.45 }, { "Normal", 1 }, { "Heavy", 2 } } },
	{ id = "time", name = "Time of day", about = "The night pays a tenth more", start = 4, choices = { { "Passing", 4 }, { "Day", 0 }, { "Sunset", 1 }, { "Night", 2 }, { "Morning", 3 } } },
	{ id = "weather", name = "Weather", about = "Rain is slippery, and pays 15% more", start = 1, choices = { { "Dry", 0 }, { "Changing", 1 }, { "Rain", 2 } } },
	{ id = "accent", name = "Menu colour", about = "The colour of buttons and of whatever is chosen", start = 0, choices = { { "Lime", 0 }, { "Pink", 1 }, { "Blue", 2 }, { "Orange", 3 }, { "Purple", 4 }, { "Red", 5 }, { "Mint", 6 }, { "White", 7 } } },
	{ id = "motion", name = "Menu movement", about = "Sliding panels, dashes and a camera that breathes", start = 1, choices = { { "Off", 0 }, { "On", 1 } } },
	{ id = "quality", name = "Picture", about = "Fast has fewer cars, lamps and drops", start = 0, choices = { { "Automatic", 0 }, { "Best", 1 }, { "Fast", 2 } } },
	{ id = "sound", name = "Sound", about = "How loud everything is", start = 0.7, choices = { { "Off", 0 }, { "Quiet", 0.4 }, { "Normal", 0.7 }, { "Loud", 1 } } },
	{ id = "engine", name = "Engine sound", about = "Your engine against the rest", start = 0.8, choices = { { "Off", 0 }, { "Soft", 0.45 }, { "Normal", 0.8 }, { "Loud", 1.2 } } },
	{ id = "music", name = "Music", about = "The menu theme and the radio", start = 0.7, choices = { { "Off", 0 }, { "Quiet", 0.4 }, { "Normal", 0.7 }, { "Loud", 1 } } },
	{ id = "station", name = "Radio", about = "What is on in the car. It has a key of its own too", start = 1, choices = { { "Off", 0 }, { "Night Drive", 1 }, { "Drift FM", 2 }, { "Plush Radio", 3 }, { "Slow Lane", 4 } } },
	{ id = "mph", name = "Speed in", about = "What the dial reads", start = 0, choices = { { "km/h", 0 }, { "mph", 1 } } },
	{ id = "shake", name = "Camera shake", about = "Knocks, crashes and nitrous", start = 1, choices = { { "Off", 0 }, { "Half", 0.5 }, { "Full", 1 } } },
	{ id = "replay", name = "Crash replay", about = "The big crash once more, slowly", start = 1, choices = { { "Off", 0 }, { "On", 1 } } },
	{ id = "rush", name = "Speed effects", about = "Streaks, wind, leaves and scraps of paper", start = 1, choices = { { "Off", 0 }, { "Half", 0.5 }, { "Full", 1 } } },
	{ id = "blur", name = "Motion blur", about = "What rushes past you smears. The road ahead stays sharp", start = 1, choices = { { "Off", 0 }, { "Half", 0.5 }, { "Full", 1 } } },
	{ id = "wide", name = "Field of view", about = "How much you see beside the car", start = 0, choices = { { "Narrow", -8 }, { "Normal", 0 }, { "Wide", 10 } } },
	{ id = "rumble", name = "Controller rumble", about = "Feel the road and the knocks in a gamepad", start = 1, choices = { { "Off", 0 }, { "Half", 0.5 }, { "Full", 1 } } },
	{ id = "gearbox", name = "Gearbox", about = "Manual: you change gear, and the brake no longer reverses", start = 0, choices = { { "Automatic", 0 }, { "Manual", 1 } } },
	{ id = "wear", name = "Tire wear", about = "Tires wear down and hold less. Always on with friends", start = 1, choices = { { "Off", 0 }, { "On", 1 } } },
	-- Off for whoever is new: a slow car is easily taken for a broken game.
	{ id = "harm", name = "Engine damage", about = "Hard knocks cost power until you repair the engine", start = 0, choices = { { "Off", 0 }, { "On", 1 } } },
	off("Steering help", "steering", "Turns no further than the tires can hold"),
	off("Drift help", "drift", "Holds a slide while you stay on the gas"),
	off("Counter-steer help", "counter", "Steers against a slide before it turns into a spin"),
	off("Traction control", "traction", "Keeps the rear wheels from spinning"),
	off("Anti-lock brakes", "brakes", "Lets you steer while braking hard"),
	{ id = "hints", name = "Key hints", about = "The list of keys while driving", start = 1, choices = { { "Off", 0 }, { "On", 1 } } },
	-- Not in the menu: the number of the update whose opening film this player has seen last, and of the one they have
	-- read about. See Shared/Updates.
	{ id = "intro", name = "Intro", about = "", start = 0, choices = numbers },
	{ id = "news", name = "News", about = "", start = 0, choices = numbers },
} :: { Option }

-- The keys are saved like any other setting. They have a page of their own, see client/SettingsRoom.
local every: { { any } } = {}
for key, name in Keys.names do
	table.insert(every, { name, key })
end
for _, action in Keys.list do
	table.insert(Options.list, { id = Keys.setting(action.id), name = action.name, about = "", start = action.key, choices = every })
end

-- The settings in the menu, page by page.
Options.pages = {
	{ name = "Game", ids = { "opens", "traffic", "time", "weather", "mph", "hints", "replay" } },
	{ name = "Picture", ids = { "accent", "motion", "quality", "rush", "blur", "wide", "shake" } },
	{ name = "Sound", ids = { "sound", "engine", "music", "station" } },
	{ name = "Driving", ids = { "gearbox", "wear", "harm", "rumble" } },
	{ name = "Assists", ids = { "counter", "drift", "steering", "traction", "brakes" } },
}

function Options.find(id: string): Option
	for _, option in Options.list do
		if option.id == id then
			return option
		end
	end
	error(`no setting {id}`)
end

-- Reads saved or sent settings. What is missing or wrong becomes what it was at the start.
function Options.read(saved: any): { [string]: number }
	local out = {}
	for _, option in Options.list do
		out[option.id] = option.start
		local value = if type(saved) == "table" then saved[option.id] else nil
		for _, choice in option.choices do
			if choice[2] == value then
				out[option.id] = value :: number
			end
		end
	end
	-- The engine used to go with the tires. Whoever played then keeps what they had.
	if type(saved) == "table" and saved.harm == nil and (saved.wear == 0 or saved.wear == 1) then
		out.harm = saved.wear
	end
	return out
end

function Options.shown(option: Option, value: number): string
	for _, choice in option.choices do
		if choice[2] == value then
			return choice[1]
		end
	end
	return ""
end

-- The choice after (or before) this one, round and round.
function Options.step(option: Option, value: number, way: number): number
	local n = #option.choices
	for i, choice in option.choices do
		if choice[2] == value then
			return option.choices[(i - 1 + way) % n + 1][2]
		end
	end
	return option.start
end

return Options

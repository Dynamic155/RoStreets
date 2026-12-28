--!strict
-- What a room is and what its host may set. Both sides use this. No Roblox calls.
local Rules = {}

Rules.MOST = 8 -- players in a room
Rules.LETTERS = "BCDFGHJKLMNPQRSTVWXZ" -- no vowels, so that a code never spells anything
Rules.LENGTH = 5
Rules.RESPAWN = 2.5 -- s after a wreck in a race
Rules.WAIT = 60 -- s the others have once somebody has finished
Rules.CUT_FIRST, Rules.CUT = 60, 30 -- s until whoever is furthest behind is out, when the last one driving wins
Rules.COUNT = 5 -- s from everyone being ready to the start

export type Option = { id: string, name: string, about: string, start: any, choices: { { any } }, isFixed: boolean?, only: string? } -- { shown, value }

-- isFixed: only while nobody is on the road. only: the one mode it matters in.
Rules.options = {
	{ id = "mode", name = "What we do", about = "Cruise, race, outlast the others, or score together", start = "Cruise", choices = { { "Free cruise", "Cruise" }, { "Race", "Race" }, { "Last one driving", "Last" }, { "Team score", "Team" } }, isFixed = true },
	{ id = "distance", name = "Race over", about = "First one there wins", start = 5000, choices = { { "2 km", 2000 }, { "5 km", 5000 }, { "10 km", 10000 }, { "20 km", 20000 } }, isFixed = true, only = "Race" },
	{ id = "road", name = "Road", about = "Highway: nothing but highway, with walls, and heavy traffic to split", start = "Open", choices = { { "Everywhere", "Open" }, { "Highway only", "Highway" } }, isFixed = true },
	{ id = "contact", name = "Contact", about = "Off: you drive right through each other", start = true, choices = { { "Off", false }, { "On", true } } },
	{ id = "density", name = "Traffic", about = "The same cars for everyone", start = 1, choices = { { "Off", 0 }, { "Light", 0.45 }, { "Normal", 1 }, { "Heavy", 2 } } },
	{ id = "time", name = "Time of day", about = "The night pays a tenth more", start = 4, choices = { { "Passing", 4 }, { "Day", 0 }, { "Sunset", 1 }, { "Night", 2 }, { "Morning", 3 } } },
	{ id = "weather", name = "Weather", about = "Rain is slippery, and pays 15% more", start = 1, choices = { { "Dry", 0 }, { "Changing", 1 }, { "Rain", 2 } } },
	{ id = "left", name = "Drive on the", about = "Which side is the right side", start = true, choices = { { "Left", true }, { "Right", false } }, isFixed = true },
	{ id = "rides", name = "Riding along", about = "Friends may sit in your car", start = true, choices = { { "Off", false }, { "On", true } } },
} :: { Option }

export type Settings = { mode: string, distance: number, road: string, contact: boolean, density: number, time: number, weather: number, left: boolean, rides: boolean }

function Rules.find(id: any): Option?
	for _, option in Rules.options do
		if option.id == id then
			return option
		end
	end
	return nil
end

function Rules.start(): Settings
	local settings: any = {}
	for _, option in Rules.options do
		settings[option.id] = option.start
	end
	return settings
end

-- Whether everybody starts together and is up against the others.
function Rules.isContest(mode: string): boolean
	return mode == "Race" or mode == "Last"
end

-- Whether a setting may be this.
function Rules.allows(id: any, value: any): boolean
	local option = Rules.find(id)
	for _, choice in if option then option.choices else {} do
		if choice[2] == value then
			return true
		end
	end
	return false
end

function Rules.shown(option: Option, value: any): string
	for _, choice in option.choices do
		if choice[2] == value then
			return choice[1]
		end
	end
	return "?"
end

function Rules.step(option: Option, value: any, way: number): any
	local at = 1
	for i, choice in option.choices do
		if choice[2] == value then
			at = i
		end
	end
	return option.choices[(at - 1 + way) % #option.choices + 1][2]
end

-- What somebody typed as a code, or nil if it cannot be one.
function Rules.code(text: any): string?
	if type(text) ~= "string" or #text > 40 then
		return nil
	end
	local code = (string.gsub(string.upper(text), "[^A-Z]", ""))
	if #code ~= Rules.LENGTH then
		return nil
	end
	for i = 1, #code do
		if not string.find(Rules.LETTERS, string.sub(code, i, i), 1, true) then
			return nil
		end
	end
	return code
end

function Rules.newCode(pick: (number, number) -> number): string
	local letters = {}
	for i = 1, Rules.LENGTH do
		local at = pick(1, #Rules.LETTERS)
		letters[i] = Rules.LETTERS:sub(at, at)
	end
	return table.concat(letters)
end

-- What a place in a race pays, $. drivers: how many started. Nobody to beat, not much to win.
function Rules.prize(place: number, drivers: number, distance: number): number
	local share = ({ 1, 0.7, 0.5 })[place] or 0.3
	local field = if drivers < 2 then 0.25 else 0.8 + 0.1 * math.min(drivers, 8)
	return math.floor(distance / 1000 * 180 * share * field / 10 + 0.5) * 10
end

-- The points a team needs next, and what each of them gets for it. level: how many goals they have reached.
function Rules.goal(level: number, drivers: number): number
	return math.floor(30000 * (1 + 0.25 * level) * math.max(drivers, 1) / 5000 + 0.5) * 5000
end
function Rules.bonus(level: number): number
	return math.min(1000 + 250 * level, 4000)
end

return Rules

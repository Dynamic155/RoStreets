--!strict
-- What the keys on a keyboard do, and which ones they may be. No Roblox calls: a key is the number Roblox knows it by.
export type Action = { id: string, name: string, key: number }

local Keys = {}

local function letter(c: string): number
	return (string.byte(c:lower())) :: number
end

-- In the order of the settings page.
Keys.list = {
	{ id = "gas", name = "Gas", key = letter("W") },
	{ id = "brake", name = "Brake", key = letter("S") },
	{ id = "left", name = "Left", key = letter("A") },
	{ id = "right", name = "Right", key = letter("D") },
	{ id = "handbrake", name = "Handbrake", key = 32 },
	{ id = "nitro", name = "Nitrous", key = 304 },
	{ id = "gearUp", name = "Gear up", key = letter("I") },
	{ id = "gearDown", name = "Gear down", key = letter("K") },
	{ id = "horn", name = "Horn", key = letter("F") },
	{ id = "view", name = "Camera", key = letter("C") },
	{ id = "lights", name = "Lights", key = letter("L") },
	{ id = "signalLeft", name = "Signal left", key = letter("Q") },
	{ id = "signalRight", name = "Signal right", key = letter("E") },
	{ id = "hazard", name = "Hazards", key = letter("X") },
	{ id = "radio", name = "Radio", key = letter("Z") },
	{ id = "time", name = "Time of day", key = letter("N") },
	{ id = "traffic", name = "Traffic", key = letter("V") },
	{ id = "job", name = "Take delivery", key = letter("J") },
	{ id = "photo", name = "Photo mode", key = letter("O") },
	{ id = "again", name = "New run", key = letter("R") },
	{ id = "garage", name = "Garage", key = letter("M") },
	{ id = "doorLeft", name = "Left door", key = 49 },
	{ id = "doorRight", name = "Right door", key = 50 },
	{ id = "hood", name = "Hood", key = 51 },
	{ id = "boot", name = "Boot", key = 52 },
	{ id = "helpers", name = "Helpers on/off", key = letter("T") },
	{ id = "telemetry", name = "Tire data", key = letter("G") },
	{ id = "bug", name = "Report a bug", key = letter("B") },
	{ id = "hints", name = "Key list", key = letter("H") },
} :: { Action }

-- Every key that may be chosen, and what is written on it. Not Enter, Escape or the arrows: those always do the same.
Keys.names = {
	[32] = "Space", [304] = "Shift", [303] = "R Shift", [306] = "Ctrl", [305] = "R Ctrl", [308] = "Alt", [307] = "R Alt", [9] = "Tab", [301] = "Caps",
	[44] = ",", [46] = ".", [47] = "/", [59] = ";", [39] = "'", [91] = "[", [93] = "]", [45] = "-", [61] = "=", [92] = "\\",
	[277] = "Insert", [278] = "Home", [279] = "End", [280] = "Page up", [281] = "Page down", [127] = "Delete",
	[266] = "Num .", [267] = "Num /", [268] = "Num *", [269] = "Num -", [270] = "Num +",
} :: { [number]: string }
for c = letter("A"), letter("Z") do
	Keys.names[c] = string.char(c):upper()
end
for d = 0, 9 do
	Keys.names[48 + d] = tostring(d)
	Keys.names[256 + d] = `Num {d}`
end

-- The name of its setting.
function Keys.setting(id: string): string
	return "key_" .. id
end

function Keys.find(id: string): Action
	for _, action in Keys.list do
		if action.id == id then
			return action
		end
	end
	error(`no key for {id}`)
end

-- Which key does this, in these settings.
function Keys.of(settings: { [string]: number }, id: string): number
	return settings[Keys.setting(id)] or Keys.find(id).key
end

function Keys.shown(settings: { [string]: number }, id: string): string
	return Keys.names[Keys.of(settings, id)] or "?"
end

-- What a key does, or nil.
function Keys.does(settings: { [string]: number }, key: number): string?
	for _, action in Keys.list do
		if Keys.of(settings, action.id) == key then
			return action.id
		end
	end
	return nil
end

-- Gives something another key. Whatever had that one gets the old one in return, so that nothing is ever left without.
-- Returns what changed by the name of its setting, or nil if that key will not do.
function Keys.give(settings: { [string]: number }, id: string, key: number): { [string]: number }?
	if not Keys.names[key] then
		return nil
	end
	local old, other = Keys.of(settings, id), Keys.does(settings, key)
	local changed = { [Keys.setting(id)] = key }
	if other and other ~= id then
		changed[Keys.setting(other)] = old
	end
	return changed
end

return Keys

--!strict
-- What is remembered of a player's driving, and how it is written down. No Roblox calls.
-- kind: what sort of number it is. The keys are those of the record in server/Save.
export type Stat = { key: string, name: string, kind: string }
export type Board = Stat & { about: string }

local Records = {}

Records.LONGEST = 100 -- places on a board

-- The boards everybody is on.
Records.boards = {
	{ key = "best", name = "Best run", kind = "points", about = "Most points in one run" },
	{ key = "farthest", name = "Longest run", kind = "way", about = "Furthest without wrecking" },
	{ key = "highway", name = "Highway", kind = "points", about = "Most points on the highway" },
	{ key = "clock", name = "Time attack", kind = "way", about = "Furthest against the clock" },
	{ key = "chase", name = "Police chase", kind = "time", about = "Longest on the run" },
	{ key = "loop", name = "Drift", kind = "points", about = "Most points in two laps" },
	{ key = "played", name = "Time played", kind = "time", about = "In the game, all visits together" },
	{ key = "metres", name = "Distance", kind = "way", about = "All runs put together" },
	{ key = "earned", name = "Money", kind = "money", about = "Earned by driving" },
} :: { Board }

-- The sheet with one's own.
Records.stats = {
	{ key = "best", name = "Best run", kind = "points" }, { key = "farthest", name = "Longest run", kind = "way" }, { key = "metres", name = "Total distance", kind = "way" },
	{ key = "highway", name = "Best on the highway", kind = "points" }, { key = "clock", name = "Time attack", kind = "way" }, { key = "chase", name = "Longest chase", kind = "time" },
	{ key = "loop", name = "Best drift run", kind = "points" }, { key = "yard", name = "Gymkhana", kind = "lap" }, { key = "races", name = "Races won", kind = "count" },
	{ key = "played", name = "Time played", kind = "time" }, { key = "seconds", name = "Time on the road", kind = "time" }, { key = "earned", name = "Money earned", kind = "money" }, { key = "runs", name = "Runs", kind = "count" },
	{ key = "wrecks", name = "Wrecks", kind = "count" }, { key = "top", name = "Top speed", kind = "speed" }, { key = "combo", name = "Best combo", kind = "combo" },
	{ key = "misses", name = "Near misses", kind = "count" }, { key = "slings", name = "Slingshots", kind = "count" }, { key = "drift", name = "Longest drift", kind = "seconds" },
	{ key = "sideways", name = "Time sideways", kind = "time" }, { key = "against", name = "Time on the wrong side", kind = "time" },
} :: { Stat }

function Records.find(key: string): Board?
	for _, board in Records.boards do
		if board.key == key then
			return board
		end
	end
	return nil
end

local function commas(value: number): string
	local text = string.format("%d", math.floor(value + 0.5))
	while true do
		local new, n = string.gsub(text, "^(-?%d+)(%d%d%d)", "%1,%2")
		text = new
		if n == 0 then
			return text
		end
	end
end

function Records.write(kind: string, value: number, isMph: boolean): string
	if kind == "way" then
		local way = value / (if isMph then 1609.344 else 1000)
		return (if way < 100 then string.format("%.1f", way) else commas(way)) .. (if isMph then " mi" else " km")
	elseif kind == "speed" then
		return string.format("%d %s", value * (if isMph then 2.236936 else 3.6) + 0.5, if isMph then "mph" else "km/h")
	elseif kind == "money" then
		return `${commas(value)}`
	elseif kind == "combo" then
		return string.format("x%g", value)
	elseif kind == "seconds" then
		return string.format("%.1f s", value)
	elseif kind == "lap" then
		return if value > 0 then string.format("%d:%04.1f", value // 60, value % 60) else "none yet"
	elseif kind == "time" then
		local minutes = value // 60
		return if minutes >= 60 then string.format("%d h %02d min", minutes // 60, minutes % 60) elseif minutes >= 1 then string.format("%d min %02d s", minutes, value % 60) else string.format("%d s", value)
	end
	return commas(value)
end

return Records

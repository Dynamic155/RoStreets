--!strict
-- A film is a clock, a number of lines that move along it, and things that happen at certain moments. No Roblox calls, so
-- that every second of it can be looked at without playing it. The same time always gives the same picture.
local Timeline = {}

-- A key: when, and what then. ease: how it gets there from the one before.
export type Key = { any } -- { at, value, ease? }
export type Line = (t: number) -> any

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

Timeline.eases = {
	linear = function(t: number): number
		return t
	end,
	smooth = smooth,
	into = function(t: number): number -- faster and faster
		return t * t
	end,
	out = function(t: number): number -- slower and slower
		return 1 - (1 - t) * (1 - t)
	end,
	hard = function(t: number): number -- very quick, then settles
		return 1 - (1 - t) ^ 4
	end,
	-- Past its place and back.
	over = function(t: number): number
		local s = 1.4
		local u = t - 1
		return 1 + (s + 1) * u * u * u + s * u * u
	end,
} :: { [string]: (number) -> number }

local function mix(a: any, b: any, t: number): any
	return if type(a) == "number" or type(a) == "vector" then a + (b - a) * t else a:Lerp(b, t)
end
Timeline.mix = mix

-- From key to key. Before the first and after the last it stands still.
function Timeline.line(keys: { Key }, ease: string?): Line
	local usual = Timeline.eases[ease or "smooth"]
	return function(t: number): any
		if t <= keys[1][1] then
			return keys[1][2]
		end
		for i = 2, #keys do
			local to = keys[i]
			if t < to[1] then
				local from = keys[i - 1]
				local how = if to[3] then Timeline.eases[to[3]] else usual
				return mix(from[2], to[2], how((t - from[1]) / (to[1] - from[1])))
			end
		end
		return keys[#keys][2]
	end
end

-- One flowing line through all of them, for numbers and vectors. The third thing in a key is how fast it goes there; left
-- out, that follows from its neighbours.
function Timeline.flow(keys: { Key }): Line
	local n = #keys
	local rates: { any } = {}
	for i, key in keys do
		local a, b = keys[math.max(i - 1, 1)], keys[math.min(i + 1, n)]
		rates[i] = if key[3] ~= nil then key[3] elseif i == 1 or i == n then key[2] * 0 else (b[2] - a[2]) / (b[1] - a[1])
	end
	return function(t: number): any
		if t <= keys[1][1] then
			return keys[1][2]
		elseif t >= keys[n][1] then
			return keys[n][2]
		end
		local i = 1
		while keys[i + 1][1] <= t do
			i += 1
		end
		local a, b = keys[i], keys[i + 1]
		local long = b[1] - a[1]
		local x = (t - a[1]) / long
		local x2, x3 = x * x, x * x * x
		return a[2] * (2 * x3 - 3 * x2 + 1) + rates[i] * ((x3 - 2 * x2 + x) * long) + b[2] * (3 * x2 - 2 * x3) + rates[i + 1] * ((x3 - x2) * long)
	end
end

-- Things that happen once, each when its moment comes.
export type Cue = { at: number, run: () -> (), isDone: boolean }

local Cues = {}
Cues.__index = Cues

function Timeline.cues()
	return setmetatable({ list = {} :: { Cue } }, Cues)
end

function Cues.on(self: any, at: number, run: () -> ())
	table.insert(self.list, { at = at, run = run, isDone = false })
	table.sort(self.list, function(a: Cue, b: Cue)
		return a.at < b.at
	end)
end

-- Runs whatever has come due by t.
function Cues.reach(self: any, t: number)
	for _, cue in self.list do
		if cue.at > t then
			break
		elseif not cue.isDone then
			cue.isDone = true
			cue.run()
		end
	end
end

return Timeline

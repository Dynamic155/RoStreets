--!strict
-- The kinds of runs one can drive alone, and the rules of the one against the clock. No Roblox calls.
export type Mode = { id: string, name: string, note: string }

local Modes = {}

Modes.ENDLESS, Modes.CLOCK, Modes.CHASE = "Endless", "Clock", "Chase"
Modes.HIGHWAY = "Highway"
Modes.DRIFT, Modes.GYMKHANA = "Drift", "Gymkhana" -- each in a place of its own, see Shared/Road/Courses
Modes.STORY = "Story" -- a job of Night Shift; those are on the phone and not in the list
Modes.list = {
	{ id = Modes.ENDLESS, name = "Endless", note = "until it hurts" },
	{ id = Modes.HIGHWAY, name = "Highway", note = "split the lanes" },
	{ id = Modes.CLOCK, name = "Time attack", note = "beat the clock" },
	{ id = Modes.CHASE, name = "Police chase", note = "do not stop" },
	{ id = Modes.DRIFT, name = "Drift", note = "two laps, sideways" },
	{ id = Modes.GYMKHANA, name = "Gymkhana", note = "cones, donuts, crates" },
} :: { Mode }

-- Whether that is driven on a course rather than on the road.
function Modes.isCourse(id: any): boolean
	return id == Modes.DRIFT or id == Modes.GYMKHANA
end

function Modes.isKnown(id: any): boolean
	if id == Modes.STORY then
		return true
	end
	for _, mode in Modes.list do
		if mode.id == id then
			return true
		end
	end
	return false
end

-- ---------------------------------------------------------------- Against the clock

local START = 40 -- s
local EVERY = 800 -- m between two gates
local FIRST, LEAST, LESS = 26, 9, 1 -- s that a gate gives: the first, the least, and how much less each time
local MOST = 60 -- s on the clock

local Clock = {}
Clock.__index = Clock
Modes.EVERY = EVERY

-- from: how far along the road it begins, m.
function Modes.clock(from: number)
	return setmetatable({ left = START, from = from, gates = 0, far = from, isOver = false }, Clock)
end

export type Clock = typeof(Modes.clock(0))

function Clock.add(self: Clock, seconds: number)
	self.left = math.min(self.left + seconds, MOST)
end

-- How far along the road the next gate stands.
function Clock.nextGate(self: Clock): number
	return self.from + (self.gates + 1) * EVERY
end

-- at: how far along the road the car is. Returns the seconds a gate has just given, and points.
function Clock.step(self: Clock, dt: number, at: number): (number?, number?)
	if self.isOver then
		return nil, nil
	end
	self.far = math.max(self.far, at)
	if self.far >= self:nextGate() then
		self.gates += 1
		local given = math.max(FIRST - LESS * (self.gates - 1), LEAST)
		self:add(given)
		return given, math.min(250 * self.gates, 2500)
	end
	self.left -= dt
	if self.left <= 0 then
		self.left, self.isOver = 0, true
	end
	return nil, nil
end

return Modes

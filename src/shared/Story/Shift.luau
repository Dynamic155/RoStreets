--!strict
-- One job of Night Shift on its way: how far it still is, the mood of whoever is on the back seat, what they say about
-- it, and how many stars that makes in the end. No Roblox calls.
local Jobs = require("./Jobs")

-- What the car does right now.
export type Now = { speed: number, along: number, side: number, isHorn: boolean, at: number } -- m/s, m/s2 forwards and sideways, m along the road

local Shift = {}
Shift.__index = Shift

local GAP = 3.2 -- s between two remarks
local AGAIN = 7 -- s before the same thing is remarked on again
local SETTLE = 4 -- s after setting off in which nobody complains about being slow
local WRECK = 30 -- mood lost with the car

function Shift.new(job: Jobs.Job, from: number, metres: number)
	return setmetatable({
		job = job, from = from, metres = metres, left = metres, seconds = 0,
		mood = if job.likes then job.likes.start else 100,
		said = {} :: { string }, -- to be shown; whoever shows them clears it
		quietFor = 0, last = {} :: { [string]: number }, nth = {} :: { [string]: number }, atWay = 1,
		brakeFor = 0, turnFor = 0, fastFor = 0, slowFor = 0,
		wrecks = 0, passes = 0, isWon = nil :: boolean?, -- of a race
		isOver = false, isLost = false,
	}, Shift)
end

export type Shift = typeof(Shift.new(nil :: any, 0, 1))

local function feel(self: Shift, by: number)
	self.mood = math.clamp(self.mood + by, 0, 100)
end

-- isUrgent: does not wait for its turn.
local function say(self: Shift, what: string, isUrgent: boolean?)
	local lines = self.job.says[what]
	if not lines or (self.quietFor > 0 and not isUrgent) or self.seconds - (self.last[what] or -math.huge) < AGAIN then
		return
	end
	local n = (self.nth[what] or 0) % #lines + 1
	self.nth[what], self.last[what], self.quietFor = n, self.seconds, GAP
	table.insert(self.said, lines[n])
end
Shift.say = say

function Shift.step(self: Shift, dt: number, now: Now)
	if self.isOver then
		return
	end
	self.seconds += dt
	self.quietFor -= dt
	self.left = math.max(0, self.from + self.metres - now.at)
	local likes, kmh = self.job.likes, now.speed * 3.6
	if likes then
		local isFine = true
		-- A short moment of it goes unnoticed.
		local function over(rule: { number }?, value: number, held: number, what: string): number
			if not rule or value <= rule[1] then
				return 0
			end
			isFine = false
			if held > 0.12 then
				feel(self, -rule[2] * dt * math.min(value / rule[1], 2))
				if held > 0.3 then
					say(self, what)
				end
			end
			return held + dt
		end
		self.brakeFor = over(likes.brake, -now.along, self.brakeFor, "brake")
		self.turnFor = over(likes.turn, math.abs(now.side), self.turnFor, "turn")
		if likes.horn and now.isHorn then
			isFine = false
			feel(self, -likes.horn * dt)
			say(self, "horn")
		end
		if likes.fast and kmh >= likes.fast[1] then
			self.fastFor += dt
			feel(self, likes.fast[2] * dt)
			if self.fastFor > 2 then
				say(self, "fast")
			end
		else
			self.fastFor = 0
		end
		if likes.slow and kmh < likes.slow[1] and self.seconds > SETTLE then
			isFine = false
			self.slowFor += dt
			if self.slowFor > 1.5 then
				feel(self, -likes.slow[2] * dt)
				say(self, "slow")
			end
		else
			self.slowFor = 0
		end
		if isFine and likes.calm and kmh > 20 then
			feel(self, likes.calm * dt)
		end
		if self.mood <= 0 then
			self.isOver, self.isLost = true, true
			return
		end
	end
	local way = self.job.way[self.atWay]
	if way and 1 - self.left / self.metres >= way[1] and self.quietFor <= 0 then
		self.atWay += 1
		self.quietFor = GAP + 1
		table.insert(self.said, way[2])
	end
	if self.left <= 0 then
		self.isOver = true
		self.isLost = self.isWon == false
	end
end

-- strength: 0 to 1.
function Shift.knock(self: Shift, strength: number)
	if self.isOver then
		return
	end
	if self.job.likes then
		feel(self, -self.job.likes.knock * math.clamp(strength * 1.3, 0.12, 1))
	end
	if strength > 0.15 then
		say(self, "knock", true)
	end
end

function Shift.near(self: Shift)
	if self.isOver then
		return
	end
	self.passes += 1
	if self.job.likes and self.job.likes.near then
		feel(self, self.job.likes.near)
	end
	say(self, "near")
end

function Shift.wreck(self: Shift)
	if self.isOver then
		return
	end
	self.wrecks += 1
	if self.job.likes then
		-- Nobody gets out because of one accident.
		self.mood = math.max(math.min(self.mood, 12), self.mood - WRECK)
	end
	say(self, "wreck", true)
end

-- 0 for a job that is lost.
function Shift.stars(self: Shift): number
	if self.isLost or not self.isOver then
		return 0
	end
	if self.job.kind == "Race" then
		return 1 + (if self.wrecks == 0 then 1 else 0) + (if self.passes >= (self.job.passes or 0) then 1 else 0)
	end
	local steps = self.job.stars or { 50, 80 }
	return if self.mood >= steps[2] then 3 elseif self.mood >= steps[1] then 2 else 1
end

-- What was asked for, and whether it was done, for the card at the end.
function Shift.goals(self: Shift): { { text: string, isDone: boolean } }
	if self.job.kind == "Race" then
		return {
			{ text = "Get there first", isDone = not self.isLost }, { text = "Keep the car in one piece", isDone = self.wrecks == 0 },
			{ text = `{math.min(self.passes, self.job.passes or 0)} of {self.job.passes} close passes`, isDone = self.passes >= (self.job.passes or 0) },
		}
	end
	local steps, what = self.job.stars or { 50, 80 }, if self.job.kind == "Parcel" then "of it in one piece" else "happy"
	return {
		{ text = "Get there", isDone = not self.isLost }, { text = `{steps[1]}% {what}`, isDone = not self.isLost and self.mood >= steps[1] }, { text = `{steps[2]}% {what}`, isDone = not self.isLost and self.mood >= steps[2] },
	}
end

return Shift

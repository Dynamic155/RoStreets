--!strict
-- The rules of a run: what earns points, and how the combo grows and fades. No Roblox calls.

-- What the car is doing right now.
export type Sample = {
	speed: number, -- m/s over the ground
	slide: number, -- deg, how far sideways it goes
	isGrounded: boolean,
	isOncoming: boolean, -- on the wrong side of the road
	x: number, z: number, -- metres that never shift
	draft: number?, -- 0 to 1, how deep in a slipstream
	pay: number, -- worth of everything, for how busy the road is
}
export type Parts = { distance: number, speed: number, near: number, oncoming: number, drift: number, draft: number, extra: number }
-- Something to show: a trick that just paid, or a lost combo.
export type Event = { kind: string, points: number }

local Score = {}
Score.__index = Score

local KMH = 3.6
local FAST, FASTEST = 80, 240 -- km/h, where speed starts to pay and where it pays most
local SPEED_WORTH = 2.5 -- points for a metre at FASTEST, on top of the one for the way itself
local ONCOMING_WORTH = 1.2 -- points for a metre
local DRIFT_WORTH = 2.2 -- points for a metre sideways at 35 degrees
local DRAFT_WORTH, SLING = 1.6, 200 -- points for a metre right behind someone, and for a full slingshot
local NEAR, VERY_NEAR = 100, 220
local ONCOMING_SPEED = 40 / KMH -- slower does not count as daring
local DRIFT_ANGLE, DRIFT_SPEED = 12, 25 / KMH
local MOST = 8 -- the biggest combo
local HOLD = 6 -- s a combo lasts without a new trick
local SLOW = 50 / KMH -- below this it fades three times as fast
local DRIFT_STEP, ONCOMING_STEP = 2, 4 -- s of each that add to the combo
local SPLIT, SPLITS = 260, 10 -- points for going through between two cars, and how many in a row still count for more
local ROW = 6 -- s between two of those that are in a row
local WRECKING = 3 -- s between two things that are wrecked in one go
local HERE, WAIT = 45, 9 -- m, s: who is still this close after this long is going round in circles

function Score.new()
	return setmetatable({
		parts = { distance = 0, speed = 0, near = 0, oncoming = 0, drift = 0, draft = 0, extra = 0 } :: Parts,
		total = 0,
		metres = 0,
		seconds = 0,
		top = 0, -- m/s
		best = 1, -- biggest combo of the run
		misses = 0,
		slings = 0,
		sideways = 0, -- s, all drifts together
		against = 0, -- s, all of it on the wrong side
		combo = 1,
		left = 0, -- s until the combo steps down
		drifting = 0, -- s and points of the drift going on
		drifted = 0,
		wrong = 0, -- s in oncoming traffic, and the points for it
		wronged = 0,
		tucked = 0, -- s in a slipstream, and the points for it
		tuckedFor = 0,
		longest = 0, -- s, the longest drift
		splits = 0, -- times between two cars
		inRow = 0, -- of those, one after the other, and s until that is over
		rowFor = 0,
		wrecked = 0, -- bins, signs and so on
		wreck = { count = 0, points = 0, left = 0 }, -- the ones going on now
		events = {} :: { Event },
		trail = {} :: { vector }, -- where it was, once a second
		trailIn = 0,
		isCircling = false,
	}, Score)
end

export type Score = typeof(Score.new())

local function tell(self: Score, kind: string, points: number)
	table.insert(self.events, { kind = kind, points = math.floor(points + 0.5) })
end

local function raise(self: Score, by: number)
	self.combo = math.min(MOST, self.combo + by)
	self.best = math.max(self.best, self.combo)
	self.left = HOLD
end

local function earn(self: Score, part: string, points: number): number
	(self.parts :: any)[part] += points
	self.total += points
	return points
end

local function endDrift(self: Score)
	if self.drifting > 0.8 then
		tell(self, "Drift", self.drifted)
	end
	self.drifting, self.drifted = 0, 0
end

local function endOncoming(self: Score)
	if self.wrong > 1.5 then
		tell(self, "Oncoming", self.wronged)
	end
	self.wrong, self.wronged = 0, 0
end

local function endDraft(self: Score)
	if self.tucked > 1 then
		tell(self, "Slipstream", self.tuckedFor)
	end
	self.tucked, self.tuckedFor = 0, 0
end

local function endWreck(self: Score)
	local wreck = self.wreck
	if wreck.count > 1 then
		tell(self, `Wrecked {wreck.count}`, wreck.points)
	end
	wreck.count, wreck.points, wreck.left = 0, 0, 0
end

local function lookBack(self: Score, x: number, z: number, dt: number)
	self.trailIn -= dt
	if self.trailIn > 0 then
		return
	end
	self.trailIn = 1
	table.insert(self.trail, vector.create(x, 0, z))
	if #self.trail > WAIT then
		local before = table.remove(self.trail, 1) :: vector
		self.isCircling = vector.magnitude(vector.create(x, 0, z) - before) < HERE
	end
end

function Score.step(self: Score, dt: number, now: Sample)
	self.seconds += dt
	lookBack(self, now.x, now.z, dt)
	self.rowFor -= dt
	if self.rowFor <= 0 then
		self.inRow = 0
	end
	if self.wreck.count > 0 then
		self.wreck.left -= dt
		if self.wreck.left <= 0 then
			endWreck(self)
		end
	end
	local way = now.speed * dt
	local kmh = now.speed * KMH
	local worth = self.combo * now.pay * (if self.isCircling then 0.1 else 1)
	if now.isGrounded and now.speed > 1.5 then
		self.metres += way
		self.top = math.max(self.top, now.speed)
		earn(self, "distance", way * worth)
		local fast = math.clamp((kmh - FAST) / (FASTEST - FAST), 0, 1)
		if fast > 0 then
			earn(self, "speed", way * fast * SPEED_WORTH * worth)
		end
	end

	if now.isGrounded and now.slide > DRIFT_ANGLE and now.speed > DRIFT_SPEED then
		local before = self.drifting // DRIFT_STEP
		self.drifting += dt
		self.sideways += dt
		self.longest = math.max(self.longest, self.drifting)
		self.drifted += earn(self, "drift", way * math.min(now.slide / 35, 1.4) * DRIFT_WORTH * worth)
		self.left = math.max(self.left, 2)
		if self.drifting // DRIFT_STEP > before and not self.isCircling then
			raise(self, 0.5)
		end
	elseif self.drifting > 0 then
		endDrift(self)
	end

	if now.isOncoming and now.isGrounded and now.speed > ONCOMING_SPEED then
		local before = self.wrong // ONCOMING_STEP
		self.wrong += dt
		self.against += dt
		self.wronged += earn(self, "oncoming", way * ONCOMING_WORTH * worth)
		if self.wrong // ONCOMING_STEP > before and not self.isCircling then
			raise(self, 0.5)
		end
	elseif self.wrong > 0 then
		endOncoming(self)
	end

	local draft = now.draft or 0
	if draft > 0.15 and now.isGrounded then
		self.tucked += dt
		self.tuckedFor += earn(self, "draft", way * draft * DRAFT_WORTH * worth)
		-- Lying in wait does not cost the combo.
		self.left = math.max(self.left, 1.5)
	elseif self.tucked > 0 then
		endDraft(self)
	end

	if self.combo > 1 then
		self.left -= dt * (if now.speed < SLOW and self.drifting == 0 then 3 else 1)
		if self.left <= 0 then
			-- Steps down rather than falling at once.
			self.combo = math.max(1, self.combo - 0.5)
			self.left = 1
		end
	end
end

-- Squeezed past another car. gap: how much room there was, m.
function Score.near(self: Score, gap: number, speed: number, pay: number)
	local isTight = gap < 0.45
	raise(self, if isTight then 1 else 0.5)
	self.misses += 1
	local points = (if isTight then VERY_NEAR else NEAR) * (1 + speed * KMH / 200) * self.combo * pay
	tell(self, if isTight then "Very close" else "Near miss", earn(self, "near", points))
end

-- Between two cars, one on either side. Returns how many in a row that makes.
function Score.split(self: Score, pay: number): number
	self.splits += 1
	self.inRow = if self.rowFor > 0 then self.inRow + 1 else 1
	self.rowFor = ROW
	raise(self, 0.5)
	local points = SPLIT * (1 + 0.15 * (math.min(self.inRow, SPLITS) - 1)) * self.combo * pay
	tell(self, if self.inRow > 1 then `Lane split x{self.inRow}` else "Lane split", earn(self, "near", points))
	return self.inRow
end

-- Something beside the road gave way. worth: points for it alone. The more in one go, the better. Returns what it paid.
function Score.smash(self: Score, worth: number, pay: number): number
	if self.isCircling then
		return 0
	end
	local wreck = self.wreck
	self.wrecked += 1
	wreck.count += 1
	wreck.left = WRECKING
	if wreck.count % 4 == 0 then
		raise(self, 0.5)
	elseif self.combo > 1 then
		self.left = math.max(self.left, 3)
	end
	local points = earn(self, "extra", worth * math.min(1 + 0.1 * (wreck.count - 1), 2) * self.combo * pay)
	wreck.points += points
	return points
end

-- Pulled out of a slipstream. charge: how much of it was gathered, 0 to 1.
function Score.sling(self: Score, charge: number, pay: number)
	endDraft(self)
	if self.isCircling then
		return
	end
	self.slings += 1
	raise(self, 0.5)
	tell(self, "Slingshot", earn(self, "draft", SLING * charge * self.combo * pay))
end

-- For something that is not a trick: a gate, or the police left behind.
function Score.bonus(self: Score, kind: string, points: number)
	tell(self, kind, earn(self, "extra", points))
end

-- Touched something. The combo is gone; the points stay.
function Score.bump(self: Score)
	endDrift(self)
	endOncoming(self)
	endDraft(self)
	if self.combo > 1 then
		tell(self, "Combo lost", 0)
	end
	self.combo, self.left = 1, 0
end

-- The last tricks still count when a run ends in the middle of them.
function Score.finish(self: Score)
	endDrift(self)
	endOncoming(self)
	endDraft(self)
	endWreck(self)
end

-- How long the combo still lasts, 0 to 1.
function Score.fuse(self: Score): number
	return if self.combo > 1 then math.clamp(self.left / HOLD, 0, 1) else 0
end

-- What a run pays, in dollars.
function Score.cash(total: number): number
	return math.floor(math.max(total, 0) / 10)
end

-- The most points a run of this length is paid for.
function Score.most(seconds: number): number
	return seconds * 3500 + 12000
end

-- Whether a run could be true, for the server to check against.
function Score.isPlausible(total: number, metres: number, seconds: number): boolean
	return total == total and metres == metres and total >= 0 and metres >= 0 and metres <= seconds * 120 + 50 and total <= 2 * Score.most(seconds)
end

return Score

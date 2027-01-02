--!strict
-- The rules of a drift run: two laps, and points for angle, speed and how long it is kept up. A chain goes on from one
-- corner to the next and is worth more the longer it lasts, but a knock or a spin takes the multiplier. No Roblox calls.
local Drift = {}
Drift.__index = Drift

Drift.LAPS = 2
Drift.MEDALS = { 5000, 14000, 26000 } -- points for bronze, silver and gold
Drift.PAYS = { 3000, 7000, 12000 } -- points of the run that these are worth

local ANGLE, SPEED = 12, 25 / 3.6 -- where a drift begins, degrees and m/s
local SPUN = 105 -- degrees; that is no drift any more
local HOLD = 1.6 -- s between two drifts of one chain
local STEP, MOST = 2.5, 5 -- s for another half of a multiplier, and the largest
local WORTH = 4 -- points for a metre at 30 degrees
local CLIP, CLOSE = 250, 3.4 -- points for touching a corner, and m from its edge that count

export type News = { kind: string, points: number } -- Banked, Lost, Clip or Lap

-- length: m of a lap. corners: from Shared/Road/Courses. half: of the track's width.
function Drift.new(length: number, half: number, corners: { any })
	return setmetatable({
		length = length, half = half, corners = corners, laps = 0, far = 0, last = nil :: number?,
		total = 0, chain = 0, mult = 1, held = 0, quiet = 0, angle = 0, isDrifting = false, longest = 0, seconds = 0, best = 0, lapFrom = 0,
		clipped = {} :: { [number]: boolean }, isOver = false, news = {} :: { News },
	}, Drift)
end
export type Drift = typeof(Drift.new(1, 1, {}))

local function tell(self: Drift, kind: string, points: number)
	table.insert(self.news, { kind = kind, points = math.floor(points + 0.5) })
end

local function forget(self: Drift)
	self.chain, self.mult, self.held, self.quiet, self.isDrifting = 0, 1, 0, 0, false
end

-- Puts what the chain is worth where nobody can take it.
function Drift.bank(self: Drift)
	local worth = self.chain * self.mult
	if worth >= 1 then
		self.total += worth
		self.best = math.max(self.best, worth)
		tell(self, "Banked", worth)
	end
	forget(self)
end

-- A wall, or round the wrong way: only what it was worth without the multiplier is left.
function Drift.lose(self: Drift)
	local lost = self.chain * (self.mult - 1)
	if self.chain >= 50 then
		tell(self, "Lost", lost)
	end
	self.total += self.chain
	forget(self)
end

-- s, d: along the track and to the right of its middle. slide: degrees.
function Drift.step(self: Drift, dt: number, now: { s: number, d: number, slide: number, speed: number, isOn: boolean })
	if self.isOver then
		return
	end
	self.seconds += dt
	local moved = now.s - (self.last or now.s)
	if moved > self.length / 2 then
		moved -= self.length
	elseif moved < -self.length / 2 then
		moved += self.length
	end
	self.last = now.s
	-- Back over the line does not count twice.
	self.far += math.clamp(moved, -20, 20)
	self.angle = now.slide
	if now.slide > SPUN and now.speed > 2 then
		self:lose()
	elseif now.slide > ANGLE and now.speed > SPEED and now.isOn then
		self.isDrifting, self.quiet = true, 0
		self.held += dt
		self.longest = math.max(self.longest, self.held)
		self.mult = math.min(1 + self.held // STEP * 0.5, MOST)
		self.chain += now.speed * dt * math.min(now.slide / 30, 1.6) * WORTH
		for i, corner in self.corners do
			local near = math.abs((now.s - corner.s + self.length / 2) % self.length - self.length / 2)
			if near < 6 and not self.clipped[i] and now.d * corner.side > self.half - CLOSE then
				self.clipped[i] = true
				self.chain += CLIP
				tell(self, "Clip", CLIP * self.mult)
			end
		end
	elseif self.chain > 0 then
		self.isDrifting = false
		self.quiet += dt
		if self.quiet > HOLD or not now.isOn and self.quiet > 0.5 then
			self:bank()
		end
	end
	if self.far >= self.length * (self.laps + 1) then
		self.laps += 1
		self.clipped = {}
		if self.laps >= Drift.LAPS then
			self:bank()
			self.isOver = true
		end
		tell(self, "Lap", self.total + self.chain * self.mult - self.lapFrom)
		self.lapFrom = self.total + self.chain * self.mult
	end
end

-- 0 for none, then bronze, silver and gold.
function Drift.medal(points: number): number
	local medal = 0
	for i, least in Drift.MEDALS do
		medal = if points >= least then i else medal
	end
	return medal
end

-- Whether that many points could be true.
function Drift.isPlausible(points: number, seconds: number): boolean
	return points == points and points >= 0 and points <= seconds * 900 and seconds > 40
end

return Drift

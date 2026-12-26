--!strict
-- The nitrous tank: empties while the button is held, fills by itself and faster with daring driving.
local Nitro = {}
Nitro.__index = Nitro

local FILL = 1 / 26 -- share of the tank in a second
local LEAST = 0.12 -- needed to open the valve again once it is empty
local OPEN, SHUT = 7, 5 -- how fast the push comes and goes, per second

-- seconds: how long a full tank lasts. 0 for a car without one.
function Nitro.new(seconds: number)
	return setmetatable({ rate = 1, seconds = seconds, left = 1, push = 0, isOpen = false, wasEmptied = false }, Nitro)
end

export type Nitro = typeof(Nitro.new(1))

-- rate: how much faster than usual it fills itself.
function Nitro.fit(self: Nitro, seconds: number, rate: number?)
	self.seconds, self.rate = seconds, rate or self.rate
	self:refill()
end

function Nitro.refill(self: Nitro)
	self.left, self.push, self.isOpen, self.wasEmptied = 1, 0, false, false
end

-- Returns the push, 0 to 1. isDriving: on the throttle and rolling forwards.
function Nitro.step(self: Nitro, wanted: boolean, isDriving: boolean, dt: number): number
	if self.seconds <= 0 then
		self.push = 0
		return 0
	end
	if self.wasEmptied and (not wanted or self.left >= 0.5) and self.left >= LEAST then
		self.wasEmptied = false
	end
	self.isOpen = wanted and isDriving and self.left > 0 and not self.wasEmptied
	if self.isOpen then
		self.left = math.max(0, self.left - dt / self.seconds)
		self.wasEmptied = self.left == 0
		self.push = math.min(1, self.push + OPEN * dt)
	else
		self.left = math.min(1, self.left + FILL * self.rate * dt)
		self.push = math.max(0, self.push - SHUT * dt)
	end
	return self.push
end

-- A trick tops it up. share: of the tank.
function Nitro.reward(self: Nitro, share: number)
	if self.seconds > 0 then
		self.left = math.min(1, self.left + share)
	end
end

return Nitro

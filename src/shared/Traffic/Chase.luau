--!strict
-- The police. They follow the way the player has taken rather than a lane, lean on the car once they are close, and
-- block the road ahead when it gets serious. Plain Luau in metres, no Roblox calls.
local Traffic = require("./Traffic")

type Car = Traffic.Car
type Unit = { car: Car, role: string, at: number, side: number, stuck: number, laneIn: number, swerve: number, age: number } -- role: Pursue or Block
export type Event = { kind: string, points: number }

local Chase = {}
Chase.__index = Chase

local STEP, LONG = 4, 130 -- m between two points of the trail, and how many are kept
local QUIET = 5 -- s of driving before anybody takes notice
local WORSE = 35 -- s until the next star
local CARS = { 1, 2, 3, 3, 4 } -- that follow, for each star
local PACE = { 0.92, 0.97, 1.01, 1.05, 1.09 } -- how fast they can go, as a share of what the player's car has shown
local SLOWEST = 36 -- m/s: they can always do that much
local BEHIND, FURTHER = 95, 170 -- m back along the trail where they turn up
Chase.SEEN = 160 -- m: further away than this they have lost sight
Chase.LOSE = 11 -- s out of sight until they give up
Chase.CATCH = 3.5 -- s standing still beside one of them until it is over
local HOLD, NEAR = 3, 15 -- m/s and m, for that
local REST = 9 -- s of peace before it starts again
local BLOCK = 28 -- s between two road blocks, from the third star on
local CLOSE = 20 -- m from which they drive at the car and not along its trail
local TOUGH, HARD = 22, 13 -- m/s of blows, all together and at once, that put one of them out
local GRIP = 10.5 -- m/s2 sideways
local TIGHT = 0.17 -- 1/m, the tightest bend they can drive
local TAKEN, AWAY = 600, 1500 -- points
local WITNESS = 45 -- m

-- ground: height at a place, and whether it is soft there. most: how many may follow at once on this device.
function Chase.new(traffic: Traffic.Traffic, ground: (number, number) -> (number, boolean), most: number)
	return setmetatable({
		traffic = traffic,
		ground = ground,
		most = most,
		units = {} :: { Unit },
		trail = {} :: { vector },
		first = 0, -- how many points of the trail have been thrown away
		heat = 0, -- stars; 0 while nobody is after the player
		since = 0, -- s this has been going on
		wave = 0, -- how often it has started
		restFor = QUIET,
		spawnIn = 0,
		blockIn = BLOCK * 0.5,
		spare = 0, -- that may still come once nobody sees the player any more, one for each star
		pace = SLOWEST,
		lost = 0, -- 0 to 1
		caught = 0, -- 0 to 1
		isCaught = false,
		nearest = math.huge,
		away = 0, -- how often they were shaken off
		taken = 0,
		events = {} :: { Event },
	}, Chase)
end

export type Chase = typeof(Chase.new(nil :: any, nil :: any, 1))

local function let(self: Chase, i: number)
	local unit = table.remove(self.units, i) :: Unit
	self.traffic:remove(unit.car)
end

function Chase.clear(self: Chase)
	for i = #self.units, 1, -1 do
		let(self, i)
	end
	table.clear(self.trail)
	table.clear(self.events)
	self.first, self.heat, self.since, self.wave, self.restFor, self.spawnIn, self.blockIn = 0, 0, 0, 0, QUIET, 0, BLOCK * 0.5
	self.pace, self.lost, self.caught, self.isCaught, self.nearest, self.away, self.taken = SLOWEST, 0, 0, false, math.huge, 0, 0
end

local function follow(self: Chase, x: number, z: number)
	local trail = self.trail
	local last = trail[#trail]
	if last then
		local d = math.sqrt((last.x - x) ^ 2 + (last.z - z) ^ 2)
		if d < STEP then
			return
		elseif d > 60 then
			-- Put back on the road somewhere else.
			self.first += #trail
			table.clear(trail)
		end
	end
	table.insert(trail, vector.create(x, 0, z))
	if #trail > LONG then
		table.remove(trail, 1)
		self.first += 1
	end
end

local function enlist(self: Chase, car: Car, role: string, at: number)
	car.y = (self.ground(car.x, car.z))
	table.insert(self.units, { car = car, role = role, at = at, side = if #self.units % 2 == 0 then 1 else -1, stuck = 0, laneIn = 0, swerve = 0, age = 0 })
end

-- Somewhere back along the trail, where nobody is looking.
local function spawn(self: Chase, me: Traffic.Body): boolean
	local trail = self.trail
	for i = #trail - BEHIND // STEP, math.max(#trail - FURTHER // STEP, 1), -2 do
		if i < 1 then
			return false
		end
		local p, q = trail[i], trail[i + 1]
		local isFree = true
		for _, car in self.traffic.cars do
			if (car.x - p.x) ^ 2 + (car.z - p.z) ^ 2 < (car.half + 8) ^ 2 then
				isFree = false
				break
			end
		end
		local dx, dz = p.x - me.x, p.z - me.z
		if isFree and dx * dx + dz * dz > 70 * 70 then
			local car = self.traffic:addPolice(p.x, p.z, math.atan2(q.x - p.x, q.z - p.z), math.max(me.v + 5, 18))
			if car then
				enlist(self, car, "Pursue", self.first + i)
				return true
			end
		end
	end
	return false
end

-- Lying across every lane that goes the player's way. The other side of the road stays open.
local function block(self: Chase, me: Traffic.Body): boolean
	local spots = self.traffic:across(me, 230, 420)
	if not spots then
		return false
	end
	for i, spot in spots do
		if i > 2 then
			break
		end
		local car = self.traffic:addPolice(spot.x, spot.z, spot.h + math.rad(if i % 2 == 0 then 78 else -78), 0)
		if car then
			enlist(self, car, "Block", 0)
		end
	end
	return true
end

-- Where to go, and how fast.
local function aim(self: Chase, unit: Unit, me: Traffic.Body, gap: number): (number, number, number)
	local car, trail = unit.car, self.trail
	local top = math.max(self.pace * PACE[math.max(self.heat, 1)], SLOWEST)
	if gap < CLOSE or #trail < 3 then
		-- At the rear corner of the car, where it hurts most.
		local ahead = 0.25 + gap * 0.012
		local side = unit.side * (if gap < 9 then 0.5 else 1.1)
		local x = me.x + me.vx * ahead + math.cos(me.h) * side
		local z = me.z + me.vz * ahead - math.sin(me.h) * side
		return x, z, math.min(top + 3, math.max(me.v, 0) + math.clamp(gap * 0.25, 2.4, 5))
	end
	-- The nearest point of the trail, looked for from the last one on, and then some way further along.
	local i = math.clamp(unit.at - self.first, 1, #trail)
	local function away(k: number): number
		return (trail[k].x - car.x) ^ 2 + (trail[k].z - car.z) ^ 2
	end
	while i < #trail and away(i + 1) <= away(i) do
		i += 1
	end
	unit.at = self.first + i
	local p = trail[math.min(i + math.ceil(math.clamp(car.v * 0.42, 7, 22) / STEP), #trail)]
	-- Brakes for the bends ahead before they are there.
	for k = i + 2, math.min(i + math.ceil((car.v * car.v / 12 + 12) / STEP), #trail - 2), 2 do
		local a, b, c = trail[k - 2], trail[k], trail[k + 2]
		if a and b and c then
			local turn = (math.atan2(c.x - b.x, c.z - b.z) - math.atan2(b.x - a.x, b.z - a.z) + math.pi) % (2 * math.pi) - math.pi
			local bend = math.abs(turn) / (2 * STEP)
			if bend > 0.004 then
				top = math.min(top, math.sqrt(GRIP * 0.85 / bend + 12 * math.max(k - i - 3, 0) * STEP))
			end
		end
	end
	return p.x, p.z, math.min(top, math.max(me.v, 0) + math.clamp((gap - 10) * 0.35, 3, 17))
end

-- Steps aside for what is in the way. Returns how far, and how fast it can still go.
local function dodge(self: Chase, unit: Unit, wanted: number): (number, number)
	local car = unit.car
	local s, c = math.sin(car.h), math.cos(car.h)
	local reach = 9 + car.v * 1.1
	local shift, least = 0, math.huge
	for _, other in self.traffic.cars do
		if other == car then
			continue
		end
		local dx, dz = other.x - car.x, other.z - car.z
		local along, side = dx * s + dz * c, dx * c - dz * s
		if along < 0 or along > reach or math.abs(side) > 5 then
			continue
		end
		local closing = car.v - (other.vx * s + other.vz * c)
		local room = (car.width + other.width) / 2 + 0.55
		if closing > 0.5 and math.abs(side) < room and along < least and along < 8 + closing * 1.6 then
			least = along
			-- Past it on whichever side is nearer.
			local near, far = side - room - 0.2, side + room + 0.2
			if side <= 0 then
				near, far = far, near
			end
			local _, isSoft = self.ground(other.x + c * (near - side), other.z - s * (near - side))
			shift = if isSoft then far else near
			if along - car.half - other.half < closing * 0.6 and math.abs(side) < room * 0.75 then
				wanted = math.min(wanted, math.max(car.v - closing, 0) + 3)
			end
		end
	end
	return shift, wanted
end

local function drive(self: Chase, unit: Unit, me: Traffic.Body, gap: number, dt: number)
	local car = unit.car
	local x, z, wanted = aim(self, unit, me, gap)
	local shift, speed = dodge(self, unit, wanted)
	unit.swerve += (math.clamp(shift, -4.2, 4.2) - unit.swerve) * math.min(1, dt * 7)
	local dx, dz = x + math.cos(car.h) * unit.swerve - car.x, z - math.sin(car.h) * unit.swerve - car.z
	local far = math.max(math.sqrt(dx * dx + dz * dz), 3)
	local turn = (math.atan2(dx, dz) - car.h + math.pi) % (2 * math.pi) - math.pi
	local bend = 2 * math.sin(math.clamp(turn, -math.pi / 2, math.pi / 2)) / far
	-- Slower where the way bends.
	speed = math.min(speed, math.sqrt(GRIP / math.max(math.abs(bend), 1e-3)))
	if math.abs(turn) > 1.2 then
		speed = math.min(speed, 7)
	end
	local most = math.min(TIGHT, GRIP / math.max(car.v * car.v, 1))
	bend = math.clamp(bend, -most, most)
	local push = math.clamp((speed - car.v) * 2.5, -11, 7.5)
	car.a = push
	car.isBraking = push < -2
	car.v = math.max(0, car.v + push * dt)
	local way = car.v * dt
	car.h += bend * way
	car.x += math.sin(car.h) * way
	car.z += math.cos(car.h) * way
	car.steer += (math.atan(bend * (car.kind.front - car.kind.rear)) - car.steer) * math.min(1, dt * 9)
	unit.stuck = if car.v < 1.5 and gap > 25 then unit.stuck + dt else 0
end

local function settle(self: Chase, unit: Unit)
	local car = unit.car
	local s, c = math.sin(car.h), math.cos(car.h)
	local front, rear = car.kind.front, car.kind.rear
	local fy, ry = (self.ground(car.x + s * front, car.z + c * front)), (self.ground(car.x + s * rear, car.z + c * rear))
	car.y = ry + (fy - ry) * (-rear / (front - rear))
	car.pitch = math.atan((fy - ry) / (front - rear))
	car.vx, car.vz = s * car.v, c * car.v
end

local function tell(self: Chase, kind: string, points: number)
	table.insert(self.events, { kind = kind, points = points })
end

-- Every frame, before the traffic moves. me: the player, in metres that never shift.
function Chase.step(self: Chase, dt: number, me: Traffic.Body)
	if self.isCaught then
		-- It is over. They pull up.
		for _, unit in self.units do
			local car = unit.car
			if car.state == "Chase" then
				car.v = math.max(0, car.v - 9 * dt)
				car.isBraking = true
				car.x += math.sin(car.h) * car.v * dt
				car.z += math.cos(car.h) * car.v * dt
				settle(self, unit)
			end
		end
		return
	end
	follow(self, me.x, me.z)
	self.pace = math.max(SLOWEST, me.v, self.pace - 0.35 * dt)
	if self.heat == 0 then
		self.restFor -= dt
		if self.restFor <= 0 and me.v > 6 and spawn(self, me) then
			self.wave += 1
			self.heat, self.since, self.spawnIn, self.lost, self.caught = math.min(self.wave, 3), 0, 4, 0, 0
			self.spare = 1
			tell(self, "Police", 0)
		end
		return
	end
	self.since += dt
	local stars = math.min(math.min(self.wave, 3) + self.since // WORSE, #CARS)
	if stars > self.heat then
		self.heat = stars
		self.spare += 1
		tell(self, "Star", 0)
	end

	local nearest, followers = math.huge, 0
	for i = #self.units, 1, -1 do
		local unit = self.units[i]
		local car = unit.car
		unit.age += dt
		if car.state == "Gone" then
			table.remove(self.units, i)
			continue
		end
		local gap = math.sqrt((car.x - me.x) ^ 2 + (car.z - me.z) ^ 2)
		unit.laneIn -= dt
		if unit.laneIn <= 0 then
			unit.laneIn = 0.5
			self.traffic:anchor(car)
		end
		if car.state == "Loose" then
			-- Every blow is counted once.
			local hit = car.hitAt
			car.harm, car.hitAt = (car.harm or 0) + math.max(hit - 3, 0), 0
			if hit > HARD or (car.harm or 0) > TOUGH or (car.loose > 1.5 and not car.isUp) then
				-- That one stays behind, as any other wreck.
				car.isPolice = false
				table.remove(self.units, i)
				self.taken += 1
				if gap < WITNESS then
					tell(self, "Takedown", TAKEN) -- further off it was not the player's doing
				end
				continue
			elseif car.loose > 0.8 and car.isUp ~= false then
				car.isBack = true
			end
		elseif unit.role == "Block" then
			settle(self, unit)
			local past = (car.x - me.x) * math.sin(me.h) + (car.z - me.z) * math.cos(me.h)
			if gap < 60 and past < -8 then
				unit.role, unit.at = "Pursue", self.first + #self.trail
			elseif gap > 480 or (past < 0 and gap > 120) or unit.age > 45 and gap > 200 then
				let(self, i)
				continue
			end
		else
			drive(self, unit, me, gap, dt)
			settle(self, unit)
			if unit.stuck > 4 or gap > 380 then
				let(self, i)
				continue
			end
		end
		if unit.role == "Pursue" then
			followers += 1
			nearest = math.min(nearest, gap)
		end
	end
	self.nearest = nearest

	-- Others only find their way here while somebody still sees the player.
	self.spawnIn -= dt
	local isBlind = nearest > Chase.SEEN
	if self.spawnIn <= 0 and (not isBlind or (self.spare > 0 and self.lost > 0.25)) and followers < math.min(CARS[self.heat], self.most) then
		local isThere = spawn(self, me)
		self.spawnIn = if isThere then 6 else 1
		self.spare -= if isThere and isBlind then 1 else 0
	end
	if self.heat >= 3 then
		self.blockIn -= dt
		if self.blockIn <= 0 and nearest < Chase.SEEN and me.v > 12 then
			self.blockIn = if block(self, me) then BLOCK else 1
		end
	end

	self.lost = if nearest > Chase.SEEN then self.lost + dt / Chase.LOSE else math.max(self.lost - dt / 3, 0)
	self.caught = if math.abs(me.v) < HOLD and nearest < NEAR then self.caught + dt / Chase.CATCH else math.max(self.caught - dt / 2, 0)
	if self.caught >= 1 then
		self.isCaught = true
		tell(self, "Busted", 0)
	elseif self.lost >= 1 then
		self.away += 1
		tell(self, "Got away", AWAY * math.min(self.away, 4))
		for i = #self.units, 1, -1 do
			let(self, i)
		end
		self.heat, self.restFor, self.lost, self.caught, self.nearest = 0, REST, 0, 0, math.huge
	end
end

return Chase

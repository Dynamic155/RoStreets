--!strict
-- Drives a rival down the road: as fast as they dare, round whoever is in the way, and a little slower or faster so that
-- it stays a race. Follows the middle of the road's line, straight on at every turning. No Roblox calls.
local Profiles = require("../Road/Profiles")
local Route = require("../Road/Route")
local Shapes = require("../Road/Shapes")

local Rival = {}
Rival.__index = Rival

local PULL, STOP = 5.2, 9 -- m/s2
local ASIDE = 5.5 -- m/s, the most it moves sideways
local LOOK = 110 -- m
local BESIDE = 2.15 -- m between the middles of two cars that pass each other
local HALF = 2.3
local SIDE = 9.5 -- m/s2 they take a bend with

-- pace: m/s when they are level. way: where it stands, m from the beginning of the road. side: which side of the road.
function Rival.new(first: Route.Piece, leftHand: boolean, pace: number, way: number)
	return setmetatable({
		piece = first, nextPiece = Route.next(first.exits[1], leftHand), leftHand = leftHand, s = way, way = way, d = 0, sideways = 0, v = 0, a = 0, pace = pace,
		x = 0, y = 0, z = 0, h = 0, yaw = 0, isOff = false, lanes = {} :: { number }, thinkIn = 0, aim = 0, bend = 99, blocked = math.huge, blockedV = 0,
	}, Rival)
end
export type Rival = typeof(Rival.new(nil :: any, true, 1, 0))

local function lanesOf(self: Rival, piece: Route.Piece): { number }
	local profile, hand, list = Profiles.list[piece.profile], if self.leftHand then -1 else 1, {}
	for i = 1, math.max(1, math.floor(profile.lanes)) do
		table.insert(list, hand * (profile.median / 2 + profile.laneWidth * (i - 0.5)))
	end
	-- And where one should not drive: beside the lanes, and, if there is nothing in between, against the traffic.
	if profile.shoulder > 2 then
		table.insert(list, hand * (Profiles.asphalt(profile) - 1.15))
	end
	if profile.median == 0 then
		table.insert(list, -hand * profile.laneWidth / 2)
	end
	return list
end

-- Where a car is, seen along this road: m ahead, and m from the middle. Nil when it is not on it.
local function spot(self: Rival, x: number, z: number): (number?, number)
	local piece = self.piece
	local px, pz = Route.toLocal(piece.frame, x, z)
	if pz > -20 then
		local _, d, s = Shapes.project(piece.path, px, pz)
		if s < piece.path.length then
			return s - self.s, d
		end
	end
	local other = self.nextPiece
	px, pz = Route.toLocal(other.frame, x, z)
	local _, d, s = Shapes.project(other.path, px, pz)
	if s >= 0 and s < other.path.length then
		return piece.path.length - self.s + s, d
	end
	return nil, 0
end

-- As fast as the bends ahead let anybody go, m/s.
local function bendOf(self: Rival): number
	local piece, s = self.piece, self.s
	local before: number? = nil
	local most = 99
	for i = 0, 4 do
		local at = s + i * 14
		if at > piece.path.length then
			if piece == self.nextPiece then
				break
			end
			s -= piece.path.length
			at -= piece.path.length
			piece, before = self.nextPiece, nil
			if at > piece.path.length then
				break
			end
		end
		local _, _, _, h = Shapes.at(piece.path, at, 0)
		if before then
			local turn = math.abs(h - before) / 14 -- rad for every metre
			if turn > 1e-4 then
				-- Further away there is still time to brake.
				most = math.min(most, math.sqrt(SIDE / turn + 2 * STOP * 0.6 * (i - 1) * 14))
			end
		end
		before = h
	end
	return most
end

-- ahead: how far in front of them the player is, m. cars: in traffic, with the player's own among them.
function Rival.step(self: Rival, dt: number, ahead: number, cars: { any })
	self.thinkIn -= dt
	if self.thinkIn <= 0 then
		self.thinkIn = 0.1
		local lanes = lanesOf(self, self.piece)
		if self.aim == 0 then
			self.aim = lanes[1]
			self.d = self.aim
		end
		local free, speed = {}, {}
		for i in lanes do
			free[i], speed[i] = LOOK, 99
		end
		local gapHere, vHere = math.huge, 0
		for _, car in cars do
			if math.abs(car.x - self.x) + math.abs(car.z - self.z) > LOOK * 1.5 then
				continue
			end
			local far, d = spot(self, car.x, car.z)
			if not far or far < -(HALF + car.half + 1) then
				continue
			end
			local gap = far - HALF - car.half
			local along = car.vx * math.sin(self.h) + car.vz * math.cos(self.h)
			for i, lane in lanes do
				if math.abs(d - lane) < BESIDE and gap - math.max(-along, 0) * 1.5 < free[i] then
					free[i], speed[i] = gap - math.max(-along, 0) * 1.5, along
				end
			end
			if gap > -HALF and math.abs(d - self.d) < BESIDE - 0.15 and gap < gapHere then
				gapHere, vHere = gap, car.vx * math.sin(self.h) + car.vz * math.cos(self.h)
			end
		end
		self.blocked, self.blockedV = gapHere, vHere
		-- The lane that lasts longest at this speed, and rather the one it is in.
		local best, most = self.aim, -math.huge
		for i, lane in lanes do
			local lasts = free[i] / math.max(self.v - speed[i], 1)
			local worth = math.min(lasts, 8) - math.abs(lane - self.d) * 0.3 + (if math.abs(lane - self.aim) < 0.5 then 0.8 else 0)
			if lane * self.aim < 0 or lane * lanes[1] < 0 then
				worth -= 2.5 -- only for a good reason
			elseif math.abs(lane) > math.abs(lanes[1]) + 4 then
				worth -= 1
			end
			if free[i] < 3 and math.abs(lane - self.d) > 1 then
				worth -= 20 -- somebody is beside it there
			end
			if worth > most then
				best, most = lane, worth
			end
		end
		self.aim = best
		self.bend = bendOf(self)
	end
	-- Lets the other one catch up a little, and tries harder from behind.
	local wanted = math.min(self.pace * (1 + math.clamp(ahead / 170, -0.2, 0.2)), self.bend)
	if self.blocked < 60 then
		wanted = math.min(wanted, math.max(self.blockedV + (self.blocked - 7) * 0.7, 0))
	end
	local change = math.clamp((wanted - self.v) * 2, -STOP, PULL * math.clamp(1.25 - self.v / 75, 0.3, 1))
	self.a = change
	self.v = math.max(0, self.v + change * dt)
	local rate = math.min(ASIDE, self.v * 0.28)
	local side = math.clamp((self.aim - self.d) * 1.6, -rate, rate)
	self.sideways += (side - self.sideways) * math.min(1, dt * 6)
	self.d += self.sideways * dt
	self.s += self.v * dt
	self.way += self.v * dt
	while self.s >= self.piece.path.length do
		self.s -= self.piece.path.length
		self.piece = self.nextPiece
		self.nextPiece = Route.next(self.piece.exits[1], self.leftHand)
	end
	self:place(dt)
end

-- Stands in the nth lane from the middle, if there are so many.
function Rival.line(self: Rival, n: number)
	local profile = Profiles.list[self.piece.profile]
	local lane = math.min(n, math.max(1, math.floor(profile.lanes)))
	self.d = (if self.leftHand then -1 else 1) * (profile.median / 2 + profile.laneWidth * (lane - 0.5))
	self.aim = self.d
	self:place(0)
end

function Rival.place(self: Rival, dt: number)
	local x, y, z, h = Shapes.at(self.piece.path, self.s, self.d)
	local p = Route.toWorld(self.piece.frame, x, y, z, h + math.atan2(self.sideways, math.max(self.v, 3)))
	if dt > 0 then
		local turn = (p.heading - self.h + math.pi) % (2 * math.pi) - math.pi
		self.yaw = turn / dt
	end
	self.x, self.y, self.z, self.h = p.x, p.y, p.z, p.heading
end

-- The stretch after this one, straight on.
function Rival.after(piece: Route.Piece, leftHand: boolean): Route.Piece
	return Route.next(piece.exits[1], leftHand)
end

return Rival

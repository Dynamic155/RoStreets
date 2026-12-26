--!strict
-- The room this player is in, if any: talks to the server, keeps the friends' cars, and shares the traffic.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared.Net.Rules)
local Wire = require(Shared.Net.Wire)
local Remote = require("./Remote")

local CAR_EVERY, ALONE_EVERY = 1 / 20, 1 / 4 -- s
local TRAFFIC_EVERY = 1 / 8
local PLACE_EVERY = 4

local Party = {}
Party.__index = Party

-- folder: where cars go.
function Party.new(folder: Instance)
	local self: any = setmetatable({
		ask_ = ReplicatedStorage:WaitForChild("Room") :: RemoteFunction,
		event = ReplicatedStorage:WaitForChild("RoomEvent") :: RemoteEvent,
		packet = ReplicatedStorage:WaitForChild("RoomPacket") :: any,
		folder = folder,
		room = nil :: any, -- as the server last told
		friends = {} :: { [number]: any }, -- Remote, by serial
		scores = {} :: { [number]: { metres: number, points: number, finished: number } },
		total = 0,
		world = nil :: any, view = nil :: any, -- while this player is out on the road of the room
		effects = nil :: any,
		carIn = 0, trafficIn = 0, placeIn = 0,
		bodies = {} :: { any },
		isBusy = false,
		-- For the screens.
		onRoom = function(_room: any, _before: any) end,
		onSay = function(_text: string) end,
		onBonus = function(_cash: number, _goal: number) end,
		onRide = function(_cash: number) end,
	}, Party)
	self.event.OnClientEvent:Connect(function(what: string, ...: any)
		local run: ((any, ...any) -> ())? = (Party :: any)["hear_" .. what]
		if run then
			run(self, ...)
		end
	end)
	self.packet.OnClientEvent:Connect(function(b: any)
		self:receive(b)
	end)
	return self
end

-- Yields. Returns the answer, or false and why not.
function Party.ask(self: any, action: string, a: any?, b: any?): (any, string?)
	local ok, answer, problem = pcall(function()
		return self.ask_:InvokeServer(action, a, b)
	end)
	if not ok then
		return false, "The server did not answer"
	end
	return answer, problem
end

function Party.isIn(self: any): boolean
	return self.room ~= nil
end

function Party.member(self: any, serial: number?): any
	for _, m in if self.room then self.room.members else {} do
		if m.serial == serial then
			return m
		end
	end
	return nil
end

function Party.me(self: any): any
	return if self.room then self:member(self.room.me) else nil
end

function Party.isHost(self: any): boolean
	return self.room ~= nil and self.room.host == self.room.me
end

-- ---------------------------------------------------------------- What the server says

function Party.hear_room(self: any, room: any)
	local before = self.room
	self.room = room
	if not room or (before and before.code ~= room.code) then
		for serial, friend in self.friends do
			friend:destroy()
			self.friends[serial] = nil
		end
		self.scores = {}
	end
	if room then
		self.total = room.total
		local here: { [number]: boolean } = {}
		for _, m in room.members do
			if m.serial ~= room.me then
				here[m.serial] = true
				local friend = self.friends[m.serial]
				if friend and friend.isLeft == room.settings.left then
					friend:dress(m)
				else
					if friend then
						friend:destroy()
					end
					self.friends[m.serial] = Remote.new(m, self.folder, room.settings.left)
				end
			end
		end
		for serial, friend in self.friends do
			if not here[serial] then
				friend:destroy()
				self.friends[serial] = nil
			end
		end
	end
	self.onRoom(room, before)
end

function Party.hear_say(self: any, text: string)
	self.onSay(text)
end

function Party.hear_claim(self: any, id: number, serial: number)
	if self.view then
		self.view.traffic:give(id, serial)
	end
end

function Party.hear_dent(self: any, serial: number, px: number, py: number, pz: number, x: number, y: number, z: number, speed: number, width: number)
	local friend = self.friends[serial]
	if friend and self.world then
		friend:dent(vector.create(px, py, pz), vector.create(x, y, z), speed, width, self.effects)
	end
end

function Party.hear_mend(self: any, serial: number)
	local friend = self.friends[serial]
	if friend then
		friend:mend()
	end
end

function Party.hear_tally(self: any, scores: { { number } }, total: number)
	for _, line in scores do
		self.scores[line[1]] = { metres = line[2], points = line[3], finished = line[4] }
	end
	self.total = total
end

function Party.hear_bonus(self: any, cash: number, goal: number)
	self.onBonus(cash, goal)
end

function Party.hear_ride(self: any, cash: number)
	self.onRide(cash)
end

function Party.receive(self: any, b: any)
	local kind = Wire.kindOf(b)
	if not kind or not self.room then
		return
	end
	local serial, sent = Wire.from(b)
	local friend = self.friends[serial]
	if not friend then
		return
	end
	if kind == Wire.CAR then
		local state = Wire.readCar(b)
		if state then
			friend:hear(state)
		end
	elseif self.view then
		local traffic = self.view.traffic
		if kind == Wire.TRAFFIC then
			local late = workspace:GetServerTimeNow() - sent
			for _, news in Wire.readTraffic(b) do
				traffic:hear(news, serial, late)
			end
		else
			for _, news in Wire.readWrecks(b, 0) do
				traffic:hearWreck(news, serial)
			end
		end
	end
end

-- ---------------------------------------------------------------- Out on the road

-- This player is on the road of the room now, or no longer.
function Party.enter(self: any, world: any, view: any, hasOthers: boolean)
	self.world, self.view = world, view
	self.carIn, self.trafficIn, self.placeIn = 0, 0, 0
	if view then
		local place = 0
		for i, m in self.room.members do
			if m.serial == self.room.me then
				place = i - 1
			end
		end
		-- Listens for a moment before putting cars of its own on the road.
		view.traffic.fillAt = view.traffic.clock + (if hasOthers then 1.4 else 0) + place * 0.45
		view.traffic.onClaim = function(id: number, isGone: boolean)
			self.event:FireServer("claim", id, isGone)
		end
	end
end

function Party.quit(self: any)
	self.world, self.view = nil, nil
	for _, friend in self.friends do
		friend.state = nil
		friend:update(0, 0, { originX = 0, originZ = 0 }, nil, false)
	end
end

function Party.now(_: any): number
	return workspace:GetServerTimeNow()
end

-- Whoever sits in the same car as this player, or this player's driver.
function Party.driver(self: any): any
	local me = self:me()
	return if me and me.rides then self.friends[me.rides] else nil
end

-- The colour of a friend's car that is touching this one.
function Party.touching(self: any, me: any): Color3?
	for _, friend in self.friends do
		if friend.isSolid and (friend.body.x - me.x) ^ 2 + (friend.body.z - me.z) ^ 2 < (friend.body.half + me.half + 0.3) ^ 2 then
			return friend.visuals.body.damage.options.color
		end
	end
	return nil
end

function Party.push(self: any, gravity: number)
	if self.world then
		for _, friend in self.friends do
			friend:push(self:now(), self.world, gravity)
		end
	end
end

function Party.shift(self: any, move: Vector3)
	for _, friend in self.friends do
		friend:shift(move)
	end
end

function Party.dent(self: any, point: vector, push: vector, speed: number, width: number)
	if self.world then
		self.event:FireServer("dent", point.x, point.y, point.z, push.x, push.y, push.z, speed, width)
	end
end

function Party.mend(self: any)
	if self.world then
		self.event:FireServer("mend")
	end
end

-- Every frame before the traffic moves. me: this player's car as traffic sees it. mine: what to tell the others, or nil
-- while riding along.
function Party.update(self: any, dt: number, me: any, mine: (() -> any)?)
	local world, view = self.world, self.view
	if not self.room or not world then
		return
	end
	local now = self:now()
	local isContact = self.room.settings.contact
	local traffic = if view then view.traffic else nil
	local hasOthers = false
	table.clear(self.bodies)
	local riding = self:driver()
	for serial, friend in self.friends do
		local m = self:member(serial)
		if m and (not m.isDriving or m.rides) then
			friend.state = nil -- gone indoors, or a passenger
		end
		-- Passengers listen as well.
		hasOthers = hasOthers or (m ~= nil and m.isDriving)
		friend:update(dt, now, world, me, isContact and riding == nil and not (m and m.rides))
		if friend:isHere() and not (m and m.rides) then
			table.insert(self.bodies, friend.body)
			if friend.behind then
				table.insert(self.bodies, friend.behind)
			end
		end
	end
	if traffic then
		table.clear(traffic.others)
		for _, body in self.bodies do
			table.insert(traffic.others, body)
		end
	end
	if not mine then
		return
	end
	self.carIn -= dt
	if self.carIn <= 0 then
		self.carIn = math.max(self.carIn + (if hasOthers then CAR_EVERY else ALONE_EVERY), 0)
		local state = mine()
		state.time, state.serial = now, 0
		self.packet:FireServer(Wire.car(state))
	end
	self.trafficIn -= dt
	if self.trafficIn <= 0 and view and hasOthers then
		self.trafficIn = math.max(self.trafficIn + TRAFFIC_EVERY, 0)
		local list, wrecks = view:news()
		for _, b in Wire.traffic(list, 0, now) do
			self.packet:FireServer(b)
		end
		for _, b in Wire.wrecks(wrecks, 0, now) do
			self.packet:FireServer(b)
		end
	end
	self.placeIn -= dt
	if self.placeIn <= 0 then
		self.placeIn = PLACE_EVERY
		self.event:FireServer("place", world:place())
	end
end

-- What one still has to do in this mode, in a few words, or nil.
function Party.goal(self: any): (number, number)
	local room = self.room
	local out = 0
	for _, m in room.members do
		out += if m.isDriving then 1 else 0
	end
	return self.total, Rules.goal(room.level, out)
end

return Party

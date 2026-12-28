--!strict
-- Rooms: who drives with whom, on which road and by which rules. Each player's own device runs their car and the
-- traffic nearest to them; the server passes that on to the others in the room, keeps the count, and checks that what
-- it is told could be true.
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Offers = require(Shared.Garage.Offers)
local Profiles = require(Shared.Road.Profiles)
local Cars = require(Shared.Garage.Cars)
local Rules = require(Shared.Net.Rules)
local Wire = require(Shared.Net.Wire)
local Save = require("./Save")

local Rooms = {}

-- Filled in by Main. After somebody has got to the end of a race.
Rooms.onWin = function(_player: Player) end

local FAR, FAR_TRAFFIC = 1200, 900 -- m; from further away one only hears now and then, and nothing of the traffic
local PACKETS, BYTES = 90, 45000 -- a second from one player
local EVENTS = 60 -- a second from one player: claims, dents and the like
local LOAD = 40 -- s for everyone to have the new road before a race starts without them
local TTL, RENEW = 150, 50 -- s a room stays listed for other servers, and how often that is renewed
local HOLD = 30 -- s a place is kept warm for nobody

type Member = {
	player: Player, serial: number, room: Room,
	isDriving: boolean, isReady: boolean, rideFor: number, -- s
	rides: number?, rode: number?, wants: number?, -- whose car they sit in, sat in until just now, or would like to sit in
	isWatching: boolean, -- came in the middle of a race; rides says whom they look at
	place: any, -- the exit behind them, for those who want to come
	x: number, z: number, at: number, -- where and when they were last heard of
	last: number, counted: number, credit: number, -- points of the run going on, and all that the team was given
	metres: number, finished: number?, prize: number?, rank: number?, isRacing: boolean,
	skipped: number,
	second: number, packets: number, bytes: number, events: number,
}
type Room = {
	code: string, isPublic: boolean, host: number, members: { Member }, nextSerial: number, seed: number, settings: Rules.Settings,
	isOn: boolean, -- out on the road, all of them together. A room for strangers always is
	phase: string, -- Open; for a race Loading, Count, Racing and Results
	starters: number, -- of a race, or of the last one driving
	-- When the others have to be there; for the last one driving, when the next one is out.
	round: number, startAt: number, endAt: number, since: number, total: number, level: number, tallyIn: number, banned: { [number]: boolean },
}

local rooms: { [string]: Room } = {}
local byPlayer: { [Player]: Member } = {}
local asking: { [Player]: boolean } = {}
local events: RemoteEvent
local packets: UnreliableRemoteEvent
local codes: any, open: any = nil, nil
local pick = Random.new()

local function now(): number
	return workspace:GetServerTimeNow()
end

-- ---------------------------------------------------------------- Telling

-- How somebody's car looks, from their save and not from their device.
local function lookOf(player: Player): any
	local record = Save.get(player)
	if not record then
		return { car = Cars.list[1].id }
	end
	local garage = record.garage
	return {
		car = record.car, parts = garage.parts, setup = garage.setup, paint = garage.paint, isVip = garage.passes.vip == true,
		plate = if garage.passes.plate and record.plate ~= "" then record.plate else Offers.plateFor(player.UserId),
	}
end

local function show(room: Room)
	local members = {}
	for _, m in room.members do
		table.insert(members, {
			serial = m.serial, name = m.player.DisplayName, id = m.player.UserId, look = lookOf(m.player), isDriving = m.isDriving, rides = m.rides, wants = m.wants, isWatching = m.isWatching,
			isRacing = m.isRacing, finished = m.finished, rank = m.rank, prize = m.prize, metres = m.metres,
		})
	end
	for _, m in room.members do
		events:FireClient(m.player, "room", {
			code = room.code, isPublic = room.isPublic, isOn = room.isOn, me = m.serial, host = room.host, settings = room.settings, seed = room.seed,
			phase = room.phase, round = room.round, startAt = room.startAt, endAt = room.endAt, total = room.total, level = room.level, members = members,
		})
	end
end

local function say(room: Room, text: string, but: Member?)
	for _, m in room.members do
		if m ~= but then
			events:FireClient(m.player, "say", text)
		end
	end
end

local function drivers(room: Room): { Member }
	local list = {}
	for _, m in room.members do
		if m.isDriving then
			table.insert(list, m)
		end
	end
	return list
end

local function find(room: Room, serial: any): Member?
	for _, m in room.members do
		if m.serial == serial then
			return m
		end
	end
	return nil
end

-- ---------------------------------------------------------------- Listed for other servers

-- Runs something that may fail, such as when the game is not published. Yields.
local function try(action: () -> any): any
	local ok, result = pcall(action)
	return if ok then result else nil
end

local function list(room: Room)
	if not codes then
		return
	end
	-- A room may have space while the server has none.
	local isFull = try(function()
		return #Players:GetPlayers() >= Players.MaxPlayers
	end) == true
	local entry = { job = game.JobId, count = #room.members, isFull = isFull }
	local isOpen = room.isPublic and #room.members < Rules.MOST and not isFull
	task.spawn(try, function()
		codes:SetAsync(room.code, entry, TTL)
	end)
	if room.isPublic then
		task.spawn(try, function()
			if isOpen then
				-- Fullest first.
				open:SetAsync(room.code, entry, TTL, Rules.MOST - entry.count)
			else
				open:RemoveAsync(room.code)
			end
		end)
	end
end

local function unlist(room: Room)
	if codes then
		task.spawn(try, function()
			codes:RemoveAsync(room.code)
		end)
		if room.isPublic then
			task.spawn(try, function()
				open:RemoveAsync(room.code)
			end)
		end
	end
end

-- Sends somebody to the server where a room is. Yields.
local function send(player: Player, job: string, code: string): boolean
	-- Their progress is saved here first, so that it is there when they arrive.
	Save.keep(player)
	local ok, problem = pcall(function()
		local options = Instance.new("TeleportOptions")
		options.ServerInstanceId = job
		options:SetTeleportData({ room = code })
		TeleportService:TeleportAsync(game.PlaceId, { player }, options)
	end)
	if not ok then
		warn(`Slipstream Streets: {player.Name} could not be sent to room {code}. {problem}`)
	end
	return ok
end

-- ---------------------------------------------------------------- Coming and going

local function newRoom(isPublic: boolean): Room
	local code
	repeat
		code = Rules.newCode(function(a, b)
			return pick:NextInteger(a, b)
		end)
	until not rooms[code]
	local settings = Rules.start()
	-- Strangers cannot wreck each other.
	settings.contact = not isPublic
	local room: Room = {
		code = code, isPublic = isPublic, host = 0, members = {}, nextSerial = 1, seed = pick:NextInteger(1, 2 ^ 31 - 1), settings = settings,
		isOn = isPublic, phase = "Open", starters = 0, round = if isPublic then 1 else 0, startAt = 0, endAt = 0, since = now(), total = 0, level = 0, tallyIn = 0, banned = {},
	}
	rooms[code] = room
	return room
end

local function close(room: Room)
	rooms[room.code] = nil
	unlist(room)
end

local function finishRace(room: Room)
	room.phase, room.since = "Results", now()
	show(room)
end

local function leave(player: Player, isGone: boolean?)
	local m = byPlayer[player]
	if not m then
		return
	end
	byPlayer[player] = nil
	local room = m.room
	table.remove(room.members, table.find(room.members, m) :: number)
	if not isGone then
		events:FireClient(player, "room", nil)
	end
	if #room.members == 0 then
		close(room)
		return
	end
	for _, other in room.members do
		if other.rides == m.serial then
			other.rode, other.rides = m.serial, nil
		end
		if other.wants == m.serial then
			other.wants = nil
		end
	end
	if room.host == m.serial then
		-- Whoever has been here longest takes over.
		room.host = room.members[1].serial
		say(room, `{room.members[1].player.DisplayName} runs the room now`)
	end
	say(room, `{player.DisplayName} has left`)
	show(room)
	list(room)
end

local function enter(player: Player, room: Room): (boolean, string?)
	if #room.members >= Rules.MOST then
		return false, "That room is full"
	end
	if player.Parent ~= Players then
		return false, nil
	elseif room.banned[player.UserId] then
		return false, "You were asked to leave that room"
	end
	leave(player)
	local m: Member = {
		player = player, serial = room.nextSerial, room = room, isDriving = false, isReady = false, rideFor = 0, rides = nil, rode = nil, wants = nil, isWatching = false, place = nil,
		x = 0, z = 0, at = 0, last = 0, counted = 0, credit = 1000, metres = 0, finished = nil, prize = nil, rank = nil, isRacing = false, skipped = 0, second = 0, packets = 0, bytes = 0, events = 0,
	}
	-- Numbers are not used again for a long time, since the cars of whoever had it before may still be about.
	room.nextSerial = room.nextSerial % 4000 + 1
	while find(room, room.nextSerial) do
		room.nextSerial = room.nextSerial % 4000 + 1
	end
	if #room.members == 0 then
		room.host = m.serial
	end
	table.insert(room.members, m)
	byPlayer[player] = m
	say(room, `{player.DisplayName} has joined`, m)
	show(room)
	list(room)
	return true, nil
end

-- Goes to a room by its code, wherever it is. Yields.
local function join(player: Player, code: string): (boolean, string?)
	local room = rooms[code]
	if room then
		if byPlayer[player] and byPlayer[player].room == room then
			return true, nil
		end
		return enter(player, room)
	end
	local entry = if codes then try(function()
		return codes:GetAsync(code)
	end) else nil
	if type(entry) ~= "table" or type(entry.job) ~= "string" or entry.job == game.JobId then
		return false, "No room has that code"
	elseif type(entry.count) == "number" and entry.count >= Rules.MOST then
		return false, "That room is full"
	elseif entry.isFull then
		return false, "The server of that room is full. Try again in a minute"
	end
	return send(player, entry.job, code), "Could not get to that room"
end

-- Any room where strangers are welcome, or a new one. Yields.
local function quick(player: Player): (boolean, string?)
	local best: Room? = nil
	for _, room in rooms do
		if room.isPublic and #room.members < Rules.MOST and not room.banned[player.UserId] and (not best or #room.members > #best.members) and not (byPlayer[player] and byPlayer[player].room == room) then
			best = room
		end
	end
	if best then
		return enter(player, best)
	end
	local found = if open then try(function()
		return open:GetRangeAsync(Enum.SortDirection.Ascending, 10)
	end) else nil
	for _, item in (found or {}) :: { any } do
		local entry = item.value
		if type(entry) == "table" and type(entry.job) == "string" and entry.job ~= game.JobId and (entry.count or 0) < Rules.MOST and not entry.isFull then
			if send(player, entry.job, item.key) then
				return true, nil
			end
			break
		end
	end
	return enter(player, newRoom(true))
end

-- ---------------------------------------------------------------- What a member may ask

local function canRide(m: Member, driver: Member?): boolean
	if not driver or driver == m or not m.room.settings.rides or driver.rides or driver.wants then
		return false
	end
	local taken = 0
	for _, other in m.room.members do
		taken += if (other.rides == driver.serial or other.wants == driver.serial) and not other.isWatching and other ~= m then 1 else 0
	end
	local record = Save.get(driver.player)
	return taken < (if record then Cars.find(record.car).seats else 1)
end

local function stopRace(room: Room)
	room.phase = "Open"
	for _, m in room.members do
		m.isRacing, m.isReady, m.finished, m.rank, m.prize, m.metres = false, false, nil, nil, nil, 0
	end
end

local actions: { [string]: (Member, any, any) -> (any, string?) } = {
	set = function(m, id, value)
		local room = m.room
		local option = Rules.find(id)
		if m.serial ~= room.host or not option or not Rules.allows(id, value) then
			return false, "Only the host decides that"
		elseif id == "contact" and room.isPublic then
			return false, "Contact stays off with strangers"
		elseif room.isPublic then
			return false, "Open rooms all have the same rules"
		elseif option.isFixed and room.isOn then
			return false, "Not while you are on the road"
		end
		(room.settings :: any)[id] = value
		if id == "rides" and not value then
			for _, other in room.members do
				other.wants = nil
				if not other.isWatching then
					other.rides = nil
				end
			end
		end
		if id == "mode" then
			stopRace(room)
			room.total, room.level = 0, 0
		end
		show(room)
		return true
	end,
	-- Out onto the road. Returns the place to come in at.
	drive = function(m)
		local room = m.room
		if not room.isOn then
			return false, "The host sets off first"
		elseif Rules.isContest(room.settings.mode) and not (m.isRacing and room.phase ~= "Results" and not (room.settings.mode == "Last" and m.finished)) then
			return false, "The host starts the race"
		end
		local place, x, z = nil, 0, 0
		if not Rules.isContest(room.settings.mode) then
			-- Near whoever has been out there longest.
			for _, other in room.members do
				if other ~= m and other.isDriving and not other.rides and (other.x ~= 0 or other.z ~= 0) and now() - other.at < HOLD then
					place, x, z = other.place, other.x, other.z
					break
				end
			end
		end
		m.isDriving, m.rides, m.isWatching, m.last, m.at, m.x, m.z = true, nil, false, 0, now(), 0, 0
		show(room)
		return { place = place, x = x, z = z, hasOthers = #drivers(room) > 1 }
	end,
	park = function(m)
		m.isDriving, m.rides, m.isWatching, m.place, m.last = false, nil, false, nil, 0
		if m.isRacing and not m.finished then
			m.isRacing = false
		end
		for _, other in m.room.members do
			if other.rides == m.serial then
				other.rode, other.rides = m.serial, nil
			end
		end
		show(m.room)
		return true
	end,
	-- Gets into somebody's car, or asks for the seat while everyone is still indoors. Without a number, one's own.
	ride = function(m, serial)
		if serial == nil then
			m.wants = nil
			if not m.isWatching then
				m.rides = nil
			end
		else
			local driver = find(m.room, serial)
			if Rules.isContest(m.room.settings.mode) or not canRide(m, driver) then
				return false, "There is no seat free in that car"
			end
			if not m.room.isOn then
				for _, other in m.room.members do
					if other.wants == m.serial then
						other.wants = nil -- who has no car of their own out cannot take anybody
					end
				end
				m.wants = serial
				show(m.room)
				return true
			end
			for _, other in m.room.members do
				if other.rides == m.serial then
					other.rides = nil
				end
			end
			m.rides, m.rode, m.rideFor, m.isDriving, m.last = serial, nil, 0, true, 0
		end
		show(m.room)
		return true
	end,
	-- Where somebody is, for whoever is about to join them.
	where = function(m, serial)
		local other = find(m.room, serial)
		return if other and other.isDriving then { place = other.place, x = other.x, z = other.z } else false
	end,
	-- For whoever came in the middle of a race: looks at one of those who drive, or with isNext at the next of them.
	watch = function(m, isNext)
		local room = m.room
		if not room.isOn or not Rules.isContest(room.settings.mode) or (m.isRacing and not (room.settings.mode == "Last" and m.finished)) then
			return false, "There is no race to watch"
		end
		local racers: { Member }, at = {}, 0
		for _, other in room.members do
			if other ~= m and other.isRacing and (not other.finished or other.serial == m.rides) then
				table.insert(racers, other)
				if other.serial == m.rides then
					at = #racers
				end
			end
		end
		if #racers == 0 then
			return false, "The race is just over. You are in for the next one"
		end
		local chosen = racers[if at > 0 and not isNext then at else at % #racers + 1]
		m.rides, m.isWatching, m.isDriving = chosen.serial, true, true
		show(room)
		return { serial = chosen.serial }
	end,
	-- Everybody out, on a road nobody has seen.
	start = function(m)
		local room = m.room
		local isRace = Rules.isContest(room.settings.mode)
		if m.serial ~= room.host or room.isPublic then
			return false, "The host sets off"
		elseif room.isOn and not (isRace and room.phase == "Results") then
			return false, "You are out already"
		end
		stopRace(room)
		room.isOn, room.since, room.round, room.total, room.level = true, now(), room.round + 1, 0, 0
		room.phase = if isRace then "Loading" else "Open"
		room.seed = pick:NextInteger(1, 2 ^ 31 - 1)
		for _, member in room.members do
			member.isRacing, member.isDriving, member.isWatching, member.place, member.counted = isRace, false, false, nil, 0
			member.rides, member.rideFor = if isRace then nil else member.wants, 0
		end
		show(room)
		return true
	end,
	-- Everybody in again.
	home = function(m)
		local room = m.room
		if m.serial ~= room.host or room.isPublic or not room.isOn then
			return false, "The host decides that"
		end
		stopRace(room)
		room.isOn = false
		for _, member in room.members do
			-- What the drivers are still to be paid counts for those beside them.
			member.rode, member.rides = if member.isWatching then nil else member.rides, nil
			member.isDriving, member.isWatching, member.place, member.last = false, false, nil, 0
		end
		show(room)
		return true
	end,
	kick = function(m, serial)
		local other = find(m.room, serial)
		if m.serial ~= m.room.host or not other or other == m then
			return false
		end
		events:FireClient(other.player, "say", "The host has asked you to leave")
		m.room.banned[other.player.UserId] = true
		leave(other.player)
		return true
	end,
}

-- An exit from somebody's road, checked before anybody builds on it.
local function isPlace(exit: any): boolean
	local function number(...: any): boolean
		for i = 1, select("#", ...) do
			local value = (select(i, ...))
			if type(value) ~= "number" or value ~= value or math.abs(value) > 1e10 then
				return false
			end
		end
		return true
	end
	if type(exit) ~= "table" or type(exit.frame) ~= "table" or type(exit.plan) ~= "table" then
		return false
	end
	local f, p = exit.frame, exit.plan
	return type(exit.profile) == "string" and (Profiles.list :: any)[exit.profile] ~= nil and type(p.last) == "string" and #p.last < 12 and type(exit.isSide) == "boolean" and (p.only == nil or p.only == "Highway")
		and number(f.x, f.y, f.z, f.heading, p.seed, p.index, p.axis, p.left) and f.y >= 0 and f.y < 50
end

local function numbers(count: number, ...: any): boolean
	for i = 1, count do
		local value = (select(i, ...))
		if type(value) ~= "number" or value ~= value or math.abs(value) > 1e6 then
			return false
		end
	end
	return true
end

-- Small things that have to arrive, in the order the server got them.
local heard: { [string]: (Member, ...any) -> () } = {
	claim = function(m, id, isGone)
		if type(id) == "number" and id >= 0 and id < 2 ^ 32 and m.isDriving then
			for _, other in m.room.members do
				if other.isDriving then
					events:FireClient(other.player, "claim", id, if isGone == true then 0 else m.serial)
				end
			end
		end
	end,
	dent = function(m, ...)
		if numbers(8, ...) and m.isDriving then
			for _, other in m.room.members do
				if other ~= m and other.isDriving then
					events:FireClient(other.player, "dent", m.serial, ...)
				end
			end
		end
	end,
	mend = function(m)
		for _, other in m.room.members do
			if other ~= m and other.isDriving then
				events:FireClient(other.player, "mend", m.serial)
			end
		end
	end,
	place = function(m, exit)
		-- None: still within reach of where the road begins.
		if exit == nil or isPlace(exit) then
			m.place = exit
		end
	end,
	ready = function(m)
		m.isReady = true
	end,
}

local function isTooMuch(m: Member, size: number): boolean
	local second = math.floor(os.clock())
	if m.second ~= second then
		m.second, m.packets, m.bytes, m.events = second, 0, 0, 0
	end
	if size == 0 then
		m.events += 1
		return m.events > EVENTS
	end
	m.packets += 1
	m.bytes += size
	return m.packets > PACKETS or m.bytes > BYTES
end

-- ---------------------------------------------------------------- Many times a second

local function pay(m: Member, prize: number, isWin: boolean)
	m.prize = prize
	Save.change(m.player, function(record)
		record.cash += prize
		record.earned += prize
		record.wins += if isWin then 1 else 0
	end)
	Rooms.onWin(m.player)
end

-- Somebody is done, when the last one driving wins: wrecked, too far behind, or the only one left.
local function retire(m: Member)
	local room, t = m.room, now()
	local left, most = 0, m.metres
	for _, other in room.members do
		if other.isRacing then
			left += if other ~= m and not other.finished then 1 else 0
			most = math.max(most, other.metres)
		end
	end
	m.finished, m.rank = t - room.startAt, left + 1
	pay(m, Rules.prize(left + 1, room.starters, math.clamp(most, 1000, 20000)), left == 0 and room.starters > 1)
	show(room)
end

local function count(m: Member, state: Wire.State)
	local room, t = m.room, now()
	local dt = math.clamp(t - m.at, 0, 5)
	m.x, m.z, m.at = state.x, state.z, t
	if room.settings.mode == "Team" then
		-- No faster than anybody could.
		local more = if state.score < m.last then state.score else state.score - m.last
		m.last = state.score
		m.credit = math.min(m.credit + 2500 * dt, 6000)
		more = math.clamp(more, 0, m.credit)
		m.credit -= more
		m.counted += more
		room.total += more
	elseif room.settings.mode == "Race" and room.phase == "Racing" and m.isRacing and not m.finished then
		m.metres = math.clamp(state.metres, 0, 125 * (t - room.startAt) + 30)
		if m.metres >= room.settings.distance then
			local place = 1
			local racers = 0
			for _, other in room.members do
				racers += if other.isRacing then 1 else 0
				place += if other.finished then 1 else 0
			end
			m.finished, m.rank = t - room.startAt, place
			-- Those who gave up count as well: they started.
			local prize = Rules.prize(place, math.max(racers, place), room.settings.distance)
			pay(m, prize, place == 1 and racers > 1)
			if place == 1 then
				room.endAt = t + Rules.WAIT
			end
			show(room)
		end
	elseif room.settings.mode == "Last" and room.phase == "Racing" and m.isRacing and not m.finished then
		m.metres = math.clamp(state.metres, 0, 125 * (t - room.startAt) + 30)
		if state.out then
			say(room, `{m.player.DisplayName} has wrecked`, m)
			retire(m)
		end
	end
end

local function pass(player: Player, packet: any)
	local m = byPlayer[player]
	local kind = Wire.kindOf(packet)
	if not m or not kind or not m.isDriving or m.rides or isTooMuch(m, buffer.len(packet)) then
		return
	end
	local _, sent = Wire.from(packet)
	local t = now()
	if sent ~= sent or sent > t + 1 or sent < t - 10 then
		return
	end
	if kind == Wire.CAR then
		local state = Wire.readCar(packet)
		if not state then
			return
		end
		count(m, state)
	end
	Wire.stamp(packet, m.serial)
	m.skipped = (m.skipped + 1) % 6
	for _, other in m.room.members do
		if other ~= m and other.isDriving then
			-- Whoever rides along hears what their driver would.
			local ears = if other.rides then find(m.room, other.rides) or other else other
			local far = math.max(math.abs(ears.x - m.x), math.abs(ears.z - m.z))
			if far < (if kind == Wire.CAR then FAR else FAR_TRAFFIC) or (kind == Wire.CAR and m.skipped == 0) then
				packets:FireClient(other.player, packet)
			end
		end
	end
end

-- ---------------------------------------------------------------- Now and then

local function tally(room: Room)
	local scores = {}
	for _, m in room.members do
		if m.isDriving then
			table.insert(scores, { m.serial, math.floor(m.metres), math.floor(m.counted), m.finished or 0 })
		end
	end
	for _, m in room.members do
		if m.isDriving then
			events:FireClient(m.player, "tally", scores, math.floor(room.total))
		end
	end
end

local function tend(room: Room, dt: number)
	local t = now()
	local mode = room.settings.mode
	for _, m in room.members do
		if m.rides then
			m.rideFor += dt
			-- Along with whoever drives.
			local driver = find(room, m.rides)
			if driver then
				m.x, m.z = driver.x, driver.z
			end
		end
	end
	if mode == "Team" then
		local out = drivers(room)
		local goal = Rules.goal(room.level, #out)
		if #out > 0 and room.total >= goal then
			local bonus = Rules.bonus(room.level)
			for _, m in out do
				-- For those who did their part.
				if m.counted > goal / #out * 0.1 or m.rides then
					Save.change(m.player, function(record)
						record.cash += bonus
						record.earned += bonus
					end)
					events:FireClient(m.player, "bonus", bonus, goal)
				end
				m.counted = 0
			end
			room.level += 1
			room.total = 0
			show(room)
		end
	elseif Rules.isContest(mode) then
		local left, waiting = 0, 0
		for _, m in room.members do
			if m.isRacing and not m.finished then
				left += 1
				waiting += if m.isReady then 0 else 1
			end
		end
		if room.phase == "Loading" then
			if (waiting == 0 and left > 0) or t - room.since > LOAD then
				room.phase, room.startAt = "Count", t + Rules.COUNT
				for _, m in room.members do
					if m.isRacing and not m.isReady then
						m.isRacing = false
					end
				end
				show(room)
			end
		elseif room.phase == "Count" and t >= room.startAt then
			room.phase, room.endAt, room.starters = "Racing", if mode == "Last" then t + Rules.CUT_FIRST else 0, left
			show(room)
		elseif room.phase == "Racing" and mode == "Last" then
			local last: Member? = nil
			for _, m in room.members do
				if m.isRacing and not m.finished and (not last or m.metres < last.metres) then
					last = m
				end
			end
			if last and left == 1 and room.starters > 1 then
				retire(last)
			elseif last and left > 1 and t > room.endAt then
				room.endAt = t + Rules.CUT
				say(room, `{last.player.DisplayName} was the furthest behind and is out`, last)
				retire(last)
			end
			if left == 0 or (left == 1 and room.starters > 1) then
				finishRace(room)
			end
		elseif room.phase == "Racing" and (left == 0 or (room.endAt > 0 and t > room.endAt)) then
			finishRace(room)
		end
	end
	room.tallyIn -= dt
	if room.tallyIn <= 0 then
		room.tallyIn = 0.5
		tally(room)
	end
end

-- Whoever sat in somebody's car gets half of what the run paid, for the part they were there.
function Rooms.share(player: Player, earned: number, seconds: number)
	local m = byPlayer[player]
	if not m or earned <= 0 then
		return
	end
	for _, other in m.room.members do
		if (other.rides == m.serial or other.rode == m.serial) and not other.isWatching then
			other.rode = nil
			local cash = math.floor(earned * 0.5 * math.clamp(other.rideFor / math.max(seconds, 1), 0, 1))
			other.rideFor = 0
			if cash > 0 then
				Save.change(other.player, function(record)
					record.cash += cash
					record.earned += cash
				end)
				events:FireClient(other.player, "ride", cash)
			end
		end
	end
end

-- A code that somebody was invited with, or that another server sent along. Yields.
function Rooms.arrive(player: Player)
	local data = try(function()
		return player:GetJoinData()
	end)
	if type(data) ~= "table" then
		return
	end
	local code = Rules.code(data.LaunchData)
	if type(data.TeleportData) == "table" and data.SourceGameId == game.GameId then
		code = Rules.code(data.TeleportData.room) or code
	end
	if code and not byPlayer[player] then
		local ok, problem = join(player, code)
		if not ok then
			events:FireClient(player, "say", problem or "That room is gone")
		end
	end
end

-- After somebody's car has changed.
function Rooms.redress(player: Player)
	local m = byPlayer[player]
	if m then
		show(m.room)
	end
end

function Rooms.leave(player: Player)
	leave(player, true)
	asking[player] = nil
end

function Rooms.start()
	events = Instance.new("RemoteEvent")
	events.Name = "RoomEvent"
	packets = Instance.new("UnreliableRemoteEvent")
	packets.Name = "RoomPacket"
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Room"
	-- Nobody else can be sent to a private server, so its rooms are for those who are on it.
	try(function()
		if game.PrivateServerId ~= "" then
			return nil
		end
		codes, open = MemoryStoreService:GetHashMap("Rooms"), MemoryStoreService:GetSortedMap("OpenRooms")
		return nil
	end)

	remote.OnServerInvoke = function(player: Player, action: any, a: any, b: any): (any, string?)
		if type(action) ~= "string" or asking[player] then
			return false, "One moment"
		end
		asking[player] = true
		local ok, answer, problem = pcall(function(): (any, string?)
			if action == "create" then
				return enter(player, newRoom(false))
			elseif action == "quick" then
				return quick(player)
			elseif action == "join" then
				local code = Rules.code(a)
				if not code then
					return false, "A code has five letters"
				end
				return join(player, code)
			elseif action == "leave" then
				leave(player)
				return true
			end
			local m, run = byPlayer[player], actions[action]
			if not m or not run then
				return false, "You are not in a room"
			end
			return run(m, a, b)
		end)
		asking[player] = nil
		if not ok then
			warn(`Slipstream Streets: a room could not do as asked. {answer}`)
			return false, "Something went wrong"
		end
		return answer, problem
	end
	events.OnServerEvent:Connect(function(player: Player, what: any, ...: any)
		local m = byPlayer[player]
		local run = if type(what) == "string" then heard[what] else nil
		if m and run and not isTooMuch(m, 0) then
			run(m, ...)
		end
	end)
	packets.OnServerEvent:Connect(pass)
	pcall(function()
		TeleportService.TeleportInitFailed:Connect(function(player: Player, result: Enum.TeleportResult)
			events:FireClient(player, "say", if result == Enum.TeleportResult.GameFull then "The server of that room is full" else "Could not get to that room. Try again")
		end)
	end)
	remote.Parent, events.Parent, packets.Parent = ReplicatedStorage, ReplicatedStorage, ReplicatedStorage

	task.spawn(function()
		local renewIn = RENEW
		while true do
			local dt = task.wait(0.1)
			renewIn -= dt
			for _, room in table.clone(rooms) do
				tend(room, dt)
				if renewIn <= 0 then
					list(room)
				end
			end
			if renewIn <= 0 then
				renewIn = RENEW
			end
		end
	end)
	game:BindToClose(function()
		for _, room in table.clone(rooms) do
			unlist(room)
		end
	end)
end

return Rooms

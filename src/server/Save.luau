--!strict
-- What a player keeps: cash, records and, later, parts. Saved in a DataStore.
-- In Studio that needs a published game with "Enable Studio Access to API Services" turned on. Without it everything
-- still works, but only until the server closes.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cars = require(Shared.Garage.Cars)
local Catalog = require(Shared.Garage.Catalog)
local Options = require(Shared.Garage.Options)
local StoryJobs = require(Shared.Story.Jobs)
local Badges = require(Shared.Scoring.Badges)
local Daily = require(Shared.Scoring.Daily)

export type Record = {
	cash: number,
	best: number, -- points
	runs: number,
	metres: number,
	farthest: number,
	combo: number,
	drift: number, -- s, the longest one
	earned: number, -- dollars, by driving
	seconds: number, -- on the road
	played: number, -- s in the game, on the road or not, all visits together
	wrecks: number,
	top: number, -- m/s
	misses: number,
	slings: number,
	races: number, -- won against the racers on the road
	sideways: number, -- s
	against: number, -- s on the wrong side
	rain: number, -- s in the rain
	deliveries: number,
	wins: number, -- races, against others
	highway: number, -- points, the best on the highway
	clock: number, -- m, the furthest against the clock
	chase: number, -- s, the longest from the police
	loop: number, -- points, the best drift run
	yard: number, -- s, the best gymkhana; 0 for none
	escapes: number, -- how often they were left behind
	met: number, -- 1 once they have been on the same server as the owner
	lesson: number, -- 1 once the first drive has been explained
	streak: number, -- days in a row
	giftDay: number, -- when the last gift for coming back was given
	daily: Daily.State, -- today's jobs
	badges: { [string]: boolean }, -- handed out, see Badges
	car: string, -- the one being driven
	garages: { [string]: Catalog.Garage }, -- one for every car that is owned
	garage: Catalog.Garage, -- of the car being driven, the very same table
	settings: { [string]: number },
	plate: string, -- own words on the number plate, or ""
	chances: number, -- second chances not used yet
	story: { [string]: number }, -- Night Shift: stars by job
	receipts: { string }, -- purchases that have been handed out
}

local Save = {}

-- Filled in by Store: passesOf and checkPlate. Both yield.
Save.passesOf = function(_player: Player): { [string]: boolean }
	return {}
end
-- Filled in by Boards. Called after every save.
Save.onWritten = function(_player: Player, _record: Record) end
Save.checkPlate = function(_player: Player, _text: string): string
	return ""
end

local EVERY = 90 -- s between saves
local TRIES = 4
-- Only one server may write a player's progress at a time, or somebody who hops between two could have the older one
-- overwrite the newer. Whoever has it puts their name on it. A name that has not been renewed for this long belongs to a
-- server that is gone.
local STALE = 240 -- s
local PATIENCE = 40 -- s to wait for another server to finish with it
local here = if game.JobId ~= "" then game.JobId else "Studio"

local records: { [Player]: Record } = {}
local changed: { [Player]: boolean } = {}
local leaving: { [Player]: boolean } = {}
-- Only what was read may be written back. Otherwise a failed read would wipe someone's cash.
local safe: { [Player]: boolean } = {}
local writing = 0
local since: { [Player]: number } = {} -- until when their time has been counted
local opened, store: any = pcall(function()
	return DataStoreService:GetDataStore("Players", "v1")
end)

local function blank(): Record
	local garage = Catalog.new()
	return { cash = Catalog.start, best = 0, runs = 0, metres = 0, farthest = 0, combo = 1, drift = 0, earned = 0, seconds = 0, played = 0, wrecks = 0, top = 0, misses = 0, slings = 0, races = 0, sideways = 0, against = 0, rain = 0, deliveries = 0, wins = 0, highway = 0, clock = 0, chase = 0, loop = 0, yard = 0, escapes = 0, met = 0, lesson = 0, streak = 0, giftDay = 0, daily = Daily.fresh(0), badges = {}, story = {}, car = garage.car, garages = { [garage.car] = garage }, garage = garage, settings = Options.read(nil), plate = "", chances = 0, receipts = {} }
end

local function try(action: () -> any): (boolean, any)
	local ok, result
	for i = 1, TRIES do
		ok, result = pcall(action)
		if ok then
			return true, result
		end
		task.wait(i)
	end
	return false, result
end

local function show(player: Player, record: Record)
	for name, value in record :: any do
		if type(value) == "number" then
			player:SetAttribute(name, value)
		end
	end
end

-- Takes another car. Returns whether there is one like that.
function Save.drive(record: Record, id: string): boolean
	local pass = Cars.find(id).pass
	-- Some come with a pass and stay in the garage without it.
	local garage = if pass and not record.garage.passes[pass] then nil else record.garages[id]
	if garage then
		record.car, record.garage = id, garage
	end
	return garage ~= nil
end

-- One more car, with what counts for every car already in its garage.
function Save.give(record: Record, id: string)
	if record.garages[id] or not Cars.exists(id) then
		return
	end
	local garage = Catalog.new(id)
	garage.passes = record.garage.passes
	-- From all of them, because not every car knows every thing.
	for _, other in record.garages do
		for thing in other.owned do
			if Catalog.isShared(thing) then
				garage.owned[thing] = true
			end
		end
	end
	record.garages[id] = garage
end

-- What the player owns on Roblox has changed. Whatever needs something else comes off, on every car.
function Save.setPasses(record: Record, passes: { [string]: boolean })
	passes = table.clone(passes)
	passes.met = passes.met or record.met == 1 or nil
	record.garage.passes = passes
	for id, garage in record.garages do
		record.garages[id] = Catalog.read(garage, passes, id)
	end
	if not Save.drive(record, record.car) then
		Save.drive(record, "coupe")
	end
end

-- Reads what is stored and puts this server's name on it, after waiting for any other to be done. Yields.
local function claim(player: Player): (boolean, any)
	local start = os.clock()
	while true do
		local isTaken = false
		local ok, found = try(function()
			local seen: any = nil
			store:UpdateAsync(`Player_{player.UserId}`, function(old)
				seen = old
				local lock = if type(old) == "table" then old.lock else nil
				isTaken = type(lock) == "table" and lock.by ~= here and type(lock.at) == "number" and os.time() - lock.at < STALE
				if type(old) ~= "table" or (isTaken and os.clock() - start < PATIENCE) then
					return nil :: any -- leaves it as it is
				end
				isTaken = false
				local new = table.clone(old)
				new.lock = { by = here, at = os.time() }
				return new, { player.UserId }
			end)
			return seen
		end)
		if not ok or not isTaken or player.Parent ~= Players then
			return ok, found
		end
		task.wait(3)
	end
end

-- Yields.
function Save.load(player: Player)
	-- Somebody who has only just left this very server is still being saved.
	for old in table.clone(leaving) do
		while leaving[old] and old.UserId == player.UserId do
			task.wait(0.2)
		end
	end
	local record = blank()
	-- First of all, because it decides what may be on the car.
	local passes = Save.passesOf(player)
	record.garage.passes = passes
	if opened then
		local ok, found = claim(player)
		safe[player] = ok
		if ok and type(found) == "table" then
			for name in record :: any do
				if type((record :: any)[name]) == "number" and type(found[name]) == "number" then
					(record :: any)[name] = found[name]
				end
			end
			-- Before this was counted, only the time on the road was.
			if type(found.played) ~= "number" then
				record.played = record.seconds
			end
			passes.met = passes.met or record.met == 1 or nil
			-- Before there was a second car, there was only the garage of the first.
			local garages = if type(found.garages) == "table" then found.garages else { coupe = found.garage }
			for _, car in Cars.list do
				if garages[car.id] ~= nil or (car.price == 0 and not car.pass) then
					record.garages[car.id] = Catalog.read(garages[car.id], passes, car.id)
					-- Something that was taken out of the shop is paid back. It is gone from what is saved next, so only once.
					local had = if type(garages[car.id]) == "table" then garages[car.id].owned else nil
					for thing, price in Catalog.retired do
						if type(had) == "table" and had[thing] == true then
							record.cash += price
							changed[player] = true
						end
					end
				end
			end
			if type(found.car) ~= "string" or not Save.drive(record, found.car) then
				Save.drive(record, record.car)
			end
			record.settings = Options.read(found.settings)
			record.story = StoryJobs.read(found.story)
			record.daily = Daily.read(found.daily, Daily.day(os.time()))
			for _, badge in Badges.list do
				if type(found.badges) == "table" and found.badges[badge.id] == true then
					record.badges[badge.id] = true
				end
			end
			-- Whoever has driven before there were lessons does not need any.
			if type(found.lesson) ~= "number" and record.runs > 0 then
				record.lesson = 1
			end
			if type(found.receipts) == "table" then
				for _, id in found.receipts do
					if type(id) == "string" then
						table.insert(record.receipts, id)
					end
				end
			end
			if type(found.plate) == "string" and found.plate ~= "" then
				record.plate = Save.checkPlate(player, found.plate)
			end
		elseif not ok then
			warn(`Slipstream Streets: the progress of {player.Name} could not be read and will not be saved this time. {found}`)
		end
	end
	if player.Parent == Players then
		records[player], since[player] = record, os.clock()
		show(player, record)
	end
end

function Save.get(player: Player): Record?
	return records[player]
end

function Save.change(player: Player, edit: (Record) -> ())
	local record = records[player]
	if record then
		edit(record)
		changed[player] = true
		show(player, record)
	end
end

-- Adds the time since the last look to what somebody has played.
function Save.clock(player: Player)
	local record, from = records[player], since[player]
	if record and from then
		local now = os.clock()
		record.played += now - from
		since[player] = now
		player:SetAttribute("played", record.played)
	end
end

-- Yields.
local function write(player: Player): boolean
	local record = records[player]
	if not record or not changed[player] or not safe[player] then
		return false
	end
	changed[player] = nil
	writing += 1
	local isLost = false
	local ok, problem = try(function()
		return store:UpdateAsync(`Player_{player.UserId}`, function(old)
			local lock = if type(old) == "table" then old.lock else nil
			isLost = type(lock) == "table" and lock.by ~= here
			if isLost then
				return nil :: any -- another server has taken over; what it has is newer
			end
			-- Anything a newer version of the game may have added stays.
			local new: { [string]: any } = if type(old) == "table" then old :: any else {}
			for name, value in record :: any do
				new[name] = value
			end
			-- Passes belong to Roblox. They are asked for again next time.
			new.garages = {}
			for id, garage in record.garages do
				local kept = table.clone(garage) :: any
				kept.passes = nil
				new.garages[id] = kept
			end
			new.garage = new.garages.coupe
			new.lock = if leaving[player] then nil else { by = here, at = os.time() }
			return new, { player.UserId }
		end)
	end)
	if isLost then
		safe[player] = false
		warn(`Slipstream Streets: {player.Name} is playing on another server, so this one no longer saves for them.`)
		writing -= 1
		return false
	end
	if ok then
		pcall(Save.onWritten, player, record)
	end
	writing -= 1
	if not ok then
		changed[player] = true
		warn(`Slipstream Streets: the progress of {player.Name} could not be saved. {problem}`)
	end
	return ok
end

-- Whether what this player has can be saved at all. In Studio without a published game nothing can, and that is fine.
function Save.isSafe(player: Player): boolean
	return safe[player] == true or (not opened and RunService:IsStudio())
end

-- Saves right now. Returns whether everything up to this moment has been written. Yields.
function Save.keep(player: Player): boolean
	if not safe[player] then
		return Save.isSafe(player)
	end
	changed[player] = true
	return write(player)
end

function Save.leave(player: Player)
	-- Always, to take the name off it.
	Save.clock(player)
	leaving[player], changed[player] = true, true
	write(player)
	records[player], changed[player], safe[player], leaving[player] = nil, nil, nil, nil
	since[player] = nil
end

function Save.start()
	if not opened then
		warn("Slipstream Streets: progress is not saved, because this place is not published. Everything else works.")
	end
	task.spawn(function()
		while true do
			task.wait(EVERY)
			for player in records do
				Save.clock(player)
				changed[player] = true -- renews the name on it as well
				task.spawn(write, player)
			end
		end
	end)
	game:BindToClose(function()
		for player in table.clone(records) do
			task.spawn(Save.leave, player)
		end
		-- Those who have just left may still be being saved.
		while writing > 0 do
			task.wait()
		end
	end)
end

return Save

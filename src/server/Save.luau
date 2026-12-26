--!strict
-- What a player keeps: cash, records and, later, parts. Saved in a DataStore.
-- In Studio that needs a published game with "Enable Studio Access to API Services" turned on. Without it everything
-- still works, but only until the server closes.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.Garage.Catalog)
local Options = require(Shared.Garage.Options)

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
	wrecks: number,
	top: number, -- m/s
	misses: number,
	slings: number,
	sideways: number, -- s
	against: number, -- s on the wrong side
	garage: Catalog.Garage,
	settings: { [string]: number },
	plate: string, -- own words on the number plate, or ""
	chances: number, -- second chances not used yet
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

local records: { [Player]: Record } = {}
local changed: { [Player]: boolean } = {}
-- Only what was read may be written back. Otherwise a failed read would wipe someone's cash.
local safe: { [Player]: boolean } = {}
local writing = 0
local opened, store: any = pcall(function()
	return DataStoreService:GetDataStore("Players", "v1")
end)

local function blank(): Record
	return { cash = Catalog.start, best = 0, runs = 0, metres = 0, farthest = 0, combo = 1, drift = 0, earned = 0, seconds = 0, wrecks = 0, top = 0, misses = 0, slings = 0, sideways = 0, against = 0, garage = Catalog.new(), settings = Options.read(nil), plate = "", chances = 0, receipts = {} }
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

-- Yields.
function Save.load(player: Player)
	local record = blank()
	-- First of all, because it decides what may be on the car.
	local passes = Save.passesOf(player)
	record.garage.passes = passes
	if opened then
		local ok, found = try(function()
			return store:GetAsync(`Player_{player.UserId}`)
		end)
		safe[player] = ok
		if ok and type(found) == "table" then
			for name in record :: any do
				if type((record :: any)[name]) == "number" and type(found[name]) == "number" then
					(record :: any)[name] = found[name]
				end
			end
			record.garage = Catalog.read(found.garage, passes)
			record.settings = Options.read(found.settings)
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
		records[player] = record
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

-- Yields.
local function write(player: Player): boolean
	local record = records[player]
	if not record or not changed[player] or not safe[player] then
		return false
	end
	changed[player] = nil
	writing += 1
	local ok, problem = try(function()
		return store:UpdateAsync(`Player_{player.UserId}`, function(old)
			-- Anything a newer version of the game may have added stays.
			local new: { [string]: any } = if type(old) == "table" then old :: any else {}
			for name, value in record :: any do
				new[name] = value
			end
			-- Passes belong to Roblox. They are asked for again next time.
			new.garage = table.clone(record.garage) :: any
			new.garage.passes = nil
			return new, { player.UserId }
		end)
	end)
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
	write(player)
	records[player], changed[player], safe[player] = nil, nil, nil
end

function Save.start()
	if not opened then
		warn("Slipstream Streets: progress is not saved, because this place is not published. Everything else works.")
	end
	task.spawn(function()
		while true do
			task.wait(EVERY)
			for player in records do
				task.spawn(write, player)
			end
		end
	end)
	game:BindToClose(function()
		for player in records do
			task.spawn(write, player)
		end
		-- Those who have just left may still be being saved.
		while writing > 0 do
			task.wait()
		end
	end)
end

return Save

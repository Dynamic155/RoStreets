--!strict
-- The best of everybody, over all servers. Each board is an ordered store with one whole number for each player.
-- A server asks Roblox for a board at most once a minute, and only while somebody is looking.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserService = game:GetService("UserService")
local Records = require(ReplicatedStorage:WaitForChild("Shared").Scoring.Records)
local Save = require("./Save")

local Boards = {}

local FRESH = 60 -- s a board is good for
local TRIES = 2
local MOST = 10 -- questions a second from one player

type Row = { id: number, value: number }
type Shown = { id: number, value: number, name: string }
type Board = { rows: { Row }, at: number, isAsking: boolean }

local stores: { [string]: any } = {}
local boards: { [string]: Board } = {}
local names: { [number]: string } = {}
local written: { [Player]: { [string]: number } } = {} -- what the boards know of whoever is here

local function whole(value: number): number
	return math.floor(math.clamp(value, 0, 2 ^ 52))
end

-- Puts a name to every number, a hundred at a time. Yields.
local function nameAll(rows: { Row })
	local unknown = {}
	for _, row in rows do
		if not names[row.id] then
			table.insert(unknown, row.id)
		end
	end
	if #unknown == 0 then
		return
	end
	local ok, found = pcall(function()
		return UserService:GetUserInfosByUserIdsAsync(unknown)
	end)
	if ok then
		for _, info in found do
			names[info.Id] = info.DisplayName
		end
	end
end

-- Yields. Returns false when there is nothing to show, not even something old.
local function refresh(key: string): boolean
	local store, board = stores[key], boards[key]
	if not store then
		return false
	end
	if board and (board.isAsking or os.clock() - board.at < FRESH) then
		-- Somebody else may be the first to ask.
		local start = os.clock()
		while board.isAsking and board.at < 0 and os.clock() - start < 10 do
			task.wait(0.1)
		end
		return board.at >= 0
	end
	local mine: Board = board or { rows = {}, at = -1, isAsking = false }
	boards[key] = mine
	mine.isAsking = true
	for i = 1, TRIES do
		local ok, page = pcall(function()
			return store:GetSortedAsync(false, Records.LONGEST):GetCurrentPage()
		end)
		if ok then
			local rows = {}
			for _, entry in page do
				local id = tonumber(entry.key)
				if id and entry.value > 0 then
					table.insert(rows, { id = id, value = entry.value })
				end
			end
			nameAll(rows)
			mine.rows, mine.at = rows, os.clock()
			break
		elseif i == TRIES then
			warn(`Slipstream Streets: the {key} board could not be read. {page}`)
		else
			task.wait(1)
		end
	end
	mine.isAsking = false
	return mine.at >= 0
end

-- The board as this player should see it: whoever is on this server with what they have right now.
local function view(key: string, player: Player): any
	local value: { [number]: number } = {}
	for _, row in boards[key].rows do
		value[row.id] = row.value
	end
	for _, other in Players:GetPlayers() do
		Save.clock(other)
		local record: any = Save.get(other)
		if record then
			names[other.UserId] = other.DisplayName
			value[other.UserId] = whole(record[key])
		end
	end
	local rows: { Shown } = {}
	for id, v in value do
		if v > 0 then
			table.insert(rows, { id = id, value = v, name = names[id] or "Somebody" })
		end
	end
	table.sort(rows, function(a: Shown, b: Shown): boolean
		return if a.value == b.value then a.id < b.id else a.value > b.value
	end)
	local place: number? = nil
	for i, row in rows do
		if row.id == player.UserId then
			place = i
		end
	end
	for i = #rows, Records.LONGEST + 1, -1 do
		rows[i] = nil
	end
	-- Beyond the end of the list nobody knows the place for sure.
	return { rows = rows, place = if place and place <= Records.LONGEST then place else nil, mine = value[player.UserId] or 0 }
end

-- After a player has been saved. Yields.
local function report(player: Player, record: any)
	local known = written[player]
	if not known then
		known = {}
		written[player] = known
	end
	for _, board in Records.boards do
		local store, value = stores[board.key], whole(record[board.key])
		if store and known[board.key] ~= value then
			local ok = pcall(function()
				if value > 0 then
					store:SetAsync(tostring(player.UserId), value)
				elseif known[board.key] then
					-- Wiped by an admin.
					store:RemoveAsync(tostring(player.UserId))
				end
			end)
			if ok then
				known[board.key] = value
			end
		end
	end
end

function Boards.start()
	for _, board in Records.boards do
		local ok, store = pcall(function()
			return DataStoreService:GetOrderedDataStore(`Board_{board.key}`, "v1")
		end)
		stores[board.key] = if ok then store else nil
	end
	Save.onWritten = report
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Boards"
	local asked: { [Player]: { at: number, count: number } } = setmetatable({}, { __mode = "k" }) :: any
	remote.OnServerInvoke = function(player: Player, key: any): any
		local now = os.clock()
		if type(key) ~= "string" or not Records.find(key) then
			return nil
		end
		-- Enough for somebody leafing through quickly, not for a flood.
		local seen = asked[player]
		if not seen or now - seen.at > 1 then
			seen = { at = now, count = 0 }
			asked[player] = seen
		end
		seen.count += 1
		if seen.count > MOST then
			return nil
		end
		if not refresh(key) then
			return nil
		end
		return view(key, player)
	end
	remote.Parent = ReplicatedStorage
end

-- An admin has cleared somebody's records: off the boards with the next save, whatever was there.
function Boards.wipe(player: Player)
	written[player] = {}
	for _, board in Records.boards do
		written[player][board.key] = -1
	end
end

function Boards.leave(player: Player)
	written[player] = nil
end

return Boards

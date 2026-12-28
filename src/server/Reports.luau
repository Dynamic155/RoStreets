--!strict
-- Bug reports: takes them from players, has Roblox check the words, keeps them, and shows them to the admins.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Kinds = require(ReplicatedStorage:WaitForChild("Shared").Scoring.Bugs)
local Admin = require("./Admin")

export type Report = { id: string, at: number, by: string, user: number, kind: string, text: string, facts: { [string]: string }, version: number }

local Reports = {}

local KEY = "inbox"
local MOST = 300 -- kept; the oldest go first
local GAP = 60 -- s between two from the same player
local EACH = 5 -- from one player in one visit
local TRIES = 3

local opened, store: any = pcall(function()
	return DataStoreService:GetDataStore("Reports", "v1")
end)
local own: { Report } = {} -- where nothing can be saved, as in Studio
local sent: { [Player]: { count: number, at: number, isBusy: boolean } } = {}

local function try(action: () -> any): (boolean, any)
	local ok, result
	for i = 1, TRIES do
		ok, result = pcall(action)
		if ok then
			return true, result
		end
		if i < TRIES then
			task.wait(i)
		end
	end
	return false, result
end

-- Changes the list, here and on every other server. Yields.
local function edit(change: ({ Report }) -> ()): boolean
	if not opened then
		change(own)
		return true
	end
	local ok, problem = try(function()
		return store:UpdateAsync(KEY, function(old: any)
			local list = if type(old) == "table" then old else {}
			change(list)
			return list
		end)
	end)
	if not ok then
		warn(`Slipstream Streets: the bug reports could not be changed. {problem}`)
	end
	return ok
end

local function all(): { Report }?
	if not opened then
		return own
	end
	local ok, found = try(function()
		return store:GetAsync(KEY)
	end)
	return if not ok then nil elseif type(found) == "table" then found else {}
end

-- What the device says about itself: only what is asked for, and only plain short words.
local function clean(facts: any): { [string]: string }
	local out: { [string]: string } = {}
	if type(facts) == "table" then
		for _, name in Kinds.facts do
			local value = facts[name]
			if type(value) == "string" or type(value) == "number" then
				out[name] = string.sub((string.gsub(tostring(value), "[^%w%s%.,:%%%-]", "")), 1, 48)
			end
		end
	end
	return out
end

local function send(player: Player, kind: any, text: any, facts: any): (boolean, string)
	if type(text) ~= "string" or not utf8.len(text) or not table.find(Kinds.list, kind) then
		return false, "That did not work"
	end
	text = string.match(text, "^%s*(.-)%s*$") :: string
	if #text < Kinds.LEAST then
		return false, "A few more words, please"
	elseif #text > Kinds.MOST * 4 or (utf8.len(text) :: number) > Kinds.MOST then
		return false, "A little shorter, please"
	end
	local mine = sent[player] or { count = 0, at = -math.huge, isBusy = false }
	sent[player] = mine
	if mine.isBusy then
		return false, "One moment"
	elseif mine.count >= EACH then
		return false, "That is a lot for one day. Thank you"
	elseif os.clock() - mine.at < GAP then
		return false, `One a minute. {math.ceil(GAP - (os.clock() - mine.at))} s to go`
	end
	mine.isBusy = true
	-- Whatever players write has to go past Roblox before somebody else reads it.
	local ok, checked = pcall(function()
		return TextService:FilterStringAsync(text, player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	if not ok then
		mine.isBusy = false
		return false, "Roblox cannot check the words right now. Try again in a minute"
	end
	local report: Report = {
		id = HttpService:GenerateGUID(false), at = os.time(), by = player.Name, user = player.UserId, kind = kind, text = checked, facts = clean(facts), version = game.PlaceVersion,
	}
	local isKept = edit(function(list)
		table.insert(list, 1, report)
		while #list > MOST do
			table.remove(list)
		end
	end)
	mine.isBusy = false
	if not isKept then
		return false, "It could not be saved. Try again in a minute"
	end
	mine.count, mine.at = mine.count + 1, os.clock()
	return true, "Got it. Thank you"
end

function Reports.start()
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Reports"
	remote.OnServerInvoke = function(player: Player, action: any, a: any, b: any, c: any): any
		if action == "send" then
			local isFine, said = send(player, a, b, c)
			return { isFine = isFine, said = said }
		elseif not Admin.is(player) then
			return nil
		elseif action == "drop" and type(a) == "string" then
			edit(function(list)
				for i, report in list do
					if report.id == a then
						table.remove(list, i)
						break
					end
				end
			end)
		elseif action ~= "list" then
			return nil
		end
		return { list = all(), now = os.time() }
	end
	remote.Parent = ReplicatedStorage
end

function Reports.leave(player: Player)
	sent[player] = nil
end

return Reports

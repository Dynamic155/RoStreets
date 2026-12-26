--!strict
-- The tools of those who run the game. Who that is stands here, on the server, and every request is checked here:
-- a changed client can draw itself the menu, but it cannot use it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.Garage.Catalog)
local Boards = require("./Boards")
local Save = require("./Save")
local Store = require("./Store")

-- User IDs. Add a line for every admin.
local ADMINS: { [number]: boolean } = {
	[2026671852] = true,
}

local MOST = 1e9 -- cash

local Admin = {}

function Admin.is(player: Player): boolean
	return ADMINS[player.UserId] == true
end

local function isNumber(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) <= MOST
end

local actions: { [string]: (Save.Record, any) -> string? } = {
	setCash = function(record, value)
		if not isNumber(value) then
			return nil
		end
		record.cash = math.clamp(math.floor(value), 0, MOST)
		return "Cash set"
	end,
	addCash = function(record, value)
		if not isNumber(value) then
			return nil
		end
		record.cash = math.clamp(record.cash + math.floor(value), 0, MOST)
		return "Cash changed"
	end,
	unlock = function(record)
		for _, slot in Catalog.slots do
			for _, thing in slot.items do
				if thing.id ~= "" then
					record.garage.owned[thing.id] = true
				end
			end
		end
		for _, list in { Catalog.finishes, Catalog.wraps } do
			for _, thing in list do
				if thing.id ~= "" then
					record.garage.owned[thing.id] = true
				end
			end
		end
		record.garage.owned[Catalog.mixer.id] = true
		return "Every part unlocked"
	end,
	strip = function(record)
		local passes = record.garage.passes
		record.garage = Catalog.new()
		record.garage.passes = passes
		return "Back to the starter car"
	end,
	records = function(record)
		record.best, record.runs, record.metres, record.farthest, record.combo, record.drift = 0, 0, 0, 0, 1, 0
		record.earned, record.seconds, record.wrecks, record.top, record.misses, record.slings, record.sideways, record.against = 0, 0, 0, 0, 0, 0, 0, 0
		return "Records cleared"
	end,
}

local function list(): { any }
	local all = {}
	for _, player in Players:GetPlayers() do
		local record = Save.get(player)
		table.insert(all, { id = player.UserId, name = player.Name, cash = if record then record.cash else 0 })
	end
	return all
end

function Admin.start()
	-- Tells a player's own device that something of theirs was changed.
	local changed = Instance.new("RemoteEvent")
	changed.Name = "StockChanged"
	changed.Parent = ReplicatedStorage

	local remote = Instance.new("RemoteFunction")
	remote.Name = "Admin"
	remote.OnServerInvoke = function(player: Player, action: any, id: any, value: any): any
		if not Admin.is(player) then
			return nil
		end
		if action == "look" then
			return { players = list() }
		end
		local run = if type(action) == "string" then actions[action] else nil
		local target = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
		if not (run or action == "passes") or not target or not Save.get(target) then
			return { players = list() }
		end
		if action == "passes" then
			-- Only for this visit, and nothing is paid or saved.
			Store.test(target, value == 1)
			return { said = if value == 1 then "All passes on, to try them" else "Passes as bought", players = list() }
		end
		local said: string? = nil
		Save.change(target, function(record)
			said = (run :: any)(record, value)
		end)
		if said then
			if action == "records" then
				Boards.wipe(target)
			end
			print(`Admin {player.Name}: {action} for {target.Name} ({tostring(value)})`)
			changed:FireClient(target)
		end
		return { said = said, players = list() }
	end
	remote.Parent = ReplicatedStorage
end

-- Lets the client know whether to draw the menu.
function Admin.join(player: Player)
	player:SetAttribute("IsAdmin", Admin.is(player))
end

return Admin

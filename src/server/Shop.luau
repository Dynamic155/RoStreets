--!strict
-- Sells and fits parts. The client asks, the server decides, and answers with how things stand.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cars = require(Shared.Garage.Cars)
local Catalog = require(Shared.Garage.Catalog)
local Options = require(Shared.Garage.Options)
local Setup = require(Shared.Garage.Setup)
local Wear = require(Shared.Garage.Wear)
local Save = require("./Save")

local Shop = {}

-- Filled in by Main: lets the others in the room know of another car.
Shop.onDrive = function(_player: Player) end
-- And whoever counts: what was bought, and for how much.
Shop.onBuy = function(_player: Player, _id: string, _price: number) end

local MOST = 12 -- requests a second

local busy: { [Player]: { at: number, count: number } } = {}

local function isTooMuch(player: Player): boolean
	local now = os.clock()
	local seen = busy[player]
	if not seen or now - seen.at > 1 then
		busy[player] = { at = now, count = 1 }
		return false
	end
	seen.count += 1
	return seen.count > MOST
end

local actions: { [string]: (Save.Record, any, any) -> boolean } = {
	-- Only looks. The first question a client asks.
	look = function()
		return true
	end,
	buy = function(record, id)
		if type(id) ~= "string" then
			return false
		end
		local ok, price = Catalog.buy(record.garage, record.cash, id)
		record.cash -= price
		if ok and Catalog.isShared(id) then
			for _, garage in record.garages do
				garage.owned[id] = true
			end
		end
		return ok
	end,
	buyCar = function(record, id)
		if type(id) ~= "string" or not Cars.exists(id) or record.garages[id] then
			return false
		end
		local pass = Cars.find(id).pass
		if pass and not record.garage.passes[pass] then
			return false
		end
		local price = Cars.find(id).price
		if record.cash < price then
			return false
		end
		record.cash -= price
		Save.give(record, id)
		return Save.drive(record, id)
	end,
	drive = function(record, id)
		return type(id) == "string" and Save.drive(record, id)
	end,
	fit = function(record, slot, id)
		return type(slot) == "string" and type(id) == "string" and Catalog.fit(record.garage, slot, id)
	end,
	paint = function(record, paint)
		record.garage.paint = Catalog.paint(record.garage, paint)
		return true
	end,
	setup = function(record, setup)
		record.garage.setup = Setup.read(setup)
		return true
	end,
	-- What the driving has done to a car. id: which one, since it may have been swapped by now.
	wear = function(record, id, wear)
		local garage = if type(id) == "string" then record.garages[id] else nil
		if garage then
			garage.wear = Wear.more(garage.wear, wear)
		end
		return garage ~= nil
	end,
	repair = function(record)
		local garage, car = record.garage, Cars.find(record.car)
		local hasEngine = record.settings.harm == 1
		local tires, engine = Wear.cost(Wear.seen(garage.wear, hasEngine), car.price, car.pass ~= nil)
		if record.cash < tires + engine then
			return false
		end
		record.cash -= tires + engine
		garage.wear = Wear.read({ engine = if hasEngine then 0 else garage.wear.engine })
		return true
	end,
	-- For whoever has no money, or none to spare.
	patch = function(record)
		local garage, hasEngine = record.garage, record.settings.harm == 1
		if not Wear.isPoor(Wear.seen(garage.wear, hasEngine)) then
			return false
		end
		local now = Wear.patch(garage.wear)
		garage.wear = Wear.read({ front = now.front, rear = now.rear, engine = if hasEngine then now.engine else garage.wear.engine })
		return true
	end,
	settings = function(record, settings)
		record.settings = Options.read(settings)
		return true
	end,
}

function Shop.start()
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Shop"
	remote.OnServerInvoke = function(player: Player, action: any, a: any, b: any): any
		local run = if type(action) == "string" then actions[action] else nil
		if not run or isTooMuch(player) then
			return nil
		end
		-- The first question may come before the save has been read.
		local start = os.clock()
		while not Save.get(player) and os.clock() - start < 20 do
			task.wait(0.1)
		end
		local ok, before = false, 0
		Save.change(player, function(record)
			before = record.cash
			ok = run(record, a, b)
		end)
		local record = Save.get(player)
		if not record then
			return nil
		end
		if ok and (action == "buy" or action == "buyCar" or action == "repair") then
			Shop.onBuy(player, if action == "repair" then "repair" else a, before - record.cash)
		end
		if action == "buyCar" or action == "drive" then
			Shop.onDrive(player)
		end
		return { ok = ok, cash = record.cash, car = record.car, garages = record.garages, settings = record.settings, plate = record.plate, chances = record.chances }
	end
	remote.Parent = ReplicatedStorage
end

function Shop.leave(player: Player)
	busy[player] = nil
end

-- For everyone else who will see this car one day.
function Shop.describe(garage: Catalog.Garage): string
	return HttpService:JSONEncode({ parts = garage.parts, paint = garage.paint })
end

return Shop

--!strict
-- Everything that has to do with Robux: who owns which pass, and handing out what was bought.
-- Passes are asked of Roblox every time and never saved. A purchase is only confirmed to Roblox once it has been saved;
-- until then Roblox keeps asking, and the list of receipts makes sure that nothing is handed out twice.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Offers = require(Shared.Garage.Offers)
local Owner = require(Shared.Scoring.Owner)
local Save = require("./Save")

local Store = {}

local TRIES = 3
local RECEIPTS = 80 -- how many are remembered

local bought: { [Player]: { [string]: boolean } } = {} -- since they joined; Roblox takes a while to admit it
local testing: { [Player]: boolean } = {} -- an admin is trying out all of them
local revived: { [Player]: boolean } = {} -- has carried on in this run

-- Yields.
local function passesOf(player: Player): { [string]: boolean }
	-- Whoever built the game has met the owner every day.
	local has: { [string]: boolean } = { met = if testing[player] or player.UserId == Owner.id then true else nil :: any }
	for key, offer in Offers.passes do
		if testing[player] or (bought[player] and bought[player][key]) then
			has[key] = true
		elseif offer.id > 0 then
			for i = 1, TRIES do
				local ok, owns = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, offer.id)
				end)
				if ok then
					has[key] = owns == true or nil
					break
				end
				task.wait(i * 0.5)
			end
		end
	end
	return has
end

-- Tells the player's own device to look again.
local function tell(player: Player)
	local changed = ReplicatedStorage:FindFirstChild("StockChanged") :: RemoteEvent?
	if changed then
		changed:FireClient(player)
	end
end

-- Yields.
function Store.refresh(player: Player)
	local has = passesOf(player)
	Save.change(player, function(record)
		Save.setPasses(record, has)
	end)
	tell(player)
end

-- For admins. Lasts until they leave.
function Store.test(player: Player, isOn: boolean)
	testing[player] = isOn or nil
	if isOn then
		Save.change(player, function(record)
			record.chances = math.max(record.chances, 3)
		end)
	end
	Store.refresh(player)
end

-- What Roblox lets others read, or nil. Yields.
local function allowed(player: Player, text: string): string?
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(text, player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	return if ok and result == text then text else nil
end

local byProduct: { [number]: any } = {}

-- Yields. Called by Roblox for every purchase until it is told that all went well.
function Store.receive(receipt: any): Enum.ProductPurchaseDecision
	local later, done = Enum.ProductPurchaseDecision.NotProcessedYet, Enum.ProductPurchaseDecision.PurchaseGranted
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local offer = byProduct[receipt.ProductId]
	if not player or not offer then
		return later
	end
	local start = os.clock()
	while not Save.get(player) and player.Parent == Players and os.clock() - start < 20 do
		task.wait(0.1)
	end
	local record = Save.get(player)
	if not record or not Save.isSafe(player) then
		return later
	end
	local id = tostring(receipt.PurchaseId)
	if not table.find(record.receipts, id) then
		Save.change(player, function(r)
			r.cash += offer.cash or 0
			r.chances += offer.chances or 0
			table.insert(r.receipts, id)
			if #r.receipts > RECEIPTS then
				table.remove(r.receipts, 1)
			end
		end)
		tell(player)
	end
	return if Save.keep(player) then done else later
end

local actions: { [string]: (Player, Save.Record, any) -> any } = {
	-- Carries on after a wreck.
	chance = function(player, record)
		if revived[player] or record.chances < 1 then
			return false
		end
		revived[player] = true
		Save.change(player, function(r)
			r.chances -= 1
		end)
		return true
	end,
	plate = function(player, record, text)
		if not record.garage.passes.plate then
			return false
		end
		local wanted = Offers.plate(text)
		if not wanted then
			-- Nothing on it: back to the one it came with.
			Save.change(player, function(r)
				r.plate = ""
			end)
			return ""
		end
		local fine = allowed(player, wanted)
		if not fine then
			return false
		end
		Save.change(player, function(r)
			r.plate = fine
		end)
		return fine
	end,
}

-- After Runs and Admin.
function Store.start()
	Save.passesOf = passesOf
	-- What was fine once may not be any more.
	Save.checkPlate = function(player: Player, text: string): string
		local wanted = Offers.plate(text)
		return if wanted then allowed(player, wanted) or "" else ""
	end
	for _, offer in Offers.products do
		if offer.id > 0 then
			byProduct[offer.id] = offer
		end
	end
	MarketplaceService.ProcessReceipt = Store.receive
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, isBought: boolean)
		if not isBought then
			return
		end
		for key, offer in Offers.passes do
			if offer.id == passId and offer.id > 0 then
				bought[player] = bought[player] or {}
				bought[player][key] = true
				Store.refresh(player)
			end
		end
	end)
	local begin = ReplicatedStorage:WaitForChild("BeginRun") :: RemoteEvent
	begin.OnServerEvent:Connect(function(player)
		revived[player] = nil
	end)
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Store"
	local asked: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
	remote.OnServerInvoke = function(player: Player, action: any, value: any): any
		local run = if type(action) == "string" then actions[action] else nil
		local record = Save.get(player)
		local now = os.clock()
		if not run or not record or now - (asked[player] or -1) < 0.4 then
			return nil
		end
		asked[player] = now
		return run(player, record, value)
	end
	remote.Parent = ReplicatedStorage
end

function Store.leave(player: Player)
	bought[player], testing[player], revived[player] = nil, nil, nil
end

return Store

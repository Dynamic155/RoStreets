--!strict
-- Asks Roblox what things cost and opens its own window to buy them. What was bought is handed out by the server.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Offers = require(ReplicatedStorage:WaitForChild("Shared").Garage.Offers)

local Market = {}

local LONGEST = 180 -- s a window may stay open
local prices: { [string]: number } = {}
local asked: { [string]: boolean } = {}
Market.onPrice = function() end

function Market.isOnSale(key: string): boolean
	local offer = Offers.find(key)
	return offer ~= nil and offer.id > 0
end

-- In Robux. Answers at once with what is known, and calls onPrice when Roblox knows better.
function Market.price(key: string): number
	local offer = Offers.find(key) :: Offers.Offer
	if offer.id > 0 and not asked[key] then
		asked[key] = true
		task.spawn(function()
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfoAsync(offer.id, if Offers.passes[key] then Enum.InfoType.GamePass else Enum.InfoType.Product)
			end)
			if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
				prices[key] = info.PriceInRobux
				Market.onPrice()
			elseif not ok then
				asked[key] = false
			end
		end)
	end
	return prices[key] or offer.robux
end

-- Opens the window. Yields until it is closed, and returns whether something was bought.
function Market.buy(key: string): boolean
	local offer = Offers.find(key)
	if not offer or offer.id <= 0 then
		return false
	end
	local player = Players.LocalPlayer
	local isPass = Offers.passes[key] ~= nil
	local answer: boolean? = nil
	local listening = if isPass
		then MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(_, id, isBought)
			if id == offer.id then
				answer = isBought
			end
		end)
		else MarketplaceService.PromptProductPurchaseFinished:Connect(function(_, id, isBought)
			if id == offer.id then
				answer = isBought
			end
		end)
	local ok = pcall(function()
		if isPass then
			MarketplaceService:PromptGamePassPurchase(player, offer.id)
		else
			MarketplaceService:PromptProductPurchase(player, offer.id)
		end
	end)
	local start = os.clock()
	while ok and answer == nil and os.clock() - start < LONGEST do
		task.wait(0.1)
	end
	listening:Disconnect()
	return answer == true
end

return Market

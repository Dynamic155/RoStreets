--!strict
-- Tells Roblox's own statistics what players do, for the Analytics page of the Creator Hub: how far new players get,
-- where money comes from and goes to, and how runs end. Nothing here may ever stop the game.
local AnalyticsService = game:GetService("AnalyticsService")

local Metrics = {}

-- The way of a new player, in order. Do not change the order once the game is out.
Metrics.STEPS = { "Joined", "Set off", "Close pass", "Slipstream", "First drive done", "First run paid", "Bought a part", "Bought a car" }

local reached: { [Player]: { [string]: boolean } } = {}

local function try(action: () -> ())
	local ok, problem = pcall(action)
	if not ok and game:GetService("RunService"):IsStudio() == false then
		warn(`Slipstream Streets: statistics. {problem}`)
	end
end

-- isNew: whether this player had never driven when they came. The others are not sent through the funnel.
function Metrics.join(player: Player, isNew: boolean)
	if isNew then
		reached[player] = {}
		Metrics.step(player, "Joined")
	end
end

function Metrics.step(player: Player, name: string)
	local seen, at = reached[player], table.find(Metrics.STEPS, name)
	if not seen or not at or seen[name] then
		return
	end
	seen[name] = true
	try(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, at, name)
	end)
end

-- Cash that came in (above 0) or went out. kind: Gameplay, Shop, TimedReward or IAP. what: a car, a part, or what for.
function Metrics.cash(player: Player, amount: number, balance: number, kind: string, what: string)
	if amount == 0 then
		return
	end
	try(function()
		AnalyticsService:LogEconomyEvent(player, if amount > 0 then Enum.AnalyticsEconomyFlowType.Source else Enum.AnalyticsEconomyFlowType.Sink, "Cash", math.abs(amount), math.max(balance, 0), kind, (string.gsub(what, "[,\"']", " "))) -- Roblox turns names with these in them away
	end)
end

function Metrics.count(player: Player, name: string, value: number?)
	try(function()
		AnalyticsService:LogCustomEvent(player, name, value or 1)
	end)
end

function Metrics.leave(player: Player)
	reached[player] = nil
end

return Metrics

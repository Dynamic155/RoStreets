--!strict
-- What a player gets besides the pay for a run: badges, the three jobs of the day, something for coming back, and the
-- reward for the first drive.
local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Badges = require(Shared.Scoring.Badges)
local Daily = require(Shared.Scoring.Daily)
local Owner = require(Shared.Scoring.Owner)
local Cars = require(Shared.Garage.Cars)
local Metrics = require("./Metrics")
local Save = require("./Save")

local Rewards = {}

Rewards.LESSON = 1000 -- for the first drive
local WAITS = { 2, 6, 20 } -- s before Roblox is asked for a badge again

local event: RemoteEvent
local seenSteps: { [Player]: number } = {}

type News = { kind: string, name: string, cash: number }

-- Has Roblox put it on their profile as well. Yields.
local function award(player: Player, badge: Badges.Badge)
	if badge.badge <= 0 then
		return
	end
	local problem: any = nil
	for i = 1, #WAITS + 1 do
		local ok, given = pcall(function(): any
			if BadgeService:UserHasBadgeAsync(player.UserId, badge.badge) then
				return true
			end
			return BadgeService:AwardBadgeAsync(player.UserId, badge.badge)
		end)
		if ok and given ~= false then
			return
		end
		problem = if ok then "Roblox said no. Is the badge turned on?" else given
		if i > #WAITS then
			break
		end
		task.wait(WAITS[i])
		if player.Parent ~= Players then
			return -- it is asked for again when they come back
		end
	end
	warn(`Slipstream Streets: the badge {badge.name} could not be given to {player.Name}. {problem}`)
end

-- Pays for a list of things and tells the player's device.
local function hand(player: Player, news: { News }, kind: string)
	if #news == 0 then
		return
	end
	local sum = 0
	for _, one in news do
		sum += one.cash
	end
	Save.change(player, function(record)
		record.cash += sum
		record.earned += sum
	end)
	local record = Save.get(player) :: Save.Record
	for _, one in news do
		Metrics.cash(player, one.cash, record.cash, kind, one.name)
	end
	event:FireClient(player, { news = news, cash = record.cash, daily = record.daily, badges = record.badges, streak = record.streak })
end

-- Looks whether anything has been earned.
function Rewards.check(player: Player)
	local record = Save.get(player)
	if not record then
		return
	end
	local due = Badges.due(record)
	if #due == 0 then
		return
	end
	local news: { News } = {}
	Save.change(player, function(r)
		for _, badge in due do
			r.badges[badge.id] = true
			table.insert(news, { kind = if badge.id == "owner" then "owner" else "badge", name = badge.name, cash = badge.cash })
		end
	end)
	for _, badge in due do
		Metrics.count(player, "Badge " .. badge.name)
		task.spawn(award, player, badge)
	end
	hand(player, news, "Gameplay")
end

-- On the same server as the owner, whoever of the two came first.
local function meet(player: Player)
	local record = Save.get(player)
	if record and record.met == 0 and player.UserId ~= Owner.id then
		Save.change(player, function(r)
			r.met = 1
			-- Which comes with a car.
			Save.setPasses(r, r.garage.passes)
		end)
		local changed = ReplicatedStorage:FindFirstChild("StockChanged") :: RemoteEvent?
		if changed then
			changed:FireClient(player)
		end
		Rewards.check(player)
	end
end

-- What somebody has done, by the names in Daily.
function Rewards.count(player: Player, happened: { [string]: number })
	local record = Save.get(player)
	if not record then
		return
	end
	local today = Daily.day(os.time())
	local news: { News } = {}
	Save.change(player, function(r)
		if r.daily.day ~= today then
			r.daily = Daily.fresh(today) -- it got late
		end
		for _, task in Daily.count(r.daily, happened) do
			table.insert(news, { kind = "task", name = task.name, cash = task.cash })
		end
		if #news > 0 and Daily.isAll(r.daily) then
			table.insert(news, { kind = "task", name = "All three jobs of the day", cash = Daily.ALL })
		end
	end)
	hand(player, news, "TimedReward")
	Rewards.check(player)
end

function Rewards.run(player: Player, happened: { [string]: number })
	local record = Save.get(player)
	Metrics.step(player, "First run paid")
	Metrics.count(player, "Run points", happened.total)
	Metrics.count(player, "Run seconds", happened.seconds)
	if record then
		Metrics.cash(player, happened.earned, record.cash, "Gameplay", "Run")
		if record.runs == 1 then
			if _G.Earnaldo then _G.Earnaldo.milestone(player, "First run paid") end
		end
	end
	Rewards.count(player, happened)
end

-- After somebody's progress has been read.
function Rewards.join(player: Player)
	local record = Save.get(player)
	if not record then
		return
	end
	Metrics.join(player, record.lesson == 0)
	local today = Daily.day(os.time())
	local streak, gift = Daily.gift(record.giftDay, record.streak, today)
	Save.change(player, function(r)
		r.daily = Daily.read(r.daily, today)
		if gift then
			r.streak, r.giftDay = streak, today
		end
	end)
	if gift then
		hand(player, { { kind = "gift", name = if streak > 1 then `Day {streak} in a row` else "Good to see you", cash = gift } }, "TimedReward")
	end
	Rewards.check(player)
	if player.UserId == Owner.id then
		for _, other in Players:GetPlayers() do
			meet(other)
		end
	elseif Players:GetPlayerByUserId(Owner.id) then
		meet(player)
	end
	-- Badges whose number was only filled in later.
	task.spawn(function()
		for _, badge in Badges.list do
			if record.badges[badge.id] and badge.badge > 0 then
				award(player, badge)
			end
		end
	end)
end

function Rewards.start()
	event = Instance.new("RemoteEvent")
	event.Name = "Rewards"
	event.Parent = ReplicatedStorage
	-- The first drive. The device says how far it has come; the money is only paid once.
	event.OnServerEvent:Connect(function(player: Player, step: any)
		local record = Save.get(player)
		if not record or type(step) ~= "string" or record.lesson > 0 then
			return
		end
		seenSteps[player] = (seenSteps[player] or 0) + 1
		if step == "First drive done" or step == "Skipped" then
			local isDone = step ~= "Skipped"
			Save.change(player, function(r)
				r.lesson = 1
			end)
			if isDone then
				Metrics.step(player, step)
				-- For play tests: tells the test service, if its script is in the place. Without it these lines do nothing.
				if _G.Earnaldo then _G.Earnaldo.milestone(player, "Finished first drive") end
				hand(player, { { kind = "lesson", name = "You know how it goes", cash = Rewards.LESSON } }, "Gameplay")
			end
		elseif seenSteps[player] < 20 then
			Metrics.step(player, step)
		end
	end)
	-- How things stand, for the page in the menu.
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Today"
	remote.OnServerInvoke = function(player: Player): any
		local record = Save.get(player)
		if not record then
			return nil
		end
		local cars = 0
		for id in record.garages do
			-- Those that come with a pass are extra.
			cars += if Cars.find(id).pass then 0 else 1
		end
		return { now = os.time(), daily = record.daily, badges = record.badges, streak = record.streak, cars = cars }
	end
	remote.Parent = ReplicatedStorage
end

function Rewards.leave(player: Player)
	seenSteps[player] = nil
	Metrics.leave(player)
end

return Rewards

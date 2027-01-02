--!strict
-- Pays for runs. The driver's own device keeps the score, so the server checks that it could be true and works out
-- the cash itself.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Offers = require(Shared.Garage.Offers)
local Drift = require(Shared.Scoring.Drift)
local Gymkhana = require(Shared.Scoring.Gymkhana)
local Modes = require(Shared.Scoring.Modes)
local Racers = require(Shared.Scoring.Racers)
local Score = require(Shared.Scoring.Score)
local Save = require("./Save")

local Runs = {}

-- Filled in by Main. Called with what a run paid and how long it took.
Runs.onPaid = function(_player: Player, _earned: number, _seconds: number) end
-- And with what happened in it, by the names in Daily.
Runs.onRun = function(_player: Player, _happened: { [string]: number }) end

local started: { [Player]: number } = {}

local function number(value: any, most: number): number
	return if type(value) == "number" and value == value then math.clamp(value, 0, most) else 0
end

function Runs.start()
	local begin = Instance.new("RemoteEvent")
	begin.Name = "BeginRun"
	begin.Parent = ReplicatedStorage
	begin.OnServerEvent:Connect(function(player)
		started[player] = os.clock()
	end)

	-- Takes what happened in a run, returns what it was worth.
	local finish = Instance.new("RemoteFunction")
	finish.Name = "FinishRun"
	finish.Parent = ReplicatedStorage
	finish.OnServerInvoke = function(player: Player, sent: any): any
		local from = started[player]
		started[player] = nil
		local record = Save.get(player)
		if not from or not record or type(sent) ~= "table" then
			return nil
		end
		local total, metres = sent.total, sent.metres
		local seconds = os.clock() - from + 5
		if type(total) ~= "number" or type(metres) ~= "number" or not Score.isPlausible(total, metres, seconds) then
			return nil
		end
		total = math.min(total, Score.most(seconds))
		local more = Offers.pay(record.garage.passes)
		-- And for the races won on the way, if there was time for so many.
		local prizes, races = Racers.pay(sent.beaten, seconds, metres)
		local earned = math.floor((Score.cash(total) + (prizes or 0)) * more + 0.001)
		if sent.kind == Modes.STORY then
			return nil -- those are paid for by the job, see Story
		end
		-- An admin who switched the damage off, or the like, is only trying things out.
		local isTest = sent.isTest == true
		-- Only an ordinary run counts for the best and the longest. The others have records of their own.
		local kind = if Modes.isKnown(sent.kind) then sent.kind else Modes.ENDLESS
		local isEndless = kind == Modes.ENDLESS
		-- Points of a drift run, or seconds of gymkhana; 0 when it was not driven to the end.
		local mark = number(sent.mark, 1e7)
		if kind == Modes.DRIFT and not Drift.isPlausible(mark, seconds) or kind == Modes.GYMKHANA and not Gymkhana.isPlausible(mark, seconds) then
			mark = 0
		end
		local isBest = false
		if isTest then
			isBest = false
		elseif kind == Modes.CLOCK then
			isBest = metres > record.clock
		elseif kind == Modes.DRIFT then
			isBest = mark > record.loop
		elseif kind == Modes.GYMKHANA then
			isBest = mark > 0 and (record.yard == 0 or mark < record.yard)
		elseif kind == Modes.HIGHWAY then
			isBest = total > record.highway
		elseif kind == Modes.CHASE then
			isBest = number(sent.seconds, seconds) > record.chase
		else
			isBest = total > record.best
		end
		Save.change(player, function(r)
			r.cash += earned
			if isTest then
				return
			end
			r.earned += earned
			r.runs += 1
			r.races += races
			r.metres += metres
			r.seconds += number(sent.seconds, seconds)
			r.wrecks += if sent.isWreck == true then 1 else 0
			r.top = math.max(r.top, number(sent.top, 120))
			r.misses += math.floor(number(sent.misses, seconds * 3))
			r.slings += math.floor(number(sent.slings, seconds))
			r.sideways += number(sent.sideways, seconds)
			r.against += number(sent.against, seconds)
			r.rain += number(sent.rain, seconds)
			if isEndless then
				r.best = math.max(r.best, math.floor(total))
				r.farthest = math.max(r.farthest, metres)
			elseif kind == Modes.HIGHWAY then
				r.highway = math.max(r.highway, math.floor(total))
			elseif kind == Modes.CLOCK then
				r.clock = math.max(r.clock, metres)
			elseif kind == Modes.DRIFT then
				r.loop = math.max(r.loop, math.floor(mark))
			elseif kind == Modes.GYMKHANA then
				r.yard = if isBest then mark else r.yard
			else
				r.chase = math.max(r.chase, number(sent.seconds, seconds))
				r.escapes += math.floor(number(sent.escapes, seconds / 20))
			end
			r.combo = math.max(r.combo, number(sent.combo, 8))
			r.drift = math.max(r.drift, number(sent.drift, 600))
		end)
		Runs.onPaid(player, earned, seconds)
		if not isTest then
			Runs.onRun(player, {
				-- A run is one that got somewhere.
				runs = if metres > 500 then 1 else 0, total = total, metres = metres, seconds = number(sent.seconds, seconds), misses = math.floor(number(sent.misses, seconds * 3)),
				slings = math.floor(number(sent.slings, seconds)), sideways = number(sent.sideways, seconds), against = number(sent.against, seconds), combo = number(sent.combo, 8), earned = earned,
			})
		end
		return { earned = earned, cash = record.cash, best = record.best, kind = kind, highway = record.highway, clock = record.clock, chase = record.chase, loop = record.loop, yard = record.yard, isBest = isBest, races = races, prizes = math.floor((prizes or 0) * more + 0.001), runs = record.runs, more = more }
	end
end

function Runs.leave(player: Player)
	started[player] = nil
end

return Runs

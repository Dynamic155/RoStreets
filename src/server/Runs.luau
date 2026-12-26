--!strict
-- Pays for runs. The driver's own device keeps the score, so the server checks that it could be true and works out
-- the cash itself.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Score = require(ReplicatedStorage:WaitForChild("Shared").Scoring.Score)
local Save = require("./Save")

local Runs = {}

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
		if type(total) ~= "number" or type(metres) ~= "number" or not Score.isPlausible(total, metres, os.clock() - from + 5) then
			return nil
		end
		local earned = Score.cash(total)
		local isBest = total > record.best
		Save.change(player, function(r)
			r.cash += earned
			r.runs += 1
			r.metres += metres
			r.best = math.max(r.best, math.floor(total))
			r.farthest = math.max(r.farthest, metres)
			r.combo = math.max(r.combo, number(sent.combo, 8))
			r.drift = math.max(r.drift, number(sent.drift, 600))
		end)
		return { earned = earned, cash = record.cash, best = record.best, isBest = isBest, runs = record.runs }
	end
end

function Runs.leave(player: Player)
	started[player] = nil
end

return Runs

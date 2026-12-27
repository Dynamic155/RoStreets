--!strict
-- Hands out deliveries and pays for them. The server decides how far and for how much; the driver's own device says
-- how the load came through, and cannot be there sooner than anybody could drive.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Jobs = require(Shared.Scoring.Jobs)
local Offers = require(Shared.Garage.Offers)
local Trailers = require(Shared.Garage.Trailers)
local Save = require("./Save")

local Server = {}

type Job = { trailer: string, metres: number, at: number? } -- at: when it was taken
local jobs: { [Player]: Job } = {}
local asked: { [Player]: number } = {}

-- Filled in by Main.
Server.onDone = function(_player: Player, _earned: number) end

local function trailerOf(player: Player): Trailers.Trailer?
	local record = Save.get(player)
	return if record then Trailers.find(record.garage.parts.trailer) else nil
end

local actions: { [string]: (Player, any) -> any } = {
	offer = function(player)
		local trailer = trailerOf(player)
		local now = os.clock()
		if not trailer or now - (asked[player] or -10) < 1 then
			return nil
		end
		asked[player] = now
		local metres = Jobs.metres(function()
			return math.random()
		end)
		jobs[player] = { trailer = trailer.id, metres = metres }
		return { metres = metres, worth = Jobs.worth(trailer, metres) }
	end,
	take = function(player)
		local job, trailer = jobs[player], trailerOf(player)
		if not job or job.at or not trailer or trailer.id ~= job.trailer then
			return nil
		end
		job.at = os.clock()
		return true
	end,
	-- good: 0 to 1, how much of it is.
	done = function(player, good)
		local job, trailer, record = jobs[player], trailerOf(player), Save.get(player)
		jobs[player] = nil
		if not job or not job.at or not trailer or not record or trailer.id ~= job.trailer or type(good) ~= "number" or good ~= good then
			return nil
		end
		if os.clock() - job.at + 5 < job.metres / Jobs.FASTEST then
			return nil
		end
		local earned = math.floor(Jobs.pay(trailer, job.metres, good) * Offers.pay(record.garage.passes) + 0.001)
		Save.change(player, function(r)
			r.cash += earned
			r.earned += earned
			r.deliveries += 1
		end)
		Server.onDone(player, earned)
		return { earned = earned, cash = record.cash }
	end,
}

function Server.start()
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Job"
	remote.OnServerInvoke = function(player: Player, action: any, value: any): any
		local run = if type(action) == "string" then actions[action] else nil
		return if run then run(player, value) else nil
	end
	remote.Parent = ReplicatedStorage
end

function Server.leave(player: Player)
	jobs[player], asked[player] = nil, nil
end

return Server

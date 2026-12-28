--!strict
-- Night Shift on the server: who may take which job, what it pays, and what is remembered of it. The driver's own device
-- says how it went, and cannot be there sooner than anybody could drive.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Jobs = require(Shared.Story.Jobs)
local Offers = require(Shared.Garage.Offers)
local Save = require("./Save")

local Story = {}

local FASTEST = 85 -- m/s
local INSTEAD = 1200 -- $, for a gift that somebody has already

local taken: { [Player]: { id: string, at: number } } = {}

-- Filled in by Main.
Story.onDone = function(_player: Player, _earned: number, _job: string) end

-- The clock, so that a test can turn it.
Story.now = os.clock

local actions: { [string]: (Player, any, any) -> any } = {
	look = function(player)
		local record = Save.get(player)
		return if record then { done = record.story, cash = record.cash } else nil
	end,
	take = function(player, id)
		local record, job = Save.get(player), Jobs.find(id)
		if not record or not job or not Jobs.isOpen(record.story, id) then
			return nil
		end
		taken[player] = { id = id, at = Story.now() }
		return true
	end,
	done = function(player, id, stars)
		local record, job, mine = Save.get(player), Jobs.find(id), taken[player]
		taken[player] = nil
		if not record or not job or not mine or mine.id ~= id or type(stars) ~= "number" or (stars ~= 1 and stars ~= 2 and stars ~= 3) then
			return nil
		end
		if Story.now() - mine.at + 5 < job.metres * 0.7 / FASTEST then
			return nil
		end
		local before = record.story[id] or 0
		local earned = math.floor(Jobs.pay(job, before, stars) * Offers.pay(record.garage.passes) * Jobs.bonus(record.car) + 0.001)
		local gift: string? = nil
		Save.change(player, function(r)
			if job.gift and before == 0 then
				local coupe = r.garages.coupe
				if coupe and not coupe.owned[job.gift] then
					coupe.owned[job.gift] = true
					gift = job.gift
				else
					earned += INSTEAD
				end
			end
			r.story[id] = math.max(before, stars)
			r.cash += earned
			r.earned += earned
		end)
		Story.onDone(player, earned, id)
		return { earned = earned, cash = record.cash, done = record.story, gift = gift, isNew = stars > before }
	end,
}

Story.actions = actions

function Story.start()
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Story"
	remote.OnServerInvoke = function(player: Player, action: any, a: any, b: any): any
		local run = if type(action) == "string" then actions[action] else nil
		return if run then run(player, a, b) else nil
	end
	remote.Parent = ReplicatedStorage
end

function Story.leave(player: Player)
	taken[player] = nil
end

return Story

--!strict
-- Tells the loading screen (src/first) how far the game is. It never goes back.
local Players = game:GetService("Players")

local Progress = {}

local at = 0
local from0, much = 1, 1 -- whatever comes after from0 takes up only so much of its usual room

-- from, to: the part of the bar this step has. share: how much of the step is done.
function Progress.step(text: string, from: number, to: number, share: number?)
	local place = from + (to - from) * math.clamp(share or 0, 0, 1)
	at = math.max(at, if place > from0 then from0 + (place - from0) * much else place)
	local player = Players.LocalPlayer
	player:SetAttribute("LoadingText", text)
	player:SetAttribute("Loading", math.min(at, 0.99))
end

-- Something else has to fit in at the end: the usual steps after from only go as far as to.
function Progress.squeeze(from: number, to: number)
	from0, much = from, (to - from) / (1 - from)
end

-- And what fits in there does not.
function Progress.free()
	from0, much = 1, 1
end

function Progress.done()
	Players.LocalPlayer:SetAttribute("Loading", 1)
end

return Progress

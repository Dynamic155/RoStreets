--!strict
-- Tells the loading screen (src/first) how far the game is. It never goes back.
local Players = game:GetService("Players")

local Progress = {}

local at = 0

-- from, to: the part of the bar this step has. share: how much of the step is done.
function Progress.step(text: string, from: number, to: number, share: number?)
	at = math.max(at, from + (to - from) * math.clamp(share or 0, 0, 1))
	local player = Players.LocalPlayer
	player:SetAttribute("LoadingText", text)
	player:SetAttribute("Loading", math.min(at, 0.99))
end

function Progress.done()
	Players.LocalPlayer:SetAttribute("Loading", 1)
end

return Progress

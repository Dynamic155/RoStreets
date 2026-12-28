--!strict
-- The line to the server for Night Shift: what is there, taking a job, and handing it in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StoryLine = {}

-- Yields. Nil when it cannot be reached, or says no.
function StoryLine.ask(action: string, a: any?, b: any?): any
	local ok, answer = pcall(function()
		return (ReplicatedStorage:WaitForChild("Story") :: RemoteFunction):InvokeServer(action, a, b)
	end)
	return if ok then answer else nil
end

return StoryLine

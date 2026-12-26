--!strict
-- Looks up free sounds from Roblox's own library for every sound we have not uploaded yet, once per server.
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Finds = require(Shared.Sounds.Finds)
local Ids = require(Shared.Sounds.Ids)
local Mix = require(Shared.Sounds.Mix)
local Pack = require(Shared.Sounds.Pack)

local Sounds = {}

local function look(find: any): number?
	for _, words in find.search do
		for try = 1, 2 do
			local ok, tracks = pcall(function()
				local params = Instance.new("AudioSearchParams")
				params.SearchKeyword = words
				params.AudioSubType = Enum.AudioSubType.SoundEffect
				params.MinDuration = math.floor(find.from)
				params.MaxDuration = math.ceil(find.to)
				return AssetService:SearchAudioAsync(params):GetCurrentPage()
			end)
			if ok then
				local best = Mix.choose(tracks, find)
				if best then
					return tonumber(best.Id)
				end
				break
			elseif try == 1 then
				task.wait(3) -- asked too often, most likely
			else
				warn(`Slipstream Streets: Roblox's sound library did not answer. {tracks}`)
				return nil
			end
		end
	end
	return nil
end

function Sounds.start()
	-- What is found is written here as attributes: the name of the sound and its number.
	local folder = Instance.new("Folder")
	folder.Name = "FoundSounds"
	folder.Parent = ReplicatedStorage
	task.spawn(function()
		-- The car first, then what is heard next.
		local order = { "on3", "off1", "screech", "crash2", "crash3", "wind", "click", "workshop", "car", "city", "country" }
		local isListed: { [string]: boolean } = {}
		for _, name in order do
			isListed[name] = true
		end
		for name in Finds.list do
			if not isListed[name] then
				table.insert(order, name)
			end
		end
		local missing, sought = 0, 0
		for _, name in order do
			if (Ids[Pack[name].file] or 0) == 0 then
				sought += 1
				local id = look(Finds.list[name])
				if id then
					folder:SetAttribute(name, id)
				else
					missing += 1
				end
				task.wait(0.12)
			end
		end
		if sought > 0 then
			print(`Slipstream Streets: borrowed {sought - missing} of {sought} sounds from Roblox's library. Upload our own to replace them, see docs/SOUNDS.md.`)
		end
	end)
end

return Sounds

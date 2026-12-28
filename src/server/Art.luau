--!strict
-- Keeps the liveries in full colour and sends one to whoever has to paint a car with it. There are far too many to
-- give all of them to everybody who joins.
local EncodingService = game:GetService("EncodingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Art = {}

-- How many somebody may ask for at once, and how many more every second. Scrolling through a page of wraps is fine.
local MOST, REFILL = 24, 1.5

local packed: { [string]: buffer } = {}
local budgets: { [Player]: { left: number, at: number } } = {}

-- The clock, so that a test can turn it.
Art.now = os.clock

local function find(name: string): buffer?
	if packed[name] then
		return packed[name]
	end
	local home = ServerStorage:FindFirstChild("LiveryArt")
	local module = if home then home:FindFirstChild(name) else nil
	if not home or not module then
		return nil
	end
	local whole = (require :: any)(module)
	if type(whole) ~= "table" then -- a piece of one
		return nil
	end
	local pieces = table.create(whole.pieces)
	for i = 1, whole.pieces do
		pieces[i] = (require :: any)(home:FindFirstChild(name .. i))
	end
	packed[name] = EncodingService:Base64Decode(buffer.fromstring(table.concat(pieces)))
	return packed[name]
end

function Art.give(player: Player, name: any): buffer?
	if type(name) ~= "string" or #name > 40 or not string.find(name, "^%w+$") then
		return nil
	end
	local now = Art.now()
	local budget = budgets[player] or { left = MOST, at = now }
	budget.left = math.min(MOST, budget.left + (now - budget.at) * REFILL)
	budget.at = now
	budgets[player] = budget
	if budget.left < 1 then
		return nil
	end
	budget.left -= 1
	return find(name)
end

function Art.start()
	local remote = Instance.new("RemoteFunction")
	remote.Name = "LiveryArt"
	remote.OnServerInvoke = Art.give :: any
	remote.Parent = ReplicatedStorage
end

function Art.leave(player: Player)
	budgets[player] = nil
end

return Art

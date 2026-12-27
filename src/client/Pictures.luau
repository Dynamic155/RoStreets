--!strict
-- Liveries in full colour: fetches the picture, from the game itself or from Roblox, and hands out its pixels.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Unpack = require(Shared.Damage.Unpack)

local SIZE = 1024 -- as large as the paint
local KEPT = 4 -- each is 4 MB

local Pictures = {}

type Id = number | string -- the number of an image on Roblox, or a name in Shared/LiveryArt
local known: { [Id]: buffer } = {}
local order: { Id } = {} -- the one used last is at the end
local broken: { [Id]: boolean } = {}

local function touch(id: Id)
	local at = table.find(order, id)
	if at then
		table.remove(order, at)
	end
	table.insert(order, id)
	if #order > KEPT then
		known[table.remove(order, 1) :: Id] = nil
	end
end

-- Stretched to the size of the paint, for one that was saved larger or smaller.
local function stretch(pixels: buffer, wide: number, tall: number): buffer
	local out = buffer.create(SIZE * SIZE * 4)
	for y = 0, SIZE - 1 do
		local row = y * tall // SIZE * wide
		for x = 0, SIZE - 1 do
			buffer.writeu32(out, (y * SIZE + x) * 4, buffer.readu32(pixels, (row + x * wide // SIZE) * 4))
		end
	end
	return out
end

-- The pixels if they are here already.
function Pictures.have(id: Id): buffer?
	if type(id) == "string" and not known[id] then
		-- One of ours. This takes a moment, but nobody has to wait for the internet.
		local art = Shared:WaitForChild("LiveryArt")
		local whole = (require :: any)(art:WaitForChild(id))
		local pieces = table.create(whole.pieces)
		for i = 1, whole.pieces do
			pieces[i] = (require :: any)(art:WaitForChild(id .. i))
		end
		known[id] = Unpack.picture(EncodingService:Base64Decode(buffer.fromstring(table.concat(pieces))), SIZE)
	end
	if known[id] then
		touch(id)
	end
	return known[id]
end

-- Whether there is any use in asking.
function Pictures.isBroken(id: Id): boolean
	return broken[id] == true
end

-- Yields. nil if Roblox does not let us have it.
function Pictures.get(id: Id): buffer?
	if type(id) == "string" or known[id] or broken[id] then
		return Pictures.have(id)
	end
	for try = 1, 3 do
		local ok, result = pcall(function()
			local image = AssetService:CreateEditableImageAsync(Content.fromAssetId(id))
			local size = image.Size
			local pixels = image:ReadPixelsBuffer(Vector2.zero, size)
			image:Destroy()
			return if size.X == SIZE and size.Y == SIZE then pixels else stretch(pixels, size.X, size.Y)
		end)
		if ok and result then
			known[id] = result
			touch(id)
			return result
		end
		if try == 3 then
			broken[id] = true
			warn(`Slipstream Streets: livery picture {id} did not load: {result}. It has to be an image (not a decal) that belongs to the owner of the game, and it may still be waiting for moderation.`)
		else
			task.wait(try)
		end
	end
	return nil
end

return Pictures

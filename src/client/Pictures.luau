--!strict
-- Liveries that were uploaded to Roblox: fetches the picture and hands out its pixels.
local AssetService = game:GetService("AssetService")

local SIZE = 1024 -- as large as the paint
local KEPT = 4 -- each is 4 MB

local Pictures = {}

local known: { [number]: buffer } = {}
local order: { number } = {} -- the one used last is at the end
local broken: { [number]: boolean } = {}

local function touch(id: number)
	local at = table.find(order, id)
	if at then
		table.remove(order, at)
	end
	table.insert(order, id)
	if #order > KEPT then
		known[table.remove(order, 1) :: number] = nil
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
function Pictures.have(id: number): buffer?
	if known[id] then
		touch(id)
	end
	return known[id]
end

-- Whether there is any use in asking.
function Pictures.isBroken(id: number): boolean
	return broken[id] == true
end

-- Yields. nil if Roblox does not let us have it.
function Pictures.get(id: number): buffer?
	if known[id] or broken[id] then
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

--!strict
--!native
-- Opens a livery that tools/livery_pack.py packed: 256 colours with an opacity each, then a number for every pixel, squeezed with LZ4.
local Unpack = {}

local function squeezed(from: buffer, i: number, size: number): buffer
	local to, o, stop = buffer.create(size), 0, buffer.len(from)
	while i < stop do
		local token = buffer.readu8(from, i)
		i += 1
		-- First some bytes as they are...
		local count = bit32.rshift(token, 4)
		if count == 15 then
			repeat
				local more = buffer.readu8(from, i)
				i += 1
				count += more
			until more < 255
		end
		buffer.copy(to, o, from, i, count)
		i += count
		o += count
		if i >= stop then
			break
		end
		-- ...then some that were there before.
		local back = buffer.readu16(from, i)
		i += 2
		count = bit32.band(token, 15)
		if count == 15 then
			repeat
				local more = buffer.readu8(from, i)
				i += 1
				count += more
			until more < 255
		end
		count += 4
		if back >= count then
			buffer.copy(to, o, to, o - back, count)
			o += count
		else
			for _ = 1, count do
				buffer.writeu8(to, o, buffer.readu8(to, o - back))
				o += 1
			end
		end
	end
	assert(o == size, "the livery is damaged")
	return to
end

-- Bytes that were only squeezed. count: how many there are.
function Unpack.raw(packed: buffer, count: number): buffer
	return squeezed(packed, 0, count)
end

-- Red, green, blue and opacity for each of size x size pixels.
function Unpack.picture(packed: buffer, size: number): buffer
	return Unpack.open(packed, size * size)
end

-- The same for any number of them.
function Unpack.open(packed: buffer, count: number): buffer
	local colors = table.create(256, 0)
	for k = 0, 255 do
		colors[k + 1] = buffer.readu32(packed, k * 4)
	end
	local numbers, pixels = squeezed(packed, 1024, count), buffer.create(count * 4)
	for k = 0, count - 1 do
		buffer.writeu32(pixels, k * 4, colors[buffer.readu8(numbers, k) + 1])
	end
	return pixels
end

return Unpack

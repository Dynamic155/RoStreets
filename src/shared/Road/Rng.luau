--!strict
-- Seeded random numbers. The same seed gives the same road on every device.
local Rng = {}
Rng.__index = Rng

export type Rng = typeof(setmetatable({} :: { state: number }, Rng))

local function mix(h: number): number
	h = bit32.bxor(h, bit32.rshift(h, 16))
	-- 32-bit multiply in two halves, so doubles never lose a bit.
	local function mul(a: number, b: number): number
		local low = bit32.band(a, 0xffff) * b
		local high = bit32.band(bit32.rshift(a, 16) * b, 0xffff)
		return (low + high * 65536) % 4294967296
	end
	h = mul(h, 0x45d9f3b)
	h = bit32.bxor(h, bit32.rshift(h, 15))
	h = mul(h, 0x2c1b3c6d % 65536)
	return bit32.bxor(h, bit32.rshift(h, 16))
end

-- Joins numbers into one seed.
function Rng.hash(...: number): number
	local h = 0x9e3779b9
	for _, v in { ... } do
		h = mix(bit32.bxor(h, (v * 2654435 + 374761) % 4294967296))
	end
	return h
end

function Rng.new(...: number): Rng
	return setmetatable({ state = Rng.hash(...) }, Rng)
end

-- 0 up to but not including 1.
function Rng.next(self: Rng): number
	self.state = (self.state + 0x9e3779b9) % 4294967296
	return mix(self.state) / 4294967296
end

function Rng.range(self: Rng, low: number, high: number): number
	return low + (high - low) * self:next()
end

function Rng.int(self: Rng, low: number, high: number): number
	return low + math.floor((high - low + 1) * self:next())
end

function Rng.chance(self: Rng, share: number): boolean
	return self:next() < share
end

function Rng.pick<T>(self: Rng, list: { T }): T
	return list[self:int(1, #list)]
end

-- 1 or -1.
function Rng.side(self: Rng): number
	return if self:next() < 0.5 then -1 else 1
end

return Rng

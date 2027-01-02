--!strict
-- What a car has been through, from one run to the next, and what it costs to put right. No Roblox calls.
-- Every number is a share: 0 as new, 1 done for.
export type Wear = { front: number, rear: number, engine: number }

local Wear = {}

Wear.USED = 0.45 -- how worn the tires are that one gets for nothing
Wear.PATCHED = 0.4 -- and how ill an engine still is that somebody had a quick look at
local LOW, ILL = 0.6, 0.45 -- from where on that is on offer; an engine coughs from about there
local RARE = 110000 -- what a car counts as that cannot be bought for cash

local function share(value: any): number
	return if type(value) == "number" and value == value then math.clamp(value, 0, 1) else 0
end

function Wear.read(saved: any): Wear
	local from = if type(saved) == "table" then saved else {}
	return { front = share(from.front), rear = share(from.rear), engine = share(from.engine) }
end

-- What counts of it: the engine only does for those who have that switched on.
function Wear.seen(wear: Wear, hasEngine: boolean): Wear
	return { front = wear.front, rear = wear.rear, engine = if hasEngine then wear.engine else 0 }
end

-- Whether nobody should set off like that without being asked.
function Wear.isIll(wear: Wear): boolean
	return wear.engine >= ILL
end

-- Dollars: for the tires, for the engine. price: of the car, 0 if it came with something else.
function Wear.cost(wear: Wear, price: number, isRare: boolean?): (number, number)
	local worth = if isRare then RARE else price
	local function round(x: number): number
		return if x < 4 then 0 else math.ceil(x / 5) * 5
	end
	return round((160 + worth * 0.0045) * (wear.front + wear.rear) / 2), round((240 + worth * 0.007) * wear.engine)
end

-- Driving only ever takes.
function Wear.more(wear: Wear, sent: any): Wear
	local now = Wear.read(sent)
	return { front = math.max(wear.front, now.front), rear = math.max(wear.rear, now.rear), engine = math.max(wear.engine, now.engine) }
end

-- Whether the free help is on offer: only for whoever really needs it.
function Wear.isPoor(wear: Wear): boolean
	return math.max(wear.front, wear.rear) >= LOW or wear.engine >= ILL
end

-- Second-hand tires and a bit of tape: good enough for a run.
function Wear.patch(wear: Wear): Wear
	local isLow = math.max(wear.front, wear.rear) >= LOW
	return {
		front = if isLow then math.min(wear.front, Wear.USED) else wear.front, rear = if isLow then math.min(wear.rear, Wear.USED) else wear.rear,
		engine = if wear.engine >= ILL then Wear.PATCHED else wear.engine,
	}
end

-- In words, what is left of it: "Tires 62%   Engine 90%". Nothing for a car that is fine.
function Wear.words(wear: Wear): string
	local list = {}
	local worn = math.max(wear.front, wear.rear)
	if worn >= 0.02 then
		table.insert(list, `Tires {math.ceil((1 - worn) * 100)}%`)
	end
	if wear.engine >= 0.02 then
		table.insert(list, `Engine {math.ceil((1 - wear.engine) * 100)}%`)
	end
	return table.concat(list, "   ")
end

return Wear

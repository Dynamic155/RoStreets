--!strict
-- What to save for next: the first part that makes the car faster, and after that the next car. No Roblox calls.
local Cars = require("../Garage/Cars")
local Catalog = require("../Garage/Catalog")

local Goal = {}

export type Goal = { name: string, price: number, car: string? }

local FIRST = { "exhaust", "intake", "wheels" } -- slots, in the order in which they are thought of

-- cars: which are owned, by their id. garage: of the car that is driven. nil when there is nothing left to want.
function Goal.next(cars: { [string]: any }, garage: any): any
	local count = 0
	for _ in cars do
		count += 1
	end
	if next(garage.owned) == nil and count < 2 then
		local book = Catalog.book(garage.car)
		for _, slot in FIRST do
			local shelf = book.slots[slot]
			for _, item in if shelf then shelf.items else {} do
				if item.price > 0 and not item.pass and not garage.owned[item.id] then
					return { name = item.name, price = item.price, car = nil }
				end
			end
		end
	end
	local best: any = nil
	for _, car in Cars.list do
		if not cars[car.id] and not car.pass and (not best or car.price < best.price) then
			best = { name = car.name, price = car.price, car = car.id }
		end
	end
	return best
end

return Goal

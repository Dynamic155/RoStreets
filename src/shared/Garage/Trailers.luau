--!strict
-- What can be hitched up: sizes in metres from the coupling, which is where the trailer's own frame begins; x right,
-- y up from the ground, z ahead. No Roblox calls.
export type Trailer = {
	id: string, name: string, price: number, note: string,
	mass: number, -- kg, with what is on it
	coupling: number, -- how high it couples when it stands level
	axle: number, -- from the coupling back to the middle of its wheels
	tail: number, -- and to its end
	front: number, -- how far it reaches ahead of the coupling
	width: number, height: number, track: number, wheel: number,
	middle: number, -- how high its weight sits
	nose: number, -- share of the weight that rests on the car
	drag: number, -- m2 of air it adds
	brakes: number, -- share of what its tires can hold; the light ones have none
	what: string, -- what is delivered
	pay: number, -- $ for a kilometre
	isSemi: boolean,
	hubs: { number }, -- z of every pair of wheels
}

local Trailers = {}

Trailers.list = {
	{
		id = "trailer.utility", name = "Utility trailer", price = 1200, note = "Crates under a net",
		mass = 620, coupling = 0.45, axle = 2.65, tail = 4.05, front = 0.15, width = 1.95, height = 1.35, track = 1.72, wheel = 0.29, middle = 0.75, nose = 0.09, drag = 0.35, brakes = 0,
		what = "a load of crates", pay = 210, isSemi = false, hubs = { -2.65 },
	},
	{
		id = "trailer.boat", name = "Speedboat", price = 4500, note = "Pointless up a mountain, and all the better for it",
		mass = 1350, coupling = 0.45, axle = 4.55, tail = 6.9, front = 0.15, width = 2.35, height = 2.3, track = 2.05, wheel = 0.32, middle = 0.95, nose = 0.08, drag = 0.7, brakes = 0.5,
		what = "somebody's boat", pay = 330, isSemi = false, hubs = { -4.55 },
	},
	{
		id = "trailer.box", name = "Box trailer", price = 3800, note = "Two axles and a lot of wind",
		mass = 1850, coupling = 0.45, axle = 3.75, tail = 5.7, front = 0.15, width = 2.25, height = 2.65, track = 2.05, wheel = 0.31, middle = 1.15, nose = 0.09, drag = 1.6, brakes = 0.7,
		what = "a house move", pay = 380, isSemi = false, hubs = { -3.35, -4.15 },
	},
	{
		id = "trailer.carrier", name = "Car carrier", price = 6500, note = "Comes with a project that does not run",
		mass = 2450, coupling = 0.45, axle = 4.35, tail = 6.5, front = 0.15, width = 2.30, height = 1.95, track = 2.06, wheel = 0.31, middle = 0.95, nose = 0.08, drag = 0.9, brakes = 0.75,
		what = "a barn find", pay = 450, isSemi = false, hubs = { -3.95, -4.75 },
	},
	{
		id = "semi.flat", name = "Container flatbed", price = 9000, note = "One box, twelve metres",
		mass = 14500, coupling = 1.12, axle = 8.1, tail = 11.6, front = 1.1, width = 2.50, height = 3.85, track = 2.05, wheel = 0.50, middle = 1.95, nose = 0.32, drag = 3.2, brakes = 0.8,
		what = "a container", pay = 820, isSemi = true, hubs = { -6.85, -8.1, -9.35 },
	},
	{
		id = "semi.box", name = "Long box", price = 12000, note = "Thirty-three pallets of nobody knows what",
		mass = 16500, coupling = 1.12, axle = 8.2, tail = 12.0, front = 1.2, width = 2.55, height = 3.98, track = 2.05, wheel = 0.50, middle = 2.05, nose = 0.32, drag = 3.6, brakes = 0.8,
		what = "thirty-three pallets", pay = 900, isSemi = true, hubs = { -6.95, -8.2, -9.45 },
	},
	{
		id = "semi.tank", name = "Tanker", price = 16000, note = "Heavy, round and best not dropped",
		mass = 19500, coupling = 1.12, axle = 7.6, tail = 10.9, front = 1.0, width = 2.50, height = 3.55, track = 2.05, wheel = 0.50, middle = 1.95, nose = 0.32, drag = 3.0, brakes = 0.8,
		what = "a tank of fuel", pay = 1050, isSemi = true, hubs = { -6.35, -7.6, -8.85 },
	},
} :: { Trailer }

function Trailers.find(id: any): Trailer?
	for _, one in Trailers.list do
		if one.id == id then
			return one
		end
	end
	return nil
end

-- What the back of the car carries when this is hitched, kg.
function Trailers.weightOn(id: any): number
	local one = Trailers.find(id)
	return if one then one.mass * one.nose else 0
end

return Trailers

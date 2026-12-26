--!strict
-- Where the camera stands in the workshop for the cars whose sizes come from Shared/Garage/Fleet: far enough off for each
-- part to fill the picture. Metres in the car's frame, z backwards.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Fleet = require(ReplicatedStorage:WaitForChild("Shared").Garage.Fleet)

type View = { eye: Vector3, look: Vector3, open: { [string]: number }? }
local Views = {}
local made: { [string]: { [string]: View } } = {}

function Views.of(id: string): { [string]: View }
	if made[id] then
		return made[id]
	end
	local at = Fleet[id]
	local nose, tail, roof, belt, wide = -at.nose, -at.tail, at.roof, at.belt, at.wide
	local k = math.max((at.nose - at.tail) / 4.4, roof / 1.45) -- how big it is next to the coupe
	local mid = roof * 0.46
	local function view(ex: number, ey: number, ez: number, lx: number, ly: number, lz: number, open: { [string]: number }?): View
		return { eye = Vector3.new(ex, ey, ez), look = Vector3.new(lx, ly, lz), open = open }
	end
	local dash = at.dash
	local front, rear = -at.axles[1], -at.axles[2]
	local door = -(at.door[1] + at.door[2]) / 2
	local out = -wide - 1.25 * (if at.is_cab then 1.5 else 1)
	local engine: vector = at.engine
	local all: { [string]: View } = {
		paint = view(-3.6 * k, mid + 0.85 * k, -3.8 * k, 0, mid, -0.05),
		wraps = view(-4.3 * k, mid + 0.95 * k, -1.7 * k, 0, mid, 0),
		wheels = view(-wide - 2.2, at.wheel + 0.32, front - 1.15, -wide + 0.15, at.wheel + 0.02, front + 0.1),
		front = view(-1.7 * k, belt + 0.10, nose - 2.7 * k, 0, belt * 0.55, nose + 0.7),
		hood = view(-1.7 * k, belt + 0.95, nose - 1.7 * k, 0, belt * 0.8, nose + 1.1),
		sides = view(-wide - 3.3 * k, mid + 0.25, -1.1 * k, 0, belt * 0.55, 0),
		rear = view(-2.3 * k, belt + 0.55, tail + 2.4 * k, 0, belt * 0.85, tail - 0.6),
		roof = view(-2.6 * k, roof + 1.0, -3.4 * k, 0, roof * 0.86, 0),
		cabin = view(out, belt + 0.42, door + 0.85, 0.1, belt - 0.10, door - 0.15, { DoorLeft = 1.05 }),
		plush = view(-1.0, at.dog[1] + 0.45, -at.dog[2] - 1.45, 0, at.dog[1] + 0.02, -at.dog[2]),
		shop = view(-3.8 * k, mid + 0.85 * k, -3.6 * k, 0, mid, 0),
		under = view(-4.1 * k, at.bottom + 0.55, -2.9 * k, 0, at.bottom + 0.20, 0),
		plate = view(-0.8, 0.95, tail + 1.9, 0.12, 0.55, tail),
		exhaust = view(1.9 * k, belt * 0.75, tail + 2.0 * k, 0.1, at.bottom + 0.22, tail - 0.4),
		chassis = view(-4.1 * k, at.bottom + 0.35, -2.6 * k, 0, at.bottom + 0.15, 0),
		tow = view(-1.5, 1.0, tail + 2.1, 0, 0.5, tail),
	}
	local lid = if at.mid then "Boot" else "Hood"
	local ahead = if at.mid then -1 else 1 -- which end the engine is at
	local ez = -engine.z
	all.engine = view(-1.5, belt + 1.15, ez - ahead * 2.3, 0, engine.y + 0.10, ez, { [lid] = 0.92 })
	all.charger = view(-0.95, belt + 1.2, ez - ahead * 2.0, 0.05, engine.y + 0.12, ez, { [lid] = 0.92 })
	all.blower = view(-1.7, belt + 0.85, ez - ahead * 2.5, 0, belt, ez)
	local bottles: vector = at.bottles
	if at.is_cab then
		-- The engine hides under the cab: looked at through the wheel arch, with the flap up.
		all.engine = view(-3.4, 0.9, nose - 2.6, 0, 0.95, -engine.z, { Hood = 1.3 })
		all.charger, all.blower = all.engine, all.engine
		all.nitro = view(-2.9, 2.5, 2.6, 0, 1.2, 0)
		all.exhaust = view(3.6, 2.2, 4.4, 0.2, 1.7, 0.2)
		all.roof = view(-4.6, 4.0, -6.0, 0, 2.7, -1.4)
		all.rear = all.roof
		all.sides = view(-6.4, 1.6, 1.4, 0, 1.0, 0.1)
		all.visor, all.horns = all.roof, all.roof
	elseif bottles.z > 0 then
		all.nitro = view(-1.2, belt + 1.0, nose - 0.9, 0, bottles.y, -bottles.z, { Hood = 0.9 })
	else
		all.nitro = view(-1.2, belt + 0.95, tail + 1.7, 0, bottles.y + 0.1, -bottles.z, { Boot = if at.side_gate then 1.35 else 1.05 })
	end
	all.fenders = all.wheels
	if rear > 0 and at.is_gate then
		all.spoiler = view(-2.2 * k, roof + 0.45, tail + 2.4 * k, 0, roof * 0.9, tail - 0.5)
		all.cage = view(-2.0, belt + 0.75, tail + 1.4, 0, belt, 0.4)
	end
	if dash.y > 0.8 then
		all.cabin = view(-3.3, 2.4, -1.0, 0.1, 1.9, -1.7, { DoorLeft = 1.05 })
	end
	made[id] = all
	return all
end

-- The same for what is in tow. hitch: of the car, z ahead. trailer: from Shared/Garage/Trailers, or nil for just the hook.
function Views.trailer(hitch: vector, trailer: any?): View
	local tail, height = if trailer then trailer.tail else 2.5, if trailer then trailer.height else 1
	local middle = tail / 2 - 1 - hitch.z
	return { eye = Vector3.new(-2.8 - tail * 0.72, 1.0 + height * 0.65, middle + tail * 0.72), look = Vector3.new(0, height * 0.42, middle - tail * 0.06) }
end

return Views

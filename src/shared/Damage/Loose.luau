--!strict
--!native
-- Finds what can come off a car: lamps, number plates and mirrors. Each is a separate lump in the mesh data, so
-- nobody has to list them by hand, and it works for every vehicle.
local Shape = require("./Shape")

export type Part = {
	name: string, -- such as "TailLight Left Back"
	kind: string, -- Lamp, Plate, Mirror, Popup or Sign
	center: vector, -- m, in the car's frame
	hold: number, -- m/s of a hit right next to it that it survives
	lumps: { Lump },
}
export type Lump = { piece: number, vertices: { number }, faces: { { number } } }
export type Source = { material: string, group: string, shape: Shape.Shape }

local Loose = {}

local HOLD = { Plate = 3.5, Mirror = 3, Lamp = 5.5, Popup = 9, Sign = 4 }
local LAMPS = { Headlight = true, TailLight = true, IndicatorLeft = true, IndicatorRight = true, ReverseLight = true }
local POPUPS = { PopLeft = true, PopRight = true }

type Found = { vertices: { number }, faces: { { number } }, low: vector, high: vector }

-- Everything that hangs together, corners that only differ in shading included.
local function lumps(shape: Shape.Shape): { Found }
	local positions = shape.positions
	local first: { [string]: number }, parent: { number } = {}, {}
	for i, p in positions do
		local key = string.format("%d %d %d", math.round(p.x * 2000), math.round(p.y * 2000), math.round(p.z * 2000))
		local known = first[key]
		if known then
			parent[i] = known
		else
			first[key], parent[i] = i, i
		end
	end
	local function root(i: number): number
		while parent[i] ~= i do
			parent[i] = parent[parent[i]]
			i = parent[i]
		end
		return i
	end
	for _, f in shape.faces do
		local a = root(f[1])
		parent[root(f[2])] = a
		parent[root(f[3])] = a
	end
	local byRoot: { [number]: Found }, out: { Found } = {}, {}
	for i, p in positions do
		local r = root(i)
		local lump = byRoot[r]
		if not lump then
			lump = { vertices = {}, faces = {}, low = p, high = p }
			byRoot[r] = lump
			table.insert(out, lump)
		end
		table.insert(lump.vertices, i)
		lump.low, lump.high = vector.min(lump.low, p), vector.max(lump.high, p)
	end
	for _, f in shape.faces do
		table.insert(byRoot[root(f[1])].faces, f)
	end
	return out
end

-- half: half the width of the body without its mirrors, m.
function Loose.find(sources: { Source }, half: number): { Part }
	local parts: { [string]: Part }, order: { Part } = {}, {}
	local function put(name: string, kind: string, piece: number, lump: Found)
		local part = parts[name]
		if not part then
			part = { name = name, kind = kind, center = (lump.low + lump.high) / 2, hold = (HOLD :: any)[kind], lumps = {} }
			parts[name] = part
			table.insert(order, part)
		end
		table.insert(part.lumps, { piece = piece, vertices = lump.vertices, faces = lump.faces })
	end
	for index, source in sources do
		if POPUPS[source.group] or source.group == "TaxiSign" then
			-- Comes off whole.
			local shape = source.shape
			local all: { number } = {}
			for i = 1, #shape.positions do
				all[i] = i
			end
			put(source.group, if source.group == "TaxiSign" then "Sign" else "Popup", index, { vertices = all, faces = shape.faces, low = shape.low, high = shape.high })
			continue
		end
		local isLamp = LAMPS[source.material]
		local isPlate = source.material == "Plate"
		local shape = source.shape
		if not isLamp and not isPlate and math.max(shape.high.x, -shape.low.x) < half + 0.03 then
			continue
		end
		for _, lump in lumps(shape) do
			local middle, size = (lump.low + lump.high) / 2, lump.high - lump.low
			local side = if middle.x < -0.05 then "Left" elseif middle.x > 0.05 then "Right" else "Middle"
			local where = if middle.z < 0 then "Front" else "Back"
			if isLamp then
				put(`{source.material} {side} {where}`, "Lamp", index, lump)
			elseif isPlate then
				put(`Plate {where}`, "Plate", index, lump)
			elseif math.max(lump.high.x, -lump.low.x) > half + 0.03 and math.max(size.x, size.y, size.z) < 0.6 and middle.y > 0.8 and middle.z < 0 then
				put(`Mirror {side}`, "Mirror", index, lump)
			end
		end
	end
	return order
end

return Loose

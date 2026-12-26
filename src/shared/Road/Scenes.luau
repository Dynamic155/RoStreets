--!strict
-- The stretches where there is something to see: a coast, a pass with hairpins, a long tunnel, a big bridge, a stadium.
-- Each is a fixed list of pieces that begins and ends in open country at the level of the plain.
local Rng = require("./Rng")

-- seed and at pick the piece; side is where the sea is, or which way the first hairpin turns.
export type State = { name: string, seed: number, at: number, side: number, left: string, right: string }

-- degrees: how far it bends, to the scene's own side when positive; free: a bend to either side, whichever leads on.
-- a: the lay on the scene's side at the end of the piece, b: on the other.
export type Step = { length: number, degrees: number?, free: number?, rise: number?, a: string, b: string, part: string? }

local Scenes = {}

local function coast(rng: Rng.Rng, profile: string): { Step }
	local isWide = profile == "Highway"
	local function open(list: { Step })
		for _ = 1, rng:int(2, 3) do
			local bend = rng:chance(0.7)
			table.insert(list, { length = if bend and isWide then 180 elseif bend then 110 else 100, free = if not bend then nil elseif isWide then 22 else rng:pick({ 22, 40 }), a = "Sea", b = "Wall" })
		end
	end
	local list: { Step } = { { length = 140, rise = 7, a = "Sea", b = "Wall", part = "Shore" } }
	open(list)
	if rng:chance(0.55) then
		table.insert(list, { length = 100, a = "Quay", b = "Yard", part = "Dock" })
		for _ = 1, rng:int(1, 2) do
			table.insert(list, { length = 100, a = "Quay", b = "Yard", part = "Port" })
		end
		table.insert(list, { length = 100, a = "Sea", b = "Wall", part = "Dock" })
	else
		table.insert(list, { length = 100, a = "Sea", b = "Shelf" })
		table.insert(list, { length = 100, a = "Sea", b = "Shelf", part = "Stop" })
		table.insert(list, { length = 100, a = "Sea", b = "Wall" })
	end
	open(list)
	table.insert(list, { length = 140, rise = -7, a = "Fall", b = "Fall", part = "ShoreEnd" })
	return list
end

local function bridge(rng: Rng.Rng): { Step }
	local kind = rng:pick({ "Hung", "Arched", "Stayed" })
	local list: { Step } = { { length = 140, rise = 7, a = "Fall", b = "Fall" } }
	for _ = 1, if kind == "Hung" then 1 else rng:int(1, 2) do
		table.insert(list, { length = 180, a = "Fall", b = "Fall", part = "Bridge" .. kind })
	end
	table.insert(list, { length = 140, rise = -7, a = "Fall", b = "Fall" })
	return list
end

local function tunnel(rng: Rng.Rng, profile: string): { Step }
	local list: { Step } = { { length = 120, a = "High", b = "High", part = "TunnelIn" } }
	for _ = 1, rng:int(1, 3) do
		local bend = rng:chance(0.6)
		table.insert(list, { length = if bend and profile == "Highway" then 180 elseif bend then 110 else 100, free = if bend then 22 else nil, a = "High", b = "High", part = "Tunnel" })
	end
	table.insert(list, { length = 120, a = "Fall", b = "Fall", part = "TunnelOut" })
	return list
end

-- Up a mountain in two hairpins, a look round at the top, and down in two more. The inside of each is open; there is a
-- rock face round the outside.
local function pass(): { Step }
	return {
		{ length = 140, rise = 10, a = "Fall", b = "Wall" },
		{ length = 130, degrees = 165, rise = 6, a = "Fall", b = "Wall", part = "Hairpin" },
		{ length = 110, rise = 10, a = "Wall", b = "Fall" },
		{ length = 130, degrees = -165, rise = 6, a = "Wall", b = "Fall", part = "Hairpin" },
		{ length = 100, rise = 8, a = "Shelf", b = "Fall" },
		{ length = 100, a = "Shelf", b = "Fall", part = "Summit" },
		{ length = 100, rise = -8, a = "Fall", b = "Wall" },
		{ length = 130, degrees = 165, rise = -6, a = "Fall", b = "Wall", part = "Hairpin" },
		{ length = 110, rise = -10, a = "Wall", b = "Fall" },
		{ length = 130, degrees = -165, rise = -6, a = "Wall", b = "Fall", part = "Hairpin" },
		{ length = 140, rise = -10, a = "Fall", b = "Fall" },
	}
end

local function stadium(): { Step }
	return { { length = 100, a = "Fall", b = "Fall" }, { length = 100, a = "Fall", b = "Fall", part = "Stadium" }, { length = 100, a = "Fall", b = "Fall" } }
end

function Scenes.steps(name: string, seed: number, profile: string): { Step }
	local rng = Rng.new(seed, 17)
	if name == "Coast" then
		return coast(rng, profile)
	elseif name == "Bridge" then
		return bridge(rng)
	elseif name == "Tunnel" then
		return tunnel(rng, profile)
	elseif name == "Pass" then
		return pass()
	end
	return stadium()
end

-- What a stretch of road may turn into. The highway is too wide for hairpins.
function Scenes.pick(rng: Rng.Rng, profile: string): string
	return if profile == "Highway" then rng:pick({ "Coast", "Bridge", "Bridge", "Tunnel", "Tunnel", "Stadium" }) else rng:pick({ "Coast", "Coast", "Pass", "Pass", "Bridge", "Tunnel" })
end

return Scenes

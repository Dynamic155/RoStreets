--!strict
-- The exact height and grip of the road at any point. The wheels feel this, not the meshes, so there are no seams.
local Lays = require("./Lays")
local Profiles = require("./Profiles")
local Route = require("./Route")
local Shapes = require("./Shapes")

-- Something on the road that a wheel can feel. x and z in the piece's own frame.
export type Feature = {
	x: number,
	z: number,
	radius: number,
	depth: number, -- m, positive is a hole and negative a bump
	grip: number, -- 1 leaves the road's grip as it is
}

export type Sample = { height: number, grip: number, rolling: number, isRoad: boolean }

local Surface = {}

local KERB, EDGE, PLAIN = Profiles.KERB_WIDTH, Profiles.EDGE, Profiles.PLAIN

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
Surface.smooth = smooth

-- Height above the road's own line at distance a from the middle, for a road whose line is at height y.
function Surface.section(p: Profiles.Profile, a: number, y: number, isCity: boolean): number
	local asphalt = Profiles.asphalt(p)
	if a <= asphalt then
		return 0
	end
	local outer = asphalt + KERB + p.walk
	local top = p.kerb * smooth((a - asphalt) / KERB)
	if a <= outer or isCity then
		return top
	end
	-- Past a flat strip the ground falls away to the open country.
	return top + (PLAIN - y - top) * smooth((a - outer - 3) / (EDGE - outer - 3))
end

local GRASS_GRIP, GRAVEL_GRIP = 0.6, 0.7

local function ground(p: Profiles.Profile, a: number, y: number, isCity: boolean): Sample
	local asphalt = Profiles.asphalt(p)
	local outer = asphalt + KERB + p.walk
	local isPaved = a <= asphalt or isCity
	local grip = if isPaved then 1 elseif a <= outer then GRAVEL_GRIP else GRASS_GRIP
	return {
		height = y + Surface.section(p, a, y, isCity),
		grip = grip,
		rolling = if isPaved then 0 elseif a <= outer then 0.015 else 0.03,
		isRoad = a <= asphalt,
	}
end

-- How far along the change from one lay to the next a piece has come. In and out of a tunnel the land has to be up before
-- the portal.
function Surface.share(piece: Route.Piece, s: number): number
	local t = s / piece.path.length
	if piece.part == "TunnelIn" then
		return smooth(t / 0.62)
	elseif piece.part == "TunnelOut" then
		return smooth((t - 0.38) / 0.62)
	end
	return smooth(t)
end

-- The inside of a hairpin: how high its middle is above the road at s, and how much of that counts there.
function Surface.knoll(piece: Route.Piece, s: number): (number?, number?)
	if piece.part ~= "Hairpin" then
		return nil, nil
	end
	return piece.path.rise / 2 - 1.5 - Shapes.height(piece.path, s), math.sin(math.pi * s / piece.path.length) ^ 2
end

local BANK = 25 -- m from each end of a bridge to the water's edge
local INSIDE = { from = "Knoll", to = "Knoll" }

-- Height above the road's line at s, d out to one side, in a scenic stretch. nil past the end of the land.
function Surface.land(piece: Route.Piece, profile: Profiles.Profile, s: number, d: number): number?
	local path = piece.path
	local side = if d < 0 then -1 else 1
	local y = piece.frame.y + Shapes.height(path, s)
	local outer = Profiles.outer(profile)
	local reach = Lays.reach(path, s, side)
	local out = math.abs(d) - outer
	if out <= 0 then
		return 0
	end
	if piece.part and string.sub(piece.part, 1, 6) == "Bridge" then
		-- The land drops away to the river; the road goes on without it.
		local over = math.min(1, math.min(s, path.length - s) / BANK)
		local bank = Lays.at({ from = "Fall", to = "Fall" }, 0, out, y, EDGE - outer)
		return bank + (-1.4 - y - bank) * over
	end
	local isInside = piece.part == "Hairpin" and side * path.bend > 0
	local lay = if isInside then INSIDE elseif side < 0 then piece.left :: Lays.Side else piece.right :: Lays.Side
	local knoll, weight = Surface.knoll(piece, s)
	return Lays.at(lay, Surface.share(piece, s), math.min(out, reach - outer), y, reach - outer, knoll, weight, EDGE - outer)
end

-- How deep a point lies inside the pavement corner of a crossing. Negative is on the asphalt.
function Surface.cornerDepth(piece: Route.Piece, x: number, z: number): number
	local hw, r = Profiles.asphalt(Profiles.list[piece.profile]), piece.corner
	local ax, az = math.abs(x), math.abs(z - piece.half)
	local cx, cz = ax - hw, az - hw
	if cx <= 0 or cz <= 0 then
		return math.min(cx, cz)
	elseif cx >= r or cz >= r then
		return math.min(cx, cz)
	end
	return r - math.sqrt((r - cx) ^ 2 + (r - cz) ^ 2)
end

-- x and z in the piece's frame. Returns nil when the point belongs to another piece.
function Surface.sample(piece: Route.Piece, x: number, z: number, features: { Feature }?): Sample?
	local base = piece.frame.y
	local profile = Profiles.list[piece.profile]
	local result: Sample

	if piece.kind == "Cross" then
		if math.abs(x) > EDGE or z < -0.01 or z > piece.half * 2 + 0.01 then
			return nil
		end
		local depth = Surface.cornerDepth(piece, x, z)
		if math.abs(x) > piece.half and math.abs(z - piece.half) <= piece.half and depth <= 0 then
			return nil -- on a side road
		end
		if depth <= 0 then
			result = { height = base, grip = 1, rolling = 0, isRoad = true }
		elseif profile.kerb > 0 then
			result = { height = base + profile.kerb * smooth(depth / KERB), grip = 1, rolling = 0, isRoad = false }
		else
			local isGravel = depth < KERB + profile.walk
			local fall = smooth((depth - 4.4) / 30)
			result = {
				height = base + (PLAIN - base) * fall,
				grip = if isGravel then GRAVEL_GRIP else GRASS_GRIP,
				rolling = if isGravel then 0.015 else 0.03,
				isRoad = false,
			}
		end
	else
		local s, d, along = Shapes.project(piece.path, x, z)
		if along < -0.01 or along > piece.path.length + 0.01 or math.abs(d) > EDGE then
			return nil
		end
		local isCity = piece.profile == "City"
		if piece.kind == "Change" then
			local t = s / piece.path.length
			profile = Profiles.blend(profile, Profiles.list[piece.toProfile], t)
			isCity = if t < 0.5 then isCity else piece.toProfile == "City"
		end
		result = ground(profile, math.abs(d), base + Shapes.height(piece.path, s), isCity)
		if piece.scene and math.abs(d) > Profiles.outer(profile) then
			result.height = base + Shapes.height(piece.path, s) + (Surface.land(piece, profile, s, d) :: number)
			if result.height < Lays.SEA - 0.5 then
				result.grip, result.rolling = 0.35, 0.3 -- in the water
			end
		end

		if piece.side and not result.isRoad then
			local sideX = (piece :: any).sideX
			local ss, sd, salong = Shapes.project(piece.side, x - sideX, z - Route.EXIT_START)
			if salong >= 0 and ss > 0 then
				local past = math.max(0, salong - piece.side.length)
				local a = math.sqrt(sd * sd + past * past)
				local wide = Profiles.asphalt(Profiles.list.Ramp)
				if a <= wide and past < 0.5 then
					result = { height = base, grip = 1, rolling = 0, isRoad = true }
				else
					-- The ground keeps level beside the slip road, then joins the fall of the main road.
					result.height = base + (result.height - base) * smooth((a - wide - 2) / 12)
				end
			end
		end
	end

	for _, f in features or {} do
		local dx, dz = x - f.x, z - f.z
		local r2 = (dx * dx + dz * dz) / (f.radius * f.radius)
		if r2 < 1 then
			result.height -= f.depth * (1 - r2) ^ 1.5
			result.grip *= f.grip + (1 - f.grip) * r2
		end
	end
	return result
end

return Surface

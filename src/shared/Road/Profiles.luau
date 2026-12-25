--!strict
-- What a road looks like cut across. Distances are metres from the centre line.
export type Profile = {
	median: number, -- full width of the strip between the directions
	lanes: number, -- each way
	laneWidth: number,
	shoulder: number, -- asphalt outside the lanes: parking in town, hard shoulder on the highway
	kerb: number, -- height
	walk: number, -- width of the pavement or gravel edge
	speed: number, -- km/h limit
}

local Profiles = {}

Profiles.EDGE = 45 -- the ground beside every road is modelled this far out
Profiles.KERB_WIDTH = 0.22
Profiles.PLAIN = -0.4 -- height of the open country beyond

local list: { [string]: Profile } = {
	City = { median = 0, lanes = 2, laneWidth = 3.4, shoulder = 2.3, kerb = 0.13, walk = 3.8, speed = 60 },
	Rural = { median = 0, lanes = 1, laneWidth = 3.6, shoulder = 0.9, kerb = 0, walk = 1.2, speed = 80 },
	Highway = { median = 2.4, lanes = 3, laneWidth = 3.7, shoulder = 3, kerb = 0, walk = 1.0, speed = 120 },
	-- One-way slip road. Its single lane is centred, so half a lane lies on each side.
	Ramp = { median = 0, lanes = 0.5, laneWidth = 4.4, shoulder = 1.2, kerb = 0, walk = 0.8, speed = 60 },
}
Profiles.list = list

-- Half the asphalt.
function Profiles.asphalt(p: Profile): number
	return p.median / 2 + p.lanes * p.laneWidth + p.shoulder
end

-- To the outside of the pavement.
function Profiles.outer(p: Profile): number
	return Profiles.asphalt(p) + Profiles.KERB_WIDTH + p.walk
end

function Profiles.blend(a: Profile, b: Profile, t: number): Profile
	t = t * t * (3 - 2 * t)
	local function mix(x: number, y: number): number
		return x + (y - x) * t
	end
	return {
		median = mix(a.median, b.median),
		lanes = mix(a.lanes, b.lanes),
		laneWidth = mix(a.laneWidth, b.laneWidth),
		shoulder = mix(a.shoulder, b.shoulder),
		kerb = mix(a.kerb, b.kerb),
		walk = mix(a.walk, b.walk),
		speed = mix(a.speed, b.speed),
	}
end

return Profiles

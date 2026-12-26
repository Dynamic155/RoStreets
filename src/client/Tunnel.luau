--!strict
-- What changes for the driver in a tunnel: the lamps come on by themselves, and everything echoes.
local SoundService = game:GetService("SoundService")
local M = 0.28

local Tunnel = { isUnder = false }
local isLit = false -- the lamps are on because of it
local wait = 0

-- world: may be nil in the garage. visuals: of the car that is driven.
function Tunnel.update(dt: number, world: any, at: Vector3, visuals: any)
	wait -= dt
	if wait > 0 then
		return
	end
	wait = 0.15
	local isUnder = world ~= nil and world:isUnder(at.X * M, -at.Z * M)
	if isUnder == Tunnel.isUnder then
		return
	end
	Tunnel.isUnder = isUnder
	if world then
		SoundService.AmbientReverb = if isUnder then Enum.ReverbType.StoneCorridor else Enum.ReverbType.NoReverb
	end
	if isUnder and not visuals.headlights then
		visuals.headlights, isLit = true, true
	elseif not isUnder and isLit then
		visuals.headlights, isLit = false, false
	end
end

return Tunnel

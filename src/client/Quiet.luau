--!strict
-- A road without any traffic on it, for the courses. It answers whatever TrafficView and the traffic in it are asked.
local Quiet = {}

function Quiet.new(): any
	local nobody = function() end
	local none = function(): { any }
		return {}
	end
	local traffic = { cars = {}, others = {}, clearAround = nobody, horn = nobody, spook = nobody, remove = nobody, onlyWatches = false, onHonk = nobody, touching = none, near = none }
	function traffic.isAgainst(): boolean
		return false
	end
	local view = {
		isReady = true, isQuiet = true, traffic = traffic, looks = {}, effects = nil :: any, massPerKg = 1, onDent = nobody, onHit = nobody,
		destroy = nobody, setDensity = nobody, shift = nobody, update = nobody, beforePhysics = nobody, show = nobody, freeze = nobody, mend = nobody, dentAgain = nobody, ram = nobody, release = nobody, destroyed = nobody, note = none,
	}
	function view.looseNear(): Color3?
		return nil
	end
	return view
end

return Quiet

--!strict
-- Cubic Hermite curves for tire grip and engine torque.
local Curve = {}
Curve.__index = Curve

export type Key = { time: number, value: number, slope: number }
export type Curve = typeof(setmetatable({} :: { keys: { Key }, peakValue: number, peakTime: number }, Curve))

function Curve.key(time: number, value: number, slope: number?): Key
	return { time = time, value = value, slope = slope or 0 }
end

function Curve.new(keys: { Key }): Curve
	local best = keys[1]
	for _, key in keys do
		if key.value > best.value then
			best = key
		end
	end
	return setmetatable({ keys = keys, peakValue = best.value, peakTime = best.time }, Curve)
end

function Curve.evaluate(self: Curve, t: number): number
	local keys = self.keys
	if t <= keys[1].time then
		return keys[1].value
	end
	if t >= keys[#keys].time then
		return keys[#keys].value
	end
	local i = 1
	while t > keys[i + 1].time do
		i += 1
	end
	local a, b = keys[i], keys[i + 1]
	local width = b.time - a.time
	local s = (t - a.time) / width
	local s2 = s * s
	local s3 = s2 * s
	return (2 * s3 - 3 * s2 + 1) * a.value
		+ (s3 - 2 * s2 + s) * width * a.slope
		+ (-2 * s3 + 3 * s2) * b.value
		+ (s3 - s2) * width * b.slope
end

-- The slip on the rising side of the curve that gives this grip.
function Curve.slipAtGrip(self: Curve, grip: number): number
	local low, high = 0, self.peakTime
	for _ = 1, 10 do
		local middle = (low + high) * 0.5
		if self:evaluate(middle) < grip then
			low = middle
		else
			high = middle
		end
	end
	return high
end

return Curve

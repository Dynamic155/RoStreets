--!strict
-- Scalar and vector helpers used by the car physics.
-- lerp and inverseLerp clamp to 0..1. sign(0) = 0, signPos(0) = 1. Each caller needs the one it uses.
local MathUtil = {}

MathUtil.DEG = 180 / math.pi
MathUtil.RPM = 60 / (2 * math.pi)

function MathUtil.clamp01(v: number): number
	return math.clamp(v, 0, 1)
end

function MathUtil.lerp(a: number, b: number, t: number): number
	return a + (b - a) * math.clamp(t, 0, 1)
end

function MathUtil.inverseLerp(a: number, b: number, v: number): number
	return if a ~= b then math.clamp((v - a) / (b - a), 0, 1) else 0
end

function MathUtil.moveTowards(current: number, target: number, maxDelta: number): number
	if math.abs(target - current) <= maxDelta then
		return target
	end
	return current + math.sign(target - current) * maxDelta
end

function MathUtil.signPos(v: number): number
	return if v >= 0 then 1 else -1
end

-- From the value without an assist to the one with it; exactly withAssist at full strength.
function MathUtil.fade(without: number, withAssist: number, strength: number): number
	return if strength >= 1 then withAssist else MathUtil.lerp(without, withAssist, strength)
end

function MathUtil.normalize(v: vector): vector
	local length = vector.magnitude(v)
	return if length > 1e-9 then v / length else vector.zero
end

-- Angle in degrees, 0..90, between the car's axis and a local velocity.
function MathUtil.slideAngle(v: vector): number
	return math.atan2(math.abs(v.x), math.abs(v.z)) * MathUtil.DEG
end

return MathUtil

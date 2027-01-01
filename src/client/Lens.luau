--!strict
-- What the camera has in focus. In the garage, the crash replay and on a picture everything behind the car is soft. On the
-- road it is the other way round: only what rushes past right beside the camera smears, never the road or anybody on it.
-- Roblox has no blur that follows a movement, this comes closest.
local Lighting = game:GetService("Lighting")
local Quality = require("./Quality")

local Lens = {}

local DEPTH = 50 -- studs on either side of the focus that can stay sharp
local BEGINS, FULL = 32, 75 -- m/s between which things beside the camera begin to smear
local MOST = 5 -- size of the blur over everything, for a moment only

Lens.amount = 1 -- of the blur at speed, as set by the player
local depth: any, smear: any = nil, nil
local kick = 0
local wasPushed = false
-- As it is, and as somebody asked for since the last frame.
local near, far = 0, 0
local wanted: { near: number, far: number, at: number, radius: number }? = nil

local function build()
	depth = Instance.new("DepthOfFieldEffect")
	depth.Name, depth.Enabled, depth.NearIntensity, depth.FarIntensity = "Lens", false, 0, 0
	depth.Parent = Lighting
	smear = Instance.new("BlurEffect")
	smear.Name, smear.Enabled, smear.Size = "Smear", false, 0
	smear.Parent = Lighting
end

-- Looks at something: whatever is further behind it than radius is soft. To be asked for every frame. Studs.
function Lens.look(from: Vector3, at: Vector3, radius: number, strength: number)
	wanted = { near = strength * 0.4, far = strength, at = (at - from).Magnitude, radius = radius }
end

-- On the road. gap: studs between the camera and the nearest of the car. speed: m/s. push: 0 to 1, the nitrous.
function Lens.rush(gap: number, speed: number, push: number)
	local share = math.clamp((speed - BEGINS) / (FULL - BEGINS), 0, 1)
	wanted = { near = math.min(share * 0.55 + push * 0.25, 0.7) * Lens.amount, far = 0, at = gap + DEPTH, radius = DEPTH }
	local isPushed = push > 0.3
	if isPushed and not wasPushed then
		Lens.kick(0.7)
	end
	wasPushed = isPushed
end

-- Everything for the blink of an eye: a shove or a knock. strength: 0 to 1.
function Lens.kick(strength: number)
	kick = math.max(kick, math.min(strength, 1) * Lens.amount)
end

-- Every frame, after whoever wants something has said so. What nobody asks for any more fades.
function Lens.update(dt: number)
	if not depth then
		build()
	end
	local ask = wanted
	wanted = nil
	-- A slow device has better things to do.
	local isAble = Quality.share > 0.6
	local toNear, toFar = if ask and isAble then ask.near else 0, if ask and isAble then ask.far else 0
	local ease = 1 - math.exp(-6 * dt)
	near += (toNear - near) * ease
	far += (toFar - far) * ease
	if ask then
		depth.FocusDistance, depth.InFocusRadius = ask.at, ask.radius
	else
		wasPushed = false
	end
	depth.NearIntensity, depth.FarIntensity = near, far
	depth.Enabled = near > 0.01 or far > 0.01
	kick *= math.exp(-7 * dt)
	smear.Size = if isAble then kick * MOST else 0
	smear.Enabled = smear.Size > 0.25
end

return Lens

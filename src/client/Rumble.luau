--!strict
-- What a gamepad feels: the road, the slides and the knocks.
local HapticService = game:GetService("HapticService")
local UserInputService = game:GetService("UserInputService")

local Rumble = {}

local PAD = Enum.UserInputType.Gamepad1
Rumble.amount = 1 -- as set by the player
local hit, big, small, wait = 0, 0, 0, 0

function Rumble.hit(strength: number)
	hit = math.max(hit, math.clamp(strength, 0, 1))
end

local function set(motor: Enum.VibrationMotor, value: number)
	pcall(function()
		HapticService:SetMotor(PAD, motor, value)
	end)
end

-- Every frame. slide: 0 to 1, rough: share of the wheels off the road, speed in m/s, push: the nitrous.
function Rumble.update(dt: number, slide: number, rough: number, speed: number, push: number)
	hit *= math.exp(-6 * dt)
	wait -= dt
	if wait > 0 then
		return
	end
	wait = 0.05
	local isOn = Rumble.amount > 0 and UserInputService:GetLastInputType() == PAD
	local pace = math.clamp(speed / 25, 0, 1)
	local newBig = if isOn then math.clamp(hit + rough * pace * 0.35 + push * 0.12, 0, 1) * Rumble.amount else 0
	local newSmall = if isOn then math.clamp(hit * 0.6 + slide * 0.45 * pace + push * 0.25, 0, 1) * Rumble.amount else 0
	if math.abs(newBig - big) > 0.02 or (newBig < 0.02 and big > 0) then
		big = if newBig < 0.02 then 0 else newBig
		set(Enum.VibrationMotor.Large, big)
	end
	if math.abs(newSmall - small) > 0.02 or (newSmall < 0.02 and small > 0) then
		small = if newSmall < 0.02 then 0 else newSmall
		set(Enum.VibrationMotor.Small, small)
	end
end

function Rumble.stop()
	hit = 0
	if big > 0 or small > 0 then
		big, small = 0, 0
		set(Enum.VibrationMotor.Large, 0)
		set(Enum.VibrationMotor.Small, 0)
	end
end

return Rumble

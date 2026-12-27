--!strict
-- How much a device is asked to draw. On Automatic it watches how long the frames take: less when they are slow, and a
-- little more again when there has been time to spare for a while.
local UserInputService = game:GetService("UserInputService")

local Quality = {}

Quality.AUTO, Quality.BEST, Quality.FAST = 0, 1, 2

local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local STEPS = { 0.35, 0.65, 1 }
local SLOW, EASY = 1 / 40, 1 / 56 -- s a frame
local PATIENCE, REST = 6, 45 -- s it has to be slow before anything goes, and fast before anything comes back

local mode = 0
local step = if isPhone then 2 else 3
local pace, slowFor, easyFor = 1 / 60, 0, 0

-- 0 to 1: how much of everything that is only there for the looks.
Quality.share = STEPS[step]
Quality.onChange = function(_share: number) end

local function become(new: number)
	if new ~= step then
		step = new
		Quality.share = STEPS[step]
		Quality.onChange(Quality.share)
	end
end

function Quality.set(newMode: number)
	if newMode == mode then
		return
	end
	mode = newMode
	slowFor, easyFor = 0, 0
	become(if mode == Quality.BEST then 3 elseif mode == Quality.FAST then 1 elseif isPhone then 2 else 3)
end

-- Every frame on the road.
function Quality.update(dt: number)
	if mode ~= Quality.AUTO then
		return
	end
	pace += (math.min(dt, 0.1) - pace) * 0.03
	slowFor = if pace > SLOW then slowFor + dt else 0
	easyFor = if pace < EASY then easyFor + dt else 0
	if slowFor > PATIENCE and step > 1 then
		slowFor, easyFor = 0, -REST -- whatever was too much a moment ago has to wait longer
		become(step - 1)
	elseif easyFor > REST and step < (if isPhone then 2 else 3) then
		easyFor = 0
		become(step + 1)
	end
end

return Quality

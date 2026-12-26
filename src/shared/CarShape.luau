--!strict
-- Gives the physical body of a player's car the size and weight of one of the cars. The server and the driver's own
-- device both call this, so that neither has to wait for the other.
local Cars = require("./Garage/Cars")
local Units = require("./Units")

local M = Units.METRES_PER_STUD
local CarShape = { hulls = 2 }

-- parts: what is fitted, since some of it moves the weight.
function CarShape.apply(model: Model, car: Cars.Car)
	local settings = car.settings()
	local chassis = model.PrimaryPart :: BasePart
	local com, box = settings.centerOfMass, settings.inertiaBox
	chassis.Size = Vector3.new(box.x, box.y, box.z) / M
	for i, hull in car.hulls do
		local part = model:FindFirstChild(`Hull{i}`) :: BasePart
		part.Size = Vector3.new(hull[1], hull[2], hull[3]) / M
		local weld = part:FindFirstChildOfClass("Weld") :: Weld
		weld.C0 = CFrame.new(Vector3.new(0, hull[4] - com.y, com.z - hull[5]) / M)
	end
	model:SetAttribute("Car", car.id)
end

return CarShape

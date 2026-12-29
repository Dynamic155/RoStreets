--!strict
-- A small picture of each wrap on its car, for the cards in the booth. Each car has a sheet of its own in
-- Shared/Interface/Wraps, from tools/ui_wraps.py, which is only opened when somebody looks at that car's wraps.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Places = require(Shared.Interface.WrapPlaces) :: any
local Unpack = require(Shared.Damage.Unpack)

local WrapPictures = {}

local KEPT = 2 -- sheets that stay open
type Sheet = { image: any, content: any }
local open: { [string]: Sheet } = {}
local order: { string } = {}

local function sheetOf(car: string): Sheet?
	local known = open[car]
	if known then
		return known
	end
	local ok, sheet = pcall(function(): Sheet
		local data = (require :: any)(Shared.Interface.Wraps:WaitForChild(car))
		local size = Vector2.new(data.wide, data.tall)
		local image = assert(AssetService:CreateEditableImage({ Size = size }), "no memory left for pictures")
		image:WritePixelsBuffer(Vector2.zero, size, Unpack.open(EncodingService:Base64Decode(buffer.fromstring(data.data)), data.wide * data.tall))
		return { image = image, content = Content.fromObject(image) }
	end)
	if not ok then
		return nil
	end
	open[car] = sheet
	table.insert(order, car)
	if #order > KEPT then
		local old = table.remove(order, 1) :: string
		open[old].image:Destroy()
		open[old] = nil
	end
	return sheet
end

-- Puts the picture of a wrap somewhere. Returns whether there is one.
function WrapPictures.show(parent: Instance, id: string, props: { [string]: any }): boolean
	local place = Places.at[id]
	local sheet = if place then sheetOf(place[1]) else nil
	if not place or not sheet then
		return false
	end
	local label: any = Instance.new("ImageLabel")
	label.BorderSizePixel = 0
	label.BackgroundTransparency = 1
	label.ScaleType = Enum.ScaleType.Fit
	label.ImageContent = sheet.content
	label.ImageRectOffset = Vector2.new(place[2] % Places.across * Places.w, place[2] // Places.across * Places.h)
	label.ImageRectSize = Vector2.new(Places.w, Places.h)
	for key, value in props do
		label[key] = value
	end
	label:SetAttribute("Wrap", id)
	label.Parent = parent
	return true
end

return WrapPictures

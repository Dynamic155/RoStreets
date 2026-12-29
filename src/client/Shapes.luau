--!strict
-- Everything in the menus that is not a rectangle: slants, cut corners and icons. They are drawn from one small picture
-- that comes with the code, so nothing had to be uploaded. See tools/ui_atlas.py.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Atlas = require(Shared.Interface.Atlas) :: any
local CarPictures = require(Shared.Interface.CarPictures) :: any
local Unpack = require(Shared.Damage.Unpack)

local Shapes = {}

local LEAN = 42 / 144 -- how far a slant leans, for each pixel it is high
Shapes.LEAN = LEAN

-- A sheet of pictures, ready to be shown. nil if this device has no room for it; then there are plain boxes instead.
type Sheet = { content: any?, isTried: boolean, draw: () -> (number, number, buffer) }
local sheets: { [string]: Sheet } = {
	shapes = { isTried = false, draw = function()
		local solid = Unpack.raw(EncodingService:Base64Decode(buffer.fromstring(Atlas.data)), Atlas.wide * Atlas.tall)
		local pixels = buffer.create(Atlas.wide * Atlas.tall * 4)
		for i = 0, Atlas.wide * Atlas.tall - 1 do
			buffer.writeu32(pixels, i * 4, bit32.bor(0xFFFFFF, bit32.lshift(buffer.readu8(solid, i), 24)))
		end
		return Atlas.wide, Atlas.tall, pixels
	end },
	cars = { isTried = false, draw = function()
		local data = EncodingService:Base64Decode(buffer.fromstring(CarPictures.data))
		return CarPictures.wide, CarPictures.tall, Unpack.open(data, CarPictures.wide * CarPictures.tall)
	end },
}

local function contentOf(name: string): any?
	local sheet = sheets[name]
	if not sheet.isTried then
		sheet.isTried = true
		local ok, problem = pcall(function()
			local wide, tall, pixels = sheet.draw()
			local size = Vector2.new(wide, tall)
			local image = AssetService:CreateEditableImage({ Size = size })
			if image then
				image:WritePixelsBuffer(Vector2.zero, size, pixels)
				sheet.content = Content.fromObject(image)
			end
		end)
		if not ok then
			warn(`Slipstream Streets: the menu has to do without its shapes. {problem}`)
		end
	end
	return sheet.content
end

-- One picture. Its colour is what Style.paint gives it.
function Shapes.image(parent: Instance?, name: string, color: Color3, props: { [string]: any }): ImageLabel
	local place = Atlas.at[name]
	assert(place, name)
	local image: any = Instance.new("ImageLabel")
	image.Name = "Fill"
	image.BorderSizePixel = 0
	image.BackgroundTransparency = 1
	image.ImageColor3 = color
	local content = contentOf("shapes")
	if content then
		image.ImageContent = content
		image.ImageRectOffset = Vector2.new(place[1], place[2])
		image.ImageRectSize = Vector2.new(place[3], place[4])
	end
	for key, value in props do
		image[key] = value
	end
	image:SetAttribute("Picture", name)
	image.Parent = parent
	return image
end

-- A car from the side, by its id.
function Shapes.car(parent: Instance?, id: string, props: { [string]: any }): ImageLabel?
	local i = table.find(CarPictures.names, id)
	local content = contentOf("cars")
	if not i or not content then
		return nil
	end
	local image: any = Instance.new("ImageLabel")
	image.BorderSizePixel = 0
	image.BackgroundTransparency = 1
	image.ImageContent = content
	image.ImageRectOffset = Vector2.new((i - 1) % CarPictures.across * CarPictures.w, (i - 1) // CarPictures.across * CarPictures.h)
	image.ImageRectSize = Vector2.new(CarPictures.w, CarPictures.h)
	for key, value in props do
		image[key] = value
	end
	image:SetAttribute("Car", id)
	image.Parent = parent
	return image
end

local function frame(parent: Instance, color: Color3, z: number, position: UDim2, size: UDim2)
	local f = Instance.new("Frame")
	f.Name = "Fill"
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.ZIndex = z
	f.Position = position
	f.Size = size
	f.Parent = parent
end

local function holder(parent: Instance?, props: { [string]: any }): any
	local h: any = Instance.new("Frame")
	h.BackgroundTransparency = 1
	h.BorderSizePixel = 0
	for key, value in props do
		h[key] = value
	end
	h.Parent = parent
	return h
end

-- A box that leans to the right. tall: how high it is, px; its width may change later. line: how thick, for only the
-- outline. sides: "both", or "left" or "right" for one upright end.
function Shapes.slant(parent: Instance?, color: Color3, tall: number, props: { [string]: any }, line: number?, sides: string?): any
	local h = holder(parent, props)
	local z, lean = h.ZIndex, math.floor(tall * LEAN + 0.5)
	local left, right = if sides == "right" then 0 else lean, if sides == "left" then 0 else lean
	if line then
		frame(h, color, z, UDim2.fromOffset(left, 0), UDim2.new(1, -left, 0, line))
		frame(h, color, z, UDim2.new(0, 0, 1, -line), UDim2.new(1, -right, 0, line))
	else
		frame(h, color, z, UDim2.fromOffset(left, 0), UDim2.new(1, -left - right, 1, 0))
	end
	for _, side in { "Left", "Right" } do
		local wide = if side == "Left" then left else right
		-- A pixel over the middle, so that no gap shows when everything is made smaller.
		local x = if side == "Left" then UDim2.new() else UDim2.new(1, -wide - 1, 0, 0)
		if wide > 0 then
			Shapes.image(h, `slant{side}{if line then "Line" else ""}`, color, { Position = x, Size = UDim2.new(0, wide + 1, 1, 0), ZIndex = z })
		elseif line then
			frame(h, color, z, if side == "Left" then UDim2.new() else UDim2.new(1, -line, 0, 0), UDim2.new(0, line, 1, 0))
		end
	end
	return h
end

-- A box with its first and its last corner cut off. cut: how much, px.
function Shapes.panel(parent: Instance?, color: Color3, cut: number, props: { [string]: any }, line: number?): any
	local h = holder(parent, props)
	local z = h.ZIndex
	if line then
		frame(h, color, z, UDim2.fromOffset(cut, 0), UDim2.new(1, -cut, 0, line))
		frame(h, color, z, UDim2.new(1, -line, 0, 0), UDim2.new(0, line, 1, -cut))
		frame(h, color, z, UDim2.new(0, 0, 1, -line), UDim2.new(1, -cut, 0, line))
		frame(h, color, z, UDim2.fromOffset(0, cut), UDim2.new(0, line, 1, -cut))
	else
		frame(h, color, z, UDim2.fromOffset(cut, 0), UDim2.new(1, -cut, 0, cut + 1))
		frame(h, color, z, UDim2.fromOffset(0, cut), UDim2.new(1, 0, 1, -cut * 2))
		frame(h, color, z, UDim2.new(0, 0, 1, -cut - 1), UDim2.new(1, -cut, 0, cut + 1))
	end
	local more = if line then "Line" else ""
	Shapes.image(h, "cutTop" .. more, color, { Size = UDim2.fromOffset(cut + 1, cut + 1), ZIndex = z })
	Shapes.image(h, "cutLow" .. more, color, { Position = UDim2.new(1, -cut - 1, 1, -cut - 1), Size = UDim2.fromOffset(cut + 1, cut + 1), ZIndex = z })
	return h
end

-- Another colour for any of these.
function Shapes.paint(shape: Instance, color: Color3)
	if shape:IsA("ImageLabel") then
		(shape :: any).ImageColor3 = color
		return
	end
	for _, piece in shape:GetChildren() do
		if piece.Name == "Fill" then
			if piece:IsA("ImageLabel") then
				(piece :: any).ImageColor3 = color
			elseif piece:IsA("Frame") then
				piece.BackgroundColor3 = color
			end
		end
	end
end

return Shapes

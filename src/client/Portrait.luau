--!strict
-- Draws the faces of Night Shift out of plain round and square pieces, so that no picture has to be uploaded. Everybody has
-- four faces: calm, happy, sad and wow.
local Style = require("./Style")

local Portrait = {}

local rgb = Color3.fromRGB
type Piece = { any } -- x, y (the middle), w, h, colour, roundness (0 to 1), turn; all in hundredths of the picture

local INK, WHITE, PINK, TONGUE = rgb(44, 38, 48), rgb(255, 255, 255), rgb(255, 150, 160), rgb(236, 96, 112)

-- eyes: how far apart and how high. brow: a colour if they have any.
local function face(add: (Piece) -> (), mood: string, y: number, apart: number, size: number, ink: Color3, isBlushing: boolean?)
	for _, side in { -1, 1 } do
		local x = 50 + side * apart
		if mood == "happy" then
			-- Shut, and curved upwards: two short strokes each.
			add({ x - size * 0.42, y, size * 0.95, size * 0.32, ink, 1, -38 })
			add({ x + size * 0.42, y, size * 0.95, size * 0.32, ink, 1, 38 })
		elseif mood == "wow" then
			add({ x, y, size * 1.7, size * 1.7, WHITE, 1 })
			add({ x, y, size * 1.05, size * 1.05, ink, 1 })
			add({ x + size * 0.25, y - size * 0.28, size * 0.36, size * 0.36, WHITE, 1 })
		elseif mood == "sad" then
			add({ x, y + 1, size * 1.05, size * 1.25, ink, 1 })
			add({ x + size * 0.2, y - size * 0.15, size * 0.42, size * 0.42, WHITE, 1 })
			add({ x, y - size * 1.05, size * 1.3, size * 0.3, ink, 1, side * 24 })
		else
			add({ x, y, size * 1.1, size * 1.4, ink, 1 })
			add({ x + size * 0.2, y - size * 0.35, size * 0.42, size * 0.42, WHITE, 1 })
		end
		if isBlushing ~= false then
			add({ x + side * size * 0.75, y + size * 1.5, size * 1.3, size * 0.7, PINK, 1 })
		end
	end
	local my = y + size * 1.75
	if mood == "happy" then
		add({ 50, my + 1, size * 1.7, size * 1.25, ink, 0.6 })
		add({ 50, my + size * 0.42, size * 1.1, size * 0.5, TONGUE, 1 })
	elseif mood == "wow" then
		add({ 50, my + 1, size * 0.9, size * 1.2, ink, 1 })
	elseif mood == "sad" then
		add({ 50 - size * 0.3, my + 1, size * 0.8, size * 0.28, ink, 1, -26 })
		add({ 50 + size * 0.3, my + 1, size * 0.8, size * 0.28, ink, 1, 26 })
	else
		add({ 50 - size * 0.32, my, size * 0.75, size * 0.28, ink, 1, 24 })
		add({ 50 + size * 0.32, my, size * 0.75, size * 0.28, ink, 1, -24 })
	end
end

local DRAW: { [string]: (add: (Piece) -> (), mood: string) -> () } = {
	-- A cat on a shelf, with a tie because he is the boss.
	boss = function(add, mood)
		local fur, light = rgb(232, 158, 84), rgb(252, 226, 184)
		add({ 50, 98, 62, 50, fur, 0.7 })
		for _, side in { -1, 1 } do
			add({ 50 + side * 24, 27, 24, 24, fur, 0.25, 45 })
			add({ 50 + side * 24, 29, 12, 12, PINK, 0.25, 45 })
		end
		add({ 50, 50, 72, 58, fur, 1 })
		add({ 50, 28, 6, 14, rgb(196, 118, 56), 1 })
		add({ 39, 29, 5, 11, rgb(196, 118, 56), 1, -12 })
		add({ 61, 29, 5, 11, rgb(196, 118, 56), 1, 12 })
		add({ 50, 62, 32, 22, light, 1 })
		face(add, mood, 49, 17, 9, INK, false)
		add({ 50, 57, 7, 5, PINK, 0.8 })
		for _, side in { -1, 1 } do
			add({ 50 + side * 34, 59, 20, 1.6, INK, 1, side * 8 })
			add({ 50 + side * 34, 65, 20, 1.6, INK, 1, side * -6 })
		end
		add({ 50, 84, 9, 8, rgb(190, 42, 30), 0.3, 45 })
		add({ 50, 95, 10, 20, rgb(190, 42, 30), 0.2 })
	end,
	wisp = function(add, mood)
		local body = rgb(236, 242, 255)
		add({ 50, 48, 62, 66, body, 1 })
		add({ 50, 70, 62, 38, body, 0.1 })
		for i = 0, 3 do
			add({ 26.5 + i * 15.7, 89, 15.7, 17, body, 1 })
		end
		add({ 34, 30, 14, 9, WHITE, 1, -34 })
		face(add, mood, 48, 13, 9, rgb(70, 78, 120))
		for _, side in { -1, 1 } do
			add({ 50 + side * 34, 66, 16, 11, body, 1, side * -24 })
		end
	end,
	-- Large, with small horns, and flour on his apron.
	dragon = function(add, mood)
		local skin, dark = rgb(126, 190, 140), rgb(70, 130, 96)
		add({ 50, 100, 86, 48, WHITE, 0.4 })
		for _, side in { -1, 1 } do
			add({ 50 + side * 33, 20, 11, 30, rgb(250, 232, 190), 0.8, side * 34 })
			-- Little frills where others have ears.
			for k = 0, 2 do
				add({ 50 + side * 37, 40 + k * 9, 20, 8, dark, 0.8, side * (k - 1) * 24 })
			end
		end
		add({ 50, 50, 70, 66, skin, 0.55 })
		add({ 50, 64, 46, 28, rgb(206, 232, 196), 0.8 })
		for _, side in { -1, 1 } do
			add({ 50 + side * 8, 56, 4, 5, dark, 1 })
			add({ 50 + side * 15, 32, 20, 5, dark, 0.8, side * -14 }) -- he cannot help how he looks
		end
		face(add, mood, 44, 16, 9, INK)
		add({ 50, 21, 34, 15, WHITE, 0.4 })
		for _, x in { 38, 50, 62 } do
			add({ x, 11, 20, 18, WHITE, 1 })
		end
	end,
	neko = function(add, mood)
		local hair, skin = rgb(255, 156, 200), rgb(255, 226, 210)
		for _, side in { -1, 1 } do
			add({ 50 + side * 34, 66, 20, 52, hair, 0.8, side * -6 })
			add({ 50 + side * 25, 19, 22, 22, hair, 0.2, 45 })
			add({ 50 + side * 25, 22, 11, 11, rgb(255, 214, 230), 0.2, 45 })
		end
		add({ 50, 100, 54, 34, rgb(52, 46, 60), 0.5 })
		add({ 50, 45, 74, 64, hair, 1 })
		add({ 50, 54, 54, 50, skin, 0.9 })
		for i, x in { 30, 43, 57, 70 } do
			add({ x, 32, 17, 20, hair, 0.5, (i - 2.5) * -9 })
		end
		if mood == "calm" then
			-- Asleep, as usual.
			for _, side in { -1, 1 } do
				add({ 50 + side * 13, 55, 12, 2.6, INK, 1 })
				add({ 50 + side * 19, 63, 9, 5, PINK, 1 })
			end
			add({ 50, 65, 6, 4, INK, 1 })
			add({ 64, 68, 13, 13, rgb(190, 226, 255), 1 })
		else
			face(add, mood, 54, 13, 8.5, rgb(120, 40, 90))
		end
	end,
	fizz = function(add, mood)
		local red = rgb(76, 178, 168)
		add({ 50, 52, 66, 88, rgb(48, 128, 122), 0.12 })
		add({ 50, 50, 60, 82, red, 0.12 })
		add({ 50, 36, 50, 42, rgb(30, 42, 52), 0.14 })
		add({ 36, 24, 14, 4, rgb(120, 150, 160), 1, -30 })
		face(add, mood, 33, 12, 7.5, rgb(150, 255, 220), true)
		for i, color in { rgb(240, 90, 80), rgb(250, 200, 80), rgb(110, 190, 250), rgb(180, 120, 230) } do
			add({ 21 + i * 11.6, 65, 8, 13, color, 0.3 })
			add({ 21 + i * 11.6, 60.5, 5, 3, WHITE, 0.4 })
		end
		add({ 50, 83, 40, 9, rgb(30, 42, 52), 0.3 })
		add({ 76, 50, 3, 10, WHITE, 0.4 })
	end,
	gran = function(add, mood)
		local skin, hair = rgb(250, 218, 196), rgb(226, 222, 236)
		add({ 50, 100, 66, 36, rgb(150, 112, 190), 0.5 })
		add({ 50, 52, 66, 60, hair, 1 })
		add({ 50, 56, 54, 50, skin, 0.9 })
		-- Her helmet, with a flower on it, and goggles pushed up.
		add({ 50, 29, 72, 40, rgb(236, 92, 110), 0.8 })
		add({ 50, 45, 74, 7, rgb(196, 60, 82), 0.5 })
		for _, side in { -1, 1 } do
			add({ 50 + side * 12, 34, 21, 15, rgb(70, 60, 80), 0.8 })
			add({ 50 + side * 12, 34, 15, 9.5, rgb(178, 226, 246), 0.8 })
			add({ 50 + side * 13, 59, 21, 21, rgb(120, 96, 70), 1 })
			add({ 50 + side * 13, 59, 17, 17, rgb(255, 240, 230), 1 })
		end
		add({ 50, 58, 7, 2.4, rgb(120, 96, 70), 1 })
		face(add, mood, 59, 13, 7.4, INK)
		for i = 0, 4 do
			local a = i / 5 * 2 * math.pi
			add({ 76 + math.sin(a) * 5, 25 - math.cos(a) * 5, 7, 7, WHITE, 1 })
		end
		add({ 76, 25, 6, 6, rgb(255, 204, 80), 1 })
	end,
	slash = function(add, mood)
		local skin, hair = rgb(248, 214, 190), rgb(40, 34, 44)
		add({ 50, 101, 72, 38, rgb(206, 34, 40), 0.4 })
		add({ 50, 92, 8, 26, WHITE, 0.2 })
		for i = 0, 6 do
			add({ 20 + i * 10, 27 - math.abs(i - 3) * -3, 17, 34, if i % 3 == 1 then rgb(220, 40, 44) else hair, 0.2, (i - 3) * 13 })
		end
		add({ 50, 42, 66, 46, hair, 0.8 })
		add({ 50, 55, 54, 50, skin, 0.9 })
		for i, x in { 31, 43, 56, 69 } do
			add({ x, 35, 15, 18, if i == 2 then rgb(220, 40, 44) else hair, 0.2, (i - 2.5) * -16 })
		end
		face(add, mood, 56, 13, 8.5, INK)
		add({ 67, 63, 13, 5, rgb(255, 236, 214), 0.6, -20 }) -- a plaster; he fell over his own shoes
		add({ 50, 83, 44, 5, hair, 0.8 })
	end,
}

-- A picture of somebody, square. Returns the frame, and a function that changes the face.
function Portrait.new(parent: Instance, who: string, size: number, props: { [string]: any }?): (any, (string) -> ())
	-- A group cuts off everything that sticks out, turned pieces too; an ordinary frame would let those through.
	local frame = Style.make("CanvasGroup", parent, { Size = UDim2.fromOffset(size, size), BackgroundColor3 = WHITE, ClipsDescendants = true })
	for name, value in props or {} do
		frame[name] = value
	end
	local shown = ""
	local z = frame.ZIndex
	local function show(mood: string)
		if mood == shown then
			return
		end
		shown = mood
		for _, child in frame:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local draw = DRAW[who]
		if not draw then
			return
		end
		draw(function(p: Piece)
			local piece = Style.make("Frame", frame, {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(p[1] / 100, p[2] / 100), Size = UDim2.fromScale(p[3] / 100, p[4] / 100), BackgroundColor3 = p[5], Rotation = p[7] or 0, ZIndex = z,
			})
			if (p[6] or 0) > 0 then
				Style.make("UICorner", piece, { CornerRadius = UDim.new((p[6] or 0) / 2, 0) })
			end
		end, mood)
	end
	show("calm")
	return frame, show
end

-- The same as a snapshot: a white edge, wider at the bottom, and a bit of tape if it hangs somewhere. Returns the snapshot
-- and what changes the face. size: of the picture itself.
function Portrait.photo(parent: Instance, who: string, size: number, color: { number }, props: { [string]: any }?, isTaped: boolean?): (any, (string) -> ())
	local edge = math.max(3, math.floor(size * 0.07 + 0.5))
	local photo = Style.make("Frame", parent, { Size = UDim2.fromOffset(size + edge * 2, size + edge * 3), BackgroundColor3 = rgb(250, 248, 240) })
	for name, value in props or {} do
		photo[name] = value
	end
	local z = photo.ZIndex
	Style.make("Frame", photo, { ZIndex = z - 1, Position = UDim2.fromOffset(2, 3), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.ink, BackgroundTransparency = 0.7 })
	Style.make("Frame", photo, { ZIndex = z, Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(250, 248, 240) })
	local _, look = Portrait.new(photo, who, size, { Position = UDim2.fromOffset(edge, edge), ZIndex = z, BackgroundColor3 = rgb(color[1], color[2], color[3]) })
	if isTaped then
		Style.strip(photo, Style.tape, #who, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 1), Size = UDim2.fromOffset(size * 0.5, math.max(9, size * 0.17)), Rotation = 4, ZIndex = z + 1 })
	end
	return photo, look
end

function Portrait.has(who: string): boolean
	return DRAW[who] ~= nil
end

return Portrait

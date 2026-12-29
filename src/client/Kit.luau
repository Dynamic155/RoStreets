--!strict
-- The building blocks of the menus: titles, buttons, tabs, lists that keep what is chosen in sight, and the bar with the
-- keys. How they look is in Style, what they are cut from in Shapes. Sizes are for a screen 720 high.
local Motion = require("./Motion")
local Shapes = require("./Shapes")
local Sounds = require("./Sounds")
local Style = require("./Style")

local Kit = {}
local CENTER, RIGHT = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
Kit.MARGIN = 44
Kit.LOW = 654 -- where the room for panels ends; below are the keys

type Props = { [string]: any }

function Kit.icon(parent: Instance, name: string, x: number, y: number, size: number, color: Color3, props: Props?): ImageLabel
	local all: Props = { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size) }
	for key, value in props or {} do
		all[key] = value
	end
	return Shapes.image(parent, name, color, all)
end

-- A dark panel with a thin edge. Returns the frame to put things on.
function Kit.panel(parent: Instance, x: number, y: number, w: number, h: number, props: Props?): any
	local holder = Style.make("Frame", parent, { BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h) })
	for key, value in props or {} do
		holder[key] = value
	end
	Shapes.panel(holder, Style.ink, 20, { Size = UDim2.fromScale(1, 1), ZIndex = holder.ZIndex })
	Shapes.panel(holder, Style.line, 20, { Size = UDim2.fromScale(1, 1), ZIndex = holder.ZIndex }, 1)
	return holder
end

-- The name of a screen, with the accent under it. more: what comes after the slash.
function Kit.title(parent: Instance, text: string, more: string?): any
	local size = 58
	local words = text:upper()
	local wide = Style.wide(words, size) + 8
	local made: any = {}
	made.label = Style.heavy(Style.words(parent, words, size, Style.bold, Style.chalk, Kit.MARGIN + 6, 34, wide + 40, { ZIndex = 3 }), 1.4)
	Style.make("Frame", parent, { Position = UDim2.fromOffset(Kit.MARGIN - 4, 98), Size = UDim2.fromOffset(wide + 14, 4), BackgroundColor3 = Style.accent, ZIndex = 3 })
	Kit.icon(parent, "slash", Kit.MARGIN + wide + 8, 58, 1, Style.accent, { Size = UDim2.fromOffset(18, 44), ZIndex = 3 })
	made.at = Kit.MARGIN + wide + 38
	made.more = Style.words(parent, if more then more:upper() else "", 25, Style.bold, Style.chalk, made.at, 66, 420, { ZIndex = 3 })
	return made
end

-- A key on a small cap. Returns how wide it is.
function Kit.cap(parent: Instance, text: string, x: number, y: number, color: Color3?, size: number?, props: Props?): number
	local tall = size or 26
	local wide = math.max(tall, Style.wide(text, tall * 0.68) + tall * 0.6)
	local cap = Style.make("Frame", parent, { BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(wide, tall), ZIndex = 4 })
	for key, value in props or {} do
		cap[key] = value
	end
	Style.make("UICorner", cap, { CornerRadius = UDim.new(0, 5) })
	Style.make("UIStroke", cap, { Color = color or Style.chalk, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	if text == "Enter" then
		Kit.icon(cap, "enter", 0, 0, 1, color or Style.chalk, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(tall * 0.62, tall * 0.62), ZIndex = cap.ZIndex })
	elseif text == "<" or text == ">" or text == "^" or text == "v" then
		Kit.icon(cap, if text == "<" then "left" else "right", 0, 0, 1, color or Style.chalk, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(tall * 0.5, tall * 0.5), Rotation = if text == "^" then -90 elseif text == "v" then 90 else 0, ZIndex = cap.ZIndex })
	else
		Style.words(cap, text, tall * 0.68, Style.bold, color or Style.chalk, 0, 0, 0, { Size = UDim2.fromScale(1, 1), TextXAlignment = CENTER, ZIndex = cap.ZIndex })
	end
	return wide
end

-- The bar along the bottom that says which key does what. keys: { "Q", "E" } and what they do.
function Kit.keys(menu: any, on: any, list: { { any } })
	if menu.isTouch then
		return
	end
	local bar = Style.corner(menu.gui, 0, 1, 1180, 46)
	bar.Parent = on.root
	Style.make("Frame", bar, { Position = UDim2.fromOffset(-400, 0), Size = UDim2.new(1, 380, 1, 0), BackgroundColor3 = Style.ink, ZIndex = 2 })
	Shapes.image(bar, "slantRight", Style.ink, { Position = UDim2.fromOffset(1160, 0), Size = UDim2.fromOffset(14, 46), ZIndex = 2 })
	Style.make("Frame", bar, { Position = UDim2.fromOffset(-400, 0), Size = UDim2.new(1, 392, 0, 1), BackgroundColor3 = Style.line, ZIndex = 2 })
	local x = Kit.MARGIN
	for i, entry in list do
		if i > 1 then
			Style.make("Frame", bar, { Position = UDim2.fromOffset(x + 4, 13), Size = UDim2.fromOffset(1, 20), BackgroundColor3 = Style.line, ZIndex = 3 })
			x += 26
		end
		for _, key in entry[1] do
			x += Kit.cap(bar, key, x, 10) + 5
		end
		local text = string.upper(entry[2])
		Style.words(bar, text, 18, Style.bold, Style.chalk, x + 6, 12, 400, { ZIndex = 3 })
		x += Style.wide(text, 18) + 28
	end
	on.bar = bar
	return bar
end

-- A slanted button. kind: "main" for the one thing to do here, "danger" for what cannot be undone, "quiet" for the rest.
-- Returns it with set(text, isLive) and paint.
function Kit.button(parent: Instance, text: string, x: number, y: number, w: number, h: number, kind: string, run: () -> (), props: Props?): any
	local press = Style.make("TextButton", parent, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), ZIndex = 4 })
	for key, value in props or {} do
		press[key] = value
	end
	local z = press.ZIndex
	local isMain = kind == "main"
	local fill = Shapes.slant(press, if isMain then Style.accent else Style.ink, h, { Size = UDim2.fromScale(1, 1), ZIndex = z })
	local rest = if kind == "danger" then Style.red else Style.line
	local edge = if isMain then nil else Shapes.slant(press, rest, h, { Size = UDim2.fromScale(1, 1), ZIndex = z }, 2)
	local size = math.min(math.floor(h * 0.62), 34)
	local label = Style.words(press, text:upper(), size, Style.bold, if isMain then Style.ink elseif kind == "danger" then Style.red:Lerp(Style.chalk, 0.35) else Style.chalk, 0, 0, 0, { Size = UDim2.fromScale(1, 1), TextXAlignment = CENTER, ZIndex = z + 1 })
	local made: any = { press = press, label = label, isLive = true }
	local isOver = false
	local function draw()
		if isMain then
			Style.paint(fill, if not made.isLive then Style.metal elseif isOver then Style.chalk else Style.accent)
			label.TextColor3 = if made.isLive then Style.ink else Style.grey
		else
			Style.paint(edge, if not isOver then rest elseif kind == "danger" then Style.chalk else Style.accent)
		end
	end
	if isMain then
		Style.heavy(label, 0.8)
	end
	press.MouseEnter:Connect(function()
		isOver = true
		draw()
	end)
	press.MouseLeave:Connect(function()
		isOver = false
		draw()
	end)
	press.Activated:Connect(function()
		Motion.click(press)
		run()
	end)
	-- isLive: whether pressing it does anything.
	function made.set(words: string, isLive: boolean?)
		label.Text = words:upper()
		made.isLive = isLive ~= false
		local stroke = label:FindFirstChildOfClass("UIStroke")
		draw()
		if stroke then
			stroke.Color = label.TextColor3
		end
	end
	return made
end

-- Tabs side by side; the chosen one is filled. keys: caps to show on them. Returns choose(i) and at.
function Kit.tabs(parent: Instance, names: { string }, x: number, y: number, w: number, h: number, onPick: (number) -> (), keys: { string }?): any
	local made: any = { at = 0, tabs = {} }
	local each = (w - 6 * (#names - 1)) / math.max(#names, 1)
	local function place(i: number): UDim2
		return UDim2.fromOffset(math.floor(x + (i - 1) * (each + 6)), y)
	end
	-- One plate for all of them, that slides to whichever is chosen: it shows where one came from.
	local plate = Shapes.slant(parent, Style.accent, h, { Position = place(1), Size = UDim2.fromOffset(math.floor(each), h), ZIndex = 5, Visible = false })
	for i, name in names do
		local press = Style.make("TextButton", parent, { Position = place(i), Size = UDim2.fromOffset(math.floor(each), h), ZIndex = 6 })
		Shapes.slant(parent, Style.ink, h, { Position = place(i), Size = UDim2.fromOffset(math.floor(each), h), ZIndex = 4 })
		local edge = Shapes.slant(press, Style.line, h, { Size = UDim2.fromScale(1, 1), ZIndex = 6 }, 1.5)
		local size = math.min(math.floor(h * 0.62), math.floor((each - (if keys then 66 else 26)) / math.max(Style.wide(name:upper(), 1), 0.1)), 26)
		local label = Style.words(press, name:upper(), size, Style.bold, Style.chalk, 0, 0, 0, { Size = UDim2.fromScale(1, 1), TextXAlignment = CENTER, ZIndex = 7 })
		if keys then
			Kit.cap(press, keys[i], 0, 0, Style.grey, 18, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -20, 0.5, 0), ZIndex = 7 })
			label.Position = UDim2.fromOffset(-10, 0)
		end
		press.MouseEnter:Connect(function()
			if i ~= made.at then
				Style.paint(edge, Style.accent)
			end
		end)
		press.MouseLeave:Connect(function()
			Style.paint(edge, if i == made.at then Style.accent else Style.line)
		end)
		press.Activated:Connect(function()
			Sounds.play("click", nil, 0.8)
			onPick(i)
		end)
		made.tabs[i] = { press = press, edge = edge, label = label }
	end
	function made.choose(i: number)
		if plate.Visible and made.at ~= i and not Motion.isCalm then
			Style.move(plate, 0.2, { Position = place(i) })
		else
			plate.Position = place(i)
		end
		plate.Visible = true
		made.at = i
		for k, tab in made.tabs do
			Style.paint(tab.edge, if k == i then Style.accent else Style.line)
			tab.label.TextColor3 = if k == i then Style.ink else Style.chalk
			local cap = tab.press:FindFirstChildOfClass("Frame")
			for _, thing in tab.press:GetDescendants() do
				if thing:IsA("TextLabel") and thing ~= tab.label then
					(thing :: any).TextColor3 = if k == i then Style.ink else Style.grey
				elseif thing:IsA("UIStroke") and cap then
					(thing :: any).Color = if k == i then Style.ink else Style.grey
				end
			end
		end
	end
	return made
end

-- A list of rows on a panel that rolls when there are more than fit. What is chosen has the accent around it, and is
-- always rolled into sight. fill(row, i): puts things on a row, which is a button of w by step - 6.
-- Returns choose(i, isAtOnce), which says whether that was a change, at, rows and roll.
function Kit.list(parent: Instance, count: number, x: number, y: number, w: number, h: number, step: number, fill: (any, number) -> (), onPick: (number) -> (), props: Props?): any
	local isLong = count * step > h + 6
	local inner = if isLong then w - 16 else w
	local roll = Style.make("ScrollingFrame", parent, {
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), CanvasSize = UDim2.fromOffset(0, count * step - 6 + 4), BackgroundTransparency = 1, ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = if isLong then 7 else 0, ScrollBarImageColor3 = Style.accent, ElasticBehavior = Enum.ElasticBehavior.Never, ZIndex = 3,
	})
	for key, value in props or {} do
		roll[key] = value
	end
	local made: any = { at = 0, rows = {}, roll = roll, wide = inner }
	for i = 1, count do
		local row = Style.make("TextButton", roll, { Position = UDim2.fromOffset(1, (i - 1) * step + 1), Size = UDim2.fromOffset(inner - 2, step - 6), ZIndex = 3 })
		local back = Shapes.panel(row, Style.panel, 9, { Size = UDim2.fromScale(1, 1), ZIndex = 3 })
		local edge = Shapes.panel(row, Style.metal, 9, { Size = UDim2.fromScale(1, 1), ZIndex = 3 }, 1)
		local bold = Shapes.panel(row, Style.accent, 9, { Size = UDim2.fromScale(1, 1), ZIndex = 6, Visible = false }, 2.5)
		made.rows[i] = { press = row, back = back, edge = edge, bold = bold }
		row.MouseEnter:Connect(function()
			if made.at ~= i then
				Sounds.play("hover", nil, 0.5)
				Style.paint(edge, Style.chalk)
			end
		end)
		row.MouseLeave:Connect(function()
			Style.paint(edge, Style.metal)
		end)
		row.Activated:Connect(function()
			Sounds.play("click", nil, 0.8)
			onPick(i)
		end)
		fill(row, i)
	end
	-- Rolls a row into sight, with the next one beside it.
	function made.show(i: number, isAtOnce: boolean?)
		local now = roll.CanvasPosition.Y
		local top, low = (i - 1) * step, i * step
		local spare = if h > step * 3 then step else 0
		local new = math.clamp(now, low + spare - h, math.max(top - spare, 0))
		new = math.clamp(new, 0, math.max(count * step - 2 - h, 0))
		if math.abs(new - now) > 0.5 then
			if isAtOnce then
				roll.CanvasPosition = Vector2.new(0, new)
			else
				Style.move(roll, 0.18, { CanvasPosition = Vector2.new(0, new) })
			end
		end
	end
	function made.choose(i: number, isAtOnce: boolean?): boolean
		if i == made.at then
			made.show(i, isAtOnce)
			return false
		end
		local old = made.rows[made.at]
		if old then
			old.bold.Visible = false
			Style.paint(old.back, Style.panel)
		end
		made.at = i
		local new = made.rows[i]
		if new then
			new.bold.Visible = true
			Style.paint(new.edge, Style.metal)
			Style.paint(new.back, Style.panel:Lerp(Style.accent, 0.14))
		end
		if not isAtOnce then
			Sounds.play("hover", nil, 0.7)
		end
		made.show(i, isAtOnce)
		return true
	end
	return made
end

-- Sections under each other, each with its icon; the chosen one is filled. entries: { name, icon }. Rolls when there are
-- more than fit. Returns the same as a list does.
function Kit.rail(parent: Instance, entries: { any }, x: number, y: number, w: number, h: number, step: number, onPick: (number) -> ()): any
	local isLong = #entries * step > h + 4
	local roll = Style.make("ScrollingFrame", parent, {
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), CanvasSize = UDim2.fromOffset(0, #entries * step), BackgroundTransparency = 1, ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = if isLong then 6 else 0, ScrollBarImageColor3 = Style.accent, ElasticBehavior = Enum.ElasticBehavior.Never, ZIndex = 3,
	})
	local made: any = { at = 0, rows = {}, roll = roll }
	local inner = if isLong then w - 10 else w
	local plate = Shapes.panel(roll, Style.accent, 7, { Size = UDim2.fromOffset(inner, step - 2), ZIndex = 3, Visible = false })
	local size = math.min(math.floor(step * 0.66), 25)
	for i, entry in entries do
		local row = Style.make("TextButton", roll, { Position = UDim2.fromOffset(0, (i - 1) * step), Size = UDim2.fromOffset(inner, step - 2), ZIndex = 4 })
		local icon = if entry.icon then Kit.icon(row, entry.icon, 12, 0, 1, Style.accent, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(size, size), ZIndex = 5 }) else nil
		local label = Style.words(row, entry.name:upper(), size, Style.bold, Style.chalk, if icon then 22 + size else 16, 0, 0, { Size = UDim2.new(1, -24, 1, 0), ZIndex = 5 })
		made.rows[i] = { press = row, icon = icon, label = label }
		row.MouseEnter:Connect(function()
			if made.at ~= i then
				label.TextColor3 = Style.accent
			end
		end)
		row.MouseLeave:Connect(function()
			label.TextColor3 = if made.at == i then Style.ink else Style.chalk
		end)
		row.Activated:Connect(function()
			Sounds.play("click", nil, 0.8)
			onPick(i)
		end)
	end
	function made.choose(i: number, isAtOnce: boolean?): boolean
		local isNew = i ~= made.at
		made.at = i
		local goal = UDim2.fromOffset(0, (i - 1) * step)
		if plate.Visible and isNew and not Motion.isCalm then
			Style.move(plate, 0.16, { Position = goal })
		else
			plate.Position = goal
		end
		plate.Visible = true
		for k, row in made.rows do
			local isHere = k == i
			row.label.TextColor3 = if isHere then Style.ink else Style.chalk
			if row.icon then
				Style.paint(row.icon, if isHere then Style.ink else Style.accent)
			end
		end
		local new = math.clamp(roll.CanvasPosition.Y, math.max(i * step - h, 0), (i - 1) * step)
		roll.CanvasPosition = Vector2.new(0, new)
		if isNew and not isAtOnce then
			Sounds.play("hover", nil, 0.7)
		end
		return isNew
	end
	return made
end

-- Which way a key goes: -1 up, 1 down, 0 for any other.
local Key = Enum.KeyCode
function Kit.way(key: Enum.KeyCode): number
	return if key == Key.Down or key == Key.S or key == Key.DPadDown then 1 elseif key == Key.Up or key == Key.W or key == Key.DPadUp then -1 else 0
end

-- The same from left to right.
function Kit.side(key: Enum.KeyCode): number
	return if key == Key.Right or key == Key.D or key == Key.DPadRight then 1 elseif key == Key.Left or key == Key.A or key == Key.DPadLeft then -1 else 0
end

-- And from tab to tab.
function Kit.turn(key: Enum.KeyCode): number
	return if key == Key.E or key == Key.ButtonR1 then 1 elseif key == Key.Q or key == Key.ButtonL1 then -1 else 0
end

function Kit.isTake(key: Enum.KeyCode): boolean
	return key == Key.Return or key == Key.Space or key == Key.ButtonA
end

-- A small slanted label, such as "Owned". Returns set(text, isBright).
function Kit.badge(parent: Instance, props: Props): any
	local holder = Style.make("Frame", parent, { BackgroundTransparency = 1, Size = UDim2.fromOffset(84, 22), ZIndex = 4 })
	for key, value in props do
		holder[key] = value
	end
	local tall = holder.Size.Y.Offset
	local fill = Shapes.slant(holder, Style.accent, tall, { Size = UDim2.fromScale(1, 1), ZIndex = holder.ZIndex })
	local label = Style.words(holder, "", math.floor(tall * 0.76), Style.bold, Style.ink, 0, 0, 0, { Size = UDim2.fromScale(1, 1), TextXAlignment = CENTER, ZIndex = holder.ZIndex + 1 })
	local made: any = { holder = holder, label = label }
	function made.set(text: string, isBright: boolean?)
		holder.Visible = text ~= ""
		label.Text = text:upper()
		local wide = Style.wide(label.Text, label.TextSize) + tall * 1.1
		holder.Size = UDim2.fromOffset(wide, tall)
		Style.paint(fill, if isBright == false then Style.metal else Style.accent)
		label.TextColor3 = if isBright == false then Style.chalk else Style.ink
	end
	return made
end

-- A heading inside a panel: a slash and words.
function Kit.heading(parent: Instance, text: string, x: number, y: number, size: number, props: Props?): any
	Kit.icon(parent, "slash", x, y + size * 0.16, 1, Style.accent, { Size = UDim2.fromOffset(size * 0.36, size * 0.86), ZIndex = 4 })
	return Style.heavy(Style.words(parent, text:upper(), size, Style.bold, Style.chalk, x + size * 0.62, y, 520, props or { ZIndex = 4 }), 0.7)
end

function Kit.rule(parent: Instance, x: number, y: number, w: number)
	return Style.make("Frame", parent, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 1), BackgroundColor3 = Style.line, ZIndex = 4 })
end

-- A bar that fills up. Returns set(share).
function Kit.bar(parent: Instance, x: number, y: number, w: number, h: number): any
	local back = Style.make("Frame", parent, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = Style.metal, ZIndex = 4 })
	local fill = Style.make("Frame", back, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Style.accent, ZIndex = 5 })
	return { back = back, set = function(share: number)
		Style.move(fill, 0.45, { Size = UDim2.fromScale(math.clamp(share, 0, 1), 1) })
	end, fill = fill }
end

Kit.CENTER, Kit.RIGHT = CENTER, RIGHT

return Kit

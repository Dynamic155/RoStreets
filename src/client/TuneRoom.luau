--!strict
-- The mechanic's bench: brakes, height, springs and gearing of the car that is being driven, with a slider for each. The
-- car beside it stands up or down as they are moved. What each does is in Shared/Garage/Setup.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cars = require(Shared.Garage.Cars)
local Setup = require(Shared.Garage.Setup)
local Kit = require("./Kit")
local Shapes = require("./Shapes")
local Sounds = require("./Sounds")
local Style = require("./Style")

local TuneRoom = {}

local Key = Enum.KeyCode
local W, STEP, TRACK = 470, 66, 344 -- px: the panel, from one dial to the next, and how long a slider is
local LISTED = 6 -- changes that fit on the sheet
-- What the car has to be seen again for.
local SEEN = { front = true, rear = true, camber = true }

-- tools: screen and corner of the menu.
function TuneRoom.build(menu: any, tools: any)
	local on = tools.screen(menu, "Tuning", { group = "Garage", keys = { { { "Q", "E" }, "Section" }, { { "^", "v" }, "Choose" }, { { "<", ">" }, "Adjust" }, { { "R" }, "Reset to stock" } }, shade = 0.7 })
	local side = tools.corner(menu, on, 0, 0, 760, 720)
	local groups: { any } = Setup.groups
	local count = #Setup.list
	Kit.panel(side, Kit.MARGIN, 122, 208, 4 * 46 + 14)
	local panel = Kit.panel(side, 264, 122, W, 508)
	local about = Style.words(panel, "", 21, Style.text, Style.grey, 24, 448, W - 48, { Size = UDim2.fromOffset(W - 48, 52), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 4 })
	Kit.rule(panel, 22, 442, W - 44)
	local rows: { any } = {}
	on.at, on.rows = 0, rows
	local stock: any = nil -- the car as it came

	-- What was changed, all together.
	local place = tools.corner(menu, on, 1, 1, 390, 384)
	local sheet = Kit.panel(place, 0, 0, 354, 320)
	Kit.heading(sheet, "Your setup", 22, 14, 28)
	Kit.rule(sheet, 22, 54, 310)
	local changes: { any } = {}
	for i = 1, LISTED do
		changes[i] = {
			name = Style.words(sheet, "", 20, Style.bold, Style.chalk, 24, 60 + (i - 1) * 30, 200, { ZIndex = 4 }),
			value = Style.words(sheet, "", 20, Style.bold, Style.accent, 24, 60 + (i - 1) * 30, 306, { TextXAlignment = Kit.RIGHT, ZIndex = 4 }),
		}
	end
	local reset: () -> ()
	Kit.button(sheet, "Reset to stock", 22, 260, 310, 44, "quiet", function()
		reset()
	end)

	local function draw(i: number)
		local dial, row = Setup.list[i], rows[i]
		local value = Setup.value(menu.stock.garage.setup, dial)
		local share = (value - dial.low) / (dial.high - dial.low)
		row.value.Text = Setup.shown(dial, value, stock)
		row.value.TextColor3 = if value == dial.stock then Style.chalk else Style.accent
		row.knob.Position = UDim2.fromScale(share, 0.5)
		row.fill.Size = UDim2.fromScale(share, 1)
	end
	local function drawChanges()
		local found: { { string } } = {}
		for _, dial in Setup.list do
			local value = Setup.value(menu.stock.garage.setup, dial)
			if value ~= dial.stock then
				table.insert(found, { dial.name, Setup.shown(dial, value, stock) })
			end
		end
		for i, line in changes do
			local one: { string }? = found[i]
			if i == LISTED and #found > LISTED then
				one = { `and {#found - LISTED + 1} more`, "" }
			end
			line.name.Text, line.value.Text = if one then one[1] else "", if one then one[2] else ""
		end
		if #found == 0 then
			changes[1].name.Text = "As she came from the factory"
			changes[1].name.Size = UDim2.fromOffset(306, 25)
		end
	end
	local function groupOf(i: number): number
		for k, group in groups do
			if i <= group.to then
				return k
			end
		end
		return #groups
	end
	local function show(i: number)
		local group = groupOf(i)
		on.at = i
		on.rail.choose(group, true)
		for k, row in rows do
			row.line.Visible = groupOf(k) == group
			Shapes.paint(row.back, if k == i then Style.panel:Lerp(Style.accent, 0.14) else Style.panel)
			Shapes.paint(row.edge, if k == i then Style.accent else Style.metal)
		end
		about.Text = Setup.list[i].about
	end
	local function put(setup: any, id: string?)
		menu.stock:tune(setup)
		if not id or SEEN[id] then
			menu.visuals:stand(menu.stock.garage.setup)
		end
		drawChanges()
	end
	-- way: how many notches.
	local function turn(i: number, way: number)
		local dial, setup = Setup.list[i], menu.stock.garage.setup
		local before = Setup.value(setup, dial)
		local new = Setup.turn(setup, dial, way)
		if Setup.value(new, dial) == before then
			Sounds.play("no", nil, 0.5)
			return
		end
		Sounds.play("click", nil, 0.8, 0.9 + 0.2 * (before - dial.low) / (dial.high - dial.low))
		put(new, dial.id)
		draw(i)
	end
	on.turn, on.show = turn, show
	on.rail = Kit.rail(side, groups, Kit.MARGIN + 7, 130, 194, 4 * 46, 46, function(k)
		show(groups[k].from)
	end)

	local held: number? = nil
	local function drag(x: number)
		if held then
			local dial, track = Setup.list[held], rows[held].track
			local value = dial.low + math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1) * (dial.high - dial.low)
			local way = math.round((value - Setup.value(menu.stock.garage.setup, dial)) / dial.step)
			if way ~= 0 then
				turn(held, way)
			end
		end
	end
	local function isPress(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	for i, dial in Setup.list do
		local at = i - groups[groupOf(i)].from
		local line = Style.make("TextButton", panel, { Position = UDim2.fromOffset(16, 20 + at * (STEP + 4)), Size = UDim2.fromOffset(W - 32, STEP), Visible = false, ZIndex = 3 })
		local back = Shapes.panel(line, Style.panel, 9, { Size = UDim2.fromScale(1, 1), ZIndex = 3 })
		local edge = Shapes.panel(line, Style.metal, 9, { Size = UDim2.fromScale(1, 1), ZIndex = 3 }, 1.5)
		Style.words(line, dial.name:upper(), 21, Style.bold, Style.chalk, 16, 5, 260, { ZIndex = 4 })
		local value = Style.words(line, "", 21, Style.bold, Style.chalk, 170, 5, W - 32 - 186, { TextXAlignment = Kit.RIGHT, ZIndex = 4 })
		local track = Style.make("Frame", line, { Position = UDim2.fromOffset((W - 32 - TRACK) / 2, 45), Size = UDim2.fromOffset(TRACK, 5), BackgroundColor3 = Style.metal, ZIndex = 4 })
		local fill = Style.make("Frame", track, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Style.accent, ZIndex = 5 })
		-- Where it stood when the car came.
		Style.make("Frame", track, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((dial.stock - dial.low) / (dial.high - dial.low), 0.5), Size = UDim2.fromOffset(2, 15), BackgroundColor3 = Style.grey, ZIndex = 5 })
		local knob = Style.make("Frame", track, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(18, 22), ZIndex = 6 })
		Shapes.slant(knob, Style.chalk, 22, { Size = UDim2.fromScale(1, 1), ZIndex = 6 })
		-- The place to take hold of it is higher than it looks, for fingers.
		local grip = Style.make("TextButton", line, { Position = UDim2.fromOffset((W - 32 - TRACK) / 2 - 10, 28), Size = UDim2.fromOffset(TRACK + 20, STEP - 28), ZIndex = 7 })
		grip.InputBegan:Connect(function(input: InputObject)
			if isPress(input) then
				show(i)
				held = i
				drag(input.Position.X)
			end
		end)
		rows[i] = { line = line, back = back, edge = edge, value = value, knob = knob, fill = fill, track = track }
		for _, way in { -1, 1 } do
			local button = Style.make("TextButton", line, { Position = if way < 0 then UDim2.fromOffset(4, 28) else UDim2.new(1, -40, 0, 28), Size = UDim2.fromOffset(36, 36), ZIndex = 8 })
			Kit.icon(button, if way < 0 then "left" else "right", 9, 10, 18, Style.chalk, { ZIndex = 8 })
			button.Activated:Connect(function()
				show(i)
				turn(i, way)
			end)
		end
		line.Activated:Connect(function()
			show(i)
		end)
	end
	UserInputService.InputChanged:Connect(function(input)
		if held and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			drag(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if isPress(input) then
			held = nil
		end
	end)

	local function drawAll()
		stock = Cars.find(menu.stock.garage.car).settings(menu.stock.garage.parts)
		for i in rows do
			draw(i)
		end
		drawChanges()
	end
	function reset()
		Sounds.play("fit")
		put({}, nil)
		drawAll()
	end

	function on.open()
		drawAll()
		show(math.max(on.at, 1))
	end
	function on.close()
		held = nil
	end
	function on.key(key: Enum.KeyCode)
		local way, aside = Kit.way(key), Kit.side(key)
		if way ~= 0 then
			show((on.at - 1 + way) % count + 1)
		elseif aside ~= 0 then
			turn(on.at, aside)
		elseif Kit.turn(key) ~= 0 then
			show(groups[(groupOf(on.at) - 1 + Kit.turn(key)) % #groups + 1].from)
		elseif key == Key.R or key == Key.ButtonX then
			reset()
		end
	end
end

return TuneRoom

--!strict
-- The mechanic's clipboard: brakes, height, springs and gearing of the car that is being driven, with a dial for each. The
-- car beside it stands up or down as they are turned. What each does is in Shared/Garage/Setup.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cars = require(Shared.Garage.Cars)
local Setup = require(Shared.Garage.Setup)
local Sounds = require("./Sounds")
local Style = require("./Style")

local TuneRoom = {}

local Key = Enum.KeyCode
local W, STEP = 620, 36
local TRACK, AT = 150, 396 -- px: how long a dial is, and where it begins
local RIGHT, CENTER = Enum.TextXAlignment.Right, Enum.TextXAlignment.Center
-- What the car has to be seen again for.
local SEEN = { front = true, rear = true, camber = true }

-- tools: screen, corner, column and hint of the menu.
function TuneRoom.build(menu: any, tools: any)
	local on = tools.screen(menu, "Tuning")
	local side = tools.corner(menu, on, 0, 0.5, 760, 710)
	local count = #Setup.list
	local board = Style.make("Frame", side, { Position = UDim2.fromOffset(40, 18), Size = UDim2.fromOffset(W + 44, 676), BackgroundColor3 = Color3.fromRGB(118, 82, 50), Rotation = -0.8 })
	Style.make("Frame", board, { Position = UDim2.fromOffset(14, 16), Size = UDim2.fromOffset(W + 16, 646), BackgroundColor3 = Style.paper })
	Style.make("Frame", board, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -10), Size = UDim2.fromOffset(150, 34), BackgroundColor3 = Color3.fromRGB(132, 134, 136), ZIndex = 4 })
	local sheet = Style.make("Frame", board, { BackgroundTransparency = 1, Position = UDim2.fromOffset(34, 28), Size = UDim2.fromOffset(W - 24, 630) })
	local title = Style.words(sheet, "Setup", 32, Style.black, Style.ink, 0, 0, 300)
	local name = Style.words(sheet, "", 22, Style.marker, Style.red, 200, 8, W - 224, { TextXAlignment = RIGHT })
	on.title, on.name = title, name
	local TOP = 48
	local pen = Style.strip(sheet, Color3.fromRGB(250, 220, 84), 6, { Position = UDim2.fromOffset(-10, TOP), Size = UDim2.fromOffset(W - 4, STEP - 6) })
	local about = Style.words(sheet, "", 18, Style.marker, Style.blue, 0, TOP + count * STEP + 4, W - 24)
	local rows: { any } = {}
	on.at, on.rows = 1, rows
	local stock: any = nil -- the car as it came

	local function draw(i: number)
		local dial, row = Setup.list[i], rows[i]
		local value = Setup.value(menu.stock.garage.setup, dial)
		row.value.Text = Setup.shown(dial, value, stock)
		row.value.TextColor3 = if value == dial.stock then Style.ink else Style.red
		row.knob.Position = UDim2.new((value - dial.low) / (dial.high - dial.low), 0, 0.5, 0)
	end
	local function show(i: number)
		on.at = i
		Style.move(pen, 0.14, { Position = UDim2.fromOffset(-10, TOP + (i - 1) * STEP) })
		about.Text = Setup.list[i].about
	end
	local function put(setup: any, id: string?)
		menu.stock:tune(setup)
		if not id or SEEN[id] then
			menu.visuals:stand(menu.stock.garage.setup)
		end
	end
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
	local function drawAll()
		stock = Cars.find(menu.stock.garage.car).settings(menu.stock.garage.parts)
		name.Text = Cars.find(menu.stock.garage.car).name
		for i in rows do
			draw(i)
		end
	end
	on.turn, on.show = turn, show

	for i, dial in Setup.list do
		local y = TOP + (i - 1) * STEP
		local line = Style.make("TextButton", sheet, { Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(AT - 30, STEP - 4), ZIndex = 2 })
		Style.words(line, dial.name, 20, Style.bold, Style.ink, 0, 2, 220, { ZIndex = 2 })
		local value = Style.words(line, "", 20, Style.marker, Style.ink, 200, 3, AT - 238, { TextXAlignment = RIGHT, ZIndex = 2 })
		Style.make("Frame", sheet, { Position = UDim2.fromOffset(0, y + STEP - 4), Size = UDim2.fromOffset(W - 24, 1), BackgroundColor3 = Style.shade })
		local track = Style.make("Frame", sheet, { Position = UDim2.fromOffset(AT, y + 14), Size = UDim2.fromOffset(TRACK, 3), BackgroundColor3 = Style.ink, ZIndex = 2 })
		-- Where it stood when the car came.
		Style.make("Frame", track, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((dial.stock - dial.low) / (dial.high - dial.low), 0.5), Size = UDim2.fromOffset(2, 13), BackgroundColor3 = Style.ink, ZIndex = 2 })
		local knob = Style.make("Frame", track, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(9, 20), BackgroundColor3 = Style.red, ZIndex = 3 })
		rows[i] = { value = value, knob = knob }
		for _, way in { -1, 1 } do
			local button = Style.make("TextButton", sheet, {
				Text = if way < 0 then "-" else "+", TextSize = 26, FontFace = Style.black, TextColor3 = Style.ink, TextXAlignment = CENTER, ZIndex = 3,
				Position = UDim2.fromOffset(if way < 0 then AT - 38 else AT + TRACK + 8, y - 1), Size = UDim2.fromOffset(32, STEP - 2),
			})
			button.Activated:Connect(function()
				show(i)
				turn(i, way)
			end)
		end
		line.MouseEnter:Connect(function()
			show(i)
		end)
		line.Activated:Connect(function()
			show(i)
		end)
	end

	local low = TOP + count * STEP + 30
	local function reset()
		Sounds.play("fit")
		put({}, nil)
		drawAll()
	end
	local function done()
		menu:go("Main", true)
	end
	local back = Style.make("TextButton", sheet, { Text = "Done", TextSize = 21, FontFace = Style.black, TextColor3 = Style.paper, BackgroundTransparency = 0, BackgroundColor3 = Style.ink, Position = UDim2.fromOffset(W - 144, low - 24), Size = UDim2.fromOffset(120, 38) })
	back.Activated:Connect(done)
	local undo = Style.make("TextButton", sheet, { Text = "Back to stock", TextSize = 19, FontFace = Style.bold, TextColor3 = Style.ink, BackgroundTransparency = 0, BackgroundColor3 = Style.shade, Position = UDim2.fromOffset(W - 294, low - 24), Size = UDim2.fromOffset(140, 38) })
	undo.Activated:Connect(reset)
	about.Size = UDim2.fromOffset(W - 310, 44)
	about.TextWrapped, about.TextYAlignment, about.TextSize = true, Enum.TextYAlignment.Top, 17

	function on.open()
		drawAll()
		show(on.at)
	end
	function on.key(key: Enum.KeyCode)
		if key == Key.Down or key == Key.S or key == Key.DPadDown then
			show(on.at % count + 1)
		elseif key == Key.Up or key == Key.W or key == Key.DPadUp then
			show((on.at - 2) % count + 1)
		elseif key == Key.Right or key == Key.D or key == Key.DPadRight then
			turn(on.at, 1)
		elseif key == Key.Left or key == Key.A or key == Key.DPadLeft then
			turn(on.at, -1)
		elseif key == Key.R or key == Key.ButtonX then
			reset()
		elseif key == Key.Escape or key == Key.Backspace or key == Key.ButtonB or key == Key.Return then
			done()
		end
	end
end

return TuneRoom

--!strict
-- Where cars are looked at, bought and chosen. The one being looked at stands on the stage, as its owner left it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cars = require(Shared.Garage.Cars)
local Tune = require(Shared.Vehicle.Tune)
local Burst = require("./Burst")
local Sounds = require("./Sounds")
local Style = require("./Style")

local CarsRoom = {}

local Key = Enum.KeyCode
local W = 440
local STEP, SHOWN = 50, 10 -- of the list: how high a line is, and how many are in sight

-- tools: screen, corner, column and hint of the menu.
function CarsRoom.build(menu: any, tools: any): any
	local on = tools.screen(menu, "Cars")
	local side = tools.corner(menu, on, 0, 0, 620, 720)
	Style.edge(Style.words(side, "Cars", 60, Style.marker, Style.chalk, 58, 24, 400, { Rotation = -2 }), 2)
	local entries: { any } = {}
	for i, car in Cars.list do
		entries[i] = { name = car.name, note = car.note }
	end
	table.insert(entries, { name = "Back" })
	local stock = menu.stock

	-- The sheet behind the windscreen.
	local place = tools.corner(menu, on, 1, 1, W + 60, 350)
	local card = Style.make("Frame", place, { Position = UDim2.fromOffset(20, 20), Size = UDim2.fromOffset(W, 300), BackgroundColor3 = Style.paper, Rotation = 0.8 })
	local title = Style.words(card, "", 34, Style.black, Style.ink, 26, 14, W - 52)
	local price = Style.words(card, "", 30, Style.marker, Style.red, W - 206, 18, 180, { TextXAlignment = Enum.TextXAlignment.Right })
	Style.make("Frame", card, { Position = UDim2.fromOffset(26, 60), Size = UDim2.fromOffset(W - 52, 3), BackgroundColor3 = Style.ink })
	local lines = {}
	for i = 1, 5 do
		lines[i] = Style.words(card, "", 18, Style.text, Style.ink, 26, 72 + (i - 1) * 27, W - 52)
	end
	local button = Style.make("TextButton", card, { Position = UDim2.fromOffset(26, 222), Size = UDim2.fromOffset(W - 52, 56) })
	local strip = Style.strip(button, Style.red, 27, { Size = UDim2.fromScale(1, 1) })
	local label = Style.words(button, "", 26, Style.black, Style.chalk, 0, 11, W - 52, { TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 2 })
	on.label, on.title, on.lines = label, title, lines
	local isBusy, isRolling = false, false

	local function chosen(): Cars.Car?
		return Cars.list[on.list.at]
	end

	function on.refresh()
		local car = chosen()
		place.Visible = car ~= nil
		if not car then
			return
		end
		local garage = stock.garages[car.id]
		local parts = if garage then garage.parts else nil
		local settings = car.settings(parts)
		title.Text = car.name
		price.Text = if garage then "yours" elseif car.pass then (if stock:may(car.id) then "for you" elseif car.pass == "vip" then "VIP" else "a secret") else `${Style.count(car.price)}`
		local text = { `{Tune.horsepower(settings.engine, Tune.of(parts or {}))} hp, {Style.count(settings.mass)} kg` }
		for _, fact in car.facts do
			table.insert(text, fact)
		end
		for i, line in lines do
			line.Text = text[i] or ""
		end
		local isLive = true
		if isBusy or isRolling then
			label.Text, isLive = if isBusy then "One moment" else "Rolling her in", false
		elseif car.pass and not stock:may(car.id) then
			-- Comes with something that cannot be had for money, or not for this kind of money.
			if car.pass == "vip" then
				label.Text = "Comes with VIP"
			else
				label.Text, isLive = "Meet the owner first", false
			end
		elseif garage then
			label.Text = if stock.car == car.id then "Work on this one" else "Take this one"
		elseif stock.cash < car.price then
			label.Text, isLive = `${Style.count(car.price - stock.cash)} short`, false
		elseif car.pass then
			label.Text = "She is yours, take her"
		else
			label.Text = `Buy   ${Style.count(car.price)}`
		end
		Style.paint(strip, if isLive then Style.red else Style.ink)
	end

	-- Rolls the chosen one onto the stage. Building it takes a few seconds the first time.
	local function try()
		local car = chosen()
		if not car then
			return
		end
		isRolling = true
		on.refresh()
		task.spawn(function()
			menu.showCar(car.id)
			if chosen() == car then
				isRolling = false
				if menu.room == "Cars" then
					on.refresh()
					menu:look()
				end
			end
		end)
	end

	local function take()
		local car = chosen()
		if not car then
			menu:go("Main", true)
			return
		end
		if isBusy or isRolling then
			return
		end
		local isOwned = stock:has(car.id) :: boolean
		if isOwned and stock.car == car.id then
			menu:go("Customize")
			return
		end
		if not stock:may(car.id) and car.pass == "vip" then
			menu:go("Shop")
			return
		end
		if not stock:may(car.id) or (not isOwned and stock.cash < car.price) then
			Sounds.play("no")
			return
		end
		isBusy = true
		on.refresh()
		local ok = if isOwned then stock:drive(car.id) else stock:buyCar(car.id)
		isBusy = false
		Sounds.play(if ok then (if isOwned then "fit" else "buy") else "no")
		if ok and not isOwned then
			Burst.play(0.5, 0.4, 60)
		end
		if menu.room == "Cars" then
			on.refresh()
		else
			menu.showCar(stock.car)
		end
	end
	button.Activated:Connect(function()
		Sounds.play("click", nil, 0.8)
		take()
	end)

	-- Brings one into sight. With keys the next one shows as well; under a mouse nothing should move that need not.
	local function show(i: number, spare: number)
		local first = math.floor(on.roll.CanvasPosition.Y / STEP + 0.5)
		local new = math.clamp(first, i + spare - SHOWN, i - 1 - spare)
		new = math.clamp(new, 0, math.max(#entries - SHOWN, 0))
		if new ~= first then
			on.roll.CanvasPosition = Vector2.new(0, new * STEP)
		end
	end
	local function choose(i: number, isKey: boolean?)
		if on.list.choose(i) then
			if isKey then
				show(i, 1)
			end
			on.refresh()
			try()
		end
	end
	-- More cars than fit under each other, so the list rolls.
	local roll = Style.make("ScrollingFrame", side, {
		Position = UDim2.fromOffset(0, 116), Size = UDim2.fromOffset(620, SHOWN * STEP + 6), CanvasSize = UDim2.fromOffset(0, #entries * STEP + 12), BorderSizePixel = 0, BackgroundTransparency = 1,
		ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 6, ScrollBarImageColor3 = Style.chalk, ScrollBarImageTransparency = 0.4, VerticalScrollBarPosition = Enum.VerticalScrollBarPosition.Left,
	})
	on.roll = roll
	on.list = tools.column(roll, entries, 6, 33, STEP, choose, function(i)
		if i > #Cars.list then
			menu:go("Main", true)
		end
	end)
	if not menu.isTouch then
		tools.hint(tools.corner(menu, on, 0, 1, 900, 42), "Up, down: choose     Enter: take it     B: back     Hold right mouse: look around")
	end

	function on.open()
		menu:begin()
		for i, car in Cars.list do
			if car.id == stock.car then
				on.list.choose(i, true)
				show(i, 1)
			end
		end
		isRolling = false
		on.refresh()
	end
	function on.close()
		-- Whatever was only looked at rolls out again.
		task.spawn(menu.showCar, stock.car)
	end
	function on.key(key: Enum.KeyCode)
		local n = #entries
		if key == Key.Down or key == Key.S or key == Key.DPadDown then
			choose(on.list.at % n + 1, true)
		elseif key == Key.Up or key == Key.W or key == Key.DPadUp then
			choose((on.list.at - 2) % n + 1, true)
		elseif key == Key.Return or key == Key.ButtonA or key == Key.Space then
			task.spawn(take)
		elseif key == Key.Escape or key == Key.Backspace or key == Key.ButtonB then
			menu:go("Main", true)
		end
	end
	return on
end

return CarsRoom

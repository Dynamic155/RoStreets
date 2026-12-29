--!strict
-- Where cars are looked at, bought and chosen. The one being looked at stands on the stage, as its owner left it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cars = require(Shared.Garage.Cars)
local Tune = require(Shared.Vehicle.Tune)
local Burst = require("./Burst")
local Kit = require("./Kit")
local Shapes = require("./Shapes")
local Sounds = require("./Sounds")
local Style = require("./Style")

local CarsRoom = {}

local PAUSE = 0.2 -- s before the chosen one is fetched
local STEP = 70 -- px from one car in the list to the next
local W, TOP = 424, 168 -- of the list

local function short(car: Cars.Car): string
	return string.upper((string.gsub(car.name, "^The ", "")))
end

-- tools: screen and corner of the menu.
function CarsRoom.build(menu: any, tools: any): any
	local on = tools.screen(menu, "Cars", { group = "Garage", keys = { { { "^", "v" }, "Choose" }, { { "Q", "E" }, "All / Owned" }, { { "Enter" }, "Select" }, { { "Right mouse" }, "Look around" } }, shade = 0.7 })
	local side = tools.corner(menu, on, 0, 0, 500, 720)
	local stock = menu.stock
	local list: { Cars.Car } = Cars.list -- the ones that are shown
	local rows: { any } = {}
	on.rows = rows

	-- What there is to know about the chosen one, and the button.
	local place = tools.corner(menu, on, 1, 1, 440, 382)
	local card = Kit.panel(place, 0, 0, 404, 318)
	local title = Kit.heading(card, "", 22, 16, 38)
	local price = Style.words(card, "", 25, Style.bold, Style.accent, 180, 26, 200, { TextXAlignment = Kit.RIGHT, ZIndex = 4 })
	Kit.rule(card, 22, 70, 360)
	local power = Style.heavy(Style.words(card, "", 33, Style.bold, Style.chalk, 24, 78, 170, { ZIndex = 4 }), 0.7)
	local weight = Style.heavy(Style.words(card, "", 33, Style.bold, Style.chalk, 200, 78, 180, { ZIndex = 4 }), 0.7)
	Style.words(card, "HORSEPOWER", 16, Style.bold, Style.grey, 24, 114, 170, { ZIndex = 4 })
	Style.words(card, "KILOGRAMS", 16, Style.bold, Style.grey, 200, 114, 170, { ZIndex = 4 })
	Kit.rule(card, 22, 142, 360)
	local lines = {}
	for i = 1, 4 do
		lines[i] = Style.words(card, "", 20, Style.text, Style.chalk, 24, 150 + (i - 1) * 25, 360, { ZIndex = 4 })
	end
	local take: () -> ()
	local button = Kit.button(card, "", 22, 258, 360, 46, "main", function()
		Sounds.play("click", nil, 0.8)
		take()
	end)
	on.label, on.title, on.lines, on.button = button.label, title, lines, button.press
	local isBusy, isRolling = false, false

	local function chosen(): Cars.Car?
		return list[on.list.at]
	end

	local function priceOf(car: Cars.Car): string
		return if stock.garages[car.id] then "Yours" elseif car.pass then (if stock:may(car.id) then "For you" elseif car.pass == "vip" then "VIP" else "A secret") else `${Style.count(car.price)}`
	end

	local function drawList()
		for i, car in list do
			local row = rows[i]
			local isMine = stock.garages[car.id] ~= nil
			row.price.Text = if isMine then "" else priceOf(car):upper()
			row.price.TextColor3 = if car.pass or stock.cash >= car.price then Style.accent else Style.grey
			row.badge.set(if stock.car == car.id then "Current" elseif isMine then "Owned" else "", stock.car == car.id)
		end
	end

	function on.refresh()
		drawList()
		local car = chosen()
		place.Visible = car ~= nil
		if not car then
			return
		end
		local garage = stock.garages[car.id]
		local parts = if garage then garage.parts else nil
		local settings = car.settings(parts)
		title.Text, price.Text = short(car), priceOf(car):upper()
		power.Text, weight.Text = `{Tune.horsepower(settings.engine, Tune.of(parts or {}))}`, Style.count(settings.mass)
		for i, line in lines do
			line.Text = if i <= #car.facts then car.facts[i] elseif i == #car.facts + 1 then `"{car.note}"` else ""
			line.TextColor3 = if i <= #car.facts then Style.chalk else Style.grey
		end
		local text, isLive = "", true
		if isBusy or isRolling then
			text, isLive = if isBusy then "One moment" else "Rolling her in", false
		elseif car.pass and not stock:may(car.id) then
			-- Comes with something that cannot be had for money, or not for this kind of money.
			if car.pass == "vip" then
				text = "Comes with VIP"
			else
				text, isLive = "Meet the owner first", false
			end
		elseif garage then
			text = if stock.car == car.id then "Customize" else "Select"
		elseif stock.cash < car.price then
			text, isLive = `${Style.count(car.price - stock.cash)} short`, false
		elseif car.pass then
			text = "Take her, she is yours"
		else
			text = `Buy   ${Style.count(car.price)}`
		end
		button.set(text, isLive)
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
			-- Whoever runs down the list does not need every car on the way built.
			task.wait(PAUSE)
			if chosen() ~= car or menu.room ~= "Cars" then
				return
			end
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

	function take()
		local car = chosen()
		if not car or isBusy or isRolling then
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

	local function choose(i: number)
		if on.list.choose(i) then
			on.refresh()
			try()
		end
	end

	-- Fills one line of the list.
	local function fill(row: any, i: number)
		local car = list[i]
		Shapes.car(row, car.id, { Position = UDim2.fromOffset(10, 5), Size = UDim2.fromOffset(130, 52), ZIndex = 4 })
		Style.words(row, short(car), 25, Style.bold, Style.chalk, 154, 6, 230, { ZIndex = 4, TextTruncate = Enum.TextTruncate.AtEnd })
		rows[i] = {
			price = Style.words(row, "", 20, Style.bold, Style.accent, 154, 34, 200, { ZIndex = 4 }),
			badge = Kit.badge(row, { Position = UDim2.fromOffset(152, 36), Size = UDim2.fromOffset(80, 20), ZIndex = 4 }),
		}
	end

	local kind = 1
	local function sort(which: number)
		kind = which
		list = {}
		for _, car in Cars.list do
			if which == 1 or stock.garages[car.id] then
				table.insert(list, car)
			end
		end
		if on.list then
			on.list.roll:Destroy()
		end
		table.clear(rows)
		on.kinds.choose(which)
		on.list = Kit.list(side, #list, Kit.MARGIN, TOP, W, (if menu.isTouch then 700 else Kit.LOW) - TOP, STEP, fill, choose)
		on.roll = on.list.roll
		-- The one that is looked at stays the one that is looked at, if it is among these.
		local at = 1
		for i, car in list do
			if car.id == menu.visuals.spec.id then
				at = i
			end
		end
		on.list.choose(at, true)
		on.refresh()
		if list[at] and list[at].id ~= menu.visuals.spec.id then
			try()
		end
	end
	on.kinds = Kit.tabs(side, { "All cars", "Owned" }, Kit.MARGIN, 122, W, 36, function(i)
		if i ~= kind then
			sort(i)
		end
	end)

	function on.open()
		menu:begin()
		isRolling = false
		sort(1)
		-- Straight to the one that somebody is saving for.
		local wants = menu.wantsCar
		menu.wantsCar = nil
		for i, car in list do
			if car.id == wants then
				choose(i)
			end
		end
	end
	function on.close()
		-- Whatever was only looked at rolls out again.
		task.spawn(menu.showCar, stock.car)
	end
	function on.key(key: Enum.KeyCode)
		local way = Kit.way(key)
		if way ~= 0 then
			choose((on.list.at - 1 + way) % #list + 1)
		elseif Kit.turn(key) ~= 0 then
			sort(3 - kind)
		elseif Kit.isTake(key) then
			task.spawn(take)
		end
	end
	return on
end

return CarsRoom

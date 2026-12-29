--!strict
-- The shop: what is sold for Robux, each tried on the car while it is being looked at.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.Garage.Catalog)
local Offers = require(Shared.Garage.Offers)
local Market = require("./Market")
local Burst = require("./Burst")
local Kit = require("./Kit")
local Sounds = require("./Sounds")
local Style = require("./Style")

local ShopRoom = {}

local W, STEP = 424, 82
local ICONS: { [string]: string } = { cash = "coins", vip = "crown", glow = "glow", plate = "plate", small = "coins", medium = "coins", large = "coins", chance = "star" }
local SAMPLE = "SLIDE 86" -- on the plate until one has been written

-- What an offer looks like on the car. trying: parts and paint, as in the booth.
local function dress(menu: any, key: string)
	local trying = menu.trying
	if key == "vip" then
		local show = Catalog.book(trying.car).show
		trying.parts.wheels = show.wheels
		trying.paint.finish, trying.paint.wrap = "finish.candy", show.wrap
		local inks = Catalog.inks[show.wrap]
		if inks then -- a printed one has none
			trying.paint.ink1, trying.paint.ink2 = inks[1], inks[2]
		end
		if trying.paint.body[1] == trying.paint.body[2] or trying.paint.body[1] == 208 then
			trying.paint.body = { 92, 48, 130 } -- candy says little on white
		end
	elseif key == "glow" and not Catalog.isLit(trying.paint.under) then
		trying.paint.under = { 92, 48, 130 }
	end
end

-- tools: screen and corner of the menu.
function ShopRoom.build(menu: any, tools: any)
	local on = tools.screen(menu, "Shop", { title = "Shop", keys = { { { "Q", "E" }, "Passes / Cash" }, { { "^", "v" }, "Choose" }, { { "Enter" }, "Buy" }, { { "B" }, "Back" } }, shade = 0.7 })
	local side = tools.corner(menu, on, 0, 0, 500, 720)
	local stock = menu.stock
	-- What is kept for good, and what is bought as often as one likes.
	local kinds: { { string } } = { {}, {} }
	for _, key in Offers.order do
		table.insert(kinds[if Offers.passes[key] then 1 else 2], key)
	end
	local order, kind = kinds[1], 1

	-- What it does, and one button.
	local place = tools.corner(menu, on, 1, 1, 440, 332)
	local card = Kit.panel(place, 0, 0, 404, 268)
	local title = Kit.heading(card, "", 22, 14, 36)
	Kit.rule(card, 22, 64, 360)
	local lines = {}
	for i = 1, 3 do
		lines[i] = Style.words(card, "", 19, Style.text, Style.chalk, 24, 74 + (i - 1) * 26, 366, { ZIndex = 4 })
	end
	local box = Style.make("TextBox", card, {
		Position = UDim2.fromOffset(22, 156), Size = UDim2.fromOffset(360, 42), BackgroundTransparency = 0, BackgroundColor3 = Style.metal, TextColor3 = Style.chalk, FontFace = Style.bold, TextSize = 27,
		ClearTextOnFocus = false, PlaceholderText = "8 letters or digits", PlaceholderColor3 = Style.grey, Visible = false, ZIndex = 5,
	})
	local take: () -> ()
	local button = Kit.button(card, "", 22, 208, 360, 46, "main", function()
		Sounds.play("click", nil, 0.8)
		take()
	end)
		on.box, on.label, on.lines, on.title = box, button.label, lines, title

	local busy, message = false, nil :: string?

	local function chosen(): string?
		return order[on.list.at]
	end
	local function has(key: string): boolean
		return stock.garage.passes[key] == true
	end
	local function say(text: string?)
		message = text
		on.refresh()
		if text then
			task.delay(3, function()
				if message == text then
					message = nil
					on.refresh()
				end
			end)
		end
	end

	function on.refresh()
		local key = chosen()
		place.Visible = key ~= nil
		if not key then
			return
		end
		local offer = Offers.find(key) :: Offers.Offer
		title.Text = offer.name:upper()
		local isPlate = key == "plate" and has(key)
		for i, line in lines do
			line.Text = if i == 3 and isPlate then "" else offer.lines[i] or ""
		end
		if key == "chance" and stock.chances > 0 then
			lines[3].Text = `You have {stock.chances} left.`
		end
		box.Visible = isPlate
		local text, isLive = "", true
		if message then
			text, isLive = message :: string, false
		elseif busy then
			text, isLive = "One moment", false
		elseif Offers.passes[key] and has(key) then
			text = if key == "vip" then "Yours. Put it on" elseif key == "glow" then "Yours. Pick a colour" elseif key == "plate" then "Screw it on" else "Yours"
			isLive = key ~= "cash"
		elseif Market.isOnSale(key) then
			text = `Buy   R$ {Style.count(Market.price(key))}`
		else
			text, isLive = "Not on sale yet", false
		end
		button.set(text, isLive)
		for i, row in on.rows do
			row.set(if Offers.passes[order[i]] and has(order[i]) then "Yours" elseif Market.isOnSale(order[i]) then `R$ {Style.count(Market.price(order[i]))}` else "Soon", has(order[i]) or Market.isOnSale(order[i]))
		end
	end

	-- Puts what is chosen on the car, and points the camera at it.
	local function try()
		local key = chosen()
		menu:putBack()
		local paints = key == "vip" or key == "glow"
		if key and paints then
			dress(menu, key)
			menu:show(true)
			if key == "vip" then
				menu:show(false)
			end
		end
		menu.visuals:letter(if key == "plate" then (if stock.plate ~= "" then stock.plate else SAMPLE) else nil, key == "vip" or nil)
		menu:look()
	end

	function take()
		local key = chosen()
		if not key or busy or message then
			return
		end
		if Offers.passes[key] and has(key) then
			if key == "vip" then
				menu:shelf("wheels", 1)
			elseif key == "glow" then
				menu:shelf("paint", 6)
			elseif key == "plate" then
				busy = true
				on.refresh()
				local answer = stock:write(box.Text)
				busy = false
				if answer then
					Sounds.play("fit")
					box.Text = answer
				else
					Sounds.play("no")
				end
				say(if answer == nil then "Roblox would not have that" else nil)
				if menu.room == "Shop" and chosen() == "plate" then
					try()
				end
			end
			return
		end
		if not Market.isOnSale(key) then
			Sounds.play("no")
			return
		end
		busy = true
		on.refresh()
		local isBought = Market.buy(key)
		busy = false
		if isBought then
			Sounds.play("buy")
			Burst.play(0.5, 0.4, 50)
			say(if Offers.passes[key] then nil else "Thank you!")
		end
		on.refresh()
	end
	local function choose(i: number)
		if on.list.choose(i) then
			message = nil
			on.refresh()
			try()
		end
	end
	local function sort(which: number, isAtOnce: boolean?)
		kind, order = which, kinds[which]
		if on.list then
			on.list.roll:Destroy()
		end
		on.rows = {}
		on.kinds.choose(which)
		on.list = Kit.list(side, #order, Kit.MARGIN, 176, W, 440, STEP, function(row, i)
			local offer = Offers.find(order[i]) :: Offers.Offer
			Kit.icon(row, ICONS[order[i]], 16, 17, 42, Style.accent, { ZIndex = 4 })
			Style.words(row, offer.name:upper(), 27, Style.bold, Style.chalk, 76, 10, 220, { ZIndex = 4 })
			Style.words(row, offer.note, 18, Style.text, Style.grey, 76, 43, 250, { ZIndex = 4 })
			on.rows[i] = Kit.badge(row, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(90, 24), ZIndex = 4 })
		end, choose)
		on.list.choose(1, true)
		message = nil
		on.refresh()
		if not isAtOnce then
			try()
		end
	end
	on.kinds = Kit.tabs(side, { "Passes", "Cash" }, Kit.MARGIN, 124, W, 40, function(i)
		if i ~= kind then
			sort(i)
		end
	end)
	-- What is being looked at, for the camera.
	function on.shows(): string?
		return chosen()
	end
	-- Straight to one offer.
	function on.point(key: string)
		for which, keys in kinds do
			local i = table.find(keys, key)
			if i then
				sort(which, true)
				on.list.choose(i, true)
				on.refresh()
				try()
			end
		end
	end

	function on.open()
		menu:begin()
		box.Text = stock.plate
		message = nil
		sort(kind, true)
		try()
	end
	function on.close()
		menu:putBack()
		menu.visuals:letter(nil, nil)
		menu.visuals.opened = {}
	end
	function on.key(key: Enum.KeyCode)
		local way = Kit.way(key)
		if way ~= 0 then
			choose((on.list.at - 1 + way) % #order + 1)
		elseif Kit.turn(key) ~= 0 then
			sort(3 - kind)
		elseif Kit.isTake(key) then
			task.spawn(take)
		end
	end
	Market.onPrice = function()
		if menu.room == "Shop" then
			on.refresh()
		end
	end
	return on
end

return ShopRoom

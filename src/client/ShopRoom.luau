--!strict
-- The shop: what is sold for Robux, each tried on the car while it is being looked at.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.Garage.Catalog)
local Offers = require(Shared.Garage.Offers)
local Market = require("./Market")
local Burst = require("./Burst")
local Sounds = require("./Sounds")
local Style = require("./Style")

local ShopRoom = {}

local Key = Enum.KeyCode
local W = 440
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

-- tools: screen, corner, column and hint of the menu.
function ShopRoom.build(menu: any, tools: any)
	local on = tools.screen(menu, "Shop")
	local side = tools.corner(menu, on, 0, 0, 620, 720)
	Style.edge(Style.words(side, "Shop", 60, Style.marker, Style.chalk, 58, 24, 400, { Rotation = -2 }), 2)
	local entries: { any } = {}
	for i, key in Offers.order do
		local offer = Offers.find(key) :: Offers.Offer
		entries[i] = { name = offer.name, note = offer.note }
	end
	table.insert(entries, { name = "Back" })
	local stock = menu.stock

	-- A card with what it does, and one button.
	local place = tools.corner(menu, on, 1, 1, W + 60, 330)
	local card = Style.make("Frame", place, { Position = UDim2.fromOffset(20, 20), Size = UDim2.fromOffset(W, 280), BackgroundColor3 = Style.paper, Rotation = 0.8 })
	local title = Style.words(card, "", 34, Style.black, Style.ink, 26, 14, W - 52)
	Style.make("Frame", card, { Position = UDim2.fromOffset(26, 60), Size = UDim2.fromOffset(W - 52, 3), BackgroundColor3 = Style.ink })
	local lines = {}
	for i = 1, 3 do
		lines[i] = Style.words(card, "", 18, Style.text, Style.ink, 26, 72 + (i - 1) * 27, W - 52)
	end
	local box = Style.make("TextBox", card, {
		Position = UDim2.fromOffset(26, 132), Size = UDim2.fromOffset(W - 52, 46), BackgroundTransparency = 0, BackgroundColor3 = Style.shade, TextColor3 = Style.ink, FontFace = Style.black, TextSize = 28,
		ClearTextOnFocus = false, PlaceholderText = "8 letters or digits", Visible = false,
	})
	local button = Style.make("TextButton", card, { Position = UDim2.fromOffset(26, 200), Size = UDim2.fromOffset(W - 52, 56) })
	local strip = Style.strip(button, Style.red, 27, { Size = UDim2.fromScale(1, 1) })
	local label = Style.words(button, "", 26, Style.black, Style.chalk, 0, 11, W - 52, { TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 2 })
	on.box, on.label, on.lines, on.title = box, label, lines, title

	local busy, message = false, nil :: string?

	local function chosen(): string?
		return Offers.order[on.list.at]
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
		title.Text = offer.name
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
		label.Text = text
		Style.paint(strip, if isLive then Style.red else Style.ink)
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

	local function take()
		local key = chosen()
		if not key then
			menu:go("Main", true)
			return
		end
		if busy or message then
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
	button.Activated:Connect(function()
		Sounds.play("click", nil, 0.8)
		take()
	end)

	local function choose(i: number)
		if on.list.choose(i) then
			message = nil
			on.refresh()
			try()
		end
	end
	on.list = tools.column(side, entries, 122, 32, 52, choose, function(i)
		if i > #Offers.order then
			menu:go("Main", true)
		end
	end)
	if not menu.isTouch then
		tools.hint(tools.corner(menu, on, 0, 1, 900, 42), "Up, down: choose     Enter: buy     B: back")
	end

	function on.open()
		menu:begin()
		box.Text = stock.plate
		message = nil
		on.list.choose(if on.list.at > 0 then on.list.at else 1, true)
		on.refresh()
		try()
	end
	function on.close()
		menu:putBack()
		menu.visuals:letter(nil, nil)
		menu.visuals.opened = {}
	end
	function on.key(key: Enum.KeyCode)
		local n = #entries
		if key == Key.Down or key == Key.S or key == Key.DPadDown then
			choose(on.list.at % n + 1)
		elseif key == Key.Up or key == Key.W or key == Key.DPadUp then
			choose((on.list.at - 2) % n + 1)
		elseif key == Key.Return or key == Key.ButtonA or key == Key.Space then
			task.spawn(take)
		elseif key == Key.Escape or key == Key.Backspace or key == Key.ButtonB then
			menu:go("Main", true)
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

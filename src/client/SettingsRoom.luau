--!strict
-- The settings, a few on each tab, and the help. What they are is in Shared/Garage/Options.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Options = require(ReplicatedStorage:WaitForChild("Shared").Garage.Options)
local Kit = require("./Kit")
local Motion = require("./Motion")
local Shapes = require("./Shapes")
local Sounds = require("./Sounds")
local Style = require("./Style")

local SettingsRoom = {}

local W, STEP, TOP = 720, 66, 180

-- tools: screen and corner of the menu.
function SettingsRoom.build(menu: any, tools: any)
	local on = tools.screen(menu, "Settings", { title = "Settings", keys = { { { "Q", "E" }, "Tab" }, { { "^", "v" }, "Choose" }, { { "<", ">" }, "Change" }, { { "B" }, "Back" } } })
	local side = tools.corner(menu, on, 0, 0, 820, 720)
	local stock = menu.stock
	local names = {}
	for i, page in Options.pages do
		names[i] = page.name
	end
	table.insert(names, "Help")
	on.page, on.at, on.rows = 0, 1, {}
	local body: any = nil

	local function draw()
		for _, row in on.rows do
			if row.option then
				local value = stock.settings[row.option.id]
				if row.value then
					row.value.Text = Options.shown(row.option, value):upper()
				end
				for i, swatch in row.swatches or {} do
					swatch.Visible = i == value + 1
				end
			end
		end
	end
	local function point(i: number)
		on.at = i
		for k, row in on.rows do
			Style.paint(row.edge, if k == i then Style.accent else Style.metal)
			Style.paint(row.back, if k == i then Style.panel:Lerp(Style.accent, 0.14) else Style.panel)
		end
	end
	local function put(option: any, value: number)
		if stock.settings[option.id] == value then
			return
		end
		Sounds.play("click", nil, 0.8)
		stock:set(option.id, value)
		menu.settle()
		draw()
		point(on.at)
	end
	local function change(i: number, way: number)
		local row = on.rows[i]
		if row and row.option then
			put(row.option, Options.step(row.option, stock.settings[row.option.id], way))
		end
	end

	local help: { any } = {
		{ name = "How to play", about = "Every button and every trick, page by page", icon = "book", run = function() menu:go("Guide") end },
		{ name = "What's new", about = "What came with the last updates", icon = "calendar", run = function() menu:news() end },
		{ name = "Watch the intro", about = "The opening film once more, from the start", icon = "arrow", run = function() menu.film() end },
		{ name = "Report a bug", about = "Something broke? Tell the one who can fix it", icon = "bug", run = function() menu.report() end },
		{ name = "Credits", about = "Who made this", icon = "person", run = function() menu:go("Credits") end },
	}
	local function take(i: number)
		local row: any = on.rows[i]
		local run: (() -> ())? = if row then row.run else nil
		if run then
			Sounds.play("click")
			run()
		else
			change(i, 1)
		end
	end

	local function show(page: number)
		if body then
			body:Destroy()
		end
		local way = if page < on.page then -1 else 1
		on.page = page
		on.tabs.choose(page)
		body = Style.make("Frame", side, { BackgroundTransparency = 1, Position = UDim2.fromOffset(Kit.MARGIN, TOP), Size = UDim2.fromOffset(W, 480) })
		table.clear(on.rows)
		local ids: { any } = if Options.pages[page] then Options.pages[page].ids else help
		for i, id in ids do
			local option: any = if type(id) == "string" then Options.find(id) else nil
			local line = Style.make("TextButton", body, { Position = UDim2.fromOffset(0, (i - 1) * STEP), Size = UDim2.fromOffset(W, STEP - 6), ZIndex = 3 })
			local back = Shapes.panel(line, Style.panel, 9, { Size = UDim2.fromScale(1, 1), ZIndex = 3 })
			local edge = Shapes.panel(line, Style.metal, 9, { Size = UDim2.fromScale(1, 1), ZIndex = 3 }, 1.5)
			local row: any = { press = line, back = back, edge = edge, option = option, run = if option then nil else id.run }
			local x = if option then 20 else 66
			Style.words(line, (if option then option.name else id.name):upper(), 23, Style.bold, Style.chalk, x, 6, 400, { ZIndex = 4 })
			Style.words(line, if option then option.about else id.about, 17, Style.text, Style.grey, x, 33, 420, { ZIndex = 4 })
			if not option then
				Kit.icon(line, id.icon, 20, 14, 32, Style.accent, { ZIndex = 4 })
				Kit.icon(line, "right", W - 44, 18, 24, Style.chalk, { ZIndex = 4 })
			elseif option.id == "accent" then
				-- Colours are shown, not named.
				row.swatches = {}
				for k, color in Style.accents do
					local press = Style.make("TextButton", line, { Position = UDim2.fromOffset(W - 20 - (#Style.accents - k + 1) * 34, 13), Size = UDim2.fromOffset(40, 34), ZIndex = 5 })
					-- A shade off, so that a new accent does not colour them all in.
					Shapes.slant(press, color:Lerp(Color3.new(), 0.02), 34, { Size = UDim2.fromScale(1, 1), ZIndex = 5 })
					local mark = Kit.icon(press, "check", 10, 7, 20, Style.ink, { ZIndex = 6, Visible = false })
					row.swatches[k] = mark
					press.Activated:Connect(function()
						point(i)
						put(option, k - 1)
					end)
				end
			else
				row.value = Style.words(line, "", 23, Style.bold, Style.accent, W - 232, 16, 170, { TextXAlignment = Kit.CENTER, ZIndex = 4 })
				for _, step in { -1, 1 } do
					local press = Style.make("TextButton", line, { Position = UDim2.fromOffset(if step < 0 then W - 270 else W - 62, 10), Size = UDim2.fromOffset(40, 40), ZIndex = 5 })
					Kit.icon(press, if step < 0 then "left" else "right", 10, 10, 20, Style.chalk, { ZIndex = 5 })
					press.Activated:Connect(function()
						point(i)
						change(i, step)
					end)
				end
			end
			on.rows[i] = row
			line.MouseEnter:Connect(function()
				point(i)
			end)
			line.Activated:Connect(function()
				point(i)
				take(i)
			end)
		end
		draw()
		point(1)
		local lines = {}
		for i, row in on.rows do
			lines[i] = row.press
		end
		Motion.push(lines, way)
	end
	on.show = show
	on.tabs = Kit.tabs(side, names, Kit.MARGIN, 124, W, 40, show)

	function on.open()
		show(if on.page > 0 then on.page else 1)
	end
	function on.key(key: Enum.KeyCode)
		local way, aside = Kit.way(key), Kit.side(key)
		if way ~= 0 then
			point((on.at - 1 + way) % #on.rows + 1)
			Sounds.play("hover", nil, 0.7)
		elseif aside ~= 0 then
			change(on.at, aside)
		elseif Kit.turn(key) ~= 0 then
			show((on.page - 1 + Kit.turn(key)) % #names + 1)
		elseif Kit.isTake(key) then
			take(on.at)
		end
	end
	return on
end

return SettingsRoom

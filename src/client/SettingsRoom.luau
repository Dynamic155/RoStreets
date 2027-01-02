--!strict
-- The settings, a few on each tab, and the help. What they are is in Shared/Garage/Options.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Options = require(ReplicatedStorage:WaitForChild("Shared").Garage.Options)
local Keys = require(ReplicatedStorage.Shared.Garage.Keys)
local Kit = require("./Kit")
local Motion = require("./Motion")
local Shapes = require("./Shapes")
local Sounds = require("./Sounds")
local Style = require("./Style")

local SettingsRoom = {}

local W, STEP, TOP = 720, 66, 180
local COLUMNS, LINE = 3, 48 -- of the page with the keys

-- tools: screen and corner of the menu.
function SettingsRoom.build(menu: any, tools: any)
	local on = tools.screen(menu, "Settings", { title = "Settings", keys = { { { "Q", "E" }, "Tab" }, { { "^", "v" }, "Choose" }, { { "<", ">" }, "Change" }, { { "B" }, "Back" } } })
	local side = tools.corner(menu, on, 0, 0, 820, 720)
	local stock = menu.stock
	local names = {}
	for i, page in Options.pages do
		names[i] = page.name
	end
	local keysAt = 0
	if not menu.isTouch then
		table.insert(names, "Keys")
		keysAt = #names
	end
	table.insert(names, "Help")
	on.page, on.at, on.rows = 0, 1, {}
	local waiting: any = nil -- the key that is being changed
	local body: any = nil

	local function draw()
		for _, row in on.rows do
			if row.option then
				local value = stock.settings[row.option.id]
				if row.cap then
					row.cap.Text = if waiting == row then "..." else Keys.shown(stock.settings, row.action)
					row.cap.TextColor3 = if waiting == row then Style.chalk else Style.accent
				elseif row.value then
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
		if row and row.option and not row.action then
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
		if row and row.action then
			waiting = row
			Sounds.play("click")
			draw()
			return
		end
		local run: (() -> ())? = if row then row.run else nil
		if run then
			Sounds.play("click")
			run()
		else
			change(i, 1)
		end
	end

	-- Every key on one page, in three columns, and the way back to how they came.
	local function keysPage()
		local each = (W - 10 * (COLUMNS - 1)) / COLUMNS
		local many = math.ceil((#Keys.list + 1) / COLUMNS)
		on.many = many
		for i = 1, #Keys.list + 1 do
			local action: any = Keys.list[i]
			local column, line = (i - 1) // many, (i - 1) % many
			local press = Style.make("TextButton", body, { Position = UDim2.fromOffset(column * (each + 10), line * LINE), Size = UDim2.fromOffset(each, LINE - 6), ZIndex = 3 })
			local back = Shapes.panel(press, Style.panel, 7, { Size = UDim2.fromScale(1, 1), ZIndex = 3 })
			local edge = Shapes.panel(press, Style.metal, 7, { Size = UDim2.fromScale(1, 1), ZIndex = 3 }, 1.5)
			local row: any = { press = press, back = back, edge = edge }
			Style.words(press, if action then action.name else "Reset all", 18, Style.bold, if action then Style.chalk else Style.accent, 12, 9, each - 24, { ZIndex = 4 })
			if action then
				row.option, row.action = Options.find(Keys.setting(action.id)), action.id
				row.cap = Style.words(press, "", 18, Style.bold, Style.accent, 12, 9, each - 24, { TextXAlignment = Kit.RIGHT, ZIndex = 4 })
			else
				row.run = function()
					for _, one in Keys.list do
						stock:set(Keys.setting(one.id), one.key)
					end
					menu.settle()
					draw()
				end
			end
			on.rows[i] = row
			press.MouseEnter:Connect(function()
				if not waiting then
					point(i)
				end
			end)
			press.Activated:Connect(function()
				point(i)
				take(i)
			end)
		end
		draw()
		point(1)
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
		waiting = nil
		if page == keysAt then
			keysPage()
			return
		end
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

	-- The next key goes to whatever is waiting for one. Backspace leaves it as it was.
	function on.takes(key: Enum.KeyCode): boolean
		local row = waiting
		if not row then
			return false
		end
		if key.Value == 0 then
			return true
		end
		if key ~= Enum.KeyCode.Backspace and key ~= Enum.KeyCode.Return and key ~= Enum.KeyCode.Escape then
			local changed = Keys.give(stock.settings, row.action, key.Value)
			if not changed then
				Sounds.play("back")
				return true -- not that one; it goes on waiting
			end
			for id, value in changed do
				stock:set(id, value)
			end
			menu.settle()
			Sounds.play("click", nil, 0.9)
		end
		waiting = nil
		draw()
		return true
	end
	function on.open()
		show(if on.page > 0 then on.page else 1)
	end
	function on.key(key: Enum.KeyCode)
		local way, aside = Kit.way(key), Kit.side(key)
		if aside ~= 0 and on.page == keysAt then
			point(math.clamp(on.at + aside * on.many, 1, #on.rows))
		elseif way ~= 0 then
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

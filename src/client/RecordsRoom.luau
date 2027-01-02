--!strict
-- The records: a sheet with one's own numbers, and the boards with everybody's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Badges = require(Shared.Scoring.Badges)
local Records = require(Shared.Scoring.Records)
local Kit = require("./Kit")
local Motion = require("./Motion")
local Shapes = require("./Shapes")
local Sounds = require("./Sounds")
local Style = require("./Style")

local RecordsRoom = {}

local STEP, SHOWN = 36, 10 -- height of a line, and how many of a board are seen at once
local AGAIN = 20 -- s before a board is asked for once more
local TOP, W = 180, 820
local INNER = 560 -- of a board
local TABS = { "My stats", "Leaderboards", "Badges" }

-- tools: screen and corner of the menu.
function RecordsRoom.build(menu: any, tools: any)
	local on = tools.screen(menu, "Records", { title = "Records", keys = { { { "Q", "E" }, "Tab" }, { { "^", "v" }, "Choose" }, { { "<", ">" }, "Scroll" }, { { "B" }, "Back" } } })
	local player = Players.LocalPlayer
	local remote = ReplicatedStorage:WaitForChild("Boards") :: RemoteFunction
	local today = ReplicatedStorage:WaitForChild("Today") :: RemoteFunction
	local side = tools.corner(menu, on, 0, 0, 920, 720)
	local function page(): any
		return Style.make("Frame", side, { BackgroundTransparency = 1, Position = UDim2.fromOffset(Kit.MARGIN, TOP), Size = UDim2.fromOffset(W, 474), Visible = false })
	end
	local function number(key: string): number
		local value = player:GetAttribute(key)
		return if type(value) == "number" then value else 0
	end

	-- One's own numbers, in two columns.
	local own = page()
	Kit.panel(own, 0, 0, W, 474)
	local values = {}
	local half = math.ceil(#Records.stats / 2)
	local each = math.floor(452 / half)
	for i, stat in Records.stats do
		local x, y = 26 + (i - 1) // half * 396, 11 + (i - 1) % half * each
		Style.words(own, stat.name, 21, Style.bold, Style.chalk, x, y + 4, 250, { ZIndex = 4 })
		values[i] = Style.words(own, "", 23, Style.bold, Style.accent, x, y + 3, 372, { TextXAlignment = Kit.RIGHT, ZIndex = 4 })
		if i % half ~= 0 and i < #Records.stats then
			Kit.rule(own, x, y + each - 5, 372)
		end
	end

	-- Everybody's.
	local board = page()
	Kit.panel(board, 0, 0, 208, 474)
	local sheet = Kit.panel(board, 220, 0, INNER + 40, 474)
	local title = Style.heavy(Style.words(sheet, "", 27, Style.bold, Style.chalk, 24, 8, 300, { ZIndex = 4 }), 0.6)
	local about = Style.words(sheet, "", 18, Style.text, Style.grey, 20, 14, INNER - 4, { TextXAlignment = Kit.RIGHT, ZIndex = 4 })
	Kit.rule(sheet, 20, 46, INNER)
	local list = Style.make("ScrollingFrame", sheet, {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(20, 50), Size = UDim2.fromOffset(INNER + 12, STEP * SHOWN), CanvasSize = UDim2.fromOffset(0, 0), ScrollBarThickness = 6, ScrollBarImageColor3 = Style.accent, ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.Never, ZIndex = 4,
	})
	local lines: { any } = {}
	local function line(i: number): any
		if not lines[i] then
			local row = Style.make("Frame", list, { BackgroundTransparency = 1, BackgroundColor3 = Style.accent, Position = UDim2.fromOffset(0, (i - 1) * STEP), Size = UDim2.fromOffset(INNER, STEP - 2), ZIndex = 4 })
			lines[i] = {
				row = row,
				place = Style.words(row, `{i}`, if i <= 3 then 25 else 20, Style.bold, if i <= 3 then Style.accent else Style.grey, 8, if i <= 3 then 1 else 4, 50, { ZIndex = 5 }),
				name = Style.words(row, "", 21, Style.bold, Style.chalk, 62, 4, 290, { TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 }),
				value = Style.words(row, "", 21, Style.bold, Style.chalk, 0, 4, INNER - 10, { TextXAlignment = Kit.RIGHT, ZIndex = 5 }),
			}
			Style.make("Frame", row, { Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Style.metal, ZIndex = 4 })
		end
		return lines[i]
	end
	local note = Style.words(sheet, "", 23, Style.bold, Style.grey, 20, 190, INNER, { TextXAlignment = Kit.CENTER, ZIndex = 5 })
	-- Oneself, always in sight at the foot.
	local foot = Style.make("Frame", sheet, { Position = UDim2.fromOffset(20, 420), Size = UDim2.fromOffset(INNER, 42), BackgroundTransparency = 1, ZIndex = 4 })
	Shapes.slant(foot, Style.accent, 42, { Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	local myPlace = Style.words(foot, "", 25, Style.bold, Style.ink, 22, 5, 90, { ZIndex = 5 })
	Style.words(foot, "YOU", 23, Style.bold, Style.ink, 100, 6, 200, { ZIndex = 5 })
	local myValue = Style.words(foot, "", 24, Style.bold, Style.ink, 0, 6, INNER - 24, { ZIndex = 5, TextXAlignment = Kit.RIGHT })
	on.title, on.values, on.lines, on.note, on.myPlace, on.myValue, on.sheetOwn, on.sheetBoard = title, values, lines, note, myPlace, myValue, own, board

	-- What there is to earn.
	local wall = page()
	Kit.panel(wall, 0, 0, W, 474)
	local have = Style.words(wall, "", 20, Style.bold, Style.accent, 26, 10, 400, { ZIndex = 4 })
	local BADGE, EACH = 62, 388
	local shelf = Style.make("ScrollingFrame", wall, {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(20, 42), Size = UDim2.fromOffset(W - 32, 420), CanvasSize = UDim2.fromOffset(0, math.ceil(#Badges.list / 2) * BADGE), ScrollBarThickness = 6, ScrollBarImageColor3 = Style.accent, ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.Never, ZIndex = 4,
	})
	on.badges = {}
	for i, badge in Badges.list do
		local spot = Style.make("Frame", shelf, { BackgroundTransparency = 1, Position = UDim2.fromOffset((i - 1) % 2 * EACH, (i - 1) // 2 * BADGE), Size = UDim2.fromOffset(EACH - 8, BADGE - 6), ZIndex = 4 })
		Shapes.panel(spot, Style.panel, 8, { Size = UDim2.fromScale(1, 1), ZIndex = 4 })
		Shapes.panel(spot, Style.metal, 8, { Size = UDim2.fromScale(1, 1), ZIndex = 4 }, 1)
		on.badges[i] = {
			mark = Kit.icon(spot, "trophy", 12, 13, 30, Style.metal, { ZIndex = 5 }),
			name = Style.words(spot, badge.name, 20, Style.bold, Style.chalk, 54, 4, 220, { ZIndex = 5 }),
			about = Style.words(spot, badge.about, 16, Style.text, Style.grey, 54, 29, 310, { ZIndex = 5, TextTruncate = Enum.TextTruncate.AtEnd }),
			value = Style.words(spot, "", 17, Style.bold, Style.accent, 0, 6, EACH - 20, { TextXAlignment = Kit.RIGHT, ZIndex = 5 }),
		}
	end
	local got: any = nil
	local function drawBadges()
		local count = 0
		for i, badge in Badges.list do
			local spot, isMine = on.badges[i], got ~= nil and got.badges[badge.id] == true
			count += if isMine then 1 else 0
			local at: any = if badge.key == "cars" then (if got then got.cars else 0) else player:GetAttribute(badge.key)
			Style.paint(spot.mark, if isMine then Style.accent else Style.metal)
			spot.name.TextColor3 = if isMine then Style.chalk else Style.grey
			spot.value.Text = if isMine then "GOT IT" elseif badge.goal > 1 then `{Style.count(math.min(if type(at) == "number" then at else 0, badge.goal))} / {Style.count(badge.goal)}` else ""
		end
		have.Text = if got then `{count} OF {#Badges.list}` else "LOOKING IT UP"
	end

	local known: { [string]: { answer: any, at: number } } = {}
	local function draw(which: Records.Board, answer: any?, problem: string?)
		local isMph = menu.stock.settings.mph == 1
		local rows = if answer then answer.rows else {}
		for i, row in rows do
			local l = line(i)
			l.row.Visible = true
			l.row.BackgroundTransparency = if row.id == player.UserId then 0.8 else 1
			l.name.Text = row.name
			l.value.Text = Records.write(which.kind, row.value, isMph)
		end
		for i = #rows + 1, #lines do
			lines[i].row.Visible = false
		end
		list.CanvasSize = UDim2.fromOffset(0, #rows * STEP)
		note.Text = problem or (if #rows == 0 then "Nobody yet. The first place is free" else "")
		local mine = number(which.key)
		myPlace.Text = if answer and answer.place then `{answer.place}.` elseif mine > 0 and #rows >= Records.LONGEST then `{Records.LONGEST}+` else ""
		myValue.Text = if mine > 0 then Records.write(which.kind, mine, isMph) else "not yet"
	end

	local function show(i: number)
		local which = Records.boards[i]
		title.Text, about.Text = which.name:upper(), which.about
		list.CanvasPosition = Vector2.zero
		local before = known[which.key]
		draw(which, if before then before.answer else nil, if before then nil else "Looking it up")
		if before and os.clock() - before.at < AGAIN then
			return
		end
		task.spawn(function()
			local ok, answer = pcall(function()
				return remote:InvokeServer(which.key)
			end)
			local isFine = ok and type(answer) == "table"
			if isFine then
				known[which.key] = { answer = answer, at = os.clock() }
			end
			-- Whoever has turned the page in the meantime does not want to see it.
			if menu.room == "Records" and on.list.at == i then
				if isFine then
					draw(which, answer)
				elseif not before then
					draw(which, nil, "The boards cannot be reached right now")
				end
			end
		end)
	end
	local function choose(i: number)
		if on.list.choose(i) then
			show(i)
		end
	end
	local entries = {}
	for i, one in Records.boards do
		entries[i] = { name = one.name }
	end
	on.list = Kit.rail(board, entries, 7, 10, 194, 454, 48, choose)

	on.tab = 0
	local function turn(tab: number)
		local way = if tab < on.tab then -1 else 1
		on.tab = tab
		on.tabs.choose(tab)
		own.Visible, board.Visible, wall.Visible = tab == 1, tab == 2, tab == 3
		Motion.push({ if tab == 1 then own elseif tab == 2 then board else wall }, way)
		if tab == 1 then
			local isMph = menu.stock.settings.mph == 1
			for k, stat in Records.stats do
				values[k].Text = Records.write(stat.kind, number(stat.key), isMph)
			end
		elseif tab == 2 then
			on.list.choose(math.max(on.list.at, 1), true)
			show(on.list.at)
		else
			drawBadges()
			task.spawn(function()
				local ok, answer = pcall(function()
					return today:InvokeServer()
				end)
				if ok and type(answer) == "table" then
					got = answer
					drawBadges()
				elseif not got then
					have.Text = "CANNOT BE REACHED RIGHT NOW"
				end
			end)
		end
	end
	on.turn = turn
	on.tabs = Kit.tabs(side, TABS, Kit.MARGIN, 124, 640, 40, turn)

	local function scroll(what: any, way: number, by: number)
		local most = math.max(0, what.CanvasSize.Y.Offset - what.Size.Y.Offset)
		Style.move(what, 0.2, { CanvasPosition = Vector2.new(0, math.clamp(what.CanvasPosition.Y + way * by, 0, most)) })
		Sounds.play("hover", nil, 0.7)
	end
	function on.open()
		turn(math.max(on.tab, 1))
	end
	function on.key(key: Enum.KeyCode)
		local way, aside = Kit.way(key), Kit.side(key)
		if Kit.turn(key) ~= 0 then
			turn((on.tab - 1 + Kit.turn(key)) % #TABS + 1)
		elseif on.tab == 2 and way ~= 0 then
			choose((on.list.at - 1 + way) % #entries + 1)
		elseif on.tab == 2 and aside ~= 0 then
			scroll(list, aside, STEP * (SHOWN - 2))
		elseif on.tab == 3 and way + aside ~= 0 then
			scroll(shelf, math.sign(way + aside), BADGE * 3)
		end
	end
	return on
end

return RecordsRoom

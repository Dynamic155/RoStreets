--!strict
-- The records: a sheet with one's own numbers, and the boards with everybody's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Records = require(ReplicatedStorage:WaitForChild("Shared").Scoring.Records)
local Sounds = require("./Sounds")
local Style = require("./Style")

local RecordsRoom = {}

local Key = Enum.KeyCode
local W, H = 560, 640
local INNER = W - 64
local RIGHT = Enum.TextXAlignment.Right
local STEP, SHOWN = 34, 14 -- height of a line, and how many of a board are seen at once
local AGAIN = 20 -- s before a board is asked for once more

-- tools: screen, corner, column and hint of the menu.
function RecordsRoom.build(menu: any, tools: any)
	local on = tools.screen(menu, "Records")
	local player = Players.LocalPlayer
	local remote = ReplicatedStorage:WaitForChild("Boards") :: RemoteFunction
	local side = tools.corner(menu, on, 0, 0, 420, 720)
	Style.edge(Style.words(side, "Records", 60, Style.marker, Style.chalk, 58, 24, 400, { Rotation = -2 }), 2)
	local entries: { any } = { { name = "My stats" } }
	for _, board in Records.boards do
		table.insert(entries, { name = board.name })
	end

	local place = tools.corner(menu, on, 0, 0.5, 980, 700)
	local sheet = Style.make("Frame", place, { Position = UDim2.fromOffset(350, 30), Size = UDim2.fromOffset(W, H), BackgroundColor3 = Style.paper }) -- straight, because Roblox does not cut off a list on a crooked sheet
	Style.make("Frame", sheet, { ZIndex = 0, Position = UDim2.fromOffset(7, 8), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.shade, Rotation = -1 })
	Style.make("Frame", sheet, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.paper })
	local title = Style.words(sheet, "", 40, Style.black, Style.ink, 32, 14, 340)
	local about = Style.words(sheet, "", 18, Style.marker, Style.blue, 32, 32, INNER, { TextXAlignment = RIGHT })
	Style.make("Frame", sheet, { Position = UDim2.fromOffset(32, 68), Size = UDim2.fromOffset(INNER, 4), BackgroundColor3 = Style.ink })

	-- One's own numbers.
	local own = Style.make("Frame", sheet, { BackgroundTransparency = 1, Position = UDim2.fromOffset(32, 84), Size = UDim2.fromOffset(INNER, H - 100) })
	local values = {}
	for i, stat in Records.stats do
		local y = (i - 1) * 38
		Style.words(own, stat.name, 20, Style.bold, Style.ink, 0, y, 300)
		values[i] = Style.words(own, "", 22, Style.marker, Style.blue, 0, y, INNER, { TextXAlignment = RIGHT })
		Style.make("Frame", own, { Position = UDim2.fromOffset(0, y + 32), Size = UDim2.fromOffset(INNER, 1), BackgroundColor3 = Style.shade })
	end

	-- Everybody's.
	local board = Style.make("Frame", sheet, { BackgroundTransparency = 1, Position = UDim2.fromOffset(32, 84), Size = UDim2.fromOffset(INNER, H - 100), Visible = false })
	local list = Style.make("ScrollingFrame", board, {
		BackgroundTransparency = 1, Size = UDim2.fromOffset(INNER + 14, STEP * SHOWN), CanvasSize = UDim2.fromOffset(0, 0), ScrollBarThickness = 6, ScrollBarImageColor3 = Style.ink, ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.Never,
	})
	local lines: { any } = {}
	local function line(i: number): any
		if not lines[i] then
			local row = Style.make("Frame", list, { BackgroundTransparency = 1, BackgroundColor3 = Style.tape, Position = UDim2.fromOffset(0, (i - 1) * STEP), Size = UDim2.fromOffset(INNER, STEP - 2) })
			lines[i] = {
				row = row,
				place = Style.words(row, `{i}`, if i <= 3 then 24 else 19, if i <= 3 then Style.marker else Style.bold, if i <= 3 then Style.red else Style.ink, 6, 3, 50),
				name = Style.words(row, "", 20, Style.bold, Style.ink, 62, 3, 270, { TextTruncate = Enum.TextTruncate.AtEnd }),
				value = Style.words(row, "", 21, Style.marker, Style.blue, 0, 3, INNER - 8, { TextXAlignment = RIGHT }),
			}
			Style.make("Frame", list, { Position = UDim2.fromOffset(0, i * STEP - 2), Size = UDim2.fromOffset(INNER, 1), BackgroundColor3 = Style.shade })
		end
		return lines[i]
	end
	local note = Style.words(board, "", 24, Style.marker, Style.ink, 0, 170, INNER, { TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, Size = UDim2.fromOffset(INNER, 70) })
	-- Oneself, always in sight at the foot of the sheet.
	local foot = Style.make("Frame", board, { Position = UDim2.fromOffset(-10, STEP * SHOWN + 12), Size = UDim2.fromOffset(INNER + 20, 50), BackgroundTransparency = 1 })
	Style.strip(foot, Style.tape, 19, { Size = UDim2.fromScale(1, 1) })
	local myPlace = Style.words(foot, "", 28, Style.marker, Style.red, 18, 6, 110, { ZIndex = 2 })
	Style.words(foot, "You", 22, Style.black, Style.ink, 120, 10, 200, { ZIndex = 2 })
	local myValue = Style.words(foot, "", 24, Style.marker, Style.ink, 0, 9, INNER, { ZIndex = 2, TextXAlignment = RIGHT })
	on.title, on.values, on.lines, on.note, on.myPlace, on.myValue, on.sheetOwn, on.sheetBoard = title, values, lines, note, myPlace, myValue, own, board

	local known: { [string]: { answer: any, at: number } } = {}
	local function number(key: string): number
		local value = player:GetAttribute(key)
		return if type(value) == "number" then value else 0
	end

	local function draw(which: Records.Board, answer: any?, problem: string?)
		local isMph = menu.stock.settings.mph == 1
		local rows = if answer then answer.rows else {}
		for i, row in rows do
			local l = line(i)
			local isMe = row.id == player.UserId
			l.row.Visible = true
			l.row.BackgroundTransparency = if isMe then 0.35 else 1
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
		local which = Records.boards[i - 1]
		own.Visible, board.Visible = which == nil, which ~= nil
		title.Text = if which then which.name else "My stats"
		about.Text = if which then which.about else ""
		if not which then
			local isMph = menu.stock.settings.mph == 1
			for k, stat in Records.stats do
				values[k].Text = Records.write(stat.kind, number(stat.key), isMph)
			end
			return
		end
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
	on.list = tools.column(side, entries, 130, 34, 58, choose, function() end)
	if not menu.isTouch then
		tools.hint(tools.corner(menu, on, 0, 1, 900, 42), "Arrows: choose, scroll     B: back")
	end
	local function scroll(way: number)
		local most = math.max(0, #(if known[(Records.boards[on.list.at - 1] or { key = "" }).key] then known[Records.boards[on.list.at - 1].key].answer.rows else {}) - SHOWN) * STEP
		Style.move(list, 0.2, { CanvasPosition = Vector2.new(0, math.clamp(list.CanvasPosition.Y + way * STEP * (SHOWN - 2), 0, most)) })
		Sounds.play("hover", nil, 0.7)
	end
	function on.open()
		on.list.choose(if on.list.at > 0 then on.list.at else 1, true)
		show(on.list.at)
	end
	function on.key(key: Enum.KeyCode)
		local n = #entries
		if key == Key.Down or key == Key.S or key == Key.DPadDown then
			choose(on.list.at % n + 1)
		elseif key == Key.Up or key == Key.W or key == Key.DPadUp then
			choose((on.list.at - 2) % n + 1)
		elseif key == Key.Right or key == Key.D or key == Key.DPadRight then
			scroll(1)
		elseif key == Key.Left or key == Key.A or key == Key.DPadLeft then
			scroll(-1)
		elseif key == Key.Escape or key == Key.Backspace or key == Key.ButtonB then
			menu:go("Main", true)
		end
	end
	return on
end

return RecordsRoom

--!strict
-- What there is to do today, and the badges: a sheet by the calendar.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Badges = require(Shared.Scoring.Badges)
local Daily = require(Shared.Scoring.Daily)
local Sounds = require("./Sounds")
local Style = require("./Style")

local TodayRoom = {}

local Key = Enum.KeyCode
local W, H = 560, 640
local INNER = W - 64
local RIGHT = Enum.TextXAlignment.Right
local STEP, SHOWN = 50, 10

-- tools: screen, corner, column and hint of the menu.
function TodayRoom.build(menu: any, tools: any)
	local on = tools.screen(menu, "Today")
	local player = Players.LocalPlayer
	local remote = ReplicatedStorage:WaitForChild("Today") :: RemoteFunction
	local side = tools.corner(menu, on, 0, 0, 420, 720)
	Style.edge(Style.words(side, "Today", 60, Style.marker, Style.chalk, 58, 24, 400, { Rotation = -2 }), 2)

	local place = tools.corner(menu, on, 0, 0.5, 980, 700)
	local sheet = Style.make("Frame", place, { Position = UDim2.fromOffset(350, 30), Size = UDim2.fromOffset(W, H), BackgroundColor3 = Style.paper })
	Style.make("Frame", sheet, { ZIndex = 0, Position = UDim2.fromOffset(7, 8), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.shade, Rotation = -1 })
	Style.make("Frame", sheet, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.paper })
	local title = Style.words(sheet, "", 40, Style.black, Style.ink, 32, 14, 340)
	local about = Style.words(sheet, "", 18, Style.marker, Style.blue, 32, 32, INNER, { TextXAlignment = RIGHT })
	Style.make("Frame", sheet, { Position = UDim2.fromOffset(32, 68), Size = UDim2.fromOffset(INNER, 4), BackgroundColor3 = Style.ink })

	-- The three jobs.
	local jobs = Style.make("Frame", sheet, { BackgroundTransparency = 1, Position = UDim2.fromOffset(32, 92), Size = UDim2.fromOffset(INNER, H - 110) })
	local rows: { any } = {}
	for i = 1, 3 do
		local y = (i - 1) * 104
		local name = Style.words(jobs, "", 26, Style.bold, Style.ink, 0, y, 380)
		local cash = Style.words(jobs, "", 26, Style.marker, Style.blue, 0, y, INNER, { TextXAlignment = RIGHT })
		local back = Style.make("Frame", jobs, { Position = UDim2.fromOffset(0, y + 42), Size = UDim2.fromOffset(INNER, 14), BackgroundColor3 = Style.shade })
		local fill = Style.make("Frame", back, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Style.tape })
		local count = Style.words(jobs, "", 17, Style.text, Style.ink, 0, y + 60, INNER)
		rows[i] = { name = name, cash = cash, fill = fill, count = count }
	end
	Style.make("Frame", jobs, { Position = UDim2.fromOffset(0, 318), Size = UDim2.fromOffset(INNER, 3), BackgroundColor3 = Style.ink })
	Style.words(jobs, "All three", 24, Style.black, Style.ink, 0, 332, 300)
	Style.words(jobs, `+${Style.count(Daily.ALL)}`, 26, Style.marker, Style.red, 0, 330, INNER, { TextXAlignment = RIGHT })
	local streak = Style.words(jobs, "", 22, Style.marker, Style.ink, 0, 400, INNER)
	Style.words(jobs, "Come back tomorrow and it pays more, up to seven days in a row", 18, Style.text, Style.ink, 0, 432, INNER)

	-- The badges.
	local wall = Style.make("Frame", sheet, { BackgroundTransparency = 1, Position = UDim2.fromOffset(32, 84), Size = UDim2.fromOffset(INNER, H - 100), Visible = false })
	local list = Style.make("ScrollingFrame", wall, {
		BackgroundTransparency = 1, Size = UDim2.fromOffset(INNER + 14, STEP * SHOWN + 30), CanvasSize = UDim2.fromOffset(0, #Badges.list * STEP), ScrollBarThickness = 6, ScrollBarImageColor3 = Style.ink, ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.Never,
	})
	local lines: { any } = {}
	for i, badge in Badges.list do
		local y = (i - 1) * STEP
		local mark = Style.make("Frame", list, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(16, y + 23), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = Style.shade, Rotation = 45 })
		local name = Style.words(list, badge.name, 21, Style.bold, Style.ink, 42, y + 1, 300)
		Style.words(list, badge.about, 16, Style.text, Style.ink, 42, y + 24, 330)
		local value = Style.words(list, "", 20, Style.marker, Style.blue, 0, y + 10, INNER - 8, { TextXAlignment = RIGHT })
		Style.make("Frame", list, { Position = UDim2.fromOffset(0, y + STEP - 2), Size = UDim2.fromOffset(INNER, 1), BackgroundColor3 = Style.shade })
		lines[i] = { mark = mark, name = name, value = value }
	end
	on.rows, on.lines, on.title, on.jobs, on.wall, on.streak = rows, lines, title, jobs, wall, streak

	local known: any = nil
	local function draw()
		local answer = known
		local which = on.list.at
		jobs.Visible, wall.Visible = which == 1, which == 2
		title.Text = if which == 1 then "Jobs of the day" else "Badges"
		if not answer then
			about.Text = "Looking it up"
			return
		end
		if which == 1 then
			local left = Daily.left(answer.now + os.clock() - answer.at)
			about.Text = `new ones in {math.floor(left / 3600)} h {math.floor(left % 3600 / 60)} min`
			for i, task in Daily.tasks(answer.daily.day) do
				local row, done = rows[i], answer.daily.done[i]
				local isDone = answer.daily.isPaid[i]
				row.name.Text = task.name
				row.cash.Text = if isDone then "done" else `+${Style.count(task.cash)}`
				row.cash.TextColor3 = if isDone then Style.red else Style.blue
				row.fill.Size = UDim2.fromScale(math.clamp(done / task.goal, 0, 1), 1)
				row.count.Text = `{Style.count(done)} of {Style.count(task.goal)}`
			end
			streak.Text = if answer.streak > 1 then `{answer.streak} days in a row` else "First day"
		else
			local have = 0
			for i, badge in Badges.list do
				local line, isMine = lines[i], answer.badges[badge.id] == true
				have += if isMine then 1 else 0
				local at = if badge.key == "cars" then answer.cars else player:GetAttribute(badge.key)
				line.mark.BackgroundColor3 = if isMine then Style.red else Style.shade
				line.name.TextTransparency = if isMine then 0 else 0.35
				line.value.Text = if isMine then "got it" else `{Style.count(math.min(if type(at) == "number" then at else 0, badge.goal))} / {Style.count(badge.goal)}`
			end
			about.Text = `{have} of {#Badges.list}`
		end
	end
	local function choose(i: number)
		if on.list.choose(i) then
			draw()
		end
	end
	on.list = tools.column(side, { { name = "Jobs" }, { name = "Badges" } }, 130, 34, 58, choose, function() end)
	if not menu.isTouch then
		tools.hint(tools.corner(menu, on, 0, 1, 900, 42), "Arrows: choose, scroll     B: back")
	end
	function on.open()
		on.list.choose(if on.list.at > 0 then on.list.at else 1, true)
		draw()
		task.spawn(function()
			local ok, answer = pcall(function()
				return remote:InvokeServer()
			end)
			if ok and type(answer) == "table" then
				answer.at = os.clock()
				known = answer
				draw()
			elseif not known then
				about.Text = "Cannot be reached right now"
			end
		end)
	end
	function on.key(key: Enum.KeyCode)
		if key == Key.Down or key == Key.S or key == Key.DPadDown or key == Key.Up or key == Key.W or key == Key.DPadUp then
			choose(3 - on.list.at)
		elseif key == Key.Right or key == Key.D or key == Key.DPadRight or key == Key.Left or key == Key.A or key == Key.DPadLeft then
			local way = if key == Key.Right or key == Key.D or key == Key.DPadRight then 1 else -1
			Style.move(list, 0.2, { CanvasPosition = Vector2.new(0, math.clamp(list.CanvasPosition.Y + way * STEP * 5, 0, math.max(0, #Badges.list * STEP - STEP * SHOWN))) })
			Sounds.play("hover", nil, 0.7)
		elseif key == Key.Escape or key == Key.Backspace or key == Key.B or key == Key.ButtonB then
			menu:go("Main", true)
		end
	end
	return on
end

return TodayRoom

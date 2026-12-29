--!strict
-- The jobs of the day: three of them, how far each has come, and what doing all of them pays.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Daily = require(Shared.Scoring.Daily)
local Kit = require("./Kit")
local Style = require("./Style")

local TodayRoom = {}

local W, STEP = 640, 106

-- tools: screen and corner of the menu.
function TodayRoom.build(menu: any, tools: any)
	local on = tools.screen(menu, "Today", { group = "Missions", keys = { { { "1", "2" }, "Tab" }, { { "B" }, "Back" } }, shade = 0.75 })
	local remote = ReplicatedStorage:WaitForChild("Today") :: RemoteFunction
	local side = tools.corner(menu, on, 0, 0, 760, 720)
	local panel = Kit.panel(side, Kit.MARGIN, 122, W, 532)
	local title = Kit.heading(panel, "Jobs of the day", 26, 16, 32)
	local about = Style.words(panel, "", 19, Style.text, Style.grey, 300, 24, W - 328, { TextXAlignment = Kit.RIGHT, ZIndex = 4 })
	Kit.rule(panel, 26, 64, W - 52)
	local rows: { any } = {}
	for i = 1, 3 do
		local y = 80 + (i - 1) * STEP
		local name = Style.words(panel, "", 25, Style.bold, Style.chalk, 28, y, 440, { ZIndex = 4 })
		local cash = Style.words(panel, "", 25, Style.bold, Style.accent, 28, y, W - 56, { TextXAlignment = Kit.RIGHT, ZIndex = 4 })
		local bar = Kit.bar(panel, 28, y + 38, W - 56, 10)
		local count = Style.words(panel, "", 18, Style.text, Style.grey, 28, y + 54, 400, { ZIndex = 4 })
		rows[i] = { name = name, cash = cash, fill = bar.fill, count = count }
		Kit.rule(panel, 26, y + 88, W - 52)
	end
	Style.words(panel, "ALL THREE", 25, Style.bold, Style.chalk, 28, 400, 300, { ZIndex = 4 })
	Style.words(panel, `+${Style.count(Daily.ALL)}`, 25, Style.bold, Style.accent, 28, 400, W - 56, { TextXAlignment = Kit.RIGHT, ZIndex = 4 })
	Style.words(panel, "Any run counts. Come back tomorrow and it pays more, up to seven days in a row", 18, Style.text, Style.grey, 28, 432, W - 56, { ZIndex = 4 })
	Kit.icon(panel, "calendar", 28, 478, 26, Style.accent, { ZIndex = 4 })
	local streak = Style.words(panel, "", 22, Style.bold, Style.chalk, 64, 477, 400, { ZIndex = 4 })
	on.rows, on.title, on.streak = rows, title, streak

	local known: any = nil
	local function draw()
		local answer = known
		if not answer then
			about.Text = "Looking it up"
			return
		end
		local left = Daily.left(answer.now + os.clock() - answer.at)
		about.Text = `new ones in {math.floor(left / 3600)} h {math.floor(left % 3600 / 60)} min`
		for i, task in Daily.tasks(answer.daily.day) do
			local row, done = rows[i], answer.daily.done[i]
			local isDone = answer.daily.isPaid[i]
			row.name.Text = task.name
			row.cash.Text = if isDone then "DONE" else `+${Style.count(task.cash)}`
			row.fill.Size = UDim2.fromScale(math.clamp(done / task.goal, 0, 1), 1)
			row.count.Text = `{Style.count(done)} of {Style.count(task.goal)}`
		end
		streak.Text = if answer.streak > 1 then `{answer.streak} days in a row` else "First day"
	end
	function on.open()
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
	return on
end

return TodayRoom

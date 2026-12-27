--!strict
-- How to play: the book on the shelf. Chapters on the left, a page on the right, and the driving lesson once more.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Guide = require(ReplicatedStorage:WaitForChild("Shared").Scoring.Guide)
local Style = require("./Style")

local GuideRoom = {}

local Key = Enum.KeyCode
local W, H = 580, 640
local INNER = W - 64
local LINES, STEP = 6, 90
local RIGHT = Enum.TextXAlignment.Right

-- tools: screen, corner, column and hint of the menu.
function GuideRoom.build(menu: any, tools: any)
	local on = tools.screen(menu, "Guide")
	local side = tools.corner(menu, on, 0, 0, 420, 720)
	Style.edge(Style.words(side, "How to play", 52, Style.marker, Style.chalk, 58, 28, 400, { Rotation = -2 }), 2)
	local place = tools.corner(menu, on, 0, 0.5, 980, 700)
	local sheet = Style.make("Frame", place, { Position = UDim2.fromOffset(370, 30), Size = UDim2.fromOffset(W, H), BackgroundColor3 = Style.paper })
	Style.make("Frame", sheet, { ZIndex = 0, Position = UDim2.fromOffset(7, 8), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.shade, Rotation = -1 })
	Style.make("Frame", sheet, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.paper })
	local title = Style.words(sheet, "", 40, Style.black, Style.ink, 32, 14, 400)
	local page = Style.words(sheet, "", 18, Style.marker, Style.blue, 32, 32, INNER, { TextXAlignment = RIGHT })
	Style.make("Frame", sheet, { Position = UDim2.fromOffset(32, 68), Size = UDim2.fromOffset(INNER, 4), BackgroundColor3 = Style.ink })
	local lines: { any } = {}
	for i = 1, LINES do
		local y = 84 + (i - 1) * STEP
		lines[i] = {
			name = Style.words(sheet, "", 22, Style.bold, Style.ink, 32, y, 330),
			key = Style.words(sheet, "", 22, Style.marker, Style.red, 32, y, INNER, { TextXAlignment = RIGHT }),
			text = Style.words(sheet, "", 20, Style.text, Style.ink, 32, y + 28, INNER, { TextWrapped = true, Size = UDim2.fromOffset(INNER, 46), TextYAlignment = Enum.TextYAlignment.Top }),
		}
	end
	on.title, on.lines = title, lines

	local function draw()
		local chapter = Guide[on.list.at]
		if not chapter then
			return
		end
		local isPad = UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1
		title.Text = chapter.title
		page.Text = `{on.list.at} of {#Guide}`
		for i, line in lines do
			local entry = chapter.lines[i]
			line.name.Text = if entry then entry.name else ""
			line.text.Text = if entry then entry.text else ""
			line.key.Text = if not entry then "" elseif menu.isTouch then entry.touch or "" elseif isPad then entry.pad or "" else entry.key or ""
		end
	end
	local function choose(i: number)
		if on.list.choose(i) then
			draw()
		end
	end
	local function learn()
		menu.learn()
		menu:drive()
	end
	local entries = {}
	for i, chapter in Guide do
		entries[i] = { name = chapter.name }
	end
	table.insert(entries, { name = "Teach me", note = "on the road" })
	on.list = tools.column(side, entries, 116, 32, 50, choose, function(i: number)
		if i > #Guide then
			learn()
		end
	end)
	if not menu.isTouch then
		tools.hint(tools.corner(menu, on, 0, 1, 900, 42), "Arrows: turn the page     B: back")
	end
	function on.open()
		on.list.choose(1, true)
		draw()
	end
	function on.key(key: Enum.KeyCode)
		local way = if key == Key.Down or key == Key.S or key == Key.DPadDown or key == Key.Right or key == Key.D or key == Key.DPadRight then 1
			elseif key == Key.Up or key == Key.W or key == Key.DPadUp or key == Key.Left or key == Key.A or key == Key.DPadLeft then -1
			else 0
		if way ~= 0 then
			choose((on.list.at - 1 + way) % #entries + 1)
		elseif (key == Key.Return or key == Key.Space or key == Key.ButtonA) and on.list.at > #Guide then
			learn()
		elseif key == Key.Escape or key == Key.Backspace or key == Key.B or key == Key.ButtonB then
			menu:go("Play", true)
		end
	end
	return on
end

return GuideRoom

--!strict
-- How to play: the book on the shelf. Chapters on the left, a page on the right, and the driving lesson once more.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Guide = require(ReplicatedStorage:WaitForChild("Shared").Scoring.Guide)
local Kit = require("./Kit")
local Style = require("./Style")

local GuideRoom = {}

local W, LINES = 640, 6

-- tools: screen and corner of the menu.
function GuideRoom.build(menu: any, tools: any)
	local on = tools.screen(menu, "Guide", { title = "How to play", keys = { { { "^", "v" }, "Chapter" }, { { "Enter" }, "Teach me" }, { { "B" }, "Back" } } })
	local side = tools.corner(menu, on, 0, 0, 940, 720)
	local step = math.min(46, math.floor(430 / #Guide))
	Kit.panel(side, Kit.MARGIN, 122, 208, 532)
	local panel = Kit.panel(side, 264, 122, W, 532)
	local title = Kit.heading(panel, "", 24, 12, 32)
	Kit.rule(panel, 24, 56, W - 48)
	local lines: { any } = {}
	for i = 1, LINES do
		local y = 62 + (i - 1) * 78
		lines[i] = {
			name = Style.words(panel, "", 22, Style.bold, Style.chalk, 26, y, 400, { ZIndex = 4 }),
			key = Style.words(panel, "", 21, Style.bold, Style.accent, 26, y, W - 52, { TextXAlignment = Kit.RIGHT, ZIndex = 4 }),
			text = Style.words(panel, "", 19, Style.text, Style.grey, 26, y + 26, W - 52, { TextWrapped = true, Size = UDim2.fromOffset(W - 52, 48), TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 4 }),
		}
	end
	on.title, on.lines = title, lines

	local function draw()
		local chapter = Guide[on.list.at]
		local isPad = UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1
		title.Text = chapter.title:upper()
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
	on.list = Kit.rail(side, entries, Kit.MARGIN + 7, 130, 194, #entries * step, step, choose)
	-- The driving lesson once more, on the road.
	Kit.button(side, "Teach me", Kit.MARGIN + 12, 596, 184, 44, "main", learn)
	function on.open()
		on.list.choose(1, true)
		draw()
	end
	function on.key(key: Enum.KeyCode)
		local way = Kit.way(key) + Kit.side(key)
		if way ~= 0 then
			choose((on.list.at - 1 + way) % #Guide + 1)
		elseif Kit.isTake(key) then
			learn()
		end
	end
	return on
end

return GuideRoom

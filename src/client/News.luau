--!strict
-- Good news, one after another: a paper tag that drops in at the top of whatever is on the screen.
local Players = game:GetService("Players")
local Sounds = require("./Sounds")
local Style = require("./Style")

local News = {}

export type Item = { kind: string, name: string, cash: number }

local TITLES: { [string]: string } = { badge = "Badge", task = "Job of the day", gift = "Welcome back", lesson = "First drive", owner = "On this server" }
local STAYS = 3.4 -- s
local queue: { Item } = {}
local isShowing = false
local gui: any, tag: any, kind: any, name: any, cash: any = nil, nil, nil, nil, nil

local function build()
	gui = Style.screen("News", 40)
	tag = Style.make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -140), Size = UDim2.fromOffset(440, 78), BackgroundColor3 = Style.paper, Rotation = -1 })
	Style.fit(gui, tag)
	Style.make("Frame", tag, { ZIndex = 0, Position = UDim2.fromOffset(5, 6), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.shade, Rotation = 0.8 })
	Style.make("Frame", tag, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.paper })
	Style.make("Frame", tag, { Position = UDim2.fromOffset(16, 32), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Style.ink, Rotation = 45 })
	kind = Style.words(tag, "", 18, Style.marker, Style.red, 46, 8, 260)
	name = Style.words(tag, "", 25, Style.black, Style.ink, 46, 32, 290, { TextTruncate = Enum.TextTruncate.AtEnd })
	cash = Style.words(tag, "", 28, Style.marker, Style.blue, 0, 22, 420, { TextXAlignment = Enum.TextXAlignment.Right })
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function run()
	if isShowing then
		return
	end
	isShowing = true
	while #queue > 0 do
		local item = table.remove(queue, 1) :: Item
		kind.Text = TITLES[item.kind] or item.kind
		name.Text = item.name
		cash.Text = if item.cash > 0 then `+${Style.count(item.cash)}` else ""
		-- During the lesson its card hangs up there, and the clock of a run against it.
		local modes = gui.Parent:FindFirstChild("ModeHud")
		local down = if gui.Parent:FindFirstChild("FirstDrive") or (modes and modes.Enabled) then 236 else 22
		Style.move(tag, 0.45, { Position = UDim2.new(0.5, 0, 0, down) }, Enum.EasingStyle.Back)
		Sounds.play("buy", nil, 0.7)
		task.wait(STAYS)
		Style.move(tag, 0.3, { Position = UDim2.new(0.5, 0, 0, -140) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.wait(0.4)
	end
	isShowing = false
end

function News.show(item: Item)
	if not gui then
		build()
	end
	table.insert(queue, item)
	task.spawn(run)
end

return News

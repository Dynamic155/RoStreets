--!strict
-- The phone of the smallest odd-job company in town: who has written, what they want, and the button to take the job.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Jobs = require(Shared.Story.Jobs)
local People = require(Shared.Story.People)
local NightHud = require("./NightHud")
local Portrait = require("./Portrait")
local Sounds = require("./Sounds")
local StoryLine = require("./StoryLine")
local Style = require("./Style")

local StoryRoom = {}

local Key = Enum.KeyCode
local rgb = Color3.fromRGB
local CENTER = Enum.TextXAlignment.Center
local CASE, PAGE, PINK, GOLD, LILAC, GONE = rgb(58, 50, 74), rgb(250, 243, 250), rgb(255, 104, 136), rgb(255, 190, 60), rgb(236, 226, 246), rgb(212, 204, 216)
local WHITE = Color3.new(1, 1, 1)
local CARD, STEP = 78, 86
local WIDE, TALL = 420, 660 -- of the phone
local TEXT, LINE = 19, 21

local function round(target: any, by: number): any
	Style.make("UICorner", target, { CornerRadius = UDim.new(0, by) })
	return target
end

-- How many lines words take in so much room, and how wide the longest is. Letters are counted a little too wide.
function StoryRoom.wrap(text: string, room: number, size: number): (number, number)
	local function wide(s: string): number
		local sum = 0
		for c in s:gmatch(".") do
			sum += if c:find("[%u%d@&%?]") then 0.60 elseif c:find("[mw]") then 0.70 elseif c:find("[ijlt%.,'!%s:]") then 0.27 else 0.485
		end
		return sum * size
	end
	local lines, at, most = 1, 0, 0
	for word in text:gmatch("%S+") do
		local w = wide(word)
		if at > 0 and at + wide(" ") + w > room then
			lines += 1
			at = w
		else
			at += (if at > 0 then wide(" ") else 0) + w
		end
		most = math.max(most, at)
	end
	return lines, most
end

-- tools: screen, corner, column and hint of the menu.
function StoryRoom.build(menu: any, tools: any)
	local on = tools.screen(menu, "Story")
	local side = tools.corner(menu, on, 0, 0, 480, 720)
	Style.edge(Style.words(side, "Night Shift", 56, Style.marker, Style.chalk, 40, 22, 420, { Rotation = -2 }), 2)
	local total = Style.words(side, "", 21, Style.bold, Style.chalk, 46, 92, 400)
	Style.edge(total)
	local rows: { any } = {}
	local choose: (number, boolean?) -> ()
	for i, job in Jobs.list do
		local card = round(Style.make("TextButton", side, { Position = UDim2.fromOffset(40, 128 + (i - 1) * STEP), Size = UDim2.fromOffset(400, CARD), BackgroundTransparency = 0, BackgroundColor3 = PAGE }), 22)
		local c = People[job.who].color
		local face = Portrait.new(card, job.who, 58, { Position = UDim2.fromOffset(10, 10), BackgroundColor3 = rgb(c[1], c[2], c[3]) })
		local lock = round(Style.make("Frame", card, { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(58, 58), BackgroundColor3 = GONE }), 99)
		Style.words(lock, "?", 36, Style.black, WHITE, 0, 8, 58, { TextXAlignment = CENTER })
		local name = Style.words(card, "", 23, Style.black, Style.ink, 82, 10, 210)
		local short = Style.words(card, "", 18, Style.text, Style.ink, 82, 40, 230)
		local stars = {}
		for k = 1, 3 do
			local box, paint = NightHud.star(card, 400 - 92 + (k - 1) * 30, 39, 28, 1)
			stars[k] = { box = box, paint = paint }
		end
		local new = round(Style.make("Frame", card, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 6, 0, -8), Size = UDim2.fromOffset(54, 26), BackgroundColor3 = PINK, Rotation = 6, ZIndex = 3 }), 13)
		Style.words(new, "new!", 17, Style.black, WHITE, 0, 2, 54, { TextXAlignment = CENTER, ZIndex = 4 })
		card.Activated:Connect(function()
			choose(i)
		end)
		rows[i] = { card = card, face = face, lock = lock, name = name, short = short, stars = stars, new = new }
	end

	-- The phone itself.
	local place = tools.corner(menu, on, 0, 0.5, 940, 700)
	local phone = round(Style.make("Frame", place, { Position = UDim2.fromOffset(486, 20), Size = UDim2.fromOffset(WIDE, TALL), BackgroundColor3 = CASE }), 44)
	-- Two round ears, because the boss chose it.
	for _, x in { 78, WIDE - 78 } do
		round(Style.make("Frame", phone, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, 8), Size = UDim2.fromOffset(62, 62), Rotation = 45, BackgroundColor3 = CASE, ZIndex = 0 }), 14)
	end
	local page = round(Style.make("Frame", phone, { Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(WIDE - 28, TALL - 28), BackgroundColor3 = PAGE }), 32)
	local W = WIDE - 28
	local head = Style.make("Frame", page, { Size = UDim2.fromOffset(W, 78), BackgroundColor3 = LILAC, ZIndex = 3 })
	round(head, 32)
	local who = Style.words(head, "", 25, Style.black, Style.ink, 86, 12, 280, { ZIndex = 4 })
	local about = Style.words(head, "", 17, Style.text, Style.ink, 86, 42, 290, { ZIndex = 4 })
	local chat = Style.make("ScrollingFrame", page, {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 84), Size = UDim2.fromOffset(W, 442), ScrollBarThickness = 4, ScrollBarImageColor3 = CASE, ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.Never, CanvasSize = UDim2.fromOffset(0, 442),
	})
	local ask = Style.words(page, "", 18, Style.bold, Style.ink, 0, 532, W, { TextXAlignment = CENTER })
	local go = round(Style.make("TextButton", page, { Position = UDim2.fromOffset(36, 564), Size = UDim2.fromOffset(W - 72, 54), BackgroundTransparency = 0, BackgroundColor3 = PINK }), 27)
	local goes = Style.words(go, "Take the job", 26, Style.black, WHITE, 0, 10, W - 72, { TextXAlignment = CENTER })
	on.rows, on.chat, on.go, on.phone = rows, chat, go, phone

	local done: { [string]: number } = {}
	local at, shows, known = 0, 0, false
	local headFace: any = nil

	-- One bubble. Returns how far down it reaches.
	local function bubble(line: Jobs.Line, y: number): number
		local isYou = line.who == "you"
		local x = if isYou then 0 else 54
		if not isYou then
			local c = People[line.who].color
			Portrait.new(chat, line.who, 38, { Position = UDim2.fromOffset(10, y), BackgroundColor3 = rgb(c[1], c[2], c[3]) })
		end
		local made: any
		local bottom: number
		if line.face then
			-- A sticker.
			local c = People[line.who].color
			made = round(Style.make("Frame", chat, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(112, 112), BackgroundColor3 = WHITE }), 99)
			local _, look = Portrait.new(made, line.who, 104, { Position = UDim2.fromOffset(4, 4), BackgroundColor3 = rgb(c[1], c[2], c[3]) })
			look(line.face)
			bottom = y + 112 + 9
		else
			local text = line.text or ""
			local lines, wide = StoryRoom.wrap(text, 256, TEXT)
			local w, h = math.min(wide * 1.06, 262) + 34, lines * LINE + 18
			local c = People[line.who]
			made = round(Style.make("Frame", chat, { Position = UDim2.fromOffset(if isYou then W - w - 14 else x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = if isYou then PINK else rgb(c.color[1], c.color[2], c.color[3]) }), 18)
			Style.words(made, text, TEXT, Style.bold, if isYou then WHITE else Style.ink, 16, 8, w - 24, { Size = UDim2.fromOffset(w - 24, h - 14), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Center })
			bottom = y + h + 9
		end
		local scale = Style.make("UIScale", made, { Scale = 0.6 })
		Style.move(scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
		return bottom
	end

	-- Writes the whole chat, one after the other if it is new.
	local function write(job: Jobs.Job, isSlow: boolean)
		shows += 1
		local mine = shows
		for _, child in chat:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		chat.CanvasPosition = Vector2.zero
		chat.CanvasSize = UDim2.fromOffset(0, 442)
		task.spawn(function()
			local y = 10
			for i, line in job.chat do
				if isSlow and i > 1 then
					task.wait(0.45 + #(line.text or "") * 0.016)
				end
				if shows ~= mine then
					return
				end
				y = bubble(line, y)
				chat.CanvasSize = UDim2.fromOffset(0, math.max(442, y + 8))
				local down = Vector2.new(0, math.max(0, y + 8 - 442))
				if isSlow then
					Sounds.play("tick", nil, 0.6, if line.who == "you" then 1.1 else 1.35)
					Style.move(chat, 0.2, { CanvasPosition = down })
				else
					chat.CanvasPosition = down
				end
			end
		end)
	end

	local function draw()
		local sum = Jobs.stars(done)
		total.Text = if known then `{sum} of {#Jobs.list * 3} stars` else "Looking for signal"
		for i, job in Jobs.list do
			local row, isOpen, have = rows[i], Jobs.isOpen(done, job.id), done[job.id] or 0
			row.face.Visible, row.lock.Visible = isOpen, not isOpen
			row.name.Text = if isOpen then People[job.who].name else "Unknown number"
			row.short.Text = if isOpen then job.short elseif sum < job.needs then `rings at {job.needs} stars` else "rings after the one above"
			row.name.TextTransparency, row.short.TextTransparency = if isOpen then 0 else 0.45, if isOpen then 0 else 0.35
			for k, star in row.stars do
				star.box.Visible = isOpen
				star.paint(if k <= have then GOLD else GONE)
			end
			row.new.Visible = known and isOpen and have == 0
			row.card.BackgroundColor3 = if i == at then rgb(255, 222, 150) elseif isOpen then PAGE else rgb(226, 220, 230)
		end
	end

	function choose(i: number, isQuiet: boolean?)
		local job = Jobs.list[i]
		if not Jobs.isOpen(done, job.id) then
			Sounds.play("no")
			return
		end
		if i == at then
			return
		end
		at = i
		if not isQuiet then
			Sounds.play("click")
		end
		local person = People[job.who]
		who.Text, about.Text = person.name, person.about
		if headFace then
			headFace:Destroy()
		end
		local face, look = Portrait.new(head, job.who, 60, { Position = UDim2.fromOffset(16, 9), ZIndex = 4, BackgroundColor3 = rgb(person.color[1], person.color[2], person.color[3]) })
		headFace = face
		look("happy")
		local km = string.format("%.1f km", job.metres / 1000)
		if menu.stock.settings.mph == 1 then
			km = string.format("%.1f mi", job.metres / 1609.344)
		end
		ask.Text = `{job.kind}, {km}, up to ${Style.count(job.cash)}`
		goes.Text = if job.kind == "Race" then "Bring it on" elseif (done[job.id] or 0) > 0 then "Take it again" else "Take the job"
		write(job, (done[job.id] or 0) == 0)
		draw()
	end
	local function take()
		local job = Jobs.list[at]
		if job and known then
			Sounds.play("buy")
			menu:drive("Story", job.id)
		else
			Sounds.play("no")
		end
	end
	go.Activated:Connect(take)
	if not menu.isTouch then
		tools.hint(tools.corner(menu, on, 0, 1, 900, 42), "Arrows: who     Enter: take the job     B: back")
	end
	-- The newest one that is still to be done, or the first with stars left.
	local function newest(): number
		local best = 1
		for i, job in Jobs.list do
			if Jobs.isOpen(done, job.id) and (done[job.id] or 0) == 0 then
				best = i
			end
		end
		return best
	end
	function on.open()
		draw()
		task.spawn(function()
			local answer = StoryLine.ask("look")
			if type(answer) == "table" then
				done, known = answer.done, true
				at = 0
				if menu.room == "Story" then
					choose(newest(), true)
				end
			elseif not known then
				total.Text = "No signal right now"
			end
		end)
	end
	function on.close()
		shows += 1
		at = 0
	end
	function on.key(key: Enum.KeyCode)
		if key == Key.Down or key == Key.S or key == Key.DPadDown or key == Key.Up or key == Key.W or key == Key.DPadUp then
			local way = if key == Key.Down or key == Key.S or key == Key.DPadDown then 1 else -1
			local i = at + way
			if Jobs.list[i] and Jobs.isOpen(done, Jobs.list[i].id) then
				choose(i)
			end
		elseif key == Key.Return or key == Key.Space or key == Key.ButtonA then
			take()
		elseif key == Key.Escape or key == Key.Backspace or key == Key.ButtonB then
			menu:go("Solo", true)
		end
	end
	return on
end

return StoryRoom

--!strict
-- What came in for the smallest odd-job company in town: who has rung, what they want, and the button to take the job.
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
local RIGHT = Enum.TextXAlignment.Right
local GOLD, SLIP = rgb(238, 176, 52), rgb(246, 243, 233)
local STEP, FIRST = 82, 134
local W, H = 500, 660 -- of the sheet
local INNER, ROOM = W - 64, 386 -- and of what is on it; ROOM is how high the chat is
local TEXT, LINE = 20, 21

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
	Style.edge(Style.words(side, "Night Shift", 60, Style.marker, Style.chalk, 58, 24, 420, { Rotation = -2 }), 2)
	local total = Style.words(side, "", 21, Style.marker, Style.tape, 64, 96, 400, { Rotation = -1 })
	Style.edge(total)
	-- Who has rung: a snapshot each, with the tape behind the one that is being read.
	local tape = Style.strip(side, Style.tape, 12, { Position = UDim2.fromOffset(42, FIRST), Size = UDim2.fromOffset(424, STEP - 6), Rotation = -0.6, Visible = false })
	local rows: { any } = {}
	local choose: (number, boolean?) -> ()
	for i, job in Jobs.list do
		local card = Style.make("TextButton", side, { Position = UDim2.fromOffset(58, FIRST + (i - 1) * STEP), Size = UDim2.fromOffset(400, STEP - 6), ZIndex = 2 })
		local tilt = if i % 2 == 0 then 2.5 else -3
		local face = Portrait.photo(card, job.who, 52, People[job.who].color, { Position = UDim2.fromOffset(6, 6), Rotation = tilt, ZIndex = 4 })
		local lock = Style.make("Frame", card, { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(60, 64), Rotation = tilt, BackgroundColor3 = Style.shade, ZIndex = 3 })
		Style.words(lock, "?", 38, Style.marker, Style.ink, 0, 8, 60, { TextXAlignment = Enum.TextXAlignment.Center, TextTransparency = 0.35, ZIndex = 4 })
		local name = Style.words(card, "", 30, Style.black, Style.chalk, 84, 6, 220, { ZIndex = 3 })
		local short = Style.words(card, "", 18, Style.bold, Style.chalk, 84, 42, 240, { ZIndex = 3 })
		local edges = { Style.edge(name), Style.edge(short) }
		local stars = {}
		for k = 1, 3 do
			local box, paint = NightHud.star(card, 326 + (k - 1) * 29, 38, 28, 4)
			stars[k] = { box = box, paint = paint }
		end
		local new = Style.words(card, "new", 26, Style.marker, Style.red, 330, 18, 80, { Rotation = -8, ZIndex = 5 })
		Style.make("UIStroke", new, { Color = Style.chalk, Thickness = 2 })
		card.Activated:Connect(function()
			choose(i)
		end)
		rows[i] = { card = card, face = face, lock = lock, name = name, short = short, stars = stars, new = new, edges = edges }
	end

	-- The sheet with the messages.
	local place = tools.corner(menu, on, 0, 0.5, 1000, 700)
	local sheet = Style.make("Frame", place, { Position = UDim2.fromOffset(480, 20), Size = UDim2.fromOffset(W, H), BackgroundColor3 = Style.paper })
	Style.make("Frame", sheet, { ZIndex = 0, Position = UDim2.fromOffset(7, 8), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.shade, Rotation = -1 })
	Style.make("Frame", sheet, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.paper })
	local head = Style.make("Frame", sheet, { BackgroundTransparency = 1, Size = UDim2.fromOffset(W, 92), ZIndex = 3 })
	local who = Style.words(head, "", 38, Style.black, Style.ink, 124, 12, 330, { ZIndex = 4 })
	local about = Style.words(head, "", 18, Style.marker, Style.blue, 124, 56, 350, { ZIndex = 4 })
	Style.make("Frame", sheet, { Position = UDim2.fromOffset(32, 90), Size = UDim2.fromOffset(INNER, 4), BackgroundColor3 = Style.ink, ZIndex = 2 })
	local chat = Style.make("ScrollingFrame", sheet, {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(32, 98), Size = UDim2.fromOffset(INNER, ROOM), ScrollBarThickness = 5, ScrollBarImageColor3 = Style.ink, ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.Never, CanvasSize = UDim2.fromOffset(0, ROOM),
	})
	Style.make("Frame", sheet, { Position = UDim2.fromOffset(32, 490), Size = UDim2.fromOffset(INNER, 4), BackgroundColor3 = Style.ink })
	local ask = Style.words(sheet, "", 21, Style.bold, Style.ink, 32, 502, INNER)
	local pays = Style.words(sheet, "", 25, Style.marker, Style.blue, 32, 499, INNER, { TextXAlignment = RIGHT })
	local go = Style.make("TextButton", sheet, { Position = UDim2.fromOffset(32, 548), Size = UDim2.fromOffset(INNER, 66) })
	local strip = Style.strip(go, Style.ink, 9, { Size = UDim2.fromScale(1, 1) })
	local goes = Style.words(go, "Take the job", 32, Style.black, Style.chalk, 26, 11, 300, { ZIndex = 2 })
	Style.words(go, if menu.isTouch then "" else "Enter", 22, Style.bold, Style.tape, 26, 19, INNER - 52, { ZIndex = 2, TextXAlignment = RIGHT })
	go.MouseEnter:Connect(function()
		Style.paint(strip, Style.red)
	end)
	go.MouseLeave:Connect(function()
		Style.paint(strip, Style.ink)
	end)
	on.rows, on.chat, on.go, on.sheet = rows, chat, go, sheet

	local done: { [string]: number } = {}
	local at, shows, known = 0, 0, false
	local headFace: any = nil

	-- One slip of paper. isSame: from whoever wrote the last one. Returns how far down it reaches.
	local function slip(line: Jobs.Line, y: number, isSame: boolean): number
		local isYou = line.who == "you"
		local made: any
		local bottom: number
		if not isYou and not isSame then
			Portrait.photo(chat, line.who, 38, People[line.who].color, { Position = UDim2.fromOffset(0, y), ZIndex = 3 })
		end
		if line.face then
			-- A sticker.
			local photo, look = Portrait.photo(chat, line.who, 88, People[line.who].color, { Position = UDim2.fromOffset(60, y + 6), ZIndex = 3 }, true)
			look(line.face)
			made, bottom = photo, y + 124
		else
			local text = line.text or ""
			local lines, wide = StoryRoom.wrap(text, 296, TEXT)
			local w, h = math.min(wide * 1.06, 304) + 40, lines * LINE + 17
			made = Style.make("Frame", chat, { BackgroundTransparency = 1, Position = UDim2.fromOffset(if isYou then INNER - w - 10 else 54, y), Size = UDim2.fromOffset(w, h), ZIndex = 2 })
			Style.strip(made, if isYou then Style.tape else SLIP, #text, { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
			Style.words(made, text, TEXT, Style.bold, Style.ink, 20, 7, w - 30, { Size = UDim2.fromOffset(w - 30, h - 14), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 3 })
			bottom = y + h + 8
			if not isYou and not isSame then
				bottom = math.max(bottom, y + 56)
			end
		end
		local scale = Style.make("UIScale", made, { Scale = 0.75 })
		Style.move(scale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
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
		chat.CanvasSize = UDim2.fromOffset(0, ROOM)
		task.spawn(function()
			local y = 10
			for i, line in job.chat do
				if isSlow and i > 1 then
					task.wait(0.45 + #(line.text or "") * 0.016)
				end
				if shows ~= mine then
					return
				end
				y = slip(line, y, i > 1 and job.chat[i - 1].who == line.who)
				chat.CanvasSize = UDim2.fromOffset(0, math.max(ROOM, y + 8))
				local down = Vector2.new(0, math.max(0, y + 8 - ROOM))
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
			local isHere = i == at
			row.name.TextColor3 = if isHere then Style.ink elseif isOpen then Style.chalk else Style.grey
			row.short.TextColor3 = row.name.TextColor3
			for _, edge in row.edges do
				edge.Enabled = not isHere
			end
			row.new.Visible = known and isOpen and have == 0
			for k, star in row.stars do
				star.box.Visible = isOpen and not row.new.Visible
				star.paint(if k <= have then (if isHere then Style.red else GOLD) elseif isHere then rgb(190, 160, 92) else rgb(96, 90, 82))
			end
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
		local to = { Position = UDim2.fromOffset(42, FIRST + (i - 1) * STEP), Rotation = if i % 2 == 0 then 0.6 else -0.6 }
		if isQuiet or not tape.Visible then
			tape.Position, tape.Rotation = to.Position, to.Rotation
		else
			Style.move(tape, 0.18, to)
			Sounds.play("hover", nil, 0.7)
		end
		tape.Visible = true
		local person = People[job.who]
		who.Text, about.Text = person.name, person.about
		if headFace then
			headFace:Destroy()
		end
		local face, look = Portrait.photo(head, job.who, 72, person.color, { Position = UDim2.fromOffset(30, -8), Rotation = -4, ZIndex = 5 }, true)
		headFace = face
		look("happy")
		local km = string.format("%.1f km", job.metres / 1000)
		if menu.stock.settings.mph == 1 then
			km = string.format("%.1f mi", job.metres / 1609.344)
		end
		ask.Text = `{job.kind}, {km}`
		pays.Text = `up to ${Style.count(math.floor(job.cash * Jobs.bonus(menu.stock.car)))}`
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

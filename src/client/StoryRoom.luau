--!strict
-- What came in for the smallest odd-job company in town: who has rung, what they want, and the button to take the job.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Jobs = require(Shared.Story.Jobs)
local People = require(Shared.Story.People)
local Kit = require("./Kit")
local Portrait = require("./Portrait")
local Shapes = require("./Shapes")
local Sounds = require("./Sounds")
local StoryLine = require("./StoryLine")
local Style = require("./Style")

local StoryRoom = {}

local STEP, TOP = 74, 122
local W = 470 -- of the panel with the chat
local INNER, ROOM = W - 48, 330 -- and of what is on it; ROOM is how high the chat is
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

-- tools: screen and corner of the menu.
function StoryRoom.build(menu: any, tools: any)
	local on = tools.screen(menu, "Story", { group = "Missions", keys = { { { "^", "v" }, "Choose" }, { { "Enter" }, "Take the job" }, { { "B" }, "Back" } }, shade = 0.75 })
	local side = tools.corner(menu, on, 0, 0, 960, 720)
	-- Who has rung.
	local total = Style.words(on.top, "", 19, Style.bold, Style.accent, 650, 66, 220, { ZIndex = 3 })
	local rows: { any } = {}
	local choose: (number, boolean?) -> ()
	on.list = Kit.list(side, #Jobs.list, Kit.MARGIN, TOP, 376, (if menu.isTouch then 700 else Kit.LOW) - TOP, STEP, function(card, i)
		local job = Jobs.list[i]
		local face = Portrait.photo(card, job.who, 48, People[job.who].color, { Position = UDim2.fromOffset(6, 4), ZIndex = 4 })
		local lock = Kit.icon(card, "lock", 18, 18, 32, Style.line, { ZIndex = 4 })
		local name = Style.words(card, "", 25, Style.bold, Style.chalk, 80, 6, 200, { ZIndex = 4 })
		local short = Style.words(card, "", 18, Style.text, Style.grey, 80, 36, 210, { ZIndex = 4, TextTruncate = Enum.TextTruncate.AtEnd })
		local stars = {}
		for k = 1, 3 do
			stars[k] = Kit.icon(card, "star", 278 + (k - 1) * 23, 24, 20, Style.metal, { ZIndex = 4 })
		end
		local new = Kit.badge(card, { Position = UDim2.fromOffset(290, 24), Size = UDim2.fromOffset(60, 22), ZIndex = 5 })
		new.set("New")
		rows[i] = { card = card, face = face, lock = lock, name = name, short = short, stars = stars, new = new.holder }
	end, function(i)
		choose(i)
	end)

	-- What they want.
	local sheet = Kit.panel(side, 440, TOP, W, Kit.LOW - TOP)
	local head = Style.make("Frame", sheet, { BackgroundTransparency = 1, Size = UDim2.fromOffset(W, 72), ZIndex = 4 })
	local who = Style.heavy(Style.words(head, "", 31, Style.bold, Style.chalk, 92, 10, 350, { ZIndex = 4 }), 0.7)
	local about = Style.words(head, "", 18, Style.text, Style.grey, 92, 44, 350, { ZIndex = 4 })
	Kit.rule(sheet, 24, 76, INNER)
	local chat = Style.make("ScrollingFrame", sheet, {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(24, 82), Size = UDim2.fromOffset(INNER, ROOM), ScrollBarThickness = 5, ScrollBarImageColor3 = Style.accent, ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.Never, CanvasSize = UDim2.fromOffset(0, ROOM), ZIndex = 4,
	})
	Kit.rule(sheet, 24, 418, INNER)
	local facts: { any } = {}
	for i, icon in { "parcel", "pin", "coins" } do
		Kit.icon(sheet, icon, 26 + (i - 1) * 142, 430, 24, Style.accent, { ZIndex = 4 })
		facts[i] = Style.words(sheet, "", 20, Style.bold, Style.chalk, 58 + (i - 1) * 142, 430, 110, { ZIndex = 4 })
	end
	local take: () -> ()
	local go = Kit.button(sheet, "Take the job", 24, 468, INNER, 48, "main", function()
		take()
	end)
	on.rows, on.chat, on.go, on.sheet = rows, chat, go.press, sheet

	local done: { [string]: number } = {}
	local at, shows, known = 0, 0, false
	local headFace: any = nil

	-- One slip of paper. isSame: from whoever wrote the last one. Returns how far down it reaches.
	local function slip(line: Jobs.Line, y: number, isSame: boolean): number
		local isYou = line.who == "you"
		local made: any
		local bottom: number
		if not isYou and not isSame then
			Portrait.photo(chat, line.who, 38, People[line.who].color, { Position = UDim2.fromOffset(0, y), ZIndex = 5 })
		end
		if line.face then
			-- A sticker.
			local photo, look = Portrait.photo(chat, line.who, 88, People[line.who].color, { Position = UDim2.fromOffset(60, y + 6), ZIndex = 5 }, true)
			look(line.face)
			made, bottom = photo, y + 124
		else
			local text = line.text or ""
			local lines, wide = StoryRoom.wrap(text, 270, TEXT)
			local w, h = math.min(wide * 1.06, 278) + 34, lines * LINE + 17
			made = Style.make("Frame", chat, { BackgroundTransparency = 1, Position = UDim2.fromOffset(if isYou then INNER - w - 10 else 54, y), Size = UDim2.fromOffset(w, h), ZIndex = 2 })
			Shapes.panel(made, if isYou then Style.accent else Style.metal, 9, { Size = UDim2.fromScale(1, 1), ZIndex = 5 })
			Style.words(made, text, TEXT, Style.text, if isYou then Style.ink else Style.chalk, 16, 7, w - 26, { Size = UDim2.fromOffset(w - 26, h - 14), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 6 })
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
		total.Text = if known then `{sum} OF {#Jobs.list * 3} STARS` else "LOOKING FOR SIGNAL"
		for i, job in Jobs.list do
			local row, isOpen, have = rows[i], Jobs.isOpen(done, job.id), done[job.id] or 0
			row.face.Visible, row.lock.Visible = isOpen, not isOpen
			row.name.Text = if isOpen then People[job.who].name:upper() else "UNKNOWN NUMBER"
			row.name.TextColor3 = if isOpen then Style.chalk else Style.grey
			row.short.Text = if isOpen then job.short elseif sum < job.needs then `rings at {job.needs} stars` else "rings after the one above"
			row.new.Visible = known and isOpen and have == 0
			for k, star in row.stars do
				star.Visible = isOpen and not row.new.Visible
				Style.paint(star, if k <= have then Style.accent else Style.metal)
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
		on.list.choose(i, isQuiet)
		local person = People[job.who]
		who.Text, about.Text = person.name:upper(), person.about
		if headFace then
			headFace:Destroy()
		end
		local face, look = Portrait.photo(head, job.who, 48, person.color, { Position = UDim2.fromOffset(24, 6), ZIndex = 5 })
		headFace = face
		look("happy")
		facts[1].Text = job.kind
		facts[2].Text = if menu.stock.settings.mph == 1 then string.format("%.1f mi", job.metres / 1609.344) else string.format("%.1f km", job.metres / 1000)
		facts[3].Text = `to ${Style.count(math.floor(job.cash * Jobs.bonus(menu.stock.car)))}`
		go.set(if job.kind == "Race" then "Bring it on" elseif (done[job.id] or 0) > 0 then "Take it again" else "Take the job")
		write(job, (done[job.id] or 0) == 0)
		draw()
	end
	function take()
		local job = Jobs.list[at]
		if job and known then
			Sounds.play("buy")
			menu:drive("Story", job.id)
		else
			Sounds.play("no")
		end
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
				total.Text = "NO SIGNAL RIGHT NOW"
			end
		end)
	end
	function on.close()
		shows += 1
		at = 0
	end
	function on.key(key: Enum.KeyCode)
		local way = Kit.way(key)
		if way ~= 0 then
			local i = at + way
			if Jobs.list[i] and Jobs.isOpen(done, Jobs.list[i].id) then
				choose(i)
			end
		elseif Kit.isTake(key) then
			take()
		end
	end
	return on
end

return StoryRoom

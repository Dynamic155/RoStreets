--!strict
-- What a room adds to the screen while driving: who is about, how the race or the team stands, the countdown and the
-- list of results.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Rules = require(ReplicatedStorage:WaitForChild("Shared").Net.Rules)
local Sounds = require("./Sounds")
local Style = require("./Style")

local PartyHud = {}
PartyHud.__index = PartyHud

local W, ROW = 330, 28
local RIGHT, CENTER = Enum.TextXAlignment.Right, Enum.TextXAlignment.Center
local PAGE = 470

-- onAgain: the host starts another race. onLobby: back to the room.
function PartyHud.new(onAgain: () -> (), onLobby: () -> ())
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local gui = Style.screen("PartyHud", 4, { Enabled = false })
	local board = Style.corner(gui, 1, 0, W + 60, 420)
	local top = if isTouch then 250 else 26
	local title = Style.words(board, "", 27, Style.marker, Style.chalk, 20, top, W, { TextXAlignment = RIGHT })
	Style.edge(title, 2)
	local back = Style.make("Frame", board, { Position = UDim2.fromOffset(20 + W - 220, top + 40), Size = UDim2.fromOffset(220, 8), BackgroundColor3 = Style.ink, BackgroundTransparency = 0.35, Visible = false })
	local fill = Style.make("Frame", back, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Style.tape, ZIndex = 2 })
	local rows = {}
	for i = 1, Rules.MOST do
		local y = top + 56 + (i - 1) * ROW
		local name = Style.words(board, "", 20, Style.bold, Style.chalk, 20, y, W - 96, { TextXAlignment = RIGHT })
		local value = Style.words(board, "", 20, Style.marker, Style.tape, 20, y, W, { TextXAlignment = RIGHT })
		Style.edge(name)
		Style.edge(value)
		rows[i] = { name = name, value = value }
	end

	local count = Style.words(gui, "", 150, Style.black, Style.chalk, 0, 0, 500, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), TextXAlignment = CENTER, Rotation = -3, Visible = false })
	Style.edge(count, 4)
	local grow = Style.make("UIScale", count, {})

	-- Things one is told while the other screens are away.
	local note = Style.words(gui, "", 26, Style.marker, Style.chalk, 0, 0, 800, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.17), TextXAlignment = CENTER, Rotation = -1, Visible = false, ZIndex = 20 })
	Style.edge(note, 2)

	local card = Style.make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(PAGE + 72, 560), BackgroundColor3 = Style.paper, Rotation = 1, Visible = false })
	Style.fit(gui, card)
	Style.make("Frame", card, { ZIndex = 0, Position = UDim2.fromOffset(-7, 8), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.shade, Rotation = -1.3 })
	Style.make("Frame", card, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.paper })
	Style.words(card, "How it ended", 44, Style.black, Style.ink, 36, 16, 330)
	local facts = Style.words(card, "", 19, Style.text, Style.ink, 36, 34, PAGE, { TextXAlignment = RIGHT })
	Style.make("Frame", card, { Position = UDim2.fromOffset(36, 78), Size = UDim2.fromOffset(PAGE, 4), BackgroundColor3 = Style.ink })
	local results = {}
	for i = 1, Rules.MOST do
		local y = 92 + (i - 1) * 40
		results[i] = {
			place = Style.words(card, "", 28, Style.black, Style.red, 36, y, 50),
			name = Style.words(card, "", 24, Style.bold, Style.ink, 84, y + 2, 200),
			time = Style.words(card, "", 24, Style.marker, Style.blue, 260, y + 1, 130, { TextXAlignment = RIGHT }),
			prize = Style.words(card, "", 22, Style.bold, Style.ink, 36, y + 3, PAGE, { TextXAlignment = RIGHT }),
		}
		Style.make("Frame", card, { Position = UDim2.fromOffset(36, y + 37), Size = UDim2.fromOffset(PAGE, 1), BackgroundColor3 = Style.shade })
	end
	local function button(x: number, w: number, color: Color3, run: () -> ()): (any, TextLabel)
		local b = Style.make("TextButton", card, { Position = UDim2.fromOffset(x, 464), Size = UDim2.fromOffset(w, 60) })
		Style.strip(b, color, x, { Size = UDim2.fromScale(1, 1) })
		local label = Style.words(b, "", 26, Style.black, Style.chalk, 0, 12, w, { ZIndex = 2, TextXAlignment = CENTER })
		b.Activated:Connect(function()
			Sounds.play("click", nil, 0.8)
			run()
		end)
		return b, label
	end
	local again, againText = button(36, 228, Style.red, onAgain)
	local lobby, lobbyText = button(278, 228, Style.ink, onLobby)
	againText.Text = "Race again"
	local waits = Style.words(card, "The host decides what comes next", 20, Style.marker, Style.blue, 36, 426, PAGE, { TextXAlignment = CENTER })
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return setmetatable({
		gui = gui, board = board, title = title, back = back, fill = fill, rows = rows, count = count, grow = grow, card = card, facts = facts, results = results, again = again, againText = againText, lobby = lobby, lobbyText = lobbyText, waits = waits, note = note, noteFor = 0,
		last = nil :: number?, everyIn = 0, isMph = false,
	}, PartyHud)
end

local function far(self: any, metres: number): string
	if self.isMph then
		return if metres < 160 then string.format("%d ft", metres * 3.28) else string.format("%.1f mi", metres / 1609.34)
	end
	return if metres < 1000 then string.format("%d m", metres) else string.format("%.1f km", metres / 1000)
end

function PartyHud.say(self: any, text: string, seconds: number?)
	self.note.Text, self.noteFor = text, seconds or 3
end

function PartyHud.clock(_: any, seconds: number): string
	return string.format("%d:%04.1f", seconds // 60, seconds % 60)
end

-- Every frame on the road of a room. metres: how far this player has come in a race.
function PartyHud.update(self: any, dt: number, party: any, me: any, metres: number)
	local room = party.room
	if not room then
		self.gui.Enabled = false
		return
	end
	self.gui.Enabled = true
	self.noteFor = math.max(0, self.noteFor - dt)
	self.note.Visible = self.noteFor > 0
	local now = party:now()
	-- Three, two, one.
	local left = room.startAt - now
	local shown: number? = nil
	if Rules.isContest(room.settings.mode) and (room.phase == "Count" or room.phase == "Racing") and left > -1.1 and left < 3.99 then
		shown = math.max(math.ceil(left), 0)
	end
	if shown ~= self.last then
		self.last = shown
		self.count.Visible = shown ~= nil
		self.count.Text = if shown == nil then "" elseif shown == 0 then "Go!" else tostring(shown)
		if shown then
			Sounds.play(if shown == 0 then "bank" else "tick", nil, 1, if shown == 0 then 1.3 else 1)
			self.grow.Scale = 1.5
			Style.move(self.grow, 0.3, { Scale = 1 })
		end
	end
	self.everyIn -= dt
	if self.everyIn > 0 then
		return
	end
	self.everyIn = 0.2
	local mode = room.settings.mode
	local list: { any } = {}
	for _, m in room.members do
		if not m.isDriving then
			continue
		end
		local isMe = m.serial == room.me
		local friend = party.friends[m.serial]
		local score = party.scores[m.serial]
		local text, order = "", 0
		if m.isWatching then
			text, order = "watching", 2e9
		elseif m.rides then
			local driver = party:member(m.rides)
			text, order = if driver then "riding" else "", 1e9
		elseif mode == "Last" then
			local way = if isMe then metres elseif friend and friend.state then friend.state.metres elseif score then score.metres else 0
			if m.finished then
				text, order = "out", 1e8 - m.finished
			elseif m.isRacing then
				text, order = far(self, way), -way
			else
				text, order = "gone", 1e9
			end
		elseif mode == "Race" then
			local way = if isMe then metres elseif friend and friend.state then friend.state.metres elseif score then score.metres else 0
			if m.finished then
				text, order = self:clock(m.finished), m.finished - 1e6
			elseif m.isRacing then
				text, order = far(self, math.max(room.settings.distance - way, 0)), -way
			else
				text, order = "out", 1e9
			end
		elseif mode == "Team" then
			local points = if score then score.points else 0
			text, order = Style.count(points), -points
		elseif isMe then
			text, order = "you", -1
		elseif friend and friend.state then
			local away = math.sqrt((friend.x - me.x) ^ 2 + (friend.z - me.z) ^ 2)
			text, order = far(self, away), away
		end
		table.insert(list, { name = m.name, text = text, order = order, isMe = isMe })
	end
	table.sort(list, function(a: any, b: any)
		return a.order < b.order
	end)
	for i, row in self.rows do
		local line = list[i]
		row.name.Visible, row.value.Visible = line ~= nil, line ~= nil
		row.name.Text = if line then (if Rules.isContest(mode) then `{i}   {line.name}` else line.name) else ""
		row.value.Text = if line then line.text else ""
		if line then
			row.name.TextColor3 = if line.isMe then Style.tape else Style.chalk
		end
	end
	self.back.Visible = mode == "Team"
	if mode == "Team" then
		local total, goal = party:goal()
		self.title.Text = `Team   {Style.count(math.min(total, goal))} of {Style.count(goal)}`
		self.fill.Size = UDim2.fromScale(math.clamp(total / goal, 0, 1), 1)
	elseif mode == "Last" then
		self.title.Text = if room.phase == "Loading" then "Waiting for everyone" elseif room.phase == "Racing" and room.endAt > 0 then `Furthest behind is out in {math.max(math.ceil(room.endAt - now), 0)} s` else "Last one driving wins"
	elseif mode == "Race" then
		self.title.Text = if room.phase == "Loading" then "Waiting for everyone" elseif room.phase == "Racing" and room.endAt > 0 then `{math.max(math.ceil(room.endAt - now), 0)} s left` else `First to {far(self, room.settings.distance)}`
	else
		self.title.Text = `Room {room.code}`
	end
end

-- The results of a race.
function PartyHud.show(self: any, party: any)
	local room = party.room
	local list = {}
	for _, m in room.members do
		if m.isRacing then
			table.insert(list, m)
		end
	end
	local isLast = room.settings.mode == "Last"
	table.sort(list, function(a: any, b: any)
		if isLast then
			return (a.rank or 99) < (b.rank or 99)
		elseif a.finished and b.finished then
			return a.finished < b.finished
		elseif a.finished or b.finished then
			return a.finished ~= nil
		end
		return a.metres > b.metres
	end)
	self.facts.Text = if isLast then "Last one driving" else far(self, room.settings.distance)
	self.againText.Text = if isLast then "Once more" else "Race again"
	for i, line in self.results do
		local m = list[i]
		line.place.Text = if m and m.finished then tostring(i) else ""
		line.name.Text = if m then m.name else ""
		line.name.TextColor3 = if m and m.serial == room.me then Style.red else Style.ink
		line.time.Text = if not m then "" elseif m.finished then self:clock(m.finished) else far(self, m.metres)
		line.prize.Text = if m and m.prize then `+${Style.count(m.prize)}` else ""
	end
	self.again.Visible = party:isHost()
	self.waits.Visible = not party:isHost()
	self.lobbyText.Text = if party:isHost() then "Everybody in" else "To the garage"
	self.lobby.Position = UDim2.fromOffset(if party:isHost() then 278 else 157, 464)
	if not self.card.Visible then
		self.card.Visible = true
		self.card.Position = UDim2.fromScale(0.5, 1.6)
		Style.move(self.card, 0.5, { Position = UDim2.fromScale(0.5, 0.5) })
		Sounds.play("stamp")
	end
end

function PartyHud.hide(self: any)
	self.card.Visible = false
	self.gui.Enabled = false
	self.count.Visible, self.last = false, nil
	self.noteFor, self.note.Visible = 0, false
end

return PartyHud

--!strict
-- The room before setting off: its code, who is in it, and what the host has decided. Everything hangs on the board
-- by the door.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cars = require(Shared.Garage.Cars)
local Rules = require(Shared.Net.Rules)
local Sounds = require("./Sounds")
local Style = require("./Style")

local LobbyRoom = {}
local Key = Enum.KeyCode
local RIGHT, CENTER = Enum.TextXAlignment.Right, Enum.TextXAlignment.Center
local W, STEP = 480, 38

-- Where a code is typed in. tools: screen, corner, column and hint of the menu.
function LobbyRoom.buildJoin(menu: any, tools: any): any
	local on = tools.screen(menu, "Join")
	local side = tools.corner(menu, on, 0, 0.5, 700, 420)
	Style.edge(Style.words(side, "What is the code?", 52, Style.marker, Style.chalk, 58, 40, 600, { Rotation = -2 }), 2)
	local tag = Style.make("Frame", side, { Position = UDim2.fromOffset(64, 150), Size = UDim2.fromOffset(380, 96), BackgroundColor3 = Style.paper, Rotation = 1 })
	local box = Style.make("TextBox", tag, { Position = UDim2.fromOffset(16, 8), Size = UDim2.fromOffset(348, 80), TextSize = 58, FontFace = Style.black, TextColor3 = Style.ink, PlaceholderText = "BCDFG", PlaceholderColor3 = Style.shade, ClearTextOnFocus = false })
	local say = Style.words(side, "", 24, Style.marker, Style.tape, 66, 262, 600, { Rotation = -1 })
	Style.edge(say)
	local button = Style.make("TextButton", side, { Position = UDim2.fromOffset(64, 312), Size = UDim2.fromOffset(240, 60) })
	Style.strip(button, Style.red, 5, { Size = UDim2.fromScale(1, 1) })
	Style.words(button, "Knock", 28, Style.black, Style.chalk, 0, 11, 240, { ZIndex = 2, TextXAlignment = CENTER })
	on.box, on.say = box, say
	local isBusy = false
	local function knock()
		if isBusy then
			return
		end
		local code = Rules.code(box.Text)
		if not code then
			say.Text = "A code has five letters"
			Sounds.play("no")
			return
		end
		isBusy = true
		say.Text = "Knocking"
		local ok, problem = menu.party:ask("join", code)
		isBusy = false
		say.Text = if ok then "Come on in" else problem or "No answer"
		Sounds.play(if ok then "click" else "no")
		-- Once the server has told of the room, the menu goes there by itself.
	end
	button.Activated:Connect(function()
		task.spawn(knock)
	end)
	box.FocusLost:Connect(function(isEnter: boolean)
		box.Text = string.sub(box.Text:upper():gsub("[^A-Z]", ""), 1, Rules.LENGTH)
		if isEnter then
			task.spawn(knock)
		end
	end)
	function on.open()
		say.Text = ""
	end
	function on.key(key: Enum.KeyCode)
		if key == Key.Return or key == Key.ButtonA then
			if #box.Text == Rules.LENGTH then
				task.spawn(knock)
			else
				box:CaptureFocus()
			end
		elseif key == Key.Escape or key == Key.Backspace or key == Key.ButtonB then
			menu:go("Rooms", true)
		end
	end
	return on
end

function LobbyRoom.build(menu: any, tools: any): any
	local on = tools.screen(menu, "Lobby")
	local party = menu.party
	local side = tools.corner(menu, on, 0, 0, 640, 720)
	local head = Style.words(side, "", 30, Style.marker, Style.chalk, 60, 34, 560, { Rotation = -1 })
	Style.edge(head, 2)
	-- The code on a big tag, to read out loud.
	local tag = Style.make("Frame", side, { Position = UDim2.fromOffset(60, 82), Size = UDim2.fromOffset(330, 92), BackgroundColor3 = Style.paper, Rotation = -1.2 })
	Style.make("Frame", tag, { Position = UDim2.fromOffset(14, 38), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Style.ink, Rotation = 45 })
	local code = Style.words(tag, "", 62, Style.black, Style.ink, 36, 6, 284, { TextXAlignment = CENTER })
	local invite = Style.make("TextButton", side, { Position = UDim2.fromOffset(410, 96), Size = UDim2.fromOffset(170, 60), Rotation = 1 })
	Style.strip(invite, Style.blue, 8, { Size = UDim2.fromScale(1, 1) })
	Style.words(invite, "Invite", 26, Style.black, Style.chalk, 0, 12, 170, { ZIndex = 2, TextXAlignment = CENTER })

	local names = {}
	for i = 1, Rules.MOST do
		local y = 196 + (i - 1) * 40
		local line = Style.make("Frame", side, { BackgroundTransparency = 1, Position = UDim2.fromOffset(60, y), Size = UDim2.fromOffset(566, 38) })
		local name = Style.words(line, "", 27, Style.black, Style.chalk, 0, 0, 260)
		Style.edge(name)
		local note = Style.words(line, "", 19, Style.marker, Style.tape, 0, 7, 400, { TextXAlignment = RIGHT })
		Style.edge(note)
		local act = Style.make("TextButton", line, { Position = UDim2.fromOffset(416, 3), Size = UDim2.fromOffset(112, 32), Text = "", TextSize = 17, FontFace = Style.bold, TextColor3 = Style.chalk, BackgroundTransparency = 0.2, BackgroundColor3 = Style.ink })
		-- For the host: out with them.
		local kick = Style.make("TextButton", line, { Position = UDim2.fromOffset(534, 3), Size = UDim2.fromOffset(30, 32), Text = "X", TextSize = 18, FontFace = Style.black, TextColor3 = Style.chalk, BackgroundTransparency = 0, BackgroundColor3 = Style.red })
		names[i] = { line = line, name = name, note = note, act = act, kick = kick, member = nil :: any, does = nil :: string? }
		kick.Activated:Connect(function()
			local row: any = names[i]
			if row.member then
				Sounds.play("click")
				on.act("kick", row.member)
			end
		end)
		act.Activated:Connect(function()
			local row: any = names[i]
			if row.member and row.does then
				Sounds.play("click")
				on.act(row.does, row.member)
			end
		end)
	end

	-- The rules on a clipboard.
	local right = tools.corner(menu, on, 1, 1, W + 100, 520)
	local board = Style.make("Frame", right, { Position = UDim2.fromOffset(20, 30), Size = UDim2.fromOffset(W + 36, 440), BackgroundColor3 = Color3.fromRGB(118, 82, 50), Rotation = 0.8 })
	Style.make("Frame", board, { Position = UDim2.fromOffset(12, 20), Size = UDim2.fromOffset(W + 12, 408), BackgroundColor3 = Style.paper })
	Style.make("Frame", board, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -10), Size = UDim2.fromOffset(150, 40), BackgroundColor3 = Color3.fromRGB(132, 134, 136), ZIndex = 4 })
	local sheet = Style.make("Frame", board, { BackgroundTransparency = 1, Position = UDim2.fromOffset(30, 36), Size = UDim2.fromOffset(W - 24, 380) })
	local pen = Style.strip(sheet, Color3.fromRGB(250, 220, 84), 6, { Position = UDim2.fromOffset(-10, 0), Size = UDim2.fromOffset(W - 4, STEP - 8) })
	local rows = {}
	local about = Style.words(sheet, "", 19, Style.marker, Style.blue, 0, 8 + #Rules.options * STEP, W - 24, { Rotation = -0.6 })
	on.at = 1
	local function point(i: number)
		on.at = i
		Style.move(pen, 0.14, { Position = UDim2.fromOffset(-10, 4 + (i - 1) * STEP) })
	end
	local function turn(i: number, way: number)
		local option = Rules.options[i]
		local room = party.room
		if not room or on.isAsking then
			return
		end
		if not party:isHost() then
			about.Text = "The host decides that"
			Sounds.play("no")
			return
		end
		on.isAsking = true
		Sounds.play("click", nil, 0.8)
		task.spawn(function()
			local ok, problem = party:ask("set", option.id, Rules.step(option, room.settings[option.id], way))
			on.isAsking = false
			about.Text = if ok then option.about else problem or ""
			if not ok then
				Sounds.play("no")
			end
		end)
	end
	for i, option in Rules.options do
		local y = 4 + (i - 1) * STEP
		local line = Style.make("TextButton", sheet, { Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(W - 24, STEP - 6), ZIndex = 2 })
		local name = Style.words(line, option.name, 20, Style.bold, Style.ink, 0, 2, 240, { ZIndex = 2 })
		local value = Style.words(line, "", 21, Style.marker, Style.ink, 170, 2, W - 24 - 170, { TextXAlignment = RIGHT, ZIndex = 2 })
		rows[i] = { name = name, value = value }
		Style.make("Frame", sheet, { Position = UDim2.fromOffset(0, y + STEP - 5), Size = UDim2.fromOffset(W - 24, 1), BackgroundColor3 = Style.shade })
		line.MouseEnter:Connect(function()
			point(i)
			about.Text = option.about
		end)
		line.Activated:Connect(function()
			point(i)
			turn(i, 1)
		end)
	end
	point(1)
	local function button(x: number, w: number, color: Color3, run: () -> ()): (any, TextLabel, any)
		local b = Style.make("TextButton", side, { Position = UDim2.fromOffset(x, 620), Size = UDim2.fromOffset(w, 66), Rotation = if x < 100 then -0.8 else 0.8 })
		local strip = Style.strip(b, color, x, { Size = UDim2.fromScale(1, 1) })
		local label = Style.words(b, "", 30, Style.black, Style.chalk, 0, 12, w, { ZIndex = 2, TextXAlignment = CENTER })
		b.Activated:Connect(function()
			Sounds.play("click")
			run()
		end)
		return b, label, strip
	end
	local say = Style.words(side, "", 23, Style.marker, Style.tape, 62, 578, 560, { Rotation = -0.6 })
	Style.edge(say)
	local isGoing = false
	local function go()
		local room = party.room
		if not room or isGoing then
			return
		end
		if room.isOn then
			menu.join()
			return
		elseif not party:isHost() then
			on.tell("The host sets off. You will be taken along")
			return
		end
		isGoing = true
		-- Everybody is called out onto the road, this player as well.
		local ok, problem = party:ask("start")
		if not ok then
			on.tell(problem or "")
		end
		isGoing = false
	end
	local _, goText, goStrip = button(60, 250, Style.red, function()
		task.spawn(go)
	end)
	local _, leaveText = button(330, 230, Style.ink, function()
		task.spawn(on.leave)
	end)
	leaveText.Text = "Leave the party"
	on.goText, on.code, on.names, on.rows, on.say = goText, code, names, rows, say

	function on.tell(text: string)
		say.Text = text
	end
	function on.leave()
		party:ask("leave")
		if menu.room == "Lobby" then
			menu:go("Rooms", true)
		end
	end
	function on.act(what: string, member: any)
		task.spawn(function()
			local ok, problem = nil, nil
			if what == "own" then
				ok, problem = party:ask("ride")
			else
				ok, problem = party:ask(what, member.serial)
			end
			if not ok then
				on.tell(problem or "")
			end
		end)
	end
	invite.Activated:Connect(function()
		task.spawn(function()
			Sounds.play("click")
			local ok = pcall(function()
				local options = Instance.new("ExperienceInviteOptions")
				options.PromptMessage = "Come for a drive?"
				options.LaunchData = if party.room then party.room.code else ""
				if SocialService:CanSendGameInviteAsync(Players.LocalPlayer) then
					SocialService:PromptGameInvite(Players.LocalPlayer, options)
				end
			end)
			if not ok then
				on.tell("Invites do not work here. Read them the code")
			end
		end)
	end)

	function on.refresh()
		local room = party.room
		if not room then
			return
		end
		local isHost, isRace = party:isHost(), Rules.isContest(room.settings.mode)
		head.Text = if room.isPublic then "Open to anyone" else "Friends with the code"
		code.Text = room.code
		for i, row in names do
			local m = room.members[i]
			row.line.Visible = m ~= nil
			row.member, row.does = m, nil
			if m then
				row.name.Text = m.name
				row.name.TextColor3 = if m.serial == room.me then Style.tape else Style.chalk
				row.note.Text = if m.serial == room.host then "host" elseif m.isWatching then "watching" elseif m.rides then "riding along" elseif m.isDriving then "on the road" else Cars.find(m.look.car).name
				local driver = if m.wants and not room.isOn then party:member(m.wants) else nil
				if driver then
					row.note.Text = `rides with {driver.name}`
				end
				row.kick.Visible = isHost and m.serial ~= room.me
				if m.serial ~= room.me then
					local mine = party:me()
					if mine and mine.wants == m.serial then
						row.does = "own"
					elseif not room.isOn and room.settings.rides and not isRace and not m.wants then
						row.does = "ride"
					end
				end
				row.act.Visible = row.does ~= nil
				row.act.Text = if row.does == "ride" then "Ride along" else "Own car"
			end
		end
		for i, option in Rules.options do
			local isOut = (option.only ~= nil and option.only ~= room.settings.mode) or (option.id == "contact" and room.isPublic) or (option.id == "rides" and isRace)
			rows[i].value.Text = Rules.shown(option, room.settings[option.id])
			rows[i].name.TextTransparency = if isOut then 0.6 else 0
			rows[i].value.TextTransparency = if isOut then 0.6 elseif isHost then 0 else 0.2
		end
		goText.Text = if room.isOn then "Join them" elseif not isHost then "Wait" elseif room.settings.mode == "Last" then "Start" elseif isRace then "Start the race" else "Start driving"
		Style.paint(goStrip, if goText.Text == "Wait" then Style.grey else Style.red)
		on.tell(if room.isOn then "They are out there. Work on your car (B), or join them" elseif not isHost then "The host takes everybody along" elseif room.settings.mode == "Last" then "One car each. Whoever falls furthest behind is out" elseif isRace then "New road, same start, same traffic" else "Everybody goes with you, and comes back with you")
	end
	function on.open()
		on.refresh()
	end
	function on.key(key: Enum.KeyCode)
		if key == Key.Down or key == Key.S or key == Key.DPadDown then
			point(on.at % #Rules.options + 1)
		elseif key == Key.Up or key == Key.W or key == Key.DPadUp then
			point((on.at - 2) % #Rules.options + 1)
		elseif key == Key.Right or key == Key.D or key == Key.DPadRight then
			turn(on.at, 1)
		elseif key == Key.Left or key == Key.A or key == Key.DPadLeft then
			turn(on.at, -1)
		elseif key == Key.Return or key == Key.ButtonA or key == Key.Space then
			task.spawn(go)
		elseif key == Key.Escape or key == Key.Backspace or key == Key.ButtonB then
			-- Looks around the workshop. The room stays open.
			menu:go("Main", true)
		end
	end
	if not menu.isTouch then
		tools.hint(tools.corner(menu, on, 0, 1, 1100, 26), "Enter to go     B for the workshop, you keep your place")
	end
	return on
end

return LobbyRoom

--!strict
-- Driving with others: the door, where a room is found or opened, and the room itself before setting off, with its code,
-- who is in it, and what the host has decided.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cars = require(Shared.Garage.Cars)
local Rules = require(Shared.Net.Rules)
local Kit = require("./Kit")
local Shapes = require("./Shapes")
local Sounds = require("./Sounds")
local Style = require("./Style")

local LobbyRoom = {}
local TOP = 122

-- The door: join anybody, open a room, or knock with a code. tools: screen and corner of the menu.
function LobbyRoom.buildDoor(menu: any, tools: any): any
	local on = tools.screen(menu, "Rooms", { title = "Multiplayer", keys = { { { "^", "v" }, "Choose" }, { { "Enter" }, "Select" }, { { "B" }, "Back" } }, shade = 0.75 })
	local side = tools.corner(menu, on, 0, 0, 640, 720)
	local W = 480
	local panel = Kit.panel(side, Kit.MARGIN, TOP, W, 500)
	local box, ask, knock
	local list: { any } = {
		{ name = "Quick join", about = "Whoever is about", icon = "people", run = function() ask("quick") end },
		{ name = "Host a room", about = "For friends with the code", icon = "crown", run = function() ask("create") end },
		{ name = "Join with a code", about = "Five letters from a friend", icon = "key", run = function() box:CaptureFocus() end },
	}
	local function choose(i: number)
		on.list.choose(i)
	end
	on.list = Kit.list(panel, #list, 18, 18, W - 36, 246, 82, function(row, i)
		local entry = list[i]
		Kit.icon(row, if entry.icon == "key" then "lock" else entry.icon, 18, 18, 40, Style.accent, { ZIndex = 4 })
		Style.heavy(Style.words(row, entry.name:upper(), 28, Style.bold, Style.chalk, 78, 9, 340, { ZIndex = 4 }), 0.6)
		Style.words(row, entry.about, 18, Style.text, Style.grey, 78, 43, 340, { ZIndex = 4 })
	end, function(i)
		choose(i)
		list[i].run()
	end)

	-- Five boxes for five letters, with one field for typing over all of them.
	Style.words(panel, "ROOM CODE", 19, Style.bold, Style.grey, 24, 272, 200, { ZIndex = 4 })
	local letters, edges = {}, {}
	for i = 1, Rules.LENGTH do
		local cell = Style.make("Frame", panel, { BackgroundTransparency = 1, Position = UDim2.fromOffset(22 + (i - 1) * 89, 302), Size = UDim2.fromOffset(80, 78), ZIndex = 4 })
		Shapes.panel(cell, Style.panel, 9, { Size = UDim2.fromScale(1, 1), ZIndex = 4 })
		edges[i] = Shapes.panel(cell, Style.line, 9, { Size = UDim2.fromScale(1, 1), ZIndex = 4 }, 2)
		letters[i] = Style.words(cell, "", 52, Style.bold, Style.chalk, 0, 0, 0, { Size = UDim2.fromScale(1, 1), TextXAlignment = Kit.CENTER, ZIndex = 5 })
	end
	box = Style.make("TextBox", panel, { Position = UDim2.fromOffset(22, 302), Size = UDim2.fromOffset(436, 78), TextTransparency = 1, TextSize = 30, ClearTextOnFocus = false, ZIndex = 7 })
	local say = Style.words(panel, "", 21, Style.bold, Style.accent, 24, 390, W - 48, { ZIndex = 4 })
	local button = Kit.button(panel, "Join", 22, 430, W - 44, 50, "main", function()
		Sounds.play("click")
		knock()
	end)
	on.box, on.say, on.letters = box, say, letters

	local function clean(): string
		return string.sub((string.gsub(box.Text:upper(), "[^A-Z]", "")), 1, Rules.LENGTH)
	end
	local function draw()
		local text = clean()
		local isTyping = box:IsFocused()
		for i, letter in letters do
			letter.Text = string.sub(text, i, i)
			Style.paint(edges[i], if isTyping and i == math.min(#text + 1, Rules.LENGTH) then Style.accent else Style.line)
		end
		button.set("Join", #text == Rules.LENGTH)
	end
	local isBusy = false
	-- Once the server has told of the room, the menu goes there by itself.
	function ask(what: string, code: string?)
		if isBusy then
			return
		end
		isBusy = true
		say.Text = if code then "Knocking" else "One moment"
		task.spawn(function()
			local ok, problem = menu.party:ask(what, code)
			isBusy = false
			say.Text = if ok then "Come on in" else problem or "That did not work"
			if not ok then
				Sounds.play("no")
			end
		end)
	end
	function knock()
		local code = Rules.code(clean())
		if code then
			ask("join", code)
		else
			say.Text = "A code has five letters"
			Sounds.play("no")
		end
	end
	on.knock = knock
	box:GetPropertyChangedSignal("Text"):Connect(draw)
	box.Focused:Connect(function()
		choose(3)
		draw()
	end)
	box.FocusLost:Connect(function(isEnter: boolean)
		box.Text = clean()
		draw()
		if isEnter then
			knock()
		end
	end)
	function on.open()
		say.Text = ""
		on.list.choose(1, true)
		draw()
	end
	function on.key(key: Enum.KeyCode)
		local way = Kit.way(key)
		if way ~= 0 then
			choose((on.list.at - 1 + way) % #list + 1)
		elseif Kit.isTake(key) then
			if on.list.at == 3 and #clean() == Rules.LENGTH then
				knock()
			else
				list[on.list.at].run()
			end
		end
	end
	return on
end

function LobbyRoom.build(menu: any, tools: any): any
	local on = tools.screen(menu, "Lobby", { title = "Room", keys = { { { "^", "v" }, "Rule" }, { { "<", ">" }, "Change" }, { { "Enter" }, "Start" }, { { "B" }, "To the garage, you keep your place" } }, shade = 0.8 })
	local party = menu.party
	local side = tools.corner(menu, on, 0, 0, 640, 720)
	-- The code, to read out loud.
	local W = 540
	local panel = Kit.panel(side, Kit.MARGIN, TOP, W, 532)
	local head = Style.words(panel, "", 18, Style.bold, Style.grey, 24, 10, 300, { ZIndex = 4 })
	local code = Style.heavy(Style.words(panel, "", 50, Style.bold, Style.accent, 24, 24, 300, { ZIndex = 4 }), 1.2)
	local invite = Kit.button(panel, "Invite", W - 180, 26, 156, 44, "quiet", function()
		on.invite()
	end)
	invite.label.TextSize = 24
	Kit.rule(panel, 22, 88, W - 44)

	local names = {}
	for i = 1, Rules.MOST do
		local y = 94 + (i - 1) * 41
		local line = Style.make("Frame", panel, { BackgroundTransparency = 1, Position = UDim2.fromOffset(20, y), Size = UDim2.fromOffset(W - 40, 38), ZIndex = 4 })
		Shapes.panel(line, Style.panel, 7, { Size = UDim2.fromScale(1, 1), ZIndex = 4 })
		local icon = Kit.icon(line, "person", 10, 8, 22, Style.accent, { ZIndex = 5 })
		local name = Style.words(line, "", 22, Style.bold, Style.chalk, 42, 5, 170, { ZIndex = 5, TextTruncate = Enum.TextTruncate.AtEnd })
		local note = Style.words(line, "", 17, Style.text, Style.grey, 214, 8, 140, { ZIndex = 5, TextTruncate = Enum.TextTruncate.AtEnd })
		local act = Kit.button(line, "", 356, 5, 106, 28, "quiet", function()
			local row: any = names[i]
			if row.member and row.does then
				Sounds.play("click")
				on.act(row.does, row.member)
			end
		end, { ZIndex = 6 })
		act.label.TextSize = 16
		-- For the host: out with them.
		local kick = Style.make("TextButton", line, { Position = UDim2.fromOffset(464, 4), Size = UDim2.fromOffset(32, 30), Text = "X", TextSize = 20, FontFace = Style.bold, TextColor3 = Style.red, ZIndex = 6 })
		names[i] = { line = line, name = name, note = note, icon = icon, act = act.press, does = nil :: string?, actText = act.label, kick = kick, member = nil :: any }
		kick.Activated:Connect(function()
			local row: any = names[i]
			if row.member then
				Sounds.play("click")
				on.act("kick", row.member)
			end
		end)
	end
	local say = Style.words(panel, "", 19, Style.text, Style.accent, 24, 428, W - 48, { ZIndex = 4 })

	-- What the host has decided.
	local RIGHT, STEP = 460, 43
	local right = tools.corner(menu, on, 1, 1, RIGHT + 36, 554)
	local sheet = Kit.panel(right, 0, 0, RIGHT, 488)
	Kit.heading(sheet, "Rules of the room", 22, 10, 26)
	Kit.rule(sheet, 22, 48, RIGHT - 44)
	local rows: { any } = {}
	local about = Style.words(sheet, "", 18, Style.text, Style.grey, 24, 56 + #Rules.options * STEP, RIGHT - 48, { ZIndex = 4 })
	on.at = 1
	local function point(i: number)
		on.at = i
		about.Text = Rules.options[i].about
		for k, row in rows do
			Style.paint(row.edge, if k == i then Style.accent else Style.metal)
		end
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
		local line = Style.make("TextButton", sheet, { Position = UDim2.fromOffset(20, 56 + (i - 1) * STEP), Size = UDim2.fromOffset(RIGHT - 40, STEP - 5), ZIndex = 4 })
		Shapes.panel(line, Style.panel, 7, { Size = UDim2.fromScale(1, 1), ZIndex = 4 })
		local edge = Shapes.panel(line, Style.metal, 7, { Size = UDim2.fromScale(1, 1), ZIndex = 4 }, 1.5)
		local name = Style.words(line, option.name, 20, Style.bold, Style.chalk, 14, 6, 200, { ZIndex = 5 })
		local value = Style.words(line, "", 20, Style.bold, Style.accent, 212, 6, 170, { TextXAlignment = Kit.CENTER, ZIndex = 5 })
		local arrows = {}
		for k, way in { -1, 1 } do
			local press = Style.make("TextButton", line, { Position = UDim2.fromOffset(if way < 0 then 184 else RIGHT - 76, 1), Size = UDim2.fromOffset(36, 36), ZIndex = 6 })
			Kit.icon(press, if way < 0 then "left" else "right", 10, 10, 16, Style.chalk, { ZIndex = 6 })
			press.Activated:Connect(function()
				point(i)
				turn(i, way)
			end)
			arrows[k] = press
		end
		rows[i] = { name = name, value = value, edge = edge, arrows = arrows }
		line.MouseEnter:Connect(function()
			point(i)
		end)
		line.Activated:Connect(function()
			point(i)
			turn(i, 1)
		end)
	end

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
	local start = Kit.button(panel, "", 22, 466, 300, 48, "main", function()
		Sounds.play("click")
		task.spawn(go)
	end)
	local leave = Kit.button(panel, "Leave", 330, 466, W - 352, 48, "quiet", function()
		Sounds.play("click")
		task.spawn(on.leave)
	end)
	leave.label.TextSize = 26
	on.goText, on.code, on.names, on.rows, on.say = start.label, code, names, rows, say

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
	function on.invite()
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
	end

	function on.refresh()
		local room = party.room
		if not room then
			return
		end
		local isHost, isRace = party:isHost(), Rules.isContest(room.settings.mode)
		head.Text = if room.isPublic then "OPEN TO ANYONE" else "FRIENDS WITH THE CODE"
		code.Text = room.code
		for i, row in names do
			local m = room.members[i]
			row.line.Visible = m ~= nil
			row.member, row.does = m, nil
			if m then
				row.name.Text = m.name
				row.name.TextColor3 = if m.serial == room.me then Style.accent else Style.chalk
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
				row.actText.Text = if row.does == "ride" then "RIDE ALONG" else "OWN CAR"
			end
		end
		for i, option in Rules.options do
			local isOut = (option.only ~= nil and option.only ~= room.settings.mode) or (option.id == "contact" and room.isPublic) or (option.id == "rides" and isRace)
			rows[i].value.Text = Rules.shown(option, room.settings[option.id])
			rows[i].name.TextTransparency = if isOut then 0.6 else 0
			rows[i].value.TextTransparency = if isOut then 0.6 else 0
			for _, arrow in rows[i].arrows do
				arrow.Visible = isHost and not isOut
			end
		end
		start.set(if room.isOn then "Join them" elseif not isHost then "Wait" elseif room.settings.mode == "Last" then "Start" elseif isRace then "Start the race" else "Start driving", room.isOn or isHost)
		on.tell(if room.isOn then "They are out there. Work on your car, or join them" elseif not isHost then "The host takes everybody along" elseif room.settings.mode == "Last" then "One car each. Whoever falls furthest behind is out" elseif isRace then "New road, same start, same traffic" else "Everybody goes with you, and comes back with you")
	end
	function on.open()
		point(on.at)
		on.refresh()
	end
	function on.key(key: Enum.KeyCode)
		local way, aside = Kit.way(key), Kit.side(key)
		if way ~= 0 then
			point((on.at - 1 + way) % #Rules.options + 1)
		elseif aside ~= 0 then
			turn(on.at, aside)
		elseif Kit.isTake(key) then
			task.spawn(go)
		end
	end
	return on
end

return LobbyRoom

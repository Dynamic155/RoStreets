--!strict
-- "Something is broken": the form for players, and for the admins the pile of what has come in.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Kinds = require(ReplicatedStorage:WaitForChild("Shared").Scoring.Bugs)
local Sounds = require("./Sounds")
local Style = require("./Style")

local Bugs = {}
Bugs.__index = Bugs

local W, H = 640, 560
local INNER = W - 64
local CENTER, RIGHT = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local NAMES = { car = "Car", run = "Run", at = "Place", road = "Road", speed = "Speed", damage = "Damage", device = "Device", fps = "Frames", memory = "Memory", screen = "Screen" }

-- facts: what goes along with a report, by the names in Shared/Scoring/Bugs.
function Bugs.new(facts: () -> { [string]: any })
	return setmetatable({
		facts = facts,
		isOpen = false,
		remote = nil :: any,
		form = nil :: any, -- the two sheets, made when they are first needed
		pile = nil :: any,
		kind = 1,
		list = {} :: { any },
		at = 1,
		now = 0,
		isBusy = false,
		isSure = false,
	}, Bugs)
end

-- A sheet of paper in the middle of the screen, over everything else.
local function sheet(self: any, name: string, title: string): any
	local gui = Style.screen(name, 45)
	Style.make("TextButton", gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.ink, BackgroundTransparency = 0.45, ZIndex = 0 })
	local place = Style.corner(gui, 0.5, 0.5, W + 40, H + 40)
	local paper = Style.make("Frame", place, { Position = UDim2.fromOffset(20, 20), Size = UDim2.fromOffset(W, H), BackgroundColor3 = Style.paper, Active = true })
	Style.make("Frame", paper, { ZIndex = 0, Position = UDim2.fromOffset(7, 8), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.shade, Rotation = -1 })
	Style.make("Frame", paper, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.paper })
	Style.words(paper, title, 40, Style.black, Style.ink, 32, 14, 420)
	Style.make("Frame", paper, { Position = UDim2.fromOffset(32, 68), Size = UDim2.fromOffset(INNER, 4), BackgroundColor3 = Style.ink })
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local on: any = { gui = gui, paper = paper }
	function on.button(text: string, x: number, y: number, w: number, color: Color3, run: (any) -> ()): any
		local b = Style.make("TextButton", paper, {
			Text = text, TextSize = 19, FontFace = Style.bold, TextXAlignment = CENTER, BackgroundTransparency = 0, BackgroundColor3 = color, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 40),
		})
		b.Activated:Connect(function()
			Sounds.play("click", nil, 0.8)
			run(b)
		end)
		return b
	end
	on.close = on.button("Close", W - 32 - 100, 18, 100, Style.ink, function()
		self:close()
	end)
	on.say = Style.words(paper, "", 21, Style.marker, Style.blue, 32, H - 54, INNER - 170)
	return on
end

local function ask(self: any, ...: any): any
	self.remote = self.remote or ReplicatedStorage:WaitForChild("Reports", 5)
	local remote, sent = self.remote, table.pack(...)
	local ok, answer = pcall(function()
		return remote:InvokeServer(table.unpack(sent, 1, sent.n))
	end)
	return if ok and type(answer) == "table" then answer else nil
end

local function buildForm(self: any)
	local on = sheet(self, "BugForm", "What broke?")
	self.form = on
	on.kinds = {}
	local w = (INNER - 20) / 3
	local function paint()
		for i, b in on.kinds do
			b.BackgroundColor3 = if i == self.kind then Style.tape else Style.shade
		end
	end
	for i, kind in Kinds.list do
		on.kinds[i] = on.button(kind, 32 + (i - 1) % 3 * (w + 10), 90 + (i - 1) // 3 * 48, w, Style.shade, function()
			self.kind = i
			paint()
		end)
		on.kinds[i].TextColor3 = Style.ink
	end
	paint()
	on.box = Style.make("TextBox", on.paper, {
		Position = UDim2.fromOffset(32, 200), Size = UDim2.fromOffset(INNER, 210), BackgroundTransparency = 0, BackgroundColor3 = Style.chalk, TextColor3 = Style.ink, TextSize = 20, TextWrapped = true, MultiLine = true, ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, PlaceholderText = "What did you do, and what happened then?", PlaceholderColor3 = Style.grey,
	})
	Style.make("UIPadding", on.box, { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10) })
	on.count = Style.words(on.paper, "", 17, Style.text, Style.ink, 32, 418, INNER, { TextXAlignment = RIGHT })
	Style.words(on.paper, "Your car, the place on the road and what you play on go along with it.", 17, Style.text, Style.ink, 32, 444, INNER)
	local function count()
		local length = utf8.len(on.box.Text) or 0
		on.count.Text = `{length} / {Kinds.MOST}`
		on.count.TextColor3 = if length > Kinds.MOST then Style.red else Style.ink
	end
	on.box:GetPropertyChangedSignal("Text"):Connect(count)
	count()
	on.send = on.button("Send", W - 32 - 150, H - 62, 150, Style.red, function()
		self:send()
	end)
end

function Bugs.send(self: any)
	if self.isBusy then
		return
	end
	local on = self.form
	self.isBusy = true
	on.say.Text = "Sending..."
	local answer = ask(self, "send", Kinds.list[self.kind], on.box.Text, self.facts())
	self.isBusy = false
	on.say.Text = if answer then answer.said else "The server does not answer"
	if answer and answer.isFine then
		on.box.Text = ""
		Sounds.play("buy", nil, 0.6)
		task.delay(1.4, function()
			if self.isOpen and on.gui.Enabled and on.box.Text == "" then
				self:close()
			end
		end)
	else
		Sounds.play("no")
	end
end

local function ago(seconds: number): string
	if seconds < 3600 then
		return `{math.max(math.floor(seconds / 60), 0)} min ago`
	elseif seconds < 86400 * 2 then
		return `{math.floor(seconds / 3600)} h ago`
	end
	return `{math.floor(seconds / 86400)} days ago`
end

local function show(self: any)
	local on, list = self.pile, self.list
	self.isSure = false
	on.drop.Text = "Done, throw away"
	self.at = math.clamp(self.at, 1, math.max(#list, 1))
	local report = list[self.at]
	on.which.Text = if report then `{self.at} of {#list}` else ""
	on.kind.Text = if report then report.kind else "Nothing here"
	on.who.Text = if report then `{report.by}   {ago(self.now - report.at)}   version {report.version}` else "Nobody has complained. Good."
	on.text.Text = if report then report.text else ""
	local lines = {}
	if report then
		for _, name in Kinds.facts do
			if report.facts[name] then
				table.insert(lines, `{NAMES[name] or name}: {report.facts[name]}`)
			end
		end
	end
	on.facts.Text = table.concat(lines, "     ")
end

local function fetch(self: any, ...: any)
	if self.isBusy then
		return
	end
	self.isBusy = true
	local answer = ask(self, ...)
	self.isBusy = false
	if answer and answer.list then
		self.list, self.now = answer.list, answer.now
		self.pile.say.Text = ""
		show(self)
	else
		self.pile.say.Text = "They could not be fetched"
	end
end

local function buildPile(self: any)
	local on = sheet(self, "BugPile", "Bug reports")
	self.pile = on
	on.which = Style.words(on.paper, "", 20, Style.marker, Style.blue, 0, 30, W - 150, { TextXAlignment = RIGHT })
	on.kind = Style.words(on.paper, "", 28, Style.bold, Style.red, 32, 86, INNER)
	on.who = Style.words(on.paper, "", 18, Style.text, Style.ink, 32, 122, INNER)
	on.text = Style.words(on.paper, "", 22, Style.text, Style.ink, 32, 162, INNER, { TextWrapped = true, Size = UDim2.fromOffset(INNER, 220), TextYAlignment = Enum.TextYAlignment.Top })
	on.facts = Style.words(on.paper, "", 17, Style.text, Style.ink, 32, 392, INNER, { TextWrapped = true, Size = UDim2.fromOffset(INNER, 74), TextYAlignment = Enum.TextYAlignment.Top })
	local function turn(by: number)
		return function()
			if #self.list > 0 then
				self.at = (self.at - 1 + by) % #self.list + 1
				show(self)
			end
		end
	end
	on.before = on.button("<", 32, H - 62, 60, Style.ink, turn(-1))
	on.after = on.button(">", 100, H - 62, 60, Style.ink, turn(1))
	on.say.Position = UDim2.fromOffset(178, H - 54)
	on.drop = on.button("Done, throw away", W - 32 - 190, H - 62, 190, Style.red, function(b: any)
		local report = self.list[self.at]
		if not report then
			return
		elseif not self.isSure then
			self.isSure = true
			b.Text = "Sure?"
			return
		end
		fetch(self, "drop", report.id)
	end)
end

function Bugs.open(self: any)
	if not self.form then
		buildForm(self)
	end
	self:close()
	self.isOpen = true
	self.form.say.Text = ""
	self.form.gui.Enabled = true
end

-- Yields until they are there.
function Bugs.look(self: any)
	if not self.pile then
		buildPile(self)
	end
	self:close()
	self.isOpen = true
	self.at = 1
	self.pile.say.Text = "Fetching them..."
	self.pile.gui.Enabled = true
	fetch(self, "list")
end

function Bugs.close(self: any)
	self.isOpen = false
	for _, on in { self.form or false, self.pile or false } do
		if on then
			(on :: any).gui.Enabled = false
		end
	end
	if self.form then
		self.form.box:ReleaseFocus()
	end
end

-- Whatever is pressed while it is open.
function Bugs.key(self: any, key: Enum.KeyCode)
	if key == Enum.KeyCode.Escape or key == Enum.KeyCode.ButtonB then
		self:close()
	elseif UserInputService:GetFocusedTextBox() then
		return
	elseif self.pile and self.pile.gui.Enabled and #self.list > 0 and (key == Enum.KeyCode.Left or key == Enum.KeyCode.Right) then
		self.at = (self.at - 1 + (if key == Enum.KeyCode.Right then 1 else -1)) % #self.list + 1
		show(self)
	end
end

return Bugs

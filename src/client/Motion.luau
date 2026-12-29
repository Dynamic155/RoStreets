--!strict
-- How things move on the screens. Everything is made of steel plates: they slide in from the side they are mounted on,
-- stop hard, and leave quicker than they came. A new movement replaces the old one, and nothing has to be waited for.
local Sounds = require("./Sounds")
local Style = require("./Style")

local Motion = {}

-- Whether the player would rather have things stand still.
Motion.isCalm = false

local HERE, AWAY = 0.34, 0.15 -- s, for a panel
local EACH = 0.03 -- s from one row to the next
local MOST = 9 -- rows that come one by one; whatever is further down is there already
local Out, In = Enum.EasingDirection.Out, Enum.EasingDirection.In
local Quint, Quad, Back = Enum.EasingStyle.Quint, Enum.EasingStyle.Quad, Enum.EasingStyle.Back

type Side = { target: any, home: UDim2, off: UDim2, order: number }

-- The panels of a screen, each with where it belongs and where it goes when it is put away.
local function sides(on: any, isNear: boolean?): { Side }
	local found: { Side } = {}
	for _, child in on.root:GetChildren() do
		local at = child:GetAttribute("Side")
		-- The title stays where it is when only the tab beside it changes.
		if at and not (isNear and child == on.top and on.group) then
			local home = UDim2.fromScale(at.X, at.Y)
			local scale = child:FindFirstChildOfClass("UIScale")
			local k = if scale then scale.Scale else 1
			local w, h = child.Size.X.Offset * k, child.Size.Y.Offset * k
			local isBar = child == on.bar
			local off = if isBar or at.X == 0.5 then UDim2.fromOffset(0, h) elseif at.X == 0 then UDim2.fromOffset(-w, 0) else UDim2.fromOffset(w, 0)
			-- What is read first comes first: title, left, right, below, and the keys last.
			local order = if child == on.top then 0 elseif isBar then 4 elseif at.X == 0 then 1 elseif at.X == 1 then 2 else 3
			table.insert(found, { target = child, home = home, off = home + off, order = order })
		end
	end
	return found
end

-- Rows of a list, one after the other, out of its left edge.
function Motion.deal(rows: { any }, from: number?)
	if Motion.isCalm then
		return
	end
	local first = 0
	for _, row in rows do
		local press = row.press or row.card
		if press and press.Visible then
			first += 1
			if first > MOST then
				break
			end
			local home = press:GetAttribute("Home") or press.Position
			press:SetAttribute("Home", home)
			press.Position = home - UDim2.fromOffset(press.Size.X.Offset + 60, 0)
			Style.move(press, 0.28, { Position = home }, Quint, Out, (from or 0) + (first - 1) * EACH)
		end
	end
end

-- Cards on a counter, pushed along from the side they come from. way: 1 from the right.
function Motion.push(cards: { any }, way: number)
	if Motion.isCalm then
		return
	end
	for i, card in cards do
		local home = card:GetAttribute("Home") or card.Position
		card:SetAttribute("Home", home)
		card.Position = home + UDim2.fromOffset(way * 44, 0)
		Style.move(card, 0.22, { Position = home }, Quint, Out, (if way > 0 then i - 1 else #cards - i) * 0.018)
	end
end

-- isJoined: whatever is on the left at the top is there already, and only what lies on it still comes.
function Motion.arrive(on: any, isNear: boolean?, isJoined: boolean?)
	local wait = if isNear then 0.05 else 0.08
	for _, side in sides(on, isNear) do
		if Motion.isCalm or isJoined and side.home.X.Scale == 0 and side.home.Y.Scale == 0 then
			side.target.Position = side.home
			continue
		end
		side.target.Position = side.off
		Style.move(side.target, if isNear then HERE * 0.8 else HERE, { Position = side.home }, Quint, Out, wait + side.order * 0.05)
	end
	if Motion.isCalm then
		return
	end
	local list = if on.rows and on.entries then on.rows elseif on.list then on.list.rows else on.dealt
	if list then
		Motion.deal(list, wait + 0.1)
	end
	if not isNear then
		-- When the plates have hit their stops, not when they set off.
		task.delay(wait + 0.2, function()
			Sounds.play("tick", nil, 0.5, 0.6)
		end)
	end
end

-- Puts a screen away. Returns how long that takes.
function Motion.leave(on: any, isNear: boolean?): number
	if Motion.isCalm then
		return 0
	end
	for _, side in sides(on, isNear) do
		Style.move(side.target, AWAY, { Position = side.off }, Quad, In)
	end
	return AWAY
end

-- A button gives way under the finger and comes back.
function Motion.click(press: any)
	if Motion.isCalm then
		return
	end
	local home = press:GetAttribute("Home") or press.Position
	press:SetAttribute("Home", home)
	press.Position = home + UDim2.fromOffset(0, 4)
	Style.move(press, 0.16, { Position = home }, Back, Out)
end

-- Something that has just been bolted on: up, and down onto its place. The sound belongs to the moment it lands.
function Motion.bolt(target: any, sound: string?)
	local home = target:GetAttribute("Home") or target.Position
	target:SetAttribute("Home", home)
	if not Motion.isCalm then
		target.Position = home - UDim2.fromOffset(0, 16)
		Style.move(target, 0.16, { Position = home }, Quad, In)
	end
	if sound then
		task.delay(if Motion.isCalm then 0 else 0.15, function()
			Sounds.play(sound)
		end)
	end
end

-- A plate that falls into its place in the middle of the screen, with a thump when it gets there.
function Motion.land(card: any, sound: string?)
	if Motion.isCalm then
		card.Position = UDim2.fromScale(0.5, 0.5)
	else
		card.Position = UDim2.fromScale(0.5, -0.6)
		Style.move(card, 0.42, { Position = UDim2.fromScale(0.5, 0.5) }, Back, Out)
	end
	task.delay(if Motion.isCalm then 0 else 0.2, function()
		Sounds.play(sound or "drop", nil, 0.3, 0.8)
	end)
end

return Motion

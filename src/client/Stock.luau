--!strict
-- This player's cash, parts, paint and settings, as the server last told, plus what has been asked for since.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.Garage.Catalog)
local Options = require(Shared.Garage.Options)

local Stock = {}
Stock.__index = Stock

-- Yields until the server has read the save.
function Stock.new()
	local self: any = setmetatable({
		remote = ReplicatedStorage:WaitForChild("Shop") :: RemoteFunction,
		store = ReplicatedStorage:WaitForChild("Store") :: RemoteFunction,
		onPlate = function() end,
		cash = 0,
		garage = Catalog.new(),
		settings = Options.read(nil),
		plate = "", -- own words, or ""
		chances = 0,
		asked = 0, -- counts questions, so that an old answer does not undo a newer choice
		waiting = {} :: { [string]: any }, -- sent a moment later, in one go
		onChange = function() end,
	}, Stock)
	self:ask("look")
	return self
end

-- Yields. Returns whether the server agreed, or nil when it gave no answer.
function Stock.ask(self: any, action: string, a: any?, b: any?): boolean?
	self.asked += 1
	local mine = self.asked
	local ok, answer = pcall(function()
		return self.remote:InvokeServer(action, a, b)
	end)
	if not ok or type(answer) ~= "table" then
		return nil
	end
	self.cash, self.plate, self.chances = answer.cash, answer.plate or "", answer.chances or 0
	if mine == self.asked and next(self.waiting) == nil then
		self.garage = Catalog.read(answer.garage, answer.garage.passes)
		self.settings = Options.read(answer.settings)
	elseif type(answer.garage.passes) == "table" then
		-- Something newer is on its way to the server, but what was bought counts at once.
		self.garage.passes = answer.garage.passes
	end
	self.onChange()
	return answer.ok == true
end

-- Own words for the plate. Yields. Returns what is on it now, or nil when that was refused.
function Stock.write(self: any, text: string): string?
	local ok, answer = pcall(function()
		return self.store:InvokeServer("plate", text)
	end)
	if not ok or type(answer) ~= "string" then
		return nil
	end
	self.plate = answer
	self.onPlate()
	return answer
end

-- Uses up a second chance. Yields. Returns whether there was one.
function Stock.useChance(self: any): boolean
	local ok, answer = pcall(function()
		return self.store:InvokeServer("chance")
	end)
	if ok and answer == true then
		self.chances = math.max(0, self.chances - 1)
		return true
	end
	return false
end

-- Yields until the server has taken the money.
function Stock.buy(self: any, id: string): boolean
	local thing = Catalog.find(id)
	if not thing or self.cash < thing.price then
		return false
	end
	local ok = self:ask("buy", id) == true
	if ok then
		self.garage.owned[id] = true
	end
	return ok
end

local function soon(self: any, key: string, action: string, a: any, b: any?, wait: number?)
	local isNew = self.waiting[key] == nil
	self.waiting[key] = { action, a, b }
	if isNew then
		task.delay(wait or 0.35, function()
			self:flush(key)
		end)
	end
end

function Stock.flush(self: any, key: string)
	local what = self.waiting[key]
	self.waiting[key] = nil
	if what then
		-- Busy: once more in a while, unless something newer is waiting by then.
		if self:ask(what[1], what[2], what[3]) == nil and self.waiting[key] == nil then
			soon(self, key, what[1], what[2], what[3], 1.2)
		end
	end
end

-- These show at once and reach the server a moment later.
function Stock.fit(self: any, slot: string, id: string): boolean
	if not Catalog.fit(self.garage, slot, id) then
		return false
	end
	soon(self, slot, "fit", slot, id)
	return true
end

function Stock.paint(self: any, paint: any)
	self.garage.paint = Catalog.paint(self.garage, paint)
	soon(self, "paint", "paint", self.garage.paint)
end

function Stock.set(self: any, id: string, value: number)
	self.settings[id] = value
	soon(self, "settings", "settings", self.settings)
end

return Stock

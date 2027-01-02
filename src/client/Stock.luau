--!strict
-- This player's cash, parts, paint and settings, as the server last told, plus what has been asked for since.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cars = require(Shared.Garage.Cars)
local Catalog = require(Shared.Garage.Catalog)
local Options = require(Shared.Garage.Options)
local Setup = require(Shared.Garage.Setup)
local Wear = require(Shared.Garage.Wear)

local Stock = {}
Stock.__index = Stock

-- Yields until the server has read the save.
function Stock.new()
	local self: any = setmetatable({
		remote = ReplicatedStorage:WaitForChild("Shop") :: RemoteFunction,
		store = ReplicatedStorage:WaitForChild("Store") :: RemoteFunction,
		onPlate = function() end,
		cash = 0,
		car = "coupe", -- the one being driven
		garages = {} :: { [string]: any }, -- of every car that is owned
		garage = Catalog.new(), -- of the one being driven
		settings = Options.read(nil),
		plate = "", -- own words, or ""
		chances = 0,
		sending = 0, -- questions without an answer yet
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
	self.sending += 1
	local ok, answer = pcall(function()
		return self.remote:InvokeServer(action, a, b)
	end)
	self.sending -= 1
	if not ok or type(answer) ~= "table" then
		return nil
	end
	self.cash, self.plate, self.chances = answer.cash, answer.plate or "", answer.chances or 0
	if mine == self.asked and next(self.waiting) == nil then
		self.garages = {}
		for id, garage in answer.garages do
			self.garages[id] = Catalog.read(garage, garage.passes, id)
		end
		self.car = answer.car
		self.garage = self.garages[self.car]
		self.settings = Options.read(answer.settings)
	elseif self.car == answer.car then
		-- Something newer is on its way to the server, but what was bought counts at once.
		self.garage.passes = answer.garages[answer.car].passes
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
	local thing = Catalog.find(self.garage, id)
	if not thing or self.cash < thing.price then
		return false
	end
	local ok = self:ask("buy", id) == true
	if ok then
		self.garage.owned[id] = true
	end
	return ok
end

-- What has been fitted to this car has to reach the server before it hears of another one. Yields.
local function settled(self: any)
	local start = os.clock()
	for key in self.waiting do
		task.spawn(self.flush, self, key)
	end
	while (next(self.waiting) ~= nil or self.sending > 0) and os.clock() - start < 6 do
		task.wait()
	end
end

-- Whether a car that comes with a pass may be had.
function Stock.may(self: any, car: string): boolean
	local pass = Cars.find(car).pass
	return pass == nil or self.garage.passes[pass] == true
end

function Stock.has(self: any, car: string): boolean
	return self.garages[car] ~= nil
end

-- Takes another car that is owned. Yields. Returns whether that worked.
function Stock.drive(self: any, car: string): boolean
	if car == self.car then
		return true
	end
	settled(self)
	return self:ask("drive", car) == true and self.car == car
end

-- Buys a car and takes it. Yields.
function Stock.buyCar(self: any, car: string): boolean
	if self:has(car) or self.cash < Cars.find(car).price or not self:may(car) then
		return false
	end
	settled(self)
	return self:ask("buyCar", car) == true and self.car == car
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

function Stock.tune(self: any, setup: any)
	self.garage.setup = Setup.read(setup)
	soon(self, "setup", "setup", self.garage.setup)
end

-- What the driving has done to this car. Tells the server now and then, and only when there is something to tell.
function Stock.wearOut(self: any, wear: Wear.Wear)
	local before = self.garage.wear
	local now = Wear.more(before, wear)
	if math.max(now.front - before.front, now.rear - before.rear, now.engine - before.engine) > 0.004 then
		self.garage.wear = now
		soon(self, "wear", "wear", self.car, now)
	end
end

-- What the car has been through, as far as it counts with these settings.
function Stock.wear(self: any): Wear.Wear
	return Wear.seen(self.garage.wear, self.settings.harm == 1)
end

-- Dollars, for the tires and for the engine.
function Stock.repairCost(self: any): (number, number)
	local car = Cars.find(self.car)
	return Wear.cost(self:wear(), car.price, car.pass ~= nil)
end

-- New tires and a healthy engine, or, for nothing, something that will do. Yields. Returns whether it is done.
function Stock.repair(self: any, isFree: boolean): boolean
	settled(self)
	return self:ask(if isFree then "patch" else "repair") == true
end

function Stock.set(self: any, id: string, value: number)
	self.settings[id] = value
	soon(self, "settings", "settings", self.settings)
end

return Stock

--!strict
--!native
--!optimize 2
-- A tire: how its pressure and temperature shape its stiffness and grip, and the force it makes from its slip.
local Tire = {}
Tire.__index = Tire

export type Settings = {
	gripAlong: number, -- peak grip at the rated load
	gripAcross: number,
	peakSlip: number, -- slip ratio where it grips most
	peakAngle: number, -- slip angle where it grips most, degrees
	slideGrip: number, -- share of the peak left when it slides
	ratedLoad: number, -- N
	loadLoss: number, -- share of grip lost per rated load on top
	pressure: number, -- bar, cold
	bestPressure: number, -- bar, warm
	stiffness: number, -- N/m, how hard the air pushes back at the best pressure
	relaxAlong: number, -- m of rolling before the force has built up
	relaxAcross: number,
	rollingResistance: number,
	wearRate: number?, -- how fast it wears, against an ordinary one
}

local AMBIENT = 22 -- deg C
local HEAT_CAPACITY = 5200 -- J/K of tread
local ATMOSPHERE = 1.013 -- bar
local TREAD = 2100 -- J of sliding that wear one off, for every newton it is made to carry
local ROLLS = 2.2 -- W for every such newton that it takes without wearing: rolling along and ordinary bends
local BALD = 0.24 -- share of the grip that is gone by then

-- The Magic Formula's shape factor. The stiffness factor follows, so that the peak lies exactly at a slip of 1.
local C = 1.45
local B = math.tan(math.pi / (2 * C))

function Tire.new(settings: Settings)
	return setmetatable({
		settings = settings,
		temperature = 48, -- tread, deg C; the car starts lightly warmed up
		gas = 40, -- air inside
		pressure = settings.pressure,
		-- Worked out from the above once per step.
		stiffness = settings.stiffness,
		condition = 1, -- grip from temperature and pressure
		peakSlip = settings.peakSlip,
		peakAcross = math.tan(math.rad(settings.peakAngle)),
		rolling = settings.rollingResistance,
		wear = 0, -- 0 new, 1 worn down
		wears = true,
	}, Tire)
end

export type Tire = typeof(Tire.new(nil :: any))

-- A new one, off the shelf.
function Tire.reset(self: Tire)
	self.temperature, self.gas, self.condition, self.wear = 48, 40, 1, 0
	Tire.update(self, 0, 0, 0)
end

-- heat: watts rubbed into the tread. Call once per step.
function Tire.update(self: Tire, heat: number, speed: number, dt: number)
	local s = self.settings
	if heat ~= heat then
		heat = 0 -- one such number would stay in the rubber for good
	end
	if self.wears then
		-- Hot rubber comes off more easily.
		self.wear = math.min(1, self.wear + math.max(heat - s.ratedLoad * ROLLS, 0) * dt / (TREAD * s.ratedLoad) * (if self.temperature > 110 then 1.6 else 1) * (s.wearRate or 1))
	end
	local cooling = (self.temperature - AMBIENT) * (16 + 1.1 * speed)
	self.temperature = math.clamp(self.temperature + (heat - cooling) / HEAT_CAPACITY * dt, AMBIENT, 170)
	self.gas += (self.temperature - self.gas) * math.min(dt / 45, 1)
	-- Warm air pushes harder: pressure follows absolute temperature.
	self.pressure = (s.pressure + ATMOSPHERE) * (self.gas + 273) / 293 - ATMOSPHERE

	local p = self.pressure / s.bestPressure
	self.stiffness = s.stiffness * (0.35 + 0.65 * p)
	-- A soft tire leans further before it pushes; a hard one has a smaller footprint.
	local lean = math.clamp(1 + 0.4 * (1 - p), 0.8, 1.4)
	self.peakSlip = s.peakSlip * lean
	self.peakAcross = math.tan(math.rad(s.peakAngle * lean))
	self.rolling = s.rollingResistance * math.max(p, 0.3) ^ -0.6
	local cold = math.max(0, 55 - self.temperature) * 0.0015
	local hot = math.max(0, self.temperature - 110) * 0.0025
	self.condition = math.max(0.75, 1 - cold - hot) * (1 - 0.3 * (p - 1) ^ 2) * (1 - BALD * self.wear ^ 1.4)
end

-- Peak grip under a load. A tire carrying twice the load does not grip quite twice as hard.
function Tire.loadFactor(self: Tire, load: number): number
	local s = self.settings
	return self.condition * math.clamp(1 - s.loadLoss * (load / s.ratedLoad - 1), 0.6, 1.2)
end

-- Share of the peak grip at a slip measured against the peak's own slip.
function Tire.curve(self: Tire, slip: number): number
	local y = math.sin(C * math.atan(B * slip))
	-- Sliding rubber settles at its own level.
	return if slip > 1 then math.max(y, self.settings.slideGrip) else y
end

return Tire

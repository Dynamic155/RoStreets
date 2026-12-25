--!strict
-- Written by tools/traffic.py. Half the track and the width of the tires, in metres.
return {
	Hatch = { track = 0.75, tire = 0.2 },
	Sedan = { track = 0.78, tire = 0.2 },
	Suv = { track = 0.8, tire = 0.23 },
	Pickup = { track = 0.8, tire = 0.24 },
	Van = { track = 0.83, tire = 0.21 },
	Truck = { track = 0.96, tire = 0.27 },
	Bus = { track = 1.03, tire = 0.29 },
	BusRight = { track = 1.03, tire = 0.29 },
} :: { [string]: { track: number, tire: number } }

--!strict
-- What was new in each update, newest first. The main menu shows the newest one to everybody who has not seen it, and a big
-- one brings the opening film back before that. No Roblox calls.
--
-- For a new update: put it on top of the list.
--   A big one gets a number, one higher than the last: everybody sees the film again, and then what is new.
--   A small one gets none: it can be read under Settings, Help, What's new, and nobody is stopped for it.
-- Seven lines fit on the card. The first words of each are bold, the rest is one sentence of up to 60 letters.
export type Update = { version: string, name: string, number: number?, lines: { { string } } }

local Updates = {}

Updates.list = {
	{
		version = "1.4.1", name = "Fewer spins", lines = {
			{ "Engine damage", "Off for new players. Settings, Driving turns it on" },
			{ "A broken engine", "You are asked before you set off with one" },
			{ "Counter-steer help", "New: catches a slide before it becomes a spin" },
			{ "Drift and gymkhana", "The other assists are off there, so the car slides" },
		},
	},
	{
		version = "1.4", name = "Sideways", number = 4, lines = {
			{ "Other racers", "They weave through traffic. Catch one, honk, and race" },
			{ "Drift", "A track of its own, two laps, and points for angle" },
			{ "Gymkhana", "Cones, donuts and crates, against the clock" },
			{ "Tires and gearboxes", "Drift, race, drag, rain and trail. See Customize" },
			{ "Repairs", "Wear stays on the car. Pay, or take a free used set" },
			{ "A new money truck", "Armoured, and it goes up with a bang. So do runaways" },
			{ "Clearer lesson", "The cars that show the way are easier to see through" },
		},
	},
	{
		version = "1.3", name = "Hands on the lever", number = 3, lines = {
			{ "Manual gearbox", "Change gear yourself. Settings, Driving" },
			{ "Your own keys", "Every key can be changed. Settings, Keys" },
			{ "Tire wear", "Drifts cost rubber, and worn tires hold less" },
			{ "Engine damage", "Knocks cost power. Mind the limiter too" },
			{ "Drivers with a temper", "Nervous, pushy and slow ones. Try your horn" },
			{ "Fire and smoke", "New nitrous flames and tire smoke" },
			{ "Motion blur", "What rushes past smears. Off in Settings, Picture" },
		},
	},
	{
		version = "1.2.1", name = "Looks and money", lines = {
			{ "Better light", "Longer golden sunsets and bluer nights" },
			{ "Softer effects", "New light trails, wind and sparks" },
			{ "Smoother traffic", "Cars steer aside now, they no longer slide" },
			{ "New car prices", "Most cars cost more. Everything you own stays yours" },
			{ "Deliveries", "The three biggest trailers pay a little less" },
		},
	},
	{
		version = "1.2", name = "Night Shift", number = 2, lines = {
			{ "Night Shift", "Six odd jobs with odd passengers. Look under Missions" },
			{ "Eight more cars", "Six in the shop, one for VIP, one for meeting the owner" },
			{ "An opening film", "Starring your own car, from the garage through the city" },
			{ "Music", "A theme for the menu, and a car radio with four stations" },
			{ "Real engine sounds", "Every car has a voice of its own, and so has the traffic" },
			{ "Toys and wraps", "Cat ears, a rubber duck, and new wraps for every car" },
			{ "A whole new menu", "One garage for everything, in a colour you pick" },
		},
	},
	{
		version = "1.1", name = "Highway", lines = {
			{ "Highway", "Heavy traffic, and points for driving between two cars" },
			{ "Events", "A money truck, a runaway car, and a minute to wreck things" },
			{ "Tuning", "Brakes, ride height, springs and gearing, all for free" },
			{ "Things that fly", "Bins, signs, stalls and lamps pay points when you hit them" },
			{ "More to see", "A skyline, mountains, balloons and fireworks" },
			{ "Quicker steering", "The car answers faster at high speed" },
		},
	},
	{
		version = "1.0", name = "The first one", lines = {
			{ "An endless road", "City, country, highway, coast, mountains, tunnels and bridges" },
			{ "Slipstreaming", "Tuck in, load up, slingshot past" },
			{ "Crashes", "Cars dent, scratch and lose parts" },
			{ "A garage", "Eight cars, with parts, paint and liveries" },
			{ "Friends", "Rooms for up to eight, to cruise or to race" },
			{ "Deliveries", "Seven trailers, and jobs that pay" },
		},
	},
} :: { Update }

-- The newest big one. Players carry the number of the last one they saw, in their hidden settings.
Updates.number = 0
for _, update in Updates.list do
	Updates.number = math.max(Updates.number, update.number or 0)
end

return Updates

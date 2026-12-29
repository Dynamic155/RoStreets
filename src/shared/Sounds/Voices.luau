--!strict
-- Written by tools/sounds.py: at how many turns a minute each engine was recorded, with the foot down and off it.
return {
	kei = { on = { 1000, 2296, 4024, 5896, 7696 }, off = { 1000, 3304, 6040 } },
	hot = { on = { 900, 2106, 3714, 5456, 7131 }, off = { 900, 3044, 5590 } },
	boxer = { on = { 1000, 2152, 3688, 5352, 6952 }, off = { 1000, 3048, 5480 } },
	six = { on = { 900, 2052, 3588, 5252, 6852 }, off = { 900, 2948, 5380 } },
	vee = { on = { 700, 1708, 3052, 4508, 5908 }, off = { 700, 2492, 4620 } },
	flat = { on = { 1000, 2332, 4108, 6032, 7882 }, off = { 1000, 3368, 6180 } },
	future = { on = { 900, 2178, 3882, 5728, 7503 }, off = { 900, 3172, 5870 } },
	vsix = { on = { 750, 1803, 3207, 4728, 6190 }, off = { 750, 2622, 4845 } },
	diesel = { on = { 600, 960, 1440, 1960, 2460 }, off = { 600, 1240, 2000 } },
} :: { [string]: { on: { number }, off: { number } } }

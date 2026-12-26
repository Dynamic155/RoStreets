--!strict
-- Written by tools/props.py. The size of each building in metres, and where on its front there is room for names:
-- x, y, z, width and height, from its middle.
return {
	Brick = { width = 15, depth = 13, ground = 4.2, middle = 9.9, most = 2, names = { { -5, 3.51, 6.62, 4.05, 0.42 }, { 0, 3.51, 6.62, 4.05, 0.42 }, { 5, 3.51, 6.62, 4.05, 0.42 } } },
	Stone = { width = 20, depth = 16, ground = 5.2, middle = 10.8, most = 3, names = {  } },
	Glass = { width = 24, depth = 20, ground = 5.5, middle = 11.4, most = 5, names = { { 0, 5.05, 10, 7, 0.55 } } },
	Flats = { width = 17, depth = 13, ground = 3.4, middle = 9, most = 3, names = {  } },
	Slab = { width = 22, depth = 14, ground = 4.4, middle = 10.5, most = 4, names = { { -8.25, 3.71, 7.12, 4.6, 0.42 }, { -2.75, 3.71, 7.12, 4.6, 0.42 }, { 2.75, 3.71, 7.12, 4.6, 0.42 }, { 8.25, 3.71, 7.12, 4.6, 0.42 } } },
	Narrow = { width = 8.5, depth = 12, ground = 4.2, middle = 9.6, most = 1, names = { { 0, 3.51, 6.12, 7, 0.42 } } },
	Shop = { width = 13, depth = 11, ground = 4.4, middle = 0, most = 0, names = { { -3.25, 3.71, 5.62, 5.4, 0.42 }, { 3.25, 3.71, 5.62, 5.4, 0.42 } } },
	Station = { width = 27, depth = 21, ground = 4, middle = 0, most = 0, names = { { -4, 3.31, -3.38, 7, 0.42 }, { 4, 3.31, -3.38, 7, 0.42 } } },
	Tanks = { width = 22, depth = 17, ground = 0, middle = 0, most = 0, names = {  } },
	ContainersA = { width = 14, depth = 9, ground = 0, middle = 0, most = 0, names = {  } },
	Diner = { width = 25, depth = 15, ground = 0, middle = 0, most = 0, names = { { 0, 5, -2.08, 8.8, 1.3 } } },
	Motel = { width = 37, depth = 19, ground = 0, middle = 0, most = 0, names = { { 0, 6.55, -0.7, 9, 0.62 } } },
	Warehouse = { width = 26, depth = 20, ground = 0, middle = 0, most = 0, names = { { 0, 6.2, 10.2, 8.4, 0.95 } } },
	Factory = { width = 32, depth = 20, ground = 0, middle = 0, most = 0, names = { { 0, 5.85, 10.3, 10.2, 1 } } },
	Stadium = { width = 134, depth = 106, ground = 0, middle = 0, most = 0, names = { { 0, 18, 54.1, 24, 3.6 } } },
} :: { [string]: { width: number, depth: number, ground: number, middle: number, most: number, names: { { number } } } }

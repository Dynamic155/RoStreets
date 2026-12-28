--!strict
-- Your own liveries. Draw one with a template from the liveries folder, upload it to Roblox as an image, and add a line
-- here. How it all goes: docs/LIVERIES.md.
export type CustomWrap = {
	car: string, -- coupe, truck, hatch, muscle, super, offroad, van, lorry, cruiser, neon, kei, wagon, rally, sedan, roadster or taxi
	id: string, -- a word of its own, letters and digits only; never change it once people have bought it
	name: string, -- what the shop calls it
	price: number,
	note: string?, -- a line under it
	image: number, -- the number Roblox gave the picture
}

local list: { CustomWrap } = {
	-- { car = "coupe", id = "MyFirst", name = "My first livery", price = 2500, note = "Drawn by hand", image = 1234567890 },
}

return list

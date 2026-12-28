--!strict
-- Who rings the smallest odd-job company in town. All of them are our own. Their faces are drawn by client/Portrait.
export type Person = { id: string, name: string, about: string, color: { number } } -- color: of their chat bubbles

local People: { [string]: Person } = {
	boss = { id = "boss", name = "Boss", about = "shelf cat, runs the company", color = { 246, 214, 158 } },
	wisp = { id = "wisp", name = "Wisp", about = "ghost, only a little bit dead", color = { 200, 216, 248 } },
	dragon = { id = "dragon", name = "Dragon", about = "scary car, soft cakes", color = { 216, 236, 210 } },
	neko = { id = "neko", name = "Neko", about = "professional napper", color = { 252, 200, 226 } },
	fizz = { id = "fizz", name = "Fizz", about = "vending machine with dreams", color = { 186, 230, 222 } },
	gran = { id = "gran", name = "Granny Gear", about = "81 years young", color = { 220, 204, 244 } },
	slash = { id = "slash", name = "Slash", about = "fastest in the city, he says", color = { 250, 190, 184 } },
}
return People

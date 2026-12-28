--!strict
-- What is sold for Robux. The numbers come from the Creator Dashboard, under Monetization: see docs/PASSES.md.
-- While one is 0, that offer is shown in the shop but cannot be bought.
-- robux: what to charge for it. Roblox knows the real price; this one is only shown until it has answered.
export type Offer = { id: number, name: string, robux: number, note: string, lines: { string } }
export type Product = Offer & { cash: number?, chances: number? }

local Offers = {}

-- Bought once, kept for good.
Offers.passes = {
	cash = { id = 2134066290, name = "2x Cash", robux = 249, note = "every run, for good", lines = { "Every run pays double.", "Works together with the night bonus and VIP." } },
	vip = { id = 2134112443, name = "VIP", robux = 399, note = "the back room", lines = { "The cruiser, with a chrome cat on its nose.", "Crown wheels, roof crown, candy paint, royal wrap.", "Gold plates. Runs pay 20% more, nitrous fills faster." } },
	glow = { id = 2133545888, name = "Underglow", robux = 149, note = "for the night shift", lines = { "Neon under the car, in any of 15 colours.", "With the colour mixer, any colour at all." } },
	plate = { id = 2134212332, name = "Custom plate", robux = 99, note = "say it with eight letters", lines = { "Your own words on the number plates.", "Change them as often as you like." } },
} :: { [string]: Offer }

-- Bought as often as one likes.
Offers.products = {
	small = { id = 3752915782, name = "$5,000", robux = 49, note = "pocket money", lines = { "Enough for a turbo, or a set of wheels and a wing." }, cash = 5000 },
	medium = { id = 3752916308, name = "$20,000", robux = 149, note = "payday", lines = { "Enough to build most of an engine." }, cash = 20000 },
	large = { id = 3752916485, name = "$60,000", robux = 349, note = "don't ask", lines = { "Enough for just about everything in the workshop." }, cash = 60000 },
	chance = { id = 3752914745, name = "Second chance", robux = 25, note = "for one bad corner", lines = { "Wrecked? Carry on with a fresh car and keep your points.", "Once a run. What you do not use is kept for later." }, chances = 1 },
} :: { [string]: Product }

Offers.order = { "cash", "vip", "glow", "plate", "small", "medium", "large", "chance" }

function Offers.find(key: string): Offer?
	return Offers.passes[key] or Offers.products[key]
end

-- How much more a run pays.
function Offers.pay(passes: { [string]: boolean }): number
	return (if passes.cash then 2 else 1) * (if passes.vip then 1.2 else 1)
end

Offers.LONGEST = 8 -- letters on a plate

-- What fits on a plate, or nil if nothing is left of it.
function Offers.plate(text: any): string?
	if type(text) ~= "string" or #text > 64 then
		return nil
	end
	local clean = string.gsub(string.upper(text), "[^A-Z0-9 %-]", "")
	clean = string.gsub(clean, "%s+", " ")
	clean = string.match(string.sub((string.match(clean, "^%s*(.-)%s*$") :: string), 1, Offers.LONGEST), "^(.-)%s*$") :: string
	return if string.find(clean, "[A-Z0-9]") then clean else nil
end

-- What everybody else drives around with.
function Offers.plateFor(userId: number): string
	return string.format("SST %03d", math.abs(userId * 7 + 113) % 1000)
end

return Offers

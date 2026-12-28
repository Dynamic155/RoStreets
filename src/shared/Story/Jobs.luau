--!strict
-- The jobs of Night Shift, in the order they come in. What somebody likes and what they say is all here; the rules that
-- make stars of it are in Shift, and client/Night puts it on the road. No Roblox calls.

-- What the mood does, out of 100. Everything is optional.
export type Likes = {
	start: number, -- how they get in
	knock: number, -- lost for the hardest knock
	brake: { number }?, -- m/s2 of braking they put up with, and what a second of more costs
	turn: { number }?, -- the same, going round corners
	fast: { number }?, -- km/h from which it is fun, and what a second of that gives
	slow: { number }?, -- km/h below which it is dull, and what a second costs
	near: number?, -- for a close pass
	horn: number?, -- for every second of it
	calm: number?, -- for every second in which nothing was wrong
}
export type Line = { who: string, text: string?, face: string? } -- face alone is a sticker
export type Job = {
	id: string, kind: string, who: string, title: string, short: string, -- kind: Taxi, Parcel or Race
	road: string, sight: string?, metres: number, -- sight: where it ends, if that has to be somewhere special
	traffic: number, time: number, -- as in the settings
	needs: number, cash: number, -- stars that have to be there already, and what three of them pay
	gift: string?, -- something for the garage, the first time
	stars: { number }?, -- mood for the second and the third
	likes: Likes?,
	pace: number?, -- km/h, of a rival
	passes: number?, -- close ones for a star
	chat: { Line },
	begin: string,
	way: { { any } }, -- share of the way, and what they say there
	says: { [string]: { string } }, -- by what happened
	bye: { string }, -- for one, two and three stars
	lost: string,
}

local Jobs = {}

Jobs.list = {
	{
		id = "wind", kind = "Taxi", who = "wisp", title = "A ghost wants to feel the wind", short = "Fast, please",
		road = "Highway", metres = 3200, traffic = 0.45, time = 2, needs = 0, cash = 900,
		likes = { start = 45, knock = 16, fast = { 110, 2.6 }, slow = { 70, 2.5 }, near = 4 },
		chat = {
			{ who = "boss", text = "Wake up. The phone rang. We are a company now." },
			{ who = "boss", text = "I am the boss. You are everybody else." },
			{ who = "wisp", text = "hello... do you drive ghosts" },
			{ who = "you", text = "Is that extra?" },
			{ who = "wisp", text = "i have not felt wind since 1987. please go fast" },
			{ who = "wisp", face = "happy" },
		},
		begin = "is the window open? i can't tell. i'm a ghost",
		way = { { 0.3, "i used to be scared of the highway. then i died and it was fine" }, { 0.65, "my hair is moving! do i have hair?" }, { 0.9, "almost there already? aw" } },
		says = {
			fast = { "WHEEEEE", "faster than my own funeral!", "this is the best day of my afterlife" }, slow = { "i float faster than this", "is something wrong with the gas?" },
			knock = { "ow. wait. no. i'm fine", "that went right through me" }, near = { "we almost had a roommate!", "ooh, close" }, wreck = { "now you are nearly a ghost too! come on, again" },
		},
		bye = { "that was more of a breeze. thank you though", "i felt it! a little! right here!", "WIND! REAL WIND! i'm telling everybody at the cemetery" },
		lost = "i think i'll haunt somebody else today",
	},
	{
		id = "cake", kind = "Parcel", who = "dragon", title = "One cake, five floors, no lid", short = "Gently",
		road = "City", metres = 2200, traffic = 0.45, time = 3, needs = 1, cash = 1100,
		likes = { start = 100, knock = 34, brake = { 5.5, 7 }, turn = { 5.5, 6 } }, stars = { 45, 78 },
		chat = {
			{ who = "boss", text = "A very big man wants something delivered. He has a dragon on his car. Be polite." },
			{ who = "dragon", text = "I NEED A DRIVER." },
			{ who = "you", text = "For what?" },
			{ who = "dragon", text = "a wedding cake. it has little sugar roses. i made them myself" },
			{ who = "dragon", face = "sad" },
			{ who = "dragon", text = "please be careful with her" },
		},
		begin = "she is on the back seat. i put a belt on her",
		way = { { 0.35, "how are the roses. tell me about the roses" }, { 0.7, "i am not crying. it is flour" } },
		says = {
			brake = { "THE THIRD FLOOR IS MOVING", "softly! softly!" }, turn = { "she leans! SHE LEANS!", "round cakes do not like round corners" },
			knock = { "what was that. what was that sound", "not the roses..." }, near = { "why was that so close" }, wreck = { "..... i have a spare. go. go!" },
		},
		bye = { "it is... modern art now. they will eat it anyway", "one rose is missing. nobody will know. i will know", "every single rose. i could hug you. i will hug you" },
		lost = "it is soup. you brought them cake soup",
	},
	{
		id = "nap", kind = "Taxi", who = "neko", title = "Do not wake the passenger", short = "Smooth and quiet",
		road = "City", metres = 2600, traffic = 1, time = 1, needs = 3, cash = 1300,
		likes = { start = 70, knock = 30, brake = { 5, 9 }, turn = { 5, 7 }, slow = { 35, 1.2 }, horn = 9, near = -2, calm = 0.9 },
		chat = {
			{ who = "neko", text = "need a ride. also need a nap. same time ok?" },
			{ who = "boss", text = "I respect this one." },
			{ who = "neko", text = "if i wake up i get grumpy and then i win every race for a week" },
			{ who = "neko", face = "calm" },
			{ who = "neko", text = "zzz" },
			{ who = "boss", text = "She sent that while asleep. A legend." },
		},
		begin = "mmh. five more minutes",
		way = { { 0.4, "no mom, the fish can drive itself" }, { 0.75, "zzz... first place... zzz" } },
		says = {
			brake = { "mrrrp?!", "who moved the bed" }, turn = { "rolling... rolling...", "the pillow is escaping" }, horn = { "WHO IS HONKING", "that is not a lullaby" },
			knock = { "HSSS", "i am awake and it is your fault" }, slow = { "zzz... are we parked... zzz" }, near = { "...something went whoosh" }, wreck = { "that dream had a very loud ending" },
		},
		bye = { "worst nap of my life. still a nap though", "nice. i only fell off twice", "best nap in a moving object. you may pet the car" },
		lost = "i'm walking. with my eyes closed",
	},
	{
		id = "sea", kind = "Taxi", who = "fizz", title = "A vending machine goes to the beach", short = "Mind the cans",
		road = "Rural", sight = "Coast", metres = 3000, traffic = 0.45, time = 1, needs = 5, cash = 1600,
		likes = { start = 75, knock = 26, brake = { 7, 5 }, turn = { 6.5, 4.5 }, slow = { 40, 1 }, calm = 0.55 },
		chat = {
			{ who = "fizz", text = "BZZT. HELLO. I HAVE STOOD AT ONE CORNER FOR NINE YEARS." },
			{ who = "fizz", text = "PEOPLE BUY 'SEA BREEZE' FLAVOUR FROM ME. I HAVE NEVER SEEN THE SEA." },
			{ who = "you", text = "How do we get you into the car?" },
			{ who = "boss", text = "Do not ask. Lift with your legs." },
			{ who = "fizz", face = "happy" },
		},
		begin = "I AM IN A CAR. PLEASE INSERT ROAD.",
		way = { { 0.25, "WHAT IS THAT GREEN STUFF. IS IT LIME FLAVOUR?" }, { 0.55, "I SMELL SALT. OR IT IS MY WIRING." }, { 0.85, "IS THAT... BLUE?" } },
		says = {
			brake = { "CLONK. THAT WAS A COLA." }, turn = { "MY CANS ARE ALL ON ONE SIDE.", "LEMONADE IS LEAKING. I AM EMOTIONAL." },
			knock = { "YOU GET ONE FREE DRINK. ALL OF YOU. IT IS EVERYWHERE.", "ERROR. ERROR. OUCH." }, near = { "THAT CAR WAS NOT A CUSTOMER." }, slow = { "I MOVED FASTER WHEN I DID NOT MOVE." }, wreck = { "RESTARTING... HELLO. I HAVE NEVER SEEN THE SEA." },
		},
		bye = { "IT IS BIG. I AM MOSTLY EMPTY BUT HAPPY.", "IT IS SO WET. LIKE THE INSIDE OF ME.", "IT IS THE BIGGEST DRINK IN THE WORLD. THANK YOU." },
		lost = "I WANT TO GO BACK TO MY CORNER.",
	},
	{
		id = "gran", kind = "Taxi", who = "gran", title = "Granny is late for bingo", short = "Show off",
		road = "City", metres = 2800, traffic = 2, time = 0, needs = 7, cash = 1900,
		likes = { start = 40, knock = 18, near = 13, fast = { 120, 1.4 }, slow = { 75, 3.2 } },
		chat = {
			{ who = "gran", text = "Hello dear. Bingo starts in five minutes and the bus driver keeps STOPPING." },
			{ who = "you", text = "At bus stops?" },
			{ who = "gran", text = "Excuses. Squeeze past a few of them, will you? It is good for my heart." },
			{ who = "boss", text = "I am hiding under the seat for this one." },
			{ who = "gran", face = "wow" },
		},
		begin = "I have my helmet on, dear. Off we go",
		way = { { 0.3, "I raced before the war. No, dear, the bakery war" }, { 0.6, "Is that the sound it makes? Mine was louder" }, { 0.9, "I can smell the bingo!" } },
		says = {
			near = { "HA! Did you see his face?", "Closer next time, dear!", "Oh, that tickled!", "My knees feel thirty again!" }, slow = { "I knit faster than this", "Are we waiting for somebody, dear?" }, fast = { "THAT'S the spirit!" },
			knock = { "Paint grows back, dear", "Touching is cheating!" }, wreck = { "Again! Again!" },
		},
		bye = { "Well, we got here. I will take the bus home", "Lovely! I only closed my eyes once", "You drive like my late husband. Beautifully, and with no brakes" },
		lost = "I think I'll jog, dear",
	},
	{
		id = "slash", kind = "Race", who = "slash", title = "Slash wants his parking spot back", short = "Beat him",
		road = "City", metres = 3400, traffic = 0.45, time = 2, needs = 9, cash = 2500, gift = "wrap.Slash", pace = 116, passes = 5,
		chat = {
			{ who = "slash", text = "yo. odd job people. i'm SLASH. fastest in the city" },
			{ who = "slash", text = "your cat parked in my spot" },
			{ who = "boss", text = "I sat in it. It is mine now. That is the law." },
			{ who = "slash", text = "RACE ME. if i lose you can have the spot AND my design" },
			{ who = "slash", face = "wow" },
			{ who = "boss", text = "Win this and I will let you hold the phone." },
		},
		begin = "try to keep up!! or don't!! i don't care!!",
		way = { { 0.3, "is that all you got" }, { 0.6, "ok wait you're kind of fast" }, { 0.85, "no no no no no" } },
		says = {
			ahead = { "HEY. that's MY front", "come back here!!" }, behind = { "see ya!!", "nice view of my bumper, huh" }, knock = { "watch the PAINT" }, near = { "show-off" }, wreck = { "haha. wait. are you ok?" },
		},
		bye = { "ok. OK. you win. i had something in my eye", "how did you DO that. teach me. no. don't", "best race of my life. do you want to be friends or something" },
		lost = "I WON!! did you see that?! ok we can go again if you want",
	},
} :: { Job }

function Jobs.find(id: any): Job?
	for _, job in Jobs.list do
		if job.id == id then
			return job
		end
	end
	return nil
end

-- Stars gathered so far. done: stars by job.
function Jobs.stars(done: { [string]: number }): number
	local sum = 0
	for _, job in Jobs.list do
		sum += done[job.id] or 0
	end
	return sum
end

-- Whether a job has come in yet: enough stars, and the one before it is done.
function Jobs.isOpen(done: { [string]: number }, id: string): boolean
	for i, job in Jobs.list do
		if job.id == id then
			return i == 1 or (Jobs.stars(done) >= job.needs and (done[Jobs.list[i - 1].id] or 0) > 0)
		end
	end
	return false
end

-- Reads what was saved, however broken.
function Jobs.read(saved: any): { [string]: number }
	local out = {}
	if type(saved) == "table" then
		for _, job in Jobs.list do
			local stars = saved[job.id]
			if type(stars) == "number" and stars >= 1 and stars <= 3 then
				out[job.id] = math.floor(stars)
			end
		end
	end
	return out
end

-- The old taxi gets something on top.
function Jobs.bonus(car: any): number
	return if car == "taxi" then 1.2 else 1
end

-- What it pays: a third of the money for every star that is new, and a little for doing it again.
function Jobs.pay(job: Job, before: number, stars: number): number
	return math.floor(job.cash / 3 * math.max(stars - before, 0) + (if before > 0 then job.cash * 0.08 * stars else 0) + 0.5)
end

return Jobs
